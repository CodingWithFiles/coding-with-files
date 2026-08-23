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

done_testing();
