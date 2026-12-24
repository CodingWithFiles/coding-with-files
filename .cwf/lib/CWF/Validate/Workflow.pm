package CWF::Validate::Workflow;
#
# CWF::Validate::Workflow - Validate phase file fields
#
# Scans every task directory under implementation-guide/, subtasks included
# (Task 288), and checks that each workflow .md file has a valid Status value
# and a ## Status section. A task directory it cannot read is a violation.
#
# Usage:
#   use CWF::Validate::Workflow qw(validate);
#   my @violations = validate($git_root);
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use CWF::TaskState qw(status_get status_is_valid);
use CWF::TaskLayout ();
use CWF::TaskPath ();
use CWF::WorkflowFiles ();
use CWF::Common ();
use CWF::ArtefactHelpers ();

our @EXPORT_OK = qw(validate off_set_files off_set_scan unrecorded_count malformed_type_headers
                    unmigrated_count unrecorded_tasks malformed_type_header_tasks unmigrated_tasks
                    pool_read undetected_format_tasks unsupported_tasks);

# Off-set phase files seen by the last validate() call: files SHAPED like a
# workflow phase file that are not in their task type's phase set. A leftover
# c-design-plan.md in a chore directory is the worked example.
#
# REPORTED, NEVER BLOCKING — which is why these come back through an accessor
# rather than as violations, following the same split CWF::Validate::SectionRefs
# already uses for its coverage gaps. An off-set file is not evidence of damage:
# a task created before its type's phase set changed, or migrated between format
# versions, carries them legitimately. This repository has five such directories
# today, all of them v1.0/v2.0-era, and reporting them as violations would make
# `cwf-manage validate` permanently red over artefacts nobody should touch —
# which is how a gate stops being read.
#
# Each entry is { task => <clamped dirname>, path => <dirname, or undef when
# withheld>, names => [...], hidden => N }.
my @OFF_SET;
sub off_set_files { return @OFF_SET }

