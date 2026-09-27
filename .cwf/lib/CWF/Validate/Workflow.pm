package CWF::Validate::Workflow;
#
# CWF::Validate::Workflow - Validate workflow step file fields
#
# Scans all task directories under implementation-guide/ and checks
# that each workflow .md file has a valid Status value and a ## Status section.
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

our @EXPORT_OK = qw(validate off_set_files off_set_scan unrecorded_count malformed_type_headers);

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
# this pass walks top-level directories — so the migration's own report, which
# walks subtasks too, is the authoritative count.
#
# Since Task 286 the record has two halves, and a task missing EITHER — its
# phase set, or its recorded-type header — is counted once, on the same line:
# the migration backfills both.
my $UNRECORDED = 0;
sub unrecorded_count { return $UNRECORDED }

# Tasks whose recorded-type header is present but unusable (malformed, a number
# not matching the directory, an unsupported type), seen by the last validate()
# call (Task 286). Reported, never blocking: the status path sets such a header
# aside and uses the directory's type, and a real type forgery is the history
# check's `type-changed` violation. Its own line, because the migration will
# not overwrite it — a human has to look.
my $MALFORMED_HEADERS = 0;
sub malformed_type_headers { return $MALFORMED_HEADERS }

# validate($git_root) - scan all workflow files and check status values
# Returns: list of violation hashrefs
sub validate {
    my ($git_root) = @_;
    my @violations;
    @OFF_SET = ();
    %SCAN = (listed => 0, dirs => {}, unchecked => {});
    $UNRECORDED = 0;
    $MALFORMED_HEADERS = 0;

    my $ig_dir = "$git_root/implementation-guide";
    return () unless -d $ig_dir;

    opendir my $dh, $ig_dir or return ();
    my @task_dirs = grep { /^\d/ && -d "$ig_dir/$_" } readdir $dh;
    closedir $dh;
    $SCAN{listed} = 1;

    for my $task_dir (sort @task_dirs) {
        my $task_path = "$ig_dir/$task_dir";
        $SCAN{dirs}{$task_dir} = 1;
        opendir my $tdh, $task_path or do { $SCAN{unchecked}{$task_dir} = 1; next };
        my @md_files = grep { _is_workflow_file($_) && -f "$task_path/$_" } readdir $tdh;
        closedir $tdh;

        for my $md_file (sort @md_files) {
            my $file = "$task_path/$md_file";
            push @violations, _check_file($file);
        }

        _collect_off_set($task_path, $task_dir, $ig_dir);
    }

    return @violations;
}

# The off-set report for one task directory.
#
# This validator keeps its OWN classifier (_is_workflow_file below) and does not
# delegate the loop above to CWF::TaskLayout — a decision, not an oversight.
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
    $UNRECORDED++ if $rc->{state} eq 'candidate' || $type_state eq 'absent';
    $MALFORMED_HEADERS++ if $type_state eq 'malformed';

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

# A task directory holds workflow step files and, since Task 251, sidecar artefacts that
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

sub _check_file {
    my ($file) = @_;
    my @violations;

    my $status_value = status_get($file);

    if ($status_value eq 'Unknown') {
        push @violations, _violation(
            $file,
            '## Status / **Status**',
            '(missing)',
            'a ## Status section containing **Status**: <value>',
            "Add a ## Status section to $file with a valid status value",
        );
    } elsif (!status_is_valid($status_value)) {
        push @violations, _violation(
            $file,
            '**Status**',
            $status_value,
            'a valid status from cwf-project.json',
            "Change **Status**: $status_value to a valid value in $file",
        );
    }

    return @violations;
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
