#!/usr/bin/env perl
#
# record-phase-sets.t - the record-phase-sets migration as a process (Task 285,
# e-testing-plan.md TC-29). Temp trees through --base-dir unless a case says
# otherwise; TC-29e runs the default path from a temp git repository.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(run_cmd write_file read_file create_git_repo add_phase_set_record);
require CWF::WorkflowFiles::V21;
require CWF::WorkflowFiles;
require CWF::TaskLayout;

my $MIG = "$FindBin::Bin/../.cwf/scripts/migrations/record-phase-sets";
plan skip_all => 'migration not executable' unless -x $MIG;

sub set_of { @{ CWF::WorkflowFiles::V21::get_workflow_files($_[0]) } }

# A task every phase of which is present, its plan file carrying a Template
# Version and no record. @drop names phases to leave out.
sub mk_task {
    my ($parent, $name, @drop) = @_;
    my ($type) = $name =~ /\A[0-9.]+-([a-z]+)-/ or die "bad name $name";
    my %drop = map { $_ => 1 } @drop;
    my $dir = "$parent/$name";
    make_path($dir);
    for my $f (grep { !$drop{$_} } set_of($type)) {
        write_file("$dir/$f", "# $f\n\n## Task Reference\n- **Template Version**: 2.1\n\n"
                            . "## Status\n**Status**: Finished\n");
    }
    return $dir;
}

sub mig {
    my ($base, @args) = @_;
    return run_cmd({}, $MIG, "--base-dir=$base", @args);
}

# Every file under $dir, path => bytes.
sub snapshot {
    my ($dir) = @_;
    my %s;
    my @todo = ($dir);
    while (my $d = shift @todo) {
        opendir(my $dh, $d) or next;
        for my $e (grep { !/\A\.\.?\z/ } readdir $dh) {
            my $p = "$d/$e";
            if (-l $p)    { $s{$p} = 'link:' . readlink $p }
            elsif (-d $p) { push @todo, $p }
            else          { $s{$p} = read_file($p) }
        }
        closedir $dh;
    }
    return \%s;
}

sub record_of {
    my ($dir) = @_;
    return CWF::WorkflowFiles::recorded_phase_set("$dir/a-task-plan.md");
}

subtest 'TC-29a: report-only changes nothing' => sub {
    my $base = tempdir(CLEANUP => 1);
    mk_task($base, '1-bugfix-a');
    mk_task($base, '2-chore-b', 'b-requirements-plan.md');
    my $before = snapshot($base);
    my ($x, $out) = mig($base);
    is($x, 0, 'exit 0');
    is_deeply(snapshot($base), $before, 'every file byte-identical');
    like($out, qr/^  task 1: candidate; would record /m, 'task 1 listed');
    like($out, qr/^  task 2: candidate \(lacks b-requirements-plan\.md, Task 260\)/m, 'task 2 listed');
    my @lines = split /\n/, $out;
    is($lines[-1], 'run: .cwf/scripts/migrations/record-phase-sets --write', 'last line is the command');
};

subtest 'TC-29b: explained written, unexplained only with --include' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $a = mk_task($base, '1-bugfix-a');
    my $b = mk_task($base, '2-bugfix-b', 'b-requirements-plan.md');
    my $u = mk_task($base, '3-bugfix-u', 'b-requirements-plan.md', 'j-retrospective.md');

    my ($x, $out) = mig($base, '--write');
    is($x, 0, 'exit 0');
    like($out, qr/\Arecord-phase-sets: write\nunexplained candidates[^\n]*\n  task 3: candidate unexplained; lacks b-requirements-plan\.md, j-retrospective\.md;/,
         'the unexplained candidate is listed first, with what it lacks');
    is(record_of($a)->{state}, 'recorded', 'a complete bugfix is recorded');
    my $rb = record_of($b);
    is($rb->{state}, 'recorded', 'a bugfix missing only b- is explained and recorded');
    is_deeply(CWF::TaskLayout::resolve($b)->{files}, $rb->{names}, 'resolve returns what was written');
    is(record_of($u)->{state}, 'absent', 'the unexplained one is not written');

    ($x) = mig($base, '--write', '--include=3');
    is($x, 0, 'exit 0 with --include');
    is(record_of($u)->{state}, 'recorded', 'with --include it is written');
};