# How complete the last off-set report was (Task 287), for a caller that must
# tell "no off-set file" from "not looked at": listed is 0 when the task tree
# could not be listed; dirs is every task directory listed; unchecked is each
# one whose own listing failed or whose type's set could not be determined.
my %SCAN;
sub off_set_scan {
    return { listed    => $SCAN{listed} // 0,
             dirs      => { %{ $SCAN{dirs} // {} } },
             unchecked => { %{ $SCAN{unchecked} // {} } } };
}

# Tasks the record-phase-sets migration would record, seen by the last
# validate() call (Task 285). Reported, never blocking, like @OFF_SET: an
# unrecorded task is an upgrade not yet run, not damage. TOP-LEVEL tasks only —
# the subtask walk (Task 288) checks Status and nothing else, and never touches
# this or the other reports — so the migration's own report, which walks
# subtasks too, is the authoritative count.
#
# Since Task 286 the record has two halves, and a task missing EITHER — its
# phase set, or its recorded-type header — is counted once, on the same line:
# the migration backfills both.
#
# Each count is the size of a list of top-level task-paths (Task 307), so the
# phase baseline can name what the count counts.
my @UNRECORDED;
sub unrecorded_count { return scalar @UNRECORDED }
sub unrecorded_tasks { return @UNRECORDED }

# Tasks whose recorded-type header is present but unusable (malformed, a number
# not matching the directory, an unsupported type), seen by the last validate()
# call (Task 286). Reported, never blocking: the status path sets such a header
# aside and uses the directory's type, and a real type forgery is the history
# check's `type-changed` violation. Its own line, because the migration will
# not overwrite it — a human has to look.
my @MALFORMED_HEADERS;
sub malformed_type_headers      { return scalar @MALFORMED_HEADERS }
sub malformed_type_header_tasks { return @MALFORMED_HEADERS }

# Top-level task trees at a format version older than the pool's, seen by the
# last validate() call (Task 302.6, D10): an upgrade not yet run, reported and
# never blocking. Zero while the pool is not newer, so nothing is said before
# there is anything to migrate to.
my @UNMIGRATED;
sub unmigrated_count { return scalar @UNMIGRATED }
sub unmigrated_tasks { return @UNMIGRATED }

# How complete the unmigrated list is (Task 307): whether the pool version was
# read, and each top-level task whose format could not be detected. Without
# both, "not in the list" cannot be told from "not looked at".
my $POOL_READ = 0;
my @UNDETECTED;
sub pool_read               { return $POOL_READ }
sub undetected_format_tasks { return @UNDETECTED }

# Tasks at any depth in the v2.0 format, which this version no longer reads
# (Task 308): task-paths, reported and never blocking. Found whether or not the
# pool version could be read.
my @UNSUPPORTED;
sub unsupported_tasks { return @UNSUPPORTED }

# validate($git_root) - scan all workflow files and check status values
# Returns: list of violation hashrefs
sub validate {
    my ($git_root) = @_;
    my @violations;
    my %reads;    # git's answers, shared by this one run, which writes nothing
    @OFF_SET = ();
    %SCAN = (listed => 0, dirs => {}, unchecked => {});
    @UNRECORDED = ();
    @MALFORMED_HEADERS = ();
    @UNMIGRATED = ();
    $POOL_READ = 0;
    @UNDETECTED = ();
    @UNSUPPORTED = ();

    my $ig_dir = "$git_root/implementation-guide";
    # lstat and ENOENT, not -d: -d follows links and is also false on EACCES, so
    # a dangling or unreachable root would read as "no task tree" — green.
    lstat $ig_dir or do { return () if $!{ENOENT}; };

    # This module is the ONE reporter of an unreadable directory, the root
    # included (Task 289.4): CWF::Validate::Consistency skips what it cannot
    # read and reports nothing for it.
    my ($nodes, @unreadable) = _walk($ig_dir);
    return @unreadable unless $nodes;
    my (undef, @nodes) = @$nodes;
    $SCAN{listed} = 1;

    # Two passes, so every top-level violation still precedes every subtask one.
    # The off-set and record checks take the root AS CONFIGURED, not the walk's
    # resolved one: record_candidate refuses a symlink anywhere on the path, the
    # base included, as the migration's own run does.
    my $pool = eval { CWF::WorkflowFiles::pool_version() };
    $POOL_READ = defined $pool ? 1 : 0;
    for my $node (grep { $_->{rel} !~ m{/} } @nodes) {
        $SCAN{dirs}{ $node->{rel} } = 1;
        push @violations, _check_files($node, \%reads);
        _collect_off_set("$ig_dir/$node->{rel}", $node->{rel}, $ig_dir);
        my ($v) = _classify_format($ig_dir, $node);
        push @UNDETECTED, $node->{rel} if defined $pool && !defined $v;
        push @UNMIGRATED, $node->{rel}
            if defined $pool && defined $v && $v eq '2.1' && CWF::Common::version_cmp($pool, $v) > 0;
    }
    push @violations, @unreadable;
    for my $node (grep { $_->{rel} =~ m{/} } @nodes) {
        push @violations, _check_files($node, \%reads);
        # A subtask whose phase files disagree is reported beside the top-level
        # ones. One with nothing to read (format-version-unknown: empty, notes
        # only, a digit-named folder that is no task) is not: the walk yields
        # every digit-leading directory, and none of those blocks a baseline.
        my (undef, $refused) = _classify_format($ig_dir, $node);
        push @UNDETECTED, $node->{rel} if $refused && $refused ne 'format-version-unknown';
    }
    return @violations;
}

# Detect a node's format and record a v2.0 task in @UNSUPPORTED. Returns
# ($version, undef), or (undef, $refused): the refusal class, or 'unreadable'.
# Only a format refusal or an unreadable directory is caught: anything else is
# a fault, never a quiet zero.
sub _classify_format {
    my ($ig_dir, $node) = @_;
    my $v = eval { CWF::TaskPath::detect_format("$ig_dir/$node->{rel}") };
    unless (defined $v) {
        my $e = $@ || "detect_format returned no version for $node->{rel}\n";
        return (undef, 'unreadable') if CWF::TaskPath::is_unreadable($e);
        my ($class) = CWF::TaskPath::trap_format_version($e);
        return (undef, $class);
    }
    push @UNSUPPORTED, $node->{rel} if $v eq '2.0';
    return ($v, undef);
}

# One walk of the tree below $ig_dir. Returns ([$root, @nodes], @unreadable),
# or (undef, $root_violation) when the root itself cannot be walked.
sub _walk {
    my ($ig_dir) = @_;
    my @unreadable;

    # The ROOT is configuration, not tree content, so it is the one link this
    # resolves; the walker refuses any symlink at or below what it is given.
    my $nodes = eval {
        # Present (the caller lstat-ed it) but not a directory: no tree to read,
        # which is not the same as no tree.
        my $root = CWF::TaskPath::resolve_task_root($ig_dir)
            // CWF::TaskPath::unreadable('not a directory', '');
        [ $root, CWF::TaskPath::walk_task_tree($root,
            include       => qr/\A\d/a,
            on_unreadable => sub {
                my ($rel) = @_;
                push @unreadable, _unreadable(CWF::TaskLayout::report_label($rel));
                # A top-level directory is in the scan report even unread.
                $SCAN{dirs}{$rel} = $SCAN{unchecked}{$rel} = 1 unless $rel =~ m{/};
            }) ];
    } or do {
        # A bug is not a filesystem state: only an unreadable error becomes a
        # violation. Its detail is never used; it carries a filesystem path.
        CWF::TaskPath::trap_unreadable($@);
        return (undef, _unreadable('implementation-guide'));
    };
    return ($nodes, @unreadable);
}

# The Status checks of one walker node's workflow files: regular files only,
# so a symlinked phase file is never read.
sub _check_files {
    my ($node, $reads) = @_;
    return map { _check_file("$node->{full_path}/$_", $node->{rel}, $_, $reads) }
           grep { _is_workflow_file($_) } @{ $node->{files} };
}

# Consistency's wording for a directory whose subtree was not read.
sub _unreadable {
    my ($label) = @_;
    return _violation("$label/", '**Readable**', 'unreadable', 'readable',
        "Cannot read task directory $label — its subtree was NOT validated. "
      . "Fix the directory's permissions or remove it, then re-run.");
}

# The off-set report for one task directory.
#
# This validator keeps its OWN classifier (_is_workflow_file below) and does not
# delegate the file checks above to CWF::TaskLayout — a decision, not an oversight.
# validate() scans EVERY task directory, including ones whose name does not
# parse and whose type is unsupported; those now resolve determined => 0, so a
# delegating validator would check no files at all in precisely the most
# malformed directories. That is a validator regression wearing a
# consolidation's clothes. It takes the owner's off_set report as an ADDITION to
# what it already does, not as a replacement for it.
sub _collect_off_set {
    my ($task_path, $task_dir, $ig_dir) = @_;

    my $cmp = do {
        # An undeterminable directory produces no off-set report, and that is
        # right: "not in this type's set" has no meaning when there is no set.
        # The condition is already carped one layer down; silence here would be
        # the only place it went unreported, which is why the carp is left to
        # reach the operator rather than being trapped.
        CWF::TaskLayout::compare($task_path);
    };

    # BEFORE the off-set return below: almost every task has no off-set file, so
    # counting after it would count almost nothing. The same decision the
    # migration makes (record_candidate never throws), with the compare this
    # pass already holds.
    my $rc = CWF::TaskLayout::record_candidate($task_path, undef,
                                               cmp => $cmp, base => $ig_dir);
    my $type_state = $rc->{type_state} // '';
    push @UNRECORDED, $task_dir if $rc->{state} eq 'candidate' || $type_state eq 'absent';
    push @MALFORMED_HEADERS, $task_dir if $type_state eq 'malformed';

    $SCAN{unchecked}{$task_dir} = 1 unless $cmp->{determined};
    return unless $cmp->{determined} && @{ $cmp->{off_set} };

    # CLAMPED. These names come from readdir and end up in operator- and
    # model-visible text; a name that fails the clamp is counted, never echoed.
    # An escaped rendering would still put attacker-chosen structure in front of
    # whoever reads the report, and the count is the whole of what an operator
    # needs in order to go and look.
    my (@safe, $hidden);
    $hidden = 0;
    for my $name (@{ $cmp->{off_set} }) {
        my $ok = CWF::TaskLayout::clamp_name($name);
        defined $ok ? push(@safe, $ok) : $hidden++;
    }

    # The TASK DIRECTORY name is clamped too. It is the one identifier this
    # report needs, and it carries an unfiltered slug.
    my $clamped = CWF::TaskLayout::clamp_name($task_dir);
    my $task = $clamped // '(unprintable task directory)';

    push @OFF_SET, { task => $task, path => (defined $clamped ? $task_dir : undef),
                     names => \@safe, hidden => $hidden };
    return;
}

# A task directory holds phase files and, since Task 251, sidecar artefacts that
# are not phases and have no status - the preserved plan-review reports
# (<plan_type>-review-reports.md). Selecting every .md made a sidecar look like a wf file
# missing its ## Status section, which is a violation report for a file that should never
# have been checked.
#
# Workflow files are the letter-prefixed v2.0/v2.1 names (a-plan.md, a-task-plan.md, ...)
# plus the bare v1.0 names, which carry no letter. Anything else in the directory is not a
# phase file.
my %V1_NAMES = map { $_ => 1 } qw(
    plan.md requirements.md design.md implementation.md
    testing.md rollout.md maintenance.md retrospective.md
);

sub _is_workflow_file {
    my ($name) = @_;
    return 1 if $name =~ /^[a-j]-[A-Za-z0-9-]+\.md$/;
    return 1 if $V1_NAMES{$name};
    return 0;
}

# Takes the directory relative to implementation-guide/, never a finished label,
# and builds the label itself, so no caller can skip the clamp.
sub _check_file {
    my ($file_abs, $rel_dir, $file, $reads) = @_;
    my @violations;

    my $status_value = status_get($file_abs);
    my $label = CWF::TaskLayout::report_label($rel_dir, $file);

    if ($status_value eq 'Unknown') {
        push @violations, _violation(
            $label,
            '## Status / **Status**',
            '(missing)',
            'a ## Status section containing **Status**: <value>',
            "Add a ## Status section to $label with a valid status value",
        );
    } elsif (!status_is_valid($status_value)) {
        my $shown = CWF::TaskLayout::clamp_status_value($status_value) // '(withheld)';
        push @violations, _violation(
            $label,
            '**Status**',
            $shown,
            'a valid status from cwf-project.json',
            "Change **Status**: $shown to a valid value in $label",
        );
    }
    push @violations, _agent_close_violation($file_abs, $label, $file, $reads)
        if $status_value eq 'Finished';

    return @violations;
}

# A Finished v2.2 phase closed at the round limit with no owner record must be
# one the limit decision closes, from the records alone (Task 305, c- D8). One
# closed below the limit is not examined: the closure gate judged it. Only
# a latest round that records its `limit` is examined: rounds written before
# that line existed are not (AC19). Every failure is reported, never skipped.
sub _agent_close_violation {
    my ($file_abs, $label, $file, $reads) = @_;
    my $letter = CWF::WorkflowFiles::phase_letter_of($file) // return ();
    my $bad = sub {
        my ($actual, $repair) = @_;
        _violation($label, 'review round limit', $actual, 'an agent close the records allow',
            $repair
            ? "No owner waiver settles this: " . $repair
            : "The phase was committed at its review round limit, and its records do not "
            . "allow an agent close. Put the range to the owner, who waives it (a waiver seal)");
    };
    my @r = eval {
        require File::Basename;
        my $task_dir = File::Basename::dirname($file_abs);
        # Once per task: it reads the header of every phase file.
        my $version = $reads->{format}{$task_dir} //= CWF::TaskPath::detect_format($task_dir);
        return () unless CWF::TaskState::shared_rounds($version)
                      && CWF::TaskState::version_resolves_findings($version, $letter);
        my $family = CWF::TaskState::letter_family($letter);
        my ($runs) = CWF::TaskState::phase_round_records($task_dir, family => $family,
                                                         letter => $letter);
        die "the review rounds cannot be listed\n" unless $runs;
        return () unless @$runs;
        # A round from before Task 305 records no limit: the rule does not reach it (AC19).
        my $rec = $runs->[-1]{record};
        return () unless $rec && defined $rec->{limit};
        my ($ans, $d) = CWF::TaskState::limit_decision($task_dir, $family, $letter, $file_abs,
                                                       records_only => 1, closed_under_old_rule => 1,
                                                       reads => $reads);
        return () if $ans eq 'agent-close' || $ans eq 'not-at-limit';
        return ($bad->($ans eq 'owner'
            ? CWF::TaskState::limit_owner_text($d->{condition}) . ": $d->{detail}"
            : $ans, $ans eq 'owner' ? CWF::TaskState::limit_repair_text($d->{condition}) : undef));
    };
    return @r unless $@;
    return ($bad->('cannot be decided: ' . CWF::ArtefactHelpers::one_line($@)));
}

sub _violation {
    my ($file, $field, $actual, $expected, $fix) = @_;
    return {
        category => 'WORKFLOW',
        file     => $file,
        field    => $field,
        actual   => $actual,
        expected => $expected,
        fix      => $fix,
    };
}

1;
