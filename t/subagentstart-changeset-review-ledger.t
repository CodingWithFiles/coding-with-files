#!/usr/bin/env perl
#
# t/subagentstart-changeset-review-ledger.t — the launch-ledger hook (Task 273).
#
# The hook is driven through its real entry point with a synthetic payload on
# stdin, in a temporary tree. $CWF::Common::SCRATCH_BASE is overridden through
# the environment-free route the hook itself uses — a wrapper that sets the
# package variable before loading it is impossible for a separate process, so
# each case builds a fake git root and runs the hook with that as its cwd,
# which makes scratch_parent() derive a path under the tempdir.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use File::Spec;
use FindBin;
use lib File::Spec->rel2abs("$FindBin::Bin/../.cwf/lib");
use CWF::IO ();
use POSIX ();
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(read_file);
use CWF::Common ();

CWFTest::Fixtures::tap_utf8();

my $HOOK = File::Spec->rel2abs(
    "$FindBin::Bin/../.cwf/scripts/hooks/subagentstart-changeset-review-ledger");
my $CAPTURE = File::Spec->rel2abs(
    "$FindBin::Bin/../.cwf/scripts/hooks/subagentstop-changeset-review-capture");

plan skip_all => 'hook not executable' unless -x $HOOK;

# A throwaway git repo. The hook runs as its own process, so a `local
# $CWF::Common::SCRATCH_BASE` here cannot reach it — what varies instead is the
# REPO ROOT, and scratch_parent() dashifies that root into the per-project
# parent. A tempdir root therefore gives this test a parent of its own, and
# nothing it writes can reach the live one where real reviewer reports live
# (Task 272 destroyed five of those with a test that did not take this care).
#
# `git init`, not a bare `.git` directory: find_git_root() shells out to
# `git rev-parse`, which refuses an empty one — and then falls back to undef, so
# the hook would form no path at all and the test would pass or fail for a
# reason having nothing to do with the ledger.
sub fake_repo {
    my $dir = tempdir(CLEANUP => 1);
    my $root = "$dir/repo";
    make_path($root);
    system('git', 'init', '-q', $root) == 0 or die 'git init failed';
    # The per-task scratch dir is created by the run boundary before any
    # reviewer launches, so in production the parent always exists by the time
    # this hook runs. Mirror that here rather than letting the hook create it:
    # the readers deliberately do NOT create anything.
    make_path(parent_for($root), { mode => 0700 });
    return ($dir, $root);
}

sub parent_for {
    my ($root) = @_;
    my ($p) = CWF::Common::scratch_parent($root);
    return $p;
}

sub run_hook {
    my ($root, $payload, $hook) = @_;
    $hook ||= $HOOK;
    return CWFTest::Fixtures::run_cmd({ chdir => $root, stdin => $payload }, $hook);
}

sub plant_marker {
    my ($parent, $family, $task, $phase, $run) = @_;
    make_path($parent, { mode => 0700 }) unless -d $parent;
    my $base = $CWF::Common::RUN_MARKER{$family}{basename};
    CWFTest::Fixtures::write_file("$parent/$base",
        scalar(CWF::Common::run_marker_text(task => $task, phase => $phase, run => $run)));
}

sub ledger_path_for { return parent_for($_[0]) . '/review-run-ledger' }


my $now_run = sprintf('%d-%d-abcdef01', time, $$);

# ---------------------------------------------------------------------------
# The happy path
# ---------------------------------------------------------------------------
subtest 'records agent_id -> run for a matched reviewer' => sub {
    plan tests => 4;
    my ($guard, $root) = fake_repo();
    plant_marker(parent_for($root), 'changeset', '273', 'implementation-exec', $now_run);
    my ($rc, $out, $err) = run_hook($root,
        qq({"agent_type":"cwf-security-reviewer-changeset","agent_id":"ag-1"}));
    is($rc, 0, 'exit 0');
    is($out, '', 'stdout is empty — this hook never speaks to the harness');
    my ($run, $lerr) = CWF::Common::read_ledger_entry(ledger_path_for($root), 'ag-1');
    is($run, $now_run, 'the launch is recorded against the marker\'s run id')
        or diag($lerr);
    is($err, '', 'nothing on stderr');
};