subtest 'TC-29c: existing records stay byte-identical' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $ok  = mk_task($base, '1-bugfix-ok');
    add_phase_set_record($ok, '2.1', set_of('bugfix'));
    my $ooo = mk_task($base, '2-bugfix-ooo');
    add_phase_set_record($ooo, '2.1', reverse set_of('bugfix'));
    my $ver = mk_task($base, '3-bugfix-ver');
    add_phase_set_record($ver, '2.0', set_of('bugfix'));
    my $before = snapshot($base);
    my ($x, $out) = mig($base, '--write');
    is($x, 0, 'exit 0');
    is_deeply(snapshot($base), $before, 'nothing rewritten');
    like($out, qr/^malformed \(never overwritten\): 2 task\(s\): 2, 3$/m, 'malformed by number only');
    like($out, qr/^recorded: 1 task\(s\)$/m, 'recorded by count');
    unlike($out, qr/j-retrospective\.md, g-testing/, 'a malformed record is never quoted');
};

subtest 'TC-29d: skipped and reported, never written' => sub {
    my $root = tempdir(CLEANUP => 1);
    my $base = "$root/ig";
    make_path($base);

    my $pl = mk_task($base, '1-bugfix-planlink');
    rename "$pl/a-task-plan.md", "$root/plan.md" or die $!;
    symlink("$root/plan.md", "$pl/a-task-plan.md") or die $!;

    my $real = mk_task("$root/elsewhere", '2-bugfix-dirlink');
    symlink($real, "$base/2-bugfix-dirlink") or die $!;

    my $parent_real = mk_task("$root/elsewhere2", '3-bugfix-parent');
    my $child = mk_task($parent_real, '3.1-chore-child');
    symlink($parent_real, "$base/3-bugfix-parent") or die $!;

    my $nosec = mk_task($base, '4-bugfix-nosec');
    write_file("$nosec/a-task-plan.md", "# x\n\n## Status\n**Status**: Finished\n");

    make_path("$base/5-bogus-type");
    write_file("$base/5-bogus-type/a-task-plan.md", "# x\n");

    my $before = snapshot($root);
    my ($x, $out, $err) = mig($base, '--write');
    is($x, 0, 'exit 0');
    is_deeply(snapshot($root), $before, 'nothing written anywhere');
    like($out, qr/^  task 1: skip plan-not-regular$/m,  'symlinked plan file');
    like($out, qr/^  task 2: skip task-dir-symlink$/m,  'symlinked task directory');
    like($out, qr/^  task 3: skip task-dir-symlink$/m,  'symlinked parent');
    like($out, qr/^  task 3\.1: skip task-dir-symlink$/m, 'a real subtask under a symlinked parent');
    like($out, qr/^  task 4: skip no-task-reference$/m, 'no Task Reference');
    like($out, qr/^  task 5: skip undeterminable$/m,    'undeterminable directory');

    # A symlinked base skips everything.
    my $lb = "$root/linkbase";
    symlink($base, $lb) or die $!;
    my $plain = mk_task($base, '6-bugfix-plain');
    ($x, $out) = mig($lb, '--write');
    like($out, qr/^  task 6: skip task-dir-symlink$/m, 'a symlinked base skips all');
    is(record_of($plain)->{state}, 'absent', 'and writes nothing');
};

subtest 'TC-29e: the default run (no --base-dir) walks symlinks too' => sub {
    my $root = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($root) or plan skip_all => 'git unavailable';
    my $base = "$repo/implementation-guide";
    make_path($base);
    my $parent_real = mk_task("$root/outside", '1-bugfix-parent');
    my $child = mk_task($parent_real, '1.1-chore-child');
    symlink($parent_real, "$base/1-bugfix-parent") or die $!;
    my $plain = mk_task($base, '2-bugfix-plain');

    local $ENV{GIT_CEILING_DIRECTORIES} = $root;
    my ($x, $out) = run_cmd({ cwd => $repo }, $MIG, '--write');
    is($x, 0, 'exit 0');
    like($out, qr/^  task 1\.1: skip task-dir-symlink$/m, 'the subtask under a symlinked parent is skipped');
    is(record_of($child)->{state}, 'absent', 'and its plan file is not written');
    is(record_of($plain)->{state}, 'recorded', 'the ordinary task is');
};

