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

done_testing();
