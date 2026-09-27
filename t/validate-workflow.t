#!/usr/bin/env perl
#
# validate-workflow.t - Unit tests for CWF::Validate::Workflow
#
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";

BEGIN { use_ok('CWF::Validate::Workflow', qw(validate)) }

# Explicit, not transitive. CWF::Validate::Workflow uses it, so the clamp
# assertions below would pass without this line — until the day the validator
# stops using it and those assertions start testing a package that is not there.
use CWF::TaskLayout ();

sub write_md {
    my ($path, $content) = @_;
    open my $fh, '>', $path or die "Cannot write $path: $!";
    print $fh $content;
    close $fh;
}

#==============================================================================
# validate()
#==============================================================================

subtest 'validate() - missing implementation-guide returns empty list' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    my @v = validate($tmp);
    is(scalar @v, 0, 'no implementation-guide → no violations');
};

subtest 'validate() - valid md file returns no violations' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/implementation-guide/1-feature-test";
    make_path($dir);
    write_md("$dir/a-task-plan.md", "# Plan\n\n## Status\n**Status**: Backlog\n");

    my @v = validate($tmp);
    is(scalar @v, 0, 'valid status → no violations');
};

subtest 'validate() - file missing Status section returns violation' => sub {
    plan tests => 2;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/implementation-guide/2-feature-test";
    make_path($dir);
    write_md("$dir/a-task-plan.md", "# Plan\n\n## Description\nSome text.\n");

    my @v = validate($tmp);
    ok(@v > 0, 'missing Status section → violation');
    like($v[0]{actual}, qr/missing/, 'actual describes missing section');
};

subtest 'validate() - unknown status returns violation' => sub {
    plan tests => 2;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/implementation-guide/3-feature-test";
    make_path($dir);
    write_md("$dir/a-task-plan.md", "# Plan\n\n## Status\n**Status**: GibberishStatus\n");

    my @v = validate($tmp);
    ok(@v > 0, 'unknown status → violation');
    is($v[0]{actual}, 'GibberishStatus', 'actual shows the bad status value');
};

subtest 'validate() - all known statuses are valid' => sub {
    plan tests => 7;

    for my $status ('Backlog', 'In Progress', 'Testing', 'Finished', 'Blocked', 'Skipped', 'Cancelled') {
        my $tmp = tempdir(CLEANUP => 1);
        my $dir = "$tmp/implementation-guide/10-feature-test";
        make_path($dir);
        write_md("$dir/a-task-plan.md", "# Plan\n\n## Status\n**Status**: $status\n");

        my @v = validate($tmp);
        is(scalar @v, 0, "\"$status\" is a valid status");
    }
};

subtest 'validate() - sidecar artefacts in a task dir are not workflow files' => sub {
    plan tests => 4;

    # Task 251 added preserved plan-review reports alongside the wf files. They are not
    # phases, carry no status, and must not be reported as wf files missing one.
    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/implementation-guide/20-feature-test";
    make_path($dir);
    write_md("$dir/a-task-plan.md", "# Plan\n\n## Status\n**Status**: Finished\n");
    write_md("$dir/requirements-review-reports.md", "## Security Review\n\nno status here\n");
    write_md("$dir/design-review-reports.md",       "## Security Review\n\nno status here\n");

    my @v = validate($tmp);
    is(scalar @v, 0, 'sidecar review-reports files produce no violation');

    # The exclusion must be by shape, not by that one filename: any non-phase .md is out.
    write_md("$dir/NOTES.md", "# Scratch notes\n");
    @v = validate($tmp);
    is(scalar @v, 0, 'an arbitrary non-phase .md is not checked either');

    # ...and it must not silence a real workflow file.
    write_md("$dir/b-requirements-plan.md", "# Reqs\n\n## Description\nNo status.\n");
    @v = validate($tmp);
    is(scalar @v, 1, 'a letter-prefixed wf file missing Status is still caught');
    like($v[0]{file}, qr/b-requirements-plan\.md$/, 'the violation names the wf file');
};