subtest 'TC-29f/g: a failed write stops, names the task, and a re-run resumes' => sub {
    plan skip_all => 'modes do not bind root' if $> == 0;
    my $base = tempdir(CLEANUP => 1);
    my $a = mk_task($base, '1-bugfix-a');
    my $b = mk_task($base, '2-bugfix-b');
    my $c = mk_task($base, '3-bugfix-c');
    chmod 0500, $b or die $!;
    my $b_before = read_file("$b/a-task-plan.md");
    my ($x, $out, $err) = mig($base, '--write');
    chmod 0700, $b;
    isnt($x, 0, 'exit non-zero');
    like($err, qr/^record-phase-sets: task 2: write failed; stopped$/m, 'names the task');
    is(record_of($a)->{state}, 'recorded', 'the task before it stays written');
    is(read_file("$b/a-task-plan.md"), $b_before, 'the failed file is unchanged');
    is(record_of($c)->{state}, 'absent', 'the task after it is untouched');

    ($x) = mig($base, '--write');
    is($x, 0, 're-run exits 0');
    is(record_of($b)->{state}, 'recorded', 'and finishes the job');
    is(record_of($c)->{state}, 'recorded', 'including the rest');

    my $before = snapshot($base);
    ($x, $out) = mig($base, '--write');
    is_deeply(snapshot($base), $before, 'TC-29g: a second --write writes nothing');
    like($out, qr/^recorded: 3 task\(s\)$/m, 'TC-29g: every task reported recorded');
};

subtest 'TC-29h: a crafted slug reaches no output line' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $name = "1-bugfix-q\"b\\c\x01z";
    mk_task($base, $name);
    my ($x, $out, $err) = mig($base);
    is($x, 0, 'exit 0');
    unlike($out . $err, qr/q"b|\\c|\x01|z\n/, 'no part of the slug appears');
    like($out, qr/^  task 1: candidate/m, 'the task is reported by number');
};

subtest 'TC-29i: a v2.1 task with f- deleted' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $d = mk_task($base, '1-bugfix-nof', 'f-implementation-exec.md');
    my ($x, $out) = mig($base, '--write');
    like($out, qr/^  task 1: candidate unexplained; lacks f-implementation-exec\.md;/m,
         'listed unexplained, lacking f-');
    is(record_of($d)->{state}, 'absent', 'not written by a plain --write');
    mig($base, '--write', '--include=1');
    my $r = record_of($d);
    is_deeply($r->{names}, [ grep { $_ ne 'f-implementation-exec.md' } set_of('bugfix') ],
              'with --include: the v2.1 set minus f-');
    is(CWF::TaskLayout::resolve($d)->{version}, '2.1', 'and it resolves v2.1');
};

subtest 'TC-29k: --include by task directory name, when numbers repeat' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $x1 = mk_task($base, '1-bugfix-first', 'j-retrospective.md');
    my $x2 = mk_task($base, '1-chore-second', 'j-retrospective.md');
    my ($x) = mig($base, '--write', '--include=1-chore-second');
    is($x, 0, 'exit 0');
    is(record_of($x2)->{state}, 'recorded', 'the named directory is written');
    is(record_of($x1)->{state}, 'absent', 'the other task 1 is not');
    mig($base, '--write', '--include=1');
    is(record_of($x1)->{state}, 'recorded', 'a number selects every task carrying it');
};

subtest 'TC-29l: a feature task that lost b- is unexplained (exec review)' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $f = mk_task($base, '1-feature-lostb', 'b-requirements-plan.md');
    my ($x, $out, $err) = mig($base, '--write', '--include=99');
    like($out, qr/^  task 1: candidate unexplained; lacks b-requirements-plan\.md;/m,
         'the carve-out is by type, so a feature b- is a missing phase');
    is(record_of($f)->{state}, 'absent', 'and a plain --write does not record it');
    like($err, qr/^record-phase-sets: 1 --include id\(s\) matched no unexplained candidate$/m,
         'an --include that selects nothing is reported, by count');
};

subtest 'TC-29j: options' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $d = mk_task($base, '1-bugfix-a');
    my $before = snapshot($base);
    my ($x) = mig($base, '--wr');
    isnt($x, 0, '--wr is rejected');
    is_deeply(snapshot($base), $before, 'and nothing is written');
    ($x) = mig($base, '--include=1;id');
    is($x, 1, 'a malformed --include is a usage error');
    my ($hx, $hout) = run_cmd({}, $MIG, '--help');
    is($hx, 0, '--help exits 0');
    like($hout, qr/record-phase-sets --write/, '--help prints the POD usage');
};

done_testing();
