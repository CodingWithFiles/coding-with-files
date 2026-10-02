package CWF::Validate::Consistency;
#
# CWF::Validate::Consistency - Cross-file consistency checks
#
# Checks, across the whole task hierarchy (every nesting depth):
#   - task directory names match the **Task** number recorded in their files
#   - the git branch is consistent with active tasks, judged by the task
#     hierarchy (an active ancestor of the current branch's task is fine;
#     siblings and off-chain tasks are not)
#   - a task in a terminal status has no descendant still active (the
#     parent/child completeness asymmetry)
#
# A directory it cannot read, the task root included, is SKIPPED and yields no
# violation from this module (Task 289.4). CWF::Validate::Workflow is the one
# reporter of an unreadable directory, so a caller must run both: alone, this
# module reads an unreadable tree as a clean one. cwf-manage validate does.
#
# Usage:
#   use CWF::Validate::Consistency qw(validate);
#   my @violations = validate($git_root);
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use POSIX ();
use CWF::MarkdownParser qw(extract_field);
use CWF::TaskState qw(status_get);
use CWF::TaskPath qw(get_parent get_depth parse_dirname version_compare
                     resolve_task_root walk_task_tree);
use CWF::TaskLayout ();
use CWF::WorkflowFiles ();

our @EXPORT_OK = qw(validate);

my %TERMINAL_STATUSES = map { $_ => 1 } qw(Finished Skipped Cancelled);

# True iff $anc_num is an ancestor of $node_num, by exact-equality walk of the
# get_parent chain (structurally rejects numeric near-misses: 1 vs 11,
# 1.1 vs 1.10). Built from the dotted-number string, not a node-pointer walk,
# so a missing intermediate directory does not break the chain.
sub _is_ancestor {
    my ($anc_num, $node_num) = @_;
    my $p = get_parent($node_num);
    while (defined $p) {
        return 1 if $p eq $anc_num;
        $p = get_parent($p);
    }
    return 0;
}

# Build a node record for one walker node. Scans its direct .md files (the
# walker's `files`: regular files only, so a symlinked one is never read) for
# the recorded branch (first **Branch**), activity (any recognised non-terminal
# status), completeness (a status was seen and none was non-terminal), and the
# inline **Task**-vs-directory violations.
sub _build_node {
    my ($wnode) = @_;
    my ($path, $rel, $dir_num) = @$wnode{qw(full_path rel num)};

    my ($branch, $active, $saw_status) = (undef, 0, 0);
    my @task_violations;
    for my $name (grep { /\.md\z/ } @{ $wnode->{files} }) {
        my ($fnum, $fbranch, $fstatus) = _extract_fields("$path/$name");
        if (defined $fnum && $fnum ne $dir_num) {
            my $label = CWF::TaskLayout::report_label($rel, $name);
            my $shown = CWF::TaskLayout::clamp_name($fnum) // '(withheld)';
            push @task_violations, _violation(
                $label, '**Task**', $shown, $dir_num,
                "Update **Task**: $shown to **Task**: $dir_num in $label to match its directory (task $dir_num)");
        }
        $branch //= $fbranch if defined $fbranch;
        if (defined $fstatus) { $saw_status = 1; $active = 1 unless $TERMINAL_STATUSES{$fstatus}; }
    }
    return {
        num   => $dir_num, label => CWF::TaskLayout::report_label($rel), branch => $branch,
        active => $active, complete => ($saw_status && !$active) ? 1 : 0,
        task_violations => \@task_violations,
    };
}