subtest 'validate() - bare v1.0 workflow names are still checked' => sub {
    plan tests => 2;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/implementation-guide/21-feature-test";
    make_path($dir);
    write_md("$dir/plan.md", "# Plan\n\n## Description\nNo status.\n");

    my @v = validate($tmp);
    is(scalar @v, 1, 'v1.0 bare name has no letter prefix but is still a wf file');
    like($v[0]{file}, qr/plan\.md$/, 'the violation names it');
};

#==============================================================================
# The off-set report (Task 265)
#==============================================================================

subtest 'off_set_files() - a phase-shaped file outside the type set is reported' => sub {
    plan tests => 4;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/implementation-guide/30-chore-leftover";
    make_path($dir);
    # v2.1 marker, so the layout resolves against the v2.1 chore set.
    for my $n (qw(a-task-plan.md f-implementation-exec.md)) {
        write_md("$dir/$n", "# $n\n\n## Status\n**Status**: Backlog\n");
    }
    # chore has no c- phase. Real, readable, expected by nothing.
    write_md("$dir/c-design-plan.md", "# c\n\n## Status\n**Status**: Backlog\n");
    # Not phase-shaped: silent, with no allowlist saying so.
    write_md("$dir/README.md", "# readme\n");
    write_md("$dir/design-notes.md", "# notes\n");

    my @v = validate($tmp);
    my @r = CWF::Validate::Workflow::off_set_files();

    is(scalar @r, 1, 'one directory reported');
    is_deeply($r[0]{names}, ['c-design-plan.md'], 'and it names the off-set file');
    is($r[0]{task}, '30-chore-leftover', 'against the task directory it is in');

    # REPORTED, NEVER BLOCKING. An off-set file is not evidence of damage — a
    # task predating a phase-set change carries them legitimately — so it must
    # not reach the exit code. (c-design-plan.md carries a valid status, so any
    # violation here would be the off-set report leaking into @violations.)
    is(scalar @v, 0, 'and it is NOT a violation');
};

subtest 'off_set_files() - an unprintable name is counted, never echoed' => sub {
    plan tests => 4;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/implementation-guide/31-chore-hostile";
    make_path($dir);
    for my $n (qw(a-task-plan.md f-implementation-exec.md)) {
        write_md("$dir/$n", "# $n\n\n## Status\n**Status**: Backlog\n");
    }

    # A phase-shaped name carrying a control byte. It matches the phase-name
    # convention through the [a-z-] class, so it IS classified off-set — and
    # then must not be rendered. An escaped rendering would still put
    # attacker-chosen structure in front of whoever reads the report.
    my $nasty = "c-design\x01plan.md";
    my $made = eval { write_md("$dir/$nasty", "# x\n"); 1 };
    plan skip_all => 'filesystem rejects control bytes in names' unless $made;

    validate($tmp);
    my @r = CWF::Validate::Workflow::off_set_files();

    # The name does not match /\A[a-j]-[a-z-]+\.md\z/ (the \x01), so it is not
    # phase-shaped at all and is silent. That is the correct disposition and the
    # assertion says so rather than pretending the clamp was exercised.
    my $all = join ' ', map { (@{ $_->{names} }, $_->{task}) } @r;
    unlike($all, qr/\x01/, 'no control byte reaches the report');

    # NON-VACUITY, and it is what makes this subtest survive a widening of the
    # off-set regex. Today NFR4's "no unclamped name is echoed" is discharged by
    # the phase-name convention, not by the clamp — so the assertion above would
    # pass even if clamp_name were deleted. This pins the reason: the hostile
    # name is silent because it is not phase-shaped. The day the convention
    # widens, this assertion fails and points at the clamp becoming load-bearing.
    ok(!(grep { $_ eq $nasty } map { @{ $_->{names} } } @r),
       'the hostile name is silent because it is not phase-shaped — '
     . 'if this ever fails, the clamp below has become the only defence');

    # The clamp itself, exercised directly, since the filesystem route above
    # cannot reach it: a name can only be off-set if it is phase-shaped, and
    # phase-shaped names cannot carry control bytes. The clamp is therefore
    # defence in depth, and is asserted as such rather than assumed.
    is(CWF::TaskLayout::clamp_name("c-design\x01plan.md"), undef,
       'the clamp refuses a control byte outright');
    is(CWF::TaskLayout::clamp_name("c-design-plan.md"), 'c-design-plan.md',
       'and passes a good name unchanged');
};