# ---------------------------------------------------------------------------
# N concurrent writers — the case that decides append-only vs whole-file
# ---------------------------------------------------------------------------
subtest 'five concurrent starts yield five readable entries' => sub {
    plan tests => 3;
    my ($guard, $root) = fake_repo();
    plant_marker(parent_for($root), 'changeset', '273', 'implementation-exec', $now_run);
    my @ids = map { "ag-concurrent-$_" } 1 .. 5;

    # fork rather than sequential runs: the whole point is that the writes
    # OVERLAP. A read-modify-write implementation loses entries here and the
    # straggler check is then off in its normal case while looking enabled.
    my @pids;
    for my $id (@ids) {
        my $pid = fork();
        die "fork: $!" unless defined $pid;
        unless ($pid) {
            run_hook($root, qq({"agent_type":"cwf-security-reviewer-changeset","agent_id":"$id"}));
            # POSIX::_exit, never exit: an inherited END block (File::Temp
            # CLEANUP) would rmtree the parent's tempdir out from under it.
            require POSIX;
            POSIX::_exit(0);
        }
        push @pids, $pid;
    }
    waitpid($_, 0) for @pids;

    my ($entries, $err) = CWF::Common::read_ledger(ledger_path_for($root));
    ok(defined $entries, 'the ledger is still parseable after concurrent appends')
        or diag($err);
    is(scalar(keys %$entries), 5, 'all five entries survived');
    is_deeply([sort keys %$entries], [sort @ids], 'and they are the five that were written');
};

# ---------------------------------------------------------------------------
# Fail-open: every refusal leaves the subagent alone
# ---------------------------------------------------------------------------
subtest 'fail-open on an unusable marker, with a named reason' => sub {
    my ($guard, $root) = fake_repo();
    my $parent = parent_for($root);

    # (a) no marker at all
    my ($rc) = run_hook($root,
        qq({"agent_type":"cwf-security-reviewer-changeset","agent_id":"ag-a"}));
    is($rc, 0, 'absent marker: exit 0');
    ok(!defined read_file(ledger_path_for($root)), 'and no ledger is created');

    # (b) expired
    plant_marker($parent, 'changeset', '273', 'implementation-exec',
                 sprintf('%d-1-abcdef01', time - CWF::Common::RUN_MARKER_TTL() - 10));
    my ($rc2) = run_hook($root,
        qq({"agent_type":"cwf-security-reviewer-changeset","agent_id":"ag-b"}));
    is($rc2, 0, 'expired marker: exit 0');
    ok(!defined read_file(ledger_path_for($root)), 'and still no entry');

    # (c) malformed
    CWFTest::Fixtures::write_file("$parent/$CWF::Common::RUN_MARKER{changeset}{basename}",
                                  "not a marker at all\n");
    my ($rc3) = run_hook($root,
        qq({"agent_type":"cwf-security-reviewer-changeset","agent_id":"ag-c"}));
    is($rc3, 0, 'malformed marker: exit 0');
    ok(!defined read_file(ledger_path_for($root)), 'and still no entry');

    # The per-refusal diagnostics are deliberately NOT asserted here. They land
    # in .cwf/changeset-review-capture.log, which is the live repo's file, and a
    # test that read it would be reading whatever the running session had just
    # written. append_diagnostic's own contract (never dies, never warns) is
    # covered in t/common.t.
    done_testing();
};

subtest 'never dies, whatever arrives on stdin' => sub {
    my ($guard, $root) = fake_repo();
    plant_marker(parent_for($root), 'changeset', '273', 'implementation-exec', $now_run);
    my @payloads = (
        ['non-JSON',            'this is not json at all'],
        ['empty',               ''],
        ['a JSON array',        '[1,2,3]'],
        ['no agent_id',         '{"agent_type":"cwf-security-reviewer-changeset"}'],
        ['agent_id is an object','{"agent_type":"cwf-security-reviewer-changeset","agent_id":{"a":1}}'],
        ['unmatched agent_type','{"agent_type":"some-other-agent","agent_id":"x"}'],
        ['no agent_type',       '{"agent_id":"x"}'],
    );
    for my $p (@payloads) {
        my ($rc, $out) = run_hook($root, $p->[1]);
        is($rc, 0, "exit 0 on $p->[0]");
        is($out, '', "silent on $p->[0]");
    }
    done_testing();
};

