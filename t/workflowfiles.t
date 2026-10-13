#!/usr/bin/env perl
#
# workflowfiles.t - Unit tests for CWF::WorkflowFiles
#
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";

use CWFTest::Fixtures qw(create_task_dir);

BEGIN { use_ok('CWF::WorkflowFiles', qw(list get_template_version load_config workflow_file_mappings)) }

#==============================================================================
# workflow_file_mappings()
#==============================================================================

subtest 'workflow_file_mappings() - returns arrayref of mappings' => sub {
    plan tests => 2;

    my $mappings = workflow_file_mappings();
    ok(ref($mappings) eq 'ARRAY', 'returns arrayref');
    ok(@$mappings > 0, 'mappings array is non-empty');
};

# Task 302.6 (D9): format version vs layout version, and the pool's version.
subtest 'layout_version_of() and pool_version()' => sub {
    is(CWF::WorkflowFiles::layout_version_of($_->[0]), $_->[1], ($_->[0] // 'undef') . ' -> ' . ($_->[1] // 'undef'))
        for ['1.0', '1.0'], ['2.0', '2.0'], ['2.1', '2.1'], ['2.2', '2.1'], ['2.3', undef], [undef, undef];
    my $tpl = CWF::WorkflowFiles::templates_dir() . '/pool/a-task-plan.md.template';
    is(CWF::WorkflowFiles::pool_version(), CWF::WorkflowFiles::template_version($tpl),
       'pool_version reads the pool header through the templates locator');
    require CWF::WorkflowFiles::V21;
    ok(scalar @{ CWF::WorkflowFiles::V21::get_workflow_files('feature') },
       'WorkflowFiles::V21 still finds its templates');
    done_testing();
};

subtest 'workflow_file_mappings() - each entry has old and new keys' => sub {
    plan tests => 1;

    my $mappings = workflow_file_mappings();
    my $all_have_keys = 1;
    for my $m (@$mappings) {
        $all_have_keys = 0 unless exists $m->{old} && exists $m->{new};
    }
    ok($all_have_keys, 'every mapping has old and new keys');
};

#==============================================================================
# get_template_version()
#==============================================================================

subtest 'get_template_version() - detects version from Template Version field' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    my $f = "$tmp/a-task-plan.md";
    open my $fh, '>', $f or die $!;
    print $fh "# Test\n\n## Task Reference\n- **Template Version**: 2.1\n\n## Status\n**Status**: Backlog\n";
    close $fh;

    is(get_template_version($f), '2.1', 'extracts version 2.1 from header');
};

subtest 'get_template_version() - defaults to 1.0 for missing marker' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    my $f = "$tmp/plan.md";
    open my $fh, '>', $f or die $!;
    print $fh "# Old Plan\n\n## Status\n**Status**: Backlog\n";
    close $fh;

    is(get_template_version($f), '1.0', 'defaults to 1.0 when no Template Version');
};

subtest 'get_template_version() - missing file defaults to 1.0' => sub {
    plan tests => 1;

    is(get_template_version('/nonexistent.md'), '1.0', 'missing file defaults to 1.0');
};

#==============================================================================
# list()
#==============================================================================

subtest 'list() - returns existing v2.0 files' => sub {
    plan tests => 2;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/1-feature-test";
    make_path($dir);
    open my $fh, '>', "$dir/a-plan.md" or die $!;
    print $fh "# Plan\n";
    close $fh;

    my $files = list($dir);
    ok(ref($files) eq 'ARRAY', 'returns arrayref');
    ok((grep { $_->{name} eq 'a-plan.md' } @$files), 'finds a-plan.md');
};

subtest 'list() - empty directory returns empty list' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    my $files = list($tmp);
    is(scalar @$files, 0, 'empty dir returns empty list');
};

# Task 289.5 TC-3: a file that could not be checked is not a file that is absent.
subtest 'list() - an unsearchable task directory croaks, never reads as empty' => sub {
    plan skip_all => 'modes do not bind root' if $> == 0;
    plan tests => 3;
    require CWF::TaskPath;
    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/1-feature-locked";
    make_path($dir);
    open my $fh, '>', "$dir/a-task-plan.md" or die $!;
    close $fh;
    chmod 0400, $dir or die "chmod: $!";
    my $files = eval { list($dir) };
    my $err = $@;
    chmod 0700, $dir;
    ok(!defined $files, 'no list returned');
    is(index($err, '[CWF] TaskPath: unreadable directory'), 0, 'the error starts with the unreadable prefix');
    like($err, qr/cannot search \Q$dir\E: /, 'names the directory, through diag_path');
};

# Task 286: the recorded-type header, read in the same pass as the phase set.
subtest 'TC-H1: recorded_phase_set() type_state on every path' => sub {
    my $root = tempdir(CLEANUP => 1);
    my $n = 0;
    my $rps = sub {
        my ($text) = @_;
        my $p = "$root/plan-" . ++$n . '.md';
        open my $fh, '>:raw', $p or die "$p: $!";
        print {$fh} $text;
        close $fh;
        return CWF::WorkflowFiles::recorded_phase_set($p);
    };
    my $ref = "## Task Reference\n- **Template Version**: 2.1\n";

    my $r = $rps->("# T\n**Task**: 12 (bugfix)\n\n$ref");
    is($r->{type_state}, 'recorded', 'recorded');
    is($r->{type}, 'bugfix', 'type');
    is($r->{type_num}, '12', 'number, as written');

    is($rps->("# T\n\n$ref")->{type_state}, 'absent', 'no line -> absent');
    is($rps->("# T\n**Task**: 12 bugfix\n$ref")->{type_state}, 'malformed', 'unparseable -> malformed');
    is($rps->("# T\n**Task**: 12 (bugfix)\n**Task**: 12 (bugfix)\n$ref")->{type_state},
       'malformed', 'a second line -> malformed');
    is($rps->("# T\n**Task**: 1\xd9\xa3 (bugfix)\n$ref")->{type_state}, 'malformed',   # U+0663
       'a non-ASCII digit -> malformed');
    is($rps->("# T\n**Task**: 12 (bugfix)\n\n## Goal\n")->{type_state}, 'recorded',
       'no Task Reference section -> still recorded');
    is($rps->("# T\n```\n**Task**: 12 (bugfix)\n```\n$ref")->{type_state}, 'absent',
       'a fenced line only -> absent');
    is($rps->("# T\n$ref\n**Task**: 12 (bugfix)\n")->{type_state}, 'absent',
       'a line after the first ## is not the header');
    is(CWF::WorkflowFiles::recorded_phase_set("$root/none.md")->{type_state}, 'absent',
       'a missing file -> absent');
    is($rps->("# T\n**Task**: 12 (bugfix)\n\xff\xfe$ref")->{type_state}, 'unreadable',
       'undecodable bytes -> unreadable, not a bad header');
  SKIP: {
        skip 'modes do not bind root', 1 if $> == 0;
        my $p = "$root/locked.md";
        open my $fh, '>', $p or die $!;
        print {$fh} "# T\n**Task**: 12 (bugfix)\n";
        close $fh;
        chmod 0000, $p;
        my $s = CWF::WorkflowFiles::recorded_phase_set($p)->{type_state};
        chmod 0600, $p;
        is($s, 'unreadable', 'an unreadable file -> unreadable, not a bad header');
    }
    ok(exists $rps->("# T\n$ref```\n")->{type_state}, 'defined on the cut-short return too');
};

done_testing();