#==============================================================================
# off_set_scan() and the row's path - Task 287, e- TC-17
#==============================================================================

use CWFTest::Fixtures qw(mode_guard permissions_enforced);

sub v21_task {
    my ($dir, @extra) = @_;
    make_path($dir);
    write_md("$dir/$_", "# $_\n\n## Status\n**Status**: Backlog\n")
        for qw(a-task-plan.md f-implementation-exec.md), @extra;
}

subtest 'off_set_scan() - listed, dirs, unchecked; the row path' => sub {
    local $SIG{__WARN__} = sub {};                 # compare carps on the undetermined dir
    my $tmp = tempdir(CLEANUP => 1);
    my $ig = "$tmp/implementation-guide";
    v21_task("$ig/40-chore-plain", 'c-design-plan.md');
    v21_task("$ig/41-chore-a b", 'c-design-plan.md');
    v21_task("$ig/42-nosuchtype-x");

    validate($tmp);
    my $s = CWF::Validate::Workflow::off_set_scan();
    is($s->{listed}, 1, 'listed');
    is_deeply([ sort keys %{ $s->{dirs} } ], [ '40-chore-plain', '41-chore-a b', '42-nosuchtype-x' ],
              'dirs: every task directory listed');
    is_deeply($s->{unchecked}, { '42-nosuchtype-x' => 1 }, 'an undetermined compare is unchecked');

    my %row = map { ($_->{path} // 'UNDEF') => $_ } CWF::Validate::Workflow::off_set_files();
    is($row{'40-chore-plain'}{task}, '40-chore-plain', 'a printable directory: path is its name');
    is($row{UNDEF}{task}, '(unprintable task directory)', 'a withheld directory: path is undef');

    $s->{dirs}{injected} = 1;
    ok(!CWF::Validate::Workflow::off_set_scan()->{dirs}{injected}, 'the accessor returns a copy');

  SKIP: {
        skip 'directory modes are not enforced here', 1 unless permissions_enforced("$ig/40-chore-plain");
        my $guard = mode_guard("$ig/40-chore-plain");
        chmod 0000, "$ig/40-chore-plain";
        validate($tmp);
        ok(CWF::Validate::Workflow::off_set_scan()->{unchecked}{'40-chore-plain'},
           'a directory that cannot be listed is unchecked');
    }

    my $empty = tempdir(CLEANUP => 1);
    validate($empty);
    is_deeply(CWF::Validate::Workflow::off_set_scan(), { listed => 0, dirs => {}, unchecked => {} },
              'reset between runs; no task tree: not listed');

  SKIP: {
        skip 'directory modes are not enforced here', 1 unless permissions_enforced($ig);
        my $guard = mode_guard($ig);
        chmod 0000, $ig;
        validate($tmp);
        is(CWF::Validate::Workflow::off_set_scan()->{listed}, 0, 'an unlistable task tree: listed is 0');
    }
};

#==============================================================================
# unrecorded_count() - Task 285, e- TC-30a
#==============================================================================

use CWFTest::Fixtures qw(add_phase_set_record);
require CWF::WorkflowFiles::V21;

# A task every phase of which is present, with a Template Version header and no
# Phase Set line: exactly what the migration would record.
sub unrecorded_task {
    my ($ig, $num, $type) = @_;
    my $dir = "$ig/$num-$type-t$num";
    make_path($dir);
    for my $f (@{ CWF::WorkflowFiles::V21::get_workflow_files($type) }) {
        write_md("$dir/$f", "# x\n**Task**: $num ($type)\n\n## Task Reference\n"
                          . "- **Template Version**: 2.1\n\n## Status\n**Status**: Finished\n");
    }
    return $dir;
}

sub count_for {
    my ($tmp) = @_;
    local $SIG{__WARN__} = sub {};
    validate($tmp);
    return CWF::Validate::Workflow::unrecorded_count();
}

subtest 'unrecorded_count() - counts what the migration would record' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    unrecorded_task($ig, 1, 'bugfix');
    unrecorded_task($ig, 2, 'chore');
    my $r = unrecorded_task($ig, 3, 'bugfix');
    add_phase_set_record($r, '2.1', @{ CWF::WorkflowFiles::V21::get_workflow_files('bugfix') });
    is(count_for($tmp), 2, '2 unrecorded + 1 recorded -> 2 (none has an off-set file)');

    add_phase_set_record("$ig/1-bugfix-t1", '2.1',
                         @{ CWF::WorkflowFiles::V21::get_workflow_files('bugfix') });
    add_phase_set_record("$ig/2-chore-t2", '2.1',
                         @{ CWF::WorkflowFiles::V21::get_workflow_files('chore') });
    is(count_for($tmp), 0, 'all recorded -> 0');
};

subtest 'unrecorded_count() - symlinks are never counted' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    my $d = unrecorded_task($ig, 1, 'bugfix');
    rename "$d/a-task-plan.md", "$tmp/plan.md" or die $!;
    symlink("$tmp/plan.md", "$d/a-task-plan.md") or die $!;
    is(count_for($tmp), 0, 'a symlinked plan file -> 0');

    my $tmp2 = tempdir(CLEANUP => 1);
    my $real = unrecorded_task("$tmp2/elsewhere", 1, 'bugfix');
    make_path("$tmp2/implementation-guide");
    symlink($real, "$tmp2/implementation-guide/1-bugfix-t1") or die $!;
    is(count_for($tmp2), 0, 'a task reached through a symlinked directory -> 0');
};

