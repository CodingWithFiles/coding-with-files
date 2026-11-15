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
use CWFTest::Fixtures qw(run_cmd write_file read_file create_git_repo add_phase_set_record
                         mode_guard tap_utf8);
tap_utf8();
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
    my ($num, $type) = $name =~ /\A([0-9.]+)-([a-z]+)-/ or die "bad name $name";
    my %drop = map { $_ => 1 } @drop;
    my $dir = "$parent/$name";
    make_path($dir);
    for my $f (grep { !$drop{$_} } set_of($type)) {
        write_file("$dir/$f", "# $f\n**Task**: $num ($type)\n\n## Task Reference\n"
                            . "- **Template Version**: 2.1\n\n## Status\n**Status**: Finished\n");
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

# Task 308: a complete v2.0 task (its carrier a-plan.md) is never written, and
# is reported by clamped name.
subtest 'Task 308: a v2.0 task is reported as unsupported, never written' => sub {
    my $base = tempdir(CLEANUP => 1);
    mk_task($base, '1-bugfix-a');
    require CWF::WorkflowFiles::V20;
    for my $name ('2-feature-old', "3-feature-\x{e9}vil") {
        make_path("$base/$name");
        write_file("$base/$name/$_", "# $_\n\n## Status\n**Status**: Finished\n")
            for @{ CWF::WorkflowFiles::V20::get_workflow_files('feature') };
    }
    my $before = snapshot("$base/2-feature-old");
    my ($x, $out) = mig($base, '--write');
    is($x, 0, 'exit 0') or diag $out;
    is_deeply(snapshot("$base/2-feature-old"), $before, 'the v2.0 task is byte-identical');
    like($out, qr/^unsupported \(the old v2\.0 phase-file names; not read, nothing written\): 2 task\(s\): 2, 3$/m,
         'reported by number, as every other line is; no directory name printed');
    unlike($out, qr/task [23]: candidate/, 'never a candidate');
};

subtest 'TC-29d: skipped and reported, never written' => sub {
    my $root = tempdir(CLEANUP => 1);
    my $base = "$root/ig";
    make_path($base);

    my $pl = mk_task($base, '1-bugfix-planlink');
    rename "$pl/a-task-plan.md", "$root/plan.md" or die $!;
    symlink("$root/plan.md", "$pl/a-task-plan.md") or die $!;

    my $nosec = mk_task($base, '4-bugfix-nosec');
    write_file("$nosec/a-task-plan.md", "# x\n\n## Status\n**Status**: Finished\n");

    make_path("$base/5-bogus-type");
    write_file("$base/5-bogus-type/a-task-plan.md", "# x\n");

    my $before = snapshot($root);
    my ($x, $out, $err) = mig($base, '--write');
    is($x, 0, 'exit 0');
    is_deeply(snapshot($root), $before, 'nothing written anywhere');
    like($out, qr/^  task 1: skip plan-not-regular$/m,  'symlinked plan file');
    like($out, qr/^  task 4: skip no-task-reference$/m, 'no Task Reference');
    like($out, qr/^  task 5: skip undeterminable$/m,    'undeterminable directory');

    # A task-named symlinked task directory, or a symlinked parent, is a broken
    # tree since Task 289.2: the run stops at 65 before writing anything.
    my $real = mk_task("$root/elsewhere", '2-bugfix-dirlink');
    symlink($real, "$base/2-bugfix-dirlink") or die $!;
    $before = snapshot($root);
    ($x, $out, $err) = mig($base, '--write');
    is($x, 65, 'a task-named symlink: exit 65');
    like($err, qr/task-shaped-link: .*2-bugfix-dirlink/, '...naming it');
    is_deeply(snapshot($root), $before, '...and nothing written');
    unlink "$base/2-bugfix-dirlink" or die $!;

    # A symlinked base skips everything.
    my $lb = "$root/linkbase";
    symlink($base, $lb) or die $!;
    my $plain = mk_task($base, '6-bugfix-plain');
    ($x, $out) = mig($lb, '--write');
    like($out, qr/^  task 6: skip task-dir-symlink$/m, 'a symlinked base skips all');
    is(record_of($plain)->{state}, 'absent', 'and writes nothing');
};

subtest 'TC-29e: the default run (no --base-dir) stops on a symlinked parent' => sub {
    my $root = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($root) or plan skip_all => 'git unavailable';
    my $base = "$repo/implementation-guide";
    make_path($base);
    my $parent_real = mk_task("$root/outside", '1-bugfix-parent');
    my $child = mk_task($parent_real, '1.1-chore-child');
    symlink($parent_real, "$base/1-bugfix-parent") or die $!;
    my $plain = mk_task($base, '2-bugfix-plain');

    # A task-named symlink is a broken tree since Task 289.2.
    local $ENV{GIT_CEILING_DIRECTORIES} = $root;
    my ($x, $out) = run_cmd({ chdir => $repo }, $MIG, '--write');
    is($x, 65, 'exit 65');
    is(record_of($child)->{state}, 'absent', 'the subtask under it is not written');
    is(record_of($plain)->{state}, 'absent', 'nor is anything else');
};

subtest 'Task 289.2 TC-6.6: an unreadable subtask is named, and the run exits 3' => sub {
    plan skip_all => 'modes do not bind root' if $> == 0;
    my $base = tempdir(CLEANUP => 1);
    my $p = mk_task($base, '1-bugfix-p');
    my $q = mk_task($p, '1.1-chore-q');
    my $guard = mode_guard($q);
    chmod 0000, $q or die $!;
    my ($x, $out) = mig($base);
    is($x, 3, 'exit 3, after the report');
    like($out, qr/^unreadable \(its tasks not examined[^\n]*\n  1-bugfix-p\/1\.1-chore-q$/m, 'names the directory');
    like($out, qr/^recorded: /m, 'the rest is still reported');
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

# (Its old fixture repeated a number, which is a broken tree since Task 289.2.)
subtest 'TC-29k: --include by task directory name, and by number' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $x1 = mk_task($base, '1-bugfix-first', 'j-retrospective.md');
    my $x2 = mk_task($base, '2-chore-second', 'j-retrospective.md');
    my ($x) = mig($base, '--write', '--include=2-chore-second');
    is($x, 0, 'exit 0');
    is(record_of($x2)->{state}, 'recorded', 'the named directory is written');
    is(record_of($x1)->{state}, 'absent', 'the other task is not');
    mig($base, '--write', '--include=1');
    is(record_of($x1)->{state}, 'recorded', 'a number selects its task');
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

subtest 'Task 289.4 TC-14/14b: an unreadable task root is not an absent one' => sub {
    my $t = tempdir(CLEANUP => 1);
    my ($x, undef, $err) = mig("$t/absent");
    is($x, 1, 'absent: exit 1');
    like($err, qr/no implementation-guide directory found/, 'absent: today\'s message');
    my $anc = "$t/locked\e[31m";
    plan skip_all => 'filesystem rejects the name' unless eval { make_path("$anc/ig"); 1 };
    plan skip_all => 'chmod 0000 is not enforced here'
        unless CWFTest::Fixtures::permissions_enforced($anc);
    for my $mode (0000, 0400) {
        my $g = mode_guard($anc);
        chmod $mode, $anc or die "chmod: $!";
        ($x, undef, $err) = mig("$anc/ig");
        is($x, 1, sprintf('a %04o ancestor: exit 1 (289.5: not partial)', $mode));
        like($err, qr/cannot read the task root/, sprintf('a %04o ancestor: says so', $mode));
        unlike($err, qr/\e/, sprintf('a %04o ancestor: no raw control byte', $mode));
    }
    done_testing();
};

subtest 'Task 289.5 TC-5: the task root itself unreadable exits 1; partial stays 3' => sub {
    my $t = tempdir(CLEANUP => 1);
    my $base = "$t/ig";
    my $p = mk_task($base, '1-bugfix-p');
    plan skip_all => 'chmod 0000 is not enforced here'
        unless CWFTest::Fixtures::permissions_enforced($base);
    for my $mode (0000, 0300) {
        my $g = mode_guard($base);
        my $before = do { chmod 0700, $base; snapshot($base) };
        chmod $mode, $base or die "chmod: $!";
        my ($x, $out, $err) = mig($base, '--write');
        chmod 0700, $base;
        is($x, 1, sprintf('a %04o root: exit 1', $mode));
        like($err, qr/^record-phase-sets: cannot read the task root \(/m,
             sprintf('a %04o root: says so', $mode));
        unlike($err, qr/ at \S.* line \d+/, sprintf('a %04o root: no Perl location', $mode));
        is_deeply(snapshot($base), $before, sprintf('a %04o root: nothing written', $mode));
    }
    my $src = read_file($MIG);
    my ($exit_pod) = $src =~ /^=head1 EXIT STATUS\n(.*?)^=/ms;
    like($exit_pod // '', qr/1 usage, or the task root is absent or could not be read/,
         'EXIT STATUS names the unreadable root under 1');
    like($exit_pod // '', qr/3 part of the task tree\s+could not be read/, 'and still names partial (3)');
    done_testing();
};

# ---------------------------------------------------------------------------
# Task 286: the recorded-type header backfill
# ---------------------------------------------------------------------------

# Remove (or, given text, replace) the plan file's **Task**: header.
sub set_header {
    my ($dir, $header) = @_;
    my $plan = "$dir/a-task-plan.md";
    my $text = read_file($plan);
    my $new  = defined $header ? "$header\n" : '';
    $text =~ s/^\*\*Task\*\*:.*\n/$new/m or die "no header in $plan";
    write_file($plan, $text);
    return $plan;
}

sub phase_set_line {
    my ($dir) = @_;
    my ($line) = read_file("$dir/a-task-plan.md") =~ /^(- \*\*Phase Set\*\*:.*\n)/m;
    return $line;
}

subtest 'TC-H5: the header backfill' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $legacy = mk_task($base, '1-bugfix-legacy', 'g-testing-exec.md');   # a phase lost
    add_phase_set_record($legacy, '2.1', set_of('bugfix'));
    set_header($legacy, undef);
    my $ps = phase_set_line($legacy);
    my $fresh = mk_task($base, '2-chore-fresh');
    set_header($fresh, undef);
    my $bad = mk_task($base, '3-bugfix-bad');
    add_phase_set_record($bad, '2.1', set_of('bugfix'));
    set_header($bad, '**Task**: 4 (bugfix)');
    my $bad_before = read_file("$bad/a-task-plan.md");
    my $notitle = mk_task($base, '5-bugfix-notitle');
    add_phase_set_record($notitle, '2.1', set_of('bugfix'));
    my $t = read_file("$notitle/a-task-plan.md");
    $t =~ s/\A# .*\n\*\*Task\*\*:.*\n//;
    write_file("$notitle/a-task-plan.md", $t);

    my $before = snapshot($base);
    my ($x, $out) = mig($base);
    is($x, 0, 'report-only exits 0');
    is_deeply(snapshot($base), $before, 'report-only writes nothing');
    like($out, qr/^type header missing, would write: 3 task\(s\): 1, 2, 5$/m, 'lists the missing headers');
    like($out, qr/^type-header-malformed \(never overwritten\): 1 task\(s\): 3$/m,
         'a wrong-number header is reported');

    ($x, $out, my $err) = mig($base, '--write');
    is($x, 0, '--write exits 0') or diag $err;
    my $r = record_of($legacy);
    is($r->{type_state}, 'recorded', 'legacy: header written');
    is("$r->{type_num} $r->{type}", '1 bugfix', 'legacy: from the directory name');
    is(phase_set_line($legacy), $ps, 'legacy: the Phase Set line is byte-identical');
    like(read_file("$legacy/a-task-plan.md"), qr/\A# a-task-plan\.md\n\*\*Task\*\*: 1 \(bugfix\)\n\n## Task Reference/,
         'legacy: directly after the title, one blank line before the next section');
    is(record_of($fresh)->{type_state}, 'recorded', 'fresh: header written by the header pass');
    is(record_of($fresh)->{state}, 'recorded', 'fresh: and its phase set by the phase-set pass');
    is(read_file("$bad/a-task-plan.md"), $bad_before, 'the wrong-number doc is never written');
    like($out, qr/^type header not written, no-title \(no H1 before the first ##\): 1 task\(s\): 5$/m,
         'no-title is reported, not written');
    like($out, qr/^type header written: 2 task\(s\): 1, 2$/m, 'the written ones are listed');

    my $after = snapshot($base);
    ($x, $out) = mig($base, '--write');
    is($x, 0, 'a second --write exits 0');
    is_deeply(snapshot($base), $after, 'and writes nothing (idempotent)');
    unlike($out, qr/^type header missing/m, 'nothing is missing any more');
};

subtest 'TC-H6: task_type_header_set() directly' => sub {
    require CWF::TaskState;
    my $set = \&CWF::TaskState::task_type_header_set;
    my $root = tempdir(CLEANUP => 1);
    my $p = "$root/plan.md";

    write_file($p, "# T\n## Task Reference\n");
    my $before = read_file($p);
    ok(!eval { $set->($p, 1, 'spike'); 1 }, 'an unsupported type is refused');
    ok(!eval { $set->($p, "1\n**Task**: 2", 'bugfix'); 1 }, 'a number with a newline is refused');
    is(read_file($p), $before, 'and the bytes are unchanged');

    $set->($p, 7, 'bugfix');
    is(read_file($p), "# T\n**Task**: 7 (bugfix)\n\n## Task Reference\n",
       'a missing blank line is added');
    ok(!eval { $set->($p, 7, 'bugfix'); 1 }, 'a header already there is refused');

    write_file($p, "# T\n\n## Task Reference\n");
    $set->($p, 7, 'bugfix');
    is(read_file($p), "# T\n**Task**: 7 (bugfix)\n\n## Task Reference\n",
       'a blank next line is not doubled');

    write_file($p, "# T\n```\n**Task**: 9 (chore)\n```\n\n## Task Reference\n");
    $set->($p, 7, 'bugfix');
    like(read_file($p), qr/\A# T\n\*\*Task\*\*: 7 \(bugfix\)\n/, 'a fenced **Task**: line is not a header');

    write_file($p, "## Task Reference\n");
    ok(!eval { $set->($p, 7, 'bugfix'); 1 }, 'no H1 -> refused');
    like($@, qr/no-title/, 'as no-title');
    ok(ref $@ && $@->isa('CWF::TaskState::Refusal') && $@->kind eq 'no-title',
       'a Refusal of kind no-title, so a caller skips by kind, not by text');
};

done_testing();