# ---------------------------------------------------------------------------
# Log forgery — the same threat as the capture hook's TC-30, at the other hook
# ---------------------------------------------------------------------------
# BOTH hooks take `agent_id` from the same untrusted harness payload, and both
# append to a diagnostics file an agent reads at the closure gate. The capture
# hook had this case from the start; this one did not, and the reasoning for it
# applies here unchanged — a newline in a diagnostic forges a finding.
subtest 'no untrusted value can forge a line in the diagnostics log' => sub {
    plan tests => 2;
    my ($guard, $root) = fake_repo();
    plant_marker(parent_for($root), 'changeset', '273', 'implementation-exec', $now_run);
    my $LOG = File::Spec->rel2abs("$FindBin::Bin/../.cwf/changeset-review-capture.log");
    my $count = sub {
        my $t = CWFTest::Fixtures::read_file($LOG) // '';
        my $n = () = $t =~ /^/mg;
        return length $t ? $n : 0;
    };
    my $before = $count->();
    # A refusal is guaranteed here (the charset rejects this id), so exactly one
    # diagnostic is expected — and it must be one LINE, not one line plus
    # whatever the payload chose to append.
    my $evil = 'ag-x\\nledger skipped: FORGED\\nag-y';
    my ($rc) = run_hook($root,
        qq({"agent_type":"cwf-security-reviewer-changeset","agent_id":"$evil"}));
    is($rc, 0, 'exit 0');
    cmp_ok($count->() - $before, '<=', 1,
           'a newline-laden agent_id adds at most ONE log line');
};

subtest 'a charset-invalid agent_id is refused by rule, not written' => sub {
    plan tests => 2;
    my ($guard, $root) = fake_repo();
    plant_marker(parent_for($root), 'changeset', '273', 'implementation-exec', $now_run);
    # A newline in the id is the forged-second-entry attack the charset exists
    # to stop: written verbatim it would add a line claiming another agent
    # belongs to a run of the attacker's choosing.
    my $evil = "ag-x\\nagent_id=ag-victim run=1700000000-1-deadbeef";
    my ($rc) = run_hook($root,
        qq({"agent_type":"cwf-security-reviewer-changeset","agent_id":"$evil"}));
    is($rc, 0, 'exit 0 — refusing is not dying');
    ok(!defined read_file(ledger_path_for($root)),
       'nothing was written, so no forged entry exists');
};

# ---------------------------------------------------------------------------
# The two hooks' matchers are ONE fact
# ---------------------------------------------------------------------------
subtest 'the start and stop hooks match the same agent types' => sub {
    plan tests => 3;
    my $read_matcher = sub {
        my ($path) = @_;
        my ($text) = CWF::IO::read_text($path);
        die "$path: unreadable" unless defined $text;
        return $text =~ /^#\s*cwf-hook-matcher:\s*(\S+)/m ? $1 : undef;
    };
    my $start = $read_matcher->($HOOK);
    my $stop  = $read_matcher->($CAPTURE);
    ok(defined $start && defined $stop, 'both hooks declare a matcher');
    # A drift between these two surfaces only as an `unledgered` diagnostic —
    # never as an error — so nothing else in the system would report it.
    is($start, $stop, 'and the two values are byte-identical');
    # And both agree with the roster that actually decides which reviewers exist.
    my @roster = CWF::Common::changeset_reviewers();
    my @missing = grep { index($start, "cwf-$_-reviewer-changeset") < 0 } @roster;
    is_deeply(\@missing, [], 'every roster reviewer appears in the matcher');
};

# ---------------------------------------------------------------------------
# Task 318 (FR5): the append takes the ledger lock shared; without it, it
# appends unlocked and says so.
# ---------------------------------------------------------------------------
subtest '318: the append runs under the lock; an unlocked one is logged' => sub {
    my ($guard, $root) = fake_repo();
    my $parent = parent_for($root);
    plant_marker($parent, 'changeset', '273', 'implementation-exec', $now_run);
    my $lock = "$parent/review-ledger.lock";
    run_hook($root, qq({"agent_type":"cwf-security-reviewer-changeset","agent_id":"ag-a"}));
    ok(-f $lock && !-l $lock, 'the lock file was taken');
    is(scalar CWF::Common::read_ledger_entry(ledger_path_for($root), 'ag-a'), $now_run,
       'and the entry appended');

    my $LOG = File::Spec->rel2abs("$FindBin::Bin/../.cwf/changeset-review-capture.log");
    my $before = length(CWFTest::Fixtures::read_file($LOG) // '');
    my $pid = CWFTest::Fixtures::held_by_child(sub {
        my ($held) = @_;
        CWF::IO::with_flock($lock, 'ex', undef, sub { $held->(); sleep 10 });
    });
    run_hook($root, qq({"agent_type":"cwf-security-reviewer-changeset","agent_id":"ag-b"}));
    kill 'TERM', $pid; waitpid $pid, 0;
    is(scalar CWF::Common::read_ledger_entry(ledger_path_for($root), 'ag-b'), $now_run,
       'under a held exclusive lock it still appends, unlocked');
    my $added = substr(CWFTest::Fixtures::read_file($LOG) // '', $before);
    like($added, qr/ledger lock busy for security — appending unlocked/, 'and logs it');
};

done_testing();