subtest 'unrecorded_count() - bad directories do not stop validate' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    unrecorded_task($ig, 1, 'bugfix');
    make_path("$ig/9-not_a_type-x");
    write_md("$ig/9-not_a_type-x/a-task-plan.md", "# x\n");
    my $u = unrecorded_task($ig, 2, 'bugfix');
  SKIP: {
        skip 'modes do not bind root', 1 if $> == 0;
        chmod 0000, "$u/a-task-plan.md";
        is(count_for($tmp), 1, 'an unparseable name and an unreadable plan file: validate returns');
        is(CWF::Validate::Workflow::malformed_type_headers(), 0,
           'an unreadable plan file is not reported as a bad type header');
        chmod 0600, "$u/a-task-plan.md";
    }
};

# Task 286: the record's second half, the recorded-type header.
sub set_plan_header {
    my ($dir, $header) = @_;
    my $plan = "$dir/a-task-plan.md";
    open my $in, '<', $plan or die $!;
    my $text = do { local $/; <$in> };
    close $in;
    my $new = defined $header ? "$header\n" : '';
    $text =~ s/^\*\*Task\*\*:.*\n/$new/m or die "no header in $plan";
    write_md($plan, $text);
}

subtest 'TC-H4/H7: a missing header is counted once; an unusable one has its own line' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    my @set = @{ CWF::WorkflowFiles::V21::get_workflow_files('bugfix') };
    my $a = unrecorded_task($ig, 1, 'bugfix');
    add_phase_set_record($a, '2.1', @set);
    set_plan_header($a, undef);
    is(count_for($tmp), 1, 'a recorded phase set with no header -> counted');
    is(CWF::Validate::Workflow::malformed_type_headers(), 0, 'and not as unusable');

    my $b = unrecorded_task($ig, 2, 'bugfix');
    set_plan_header($b, undef);
    is(count_for($tmp), 2, 'no phase set and no header -> counted ONCE, not twice');

    my $c = unrecorded_task($ig, 3, 'bugfix');
    add_phase_set_record($c, '2.1', @set);
    set_plan_header($c, '**Task**: 4 (bugfix)');
    is(count_for($tmp), 2, 'a wrong-number header is not counted as unrecorded');
    is(CWF::Validate::Workflow::malformed_type_headers(), 1, 'but is reported as unusable');
};

done_testing();
