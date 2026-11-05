#!/usr/bin/env perl
#
# workflowfiles-v20.t - Unit tests for CWF::WorkflowFiles::V20
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();

CWFTest::Fixtures::tap_utf8();

use_ok('CWF::WorkflowFiles::V20');

subtest 'get_workflow_files() - feature task type' => sub {
    plan tests => 2;

    my $files = CWF::WorkflowFiles::V20::get_workflow_files('feature');
    ok(ref($files) eq 'ARRAY', 'returns arrayref');
    ok(grep { $_ eq 'a-plan.md' } @$files, 'feature includes a-plan.md');
};

subtest 'get_workflow_files() - bugfix is smaller than feature' => sub {
    plan tests => 2;

    my $feature = CWF::WorkflowFiles::V20::get_workflow_files('feature');
    my $bugfix  = CWF::WorkflowFiles::V20::get_workflow_files('bugfix');
    ok(scalar @$feature > scalar @$bugfix, 'feature has more files than bugfix');
    ok(!grep { $_ eq 'b-requirements.md' } @$bugfix, 'bugfix has no b-requirements.md');
};

subtest 'get_workflow_files() - v2.0 uses old file names' => sub {
    plan tests => 2;

    my $files = CWF::WorkflowFiles::V20::get_workflow_files('feature');
    ok(grep { $_ eq 'a-plan.md' } @$files,       'v2.0 has a-plan.md');
    ok(!grep { $_ eq 'a-task-plan.md' } @$files, 'v2.0 does not have a-task-plan.md');
};

# INVERTED at Task 265 (C4). The fallback to the feature set was the one
# condition in the phase-set space that answered confidently and wrongly: a
# project with an unsupported type got somebody else's phase set and no
# indication of it.
subtest 'get_workflow_files() - unknown type is an empty set, not the feature set'
    => sub {
    plan tests => 2;

    # An EMPTY arrayref, matching V21's shape for the same condition. Two
    # shapes for one answer are not interchangeable: `@{ $ref }` on an undef
    # dies under strict refs where an empty arrayref is simply empty.
    my $files = CWF::WorkflowFiles::V20::get_workflow_files('nonexistent');
    is_deeply($files, [], 'unknown type answers an empty arrayref');

    my $feature = CWF::WorkflowFiles::V20::get_workflow_files('feature');
    ok(ref($feature) eq 'ARRAY' && @$feature > 0,
       'while a supported type still answers with its set');
};

subtest 'get_workflow_files() - all supported task types return non-empty' => sub {
    plan tests => 5;

    for my $type (qw(feature bugfix hotfix chore discovery)) {
        my $files = CWF::WorkflowFiles::V20::get_workflow_files($type);
        ok(@$files > 0, "$type returns non-empty list");
    }
};

# AC3, NARROWED at Task 265: v2.0 reads a literal, so the ENVIRONMENT conditions
# (C1-C3) still cannot arise here. Asserted rather than assumed, so a later edit
# that introduces an empty return is caught here rather than at a consumer
# reading it as "this task is terminal".
subtest 'phase_set() - a supported type is always determined' => sub {
    plan tests => 3 * 5;

    for my $type (qw(feature bugfix hotfix chore discovery)) {
        my $set = CWF::WorkflowFiles::V20::phase_set($type);
        is($set->{determined}, 1, "$type is determined");
        is(ref($set->{files}), 'ARRAY', "$type carries an arrayref");
        ok(scalar @{ $set->{files} } > 0, "$type carries a non-empty set");
    }
};

# C4 in the v2.0 backend. The symmetry with v2.1 is required, not tidy: if only
# one backend reported undeterminable, a directory's answer for the SAME type
# would depend on which format it happened to be in.
subtest 'phase_set() - C4: an unsupported type is undeterminable here too' => sub {
    plan tests => 3;

    my @warnings;
    my $set;
    {
        local $SIG{__WARN__} = sub { push @warnings, $_[0] };
        $set = CWF::WorkflowFiles::V20::phase_set('nonexistent');
    }

    is($set->{determined}, 0,     'determined => 0');
    is($set->{files},      undef, 'files => undef, never []');
    ok((grep { /not a supported task type/ } @warnings),
       'and it carps rather than answering silently — C4 had no diagnostic at all');
};

subtest 'list() - a linked phase file is not listed, and not shadowed (Task 289.3)' => sub {
    require CWF::WorkflowFiles;
    require File::Temp;
    my $dir = File::Temp::tempdir(CLEANUP => 1);
    for my $f (qw(a-plan.md target.md)) {
        CWFTest::Fixtures::write_file("$dir/$f", "## Status\n**Status**: Finished\n");
    }
    symlink("$dir/target.md", "$dir/b-requirements.md") or die $!;
    my $names = sub { [ map { $_->{name} } @{ CWF::WorkflowFiles::list($dir) } ] };
    is_deeply($names->(), ['a-plan.md'], 'the linked new name is not listed');

    CWFTest::Fixtures::write_file("$dir/requirements.md", '');
    is_deeply($names->(), ['a-plan.md'],
              'beside a regular old name, neither is listed: no fallback past a link');
};

done_testing();