# validate($git_root)
# Returns: list of violation hashrefs
sub validate {
    my ($git_root) = @_;
    my $ig_dir = "$git_root/implementation-guide";

    # One walk from the resolved root. An absent root yields no nodes; an
    # unreadable one, or one that is not a directory, yields none either, and an
    # unreadable directory below it is skipped with its subtree: Workflow reports
    # each (see the header). Anything else — a broken tree, a bug — propagates.
    my @wnodes = eval {
        my $root = resolve_task_root($ig_dir);
        defined $root ? walk_task_tree($root,
            select        => sub { my @p = parse_dirname($_[0]); scalar @p },
            on_unreadable => sub { }) : ();
    };
    if (my $err = $@) {
        CWF::TaskPath::rethrow_if_broken($err);
        die $err unless index($err, $CWF::TaskPath::UNREADABLE_PREFIX) >= 0;
    }

    my (@nodes, @violations);
    for my $w (@wnodes) {
        my $node = _build_node($w);
        push @nodes, $node;
        push @violations, @{ $node->{task_violations} };
    }

    my $current = _current_branch($git_root);

    # Leaf = the unique node recording the current branch; 0 or >1 => fail closed.
    my @leaves = grep { defined $_->{branch} && defined $current
                        && $_->{branch} eq $current } @nodes;
    my $leaf = (@leaves == 1) ? $leaves[0] : undef;

    # Branch pass (directional): flag active nodes off the leaf's ancestry chain.
    for my $n (@nodes) {
        next unless $n->{active} && defined $n->{branch} && defined $current;
        next if $n->{branch} eq $current;                       # on its own branch
        next if $leaf && _is_ancestor($n->{num}, $leaf->{num}); # ancestor of leaf
        # A branch is slash-separated, so it is clamped as a task-path is.
        my ($recorded, $now) = map { CWF::TaskLayout::clamp_task_path($_) // '(withheld)' }
                               $n->{branch}, $current;
        push @violations, _violation(
            "$n->{label}/", '**Branch**', $recorded, $now,
            "Task $n->{num} has active files but **Branch**: $recorded does not match "
          . "current branch $now. Either checkout the task branch or update the Branch field.");
    }

    # Completeness pass: a complete node must have no active descendant.
    for my $c (@nodes) {
        next unless $c->{complete};
        my @active_desc = grep { $_->{active} && _is_ancestor($c->{num}, $_->{num}) } @nodes;
        next unless @active_desc;
        my ($near) = sort { get_depth($a->{num}) <=> get_depth($b->{num})
                            || version_compare($a->{num}, $b->{num}) } @active_desc;
        push @violations, _violation(
            "$c->{label}/", '**Status**', "complete (task $c->{num})",
            "active descendant $near->{num}",
            "Task $c->{num} is complete but descendant $near->{num} is still active — "
          . "reopen $c->{num} or finish $near->{num}.");
    }

    return @violations;
}

my $TASK_REF_SECTION_RE = $CWF::WorkflowFiles::TASK_REFERENCE_RE;

sub _extract_fields {
    my ($file) = @_;

    my $task_num = extract_field($file, $TASK_REF_SECTION_RE, qr/^-?\s*\*\*Task\*\*:\s*(\S+)/);
    my $branch   = extract_field($file, $TASK_REF_SECTION_RE, qr/^-?\s*\*\*Branch\*\*:\s*(\S+)/);
    my $status   = status_get($file);

    return (
        ($task_num ne 'Unknown' ? $task_num : undef),
        ($branch   ne 'Unknown' ? $branch   : undef),
        ($status   ne 'Unknown' ? $status   : undef),
    );
}

# List-form, no shell: $git_root is a checkout path, and the backtick form this
# replaced protected it with double quotes, which stop word splitting but not
# `$` or command substitution.
sub _current_branch {
    my ($git_root) = @_;
    my $pid = open(my $ph, '-|');
    return undef unless defined $pid;
    if (!$pid) {
        open(STDERR, '>', '/dev/null');
        exec('git', '-C', $git_root, 'rev-parse', '--abbrev-ref', 'HEAD')
            or POSIX::_exit(127);
    }
    my $branch = <$ph>;
    close($ph);
    return undef unless defined $branch;
    chomp $branch;
    return $branch || undef;
}

sub _violation {
    my ($file, $field, $actual, $expected, $fix) = @_;
    return {
        category => 'CONSISTENCY',
        file     => $file,
        field    => $field,
        actual   => $actual,
        expected => $expected,
        fix      => $fix,
    };
}

1;
