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
# Usage:
#   use CWF::Validate::Consistency qw(validate);
#   my @violations = validate($git_root);
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use Carp qw(croak);
use POSIX ();
use File::Basename qw(basename);
use CWF::MarkdownParser qw(extract_field);
use CWF::TaskState qw(status_get);
use CWF::TaskPath qw(get_parent get_depth parse_dirname version_compare
                     list_task_dirs list_md_files);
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

# Build a node record for one task directory. Scans its direct .md files for the
# recorded branch (first **Branch**), activity (any recognised non-terminal
# status), completeness (a status was seen and none was non-terminal), and the
# inline **Task**-vs-directory violations.
sub _build_node {
    my ($path, $dir_num, $dir_name) = @_;
    # list_md_files returns FULL PATHS, applies the -f test, and sorts by
    # basename — so there is no re-join here, and a literal swap that kept one
    # would open "$path/$path/x.md", where extract_field returns 'Unknown' for
    # every field and the validator reports a clean tree it never read.
    my @md = list_md_files($path);

    my ($branch, $active, $saw_status) = (undef, 0, 0);
    my @task_violations;
    for my $file (@md) {
        my ($fnum, $fbranch, $fstatus) = _extract_fields($file);
        if (defined $fnum && $fnum ne $dir_num) {
            push @task_violations, _violation(
                $file, '**Task**', $fnum, $dir_num,
                "Update **Task**: $fnum to **Task**: $dir_num in $file to match directory name $dir_name");
        }
        $branch //= $fbranch if defined $fbranch;
        if (defined $fstatus) { $saw_status = 1; $active = 1 unless $TERMINAL_STATUSES{$fstatus}; }
    }
    return {
        num   => $dir_num, path => $path, branch => $branch,
        active => $active, complete => ($saw_status && !$active) ? 1 : 0,
        task_violations => \@task_violations,
    };
}

# Recursively collect task nodes under $dir. list_task_dirs sorts by basename
# per level (matching the prior flat `sort @task_dirs`, so a flat repo's
# **Task** violation order is unchanged) and applies the parse_dirname node-gate.
#
# Symlink containment is a FILTER ON THE CALL, not an ordering rule inside the
# loop: written that way there is no position for it to be in, so no later edit
# can move it after the descent. list_task_dirs applies a link-following -d, so
# a symlink-to-directory is returned here and filtered out while a
# symlink-to-file never appears at all — the same selected set the old
# -l-before--d ordering produced. The stat does follow the link, but nothing
# under it is opened or read, and this grep is what keeps traversal inside
# implementation-guide/.
sub _collect_nodes {
    my ($dir, $nodes, $violations) = @_;
    my @dirs = grep { !-l $_ } list_task_dirs($dir);

    for my $full (@dirs) {
        my $e = basename($full);
        my ($num) = parse_dirname($e);
        next unless defined $num;   # already gated in list_task_dirs; belt-and-braces

        # ONE trap for the whole loop body. _build_node has exactly one caller,
        # so this catches every croak the conversion can raise below the top,
        # including a child level's own list_task_dirs croak arriving through
        # the recursion.
        eval {
            my $node = _build_node($full, $num, $e);
            if ($node) {
                push @$nodes, $node;
                push @$violations, @{ $node->{task_violations} };
                _collect_nodes($full, $nodes, $violations);   # nested subtasks
            }
            1;
        } or do {
            my $err = $@;
            # RETHROW ANYTHING THIS TRAP DOES NOT RECOGNISE. The eval also covers
            # _extract_fields and status_get, which have nothing to do with
            # enumeration; relabelling their failures "cannot read task
            # directory" would hand an operator a fix instruction (chmod it, or
            # delete it) for a directory that is perfectly readable.
            die $err unless index($err, $CWF::TaskPath::UNREADABLE_PREFIX) >= 0;

            # A VIOLATION, not a warn. This module's return value is one term of
            # @all_violations in cwf-manage, so only a violation reaches the exit
            # code; a warn would leave "validate: OK" printing and every machine
            # consumer seeing green over a subtree that was never read.
            #
            # $@ is deliberately NOT interpolated: it carries a filesystem-derived
            # path, and validator-visible text uses clamp_name's never-echo policy
            # (matching CWF::Validate::Workflow), not TaskPath's strip-and-print.
            my $label = CWF::TaskLayout::clamp_name($e)
                     // "task $num (directory name not printable)";
            push @$violations, _violation(
                "$label/", '**Readable**', 'unreadable', 'readable',
                "Cannot read task directory $label — its subtree was NOT validated. "
              . "Fix the directory's permissions or remove it, then re-run.");
        };
    }
}

# validate($git_root)
# Returns: list of violation hashrefs
sub validate {
    my ($git_root) = @_;
    my $ig_dir = "$git_root/implementation-guide";

    # No -d pre-gate. It duplicated a check list_task_dirs now owns (buying a
    # TOCTOU gap for nothing) and, being false for EACCES on an ancestor as well
    # as for ENOENT, it turned an unreadable tree into an empty violation list.
    # An absent implementation-guide/ still yields no violations — that is
    # list_task_dirs' ENOENT contract — but an unreadable one is now FATAL here:
    # no answer about the task tree is correct if the tree cannot be read. The
    # per-directory traps in _collect_nodes cover descendants; this level is
    # deliberately outside them.
    my (@nodes, @violations);
    eval { _collect_nodes($ig_dir, \@nodes, \@violations); 1 }
        or croak "[CWF] Consistency: cannot validate the task tree under $ig_dir: $@";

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
        push @violations, _violation(
            "$n->{path}/", '**Branch**', $n->{branch}, $current,
            "Task $n->{num} has active files but **Branch**: $n->{branch} does not match "
          . "current branch $current. Either checkout the task branch or update the Branch field.");
    }

    # Completeness pass: a complete node must have no active descendant.
    for my $c (@nodes) {
        next unless $c->{complete};
        my @active_desc = grep { $_->{active} && _is_ancestor($c->{num}, $_->{num}) } @nodes;
        next unless @active_desc;
        my ($near) = sort { get_depth($a->{num}) <=> get_depth($b->{num})
                            || version_compare($a->{num}, $b->{num}) } @active_desc;
        push @violations, _violation(
            "$c->{path}/", '**Status**', "complete (task $c->{num})",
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
