#!/usr/bin/env perl
#
# phase-set-status-no-git.t - the status path runs no history-check git (Task 286,
# c- D2, e- TC-9 to TC-11). The history check is cwf-manage validate's; a status
# run reads only the plan file's record. Status helpers still run git for other
# reasons, so the subprocess claim is scoped: no `ls-tree`, no `log -M`.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Spec;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(isolate_git create_git_repo create_task_dir add_phase_set_record
                         write_file read_file run_cmd tap_utf8);
use CWF::TaskLayout ();
use CWF::TaskState ();
tap_utf8();

my ($real_git) = grep { -x } map { "$_/git" } File::Spec->path;
plan skip_all => 'git not found' unless $real_git;

local %ENV = %ENV;
my $tmp = tempdir(CLEANUP => 1);
isolate_git("$tmp/home");

# An argv-logging, pass-through git, first on PATH.
my $shim_dir = "$tmp/shim";
my $log      = "$tmp/git.log";
make_path($shim_dir);
write_file("$shim_dir/git", "#!/bin/sh\nprintf '%s\\n' \"\$*\" >> '$log'\nexec '$real_git' \"\$@\"\n", 0700);
$ENV{PATH} = "$shim_dir:$ENV{PATH}";

my $repo = create_git_repo($tmp) or plan skip_all => 'cannot build a git repo';
my $ig   = "$repo/implementation-guide";
make_path($ig);
my $task = create_task_dir($ig, 'bugfix', ('In Progress') x 10);
add_phase_set_record($task, '2.1', @{ CWF::WorkflowFiles::V21::get_workflow_files('bugfix') });
unlink $log;

subtest 'TC-9: resolve and compare in-process run no git at all' => sub {
    my $l = CWF::TaskLayout::resolve($task);
    my $c = CWF::TaskLayout::compare($task);
    ok($l->{determined} && $c->{determined}, 'the recorded task resolves');
    ok(!-e $log, 'the shim was never called') or diag read_file($log);
};

subtest 'TC-10: status-aggregator-v2.1 runs no history git' => sub {
    my $agg = "$FindBin::Bin/../.cwf/scripts/command-helpers/status-aggregator-v2.1";
    my ($x, $out, $err) = run_cmd({ chdir => $repo }, $agg, '--depth=-1', '--workflow');
    is($x, 0, 'the aggregator ran') or diag $err;
    my @calls = -e $log ? split /\n/, read_file($log) : ();
    ok(!(grep { /\bls-tree\b/ } @calls), 'no ls-tree') or diag join "\n", @calls;
    ok(!(grep { /\blog\b/ && /(?:^|\s)-M\b/ } @calls), 'no log -M') or diag join "\n", @calls;

    # Non-vacuity: the shim is on PATH and logs what reaches it.
    run_cmd({ chdir => $repo }, 'git', 'ls-tree', 'HEAD');
    like(read_file($log) // '', qr/^ls-tree HEAD$/m, 'the shim logs an ls-tree when one runs');
};

subtest 'TC-11: the history module is not loaded by the status path' => sub {
    CWF::TaskState::state_done($task);
    ok(!exists $INC{'CWF/PhaseSetHistory.pm'}, 'CWF::PhaseSetHistory is not in %INC');
};

done_testing();
