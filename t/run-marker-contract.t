#!/usr/bin/env perl
#
# t/run-marker-contract.t — the run-marker and launch-ledger contract (Task 273).
#
# EVERY test here localises $CWF::Common::SCRATCH_BASE to a File::Temp tree.
# Nothing in this file may touch the live scratch parent: Task 272 destroyed five
# reviewer reports with a test that invoked a run-boundary helper for real, and
# the marker and ledger both live in exactly that directory.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp ();
use File::Path ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::Common qw(
    RUN_MARKER_TTL run_marker_path run_marker_family_for_phase run_marker_text
    parse_run_marker read_run_marker mint_run_id run_ledger_path
    ledger_entry_text read_ledger read_ledger_entry
);

# A scratch base with the cwf<dashed-root> parent already present, so the
# readers' create-off triad finds it. The root is whatever find_git_root()
# returns for the cwd, which is this repo — but the BASE is the tempdir, so no
# path here can reach the real /tmp/claude-<uid> tree.
sub fresh_base {
    my $dir = File::Temp->newdir(CLEANUP => 1);
    my $base = "$dir";
    my ($parent) = do {
        local $CWF::Common::SCRATCH_BASE = $base;
        CWF::Common::scratch_parent();
    };
    File::Path::make_path($parent, { mode => 0700 });
    return ($dir, $base, $parent);
}

sub write_file {
    my ($path, $text) = @_;
    open(my $fh, '>:encoding(UTF-8)', $path) or die "write $path: $!";
    print $fh $text;
    close $fh or die "close $path: $!";
}

my $RUN_A = '1700000000-1234-abcdef01';
my $RUN_B = '1700000000-1234-abcdef02';

# ---------------------------------------------------------------------------
# TC-1 — one path per family, derived and never spelled by the test
# ---------------------------------------------------------------------------
subtest 'TC-1: a distinct marker path per family, agreed through the accessor' => sub {
    my ($guard, $base, $parent) = fresh_base();
    local $CWF::Common::SCRATCH_BASE = $base;

    my ($cs, $cerr) = run_marker_path('changeset');
    my ($pl, $perr) = run_marker_path('plan');
    ok(defined $cs && defined $pl, 'both families resolve') or diag("$cerr / $perr");
    isnt($cs, $pl, 'the two families do NOT share a marker file');
    # Agreement is asserted through the accessor, never against a literal: a
    # test that spells the basename would keep passing after the writer and the
    # reader were changed to disagree with each other.
    is(scalar(run_marker_path('changeset')), $cs, 'a second call agrees');
    my (undef, $uerr) = run_marker_path('nonesuch');
    is($uerr, 'unknown_family', 'an unknown family refuses by name');
};

# ---------------------------------------------------------------------------
# TC-2 — the phase sets are pairwise disjoint
# ---------------------------------------------------------------------------
subtest 'TC-2: family phase sets are pairwise disjoint' => sub {
    plan tests => 3;
    my @fams = sort keys %CWF::Common::RUN_MARKER;
    is(scalar(@fams), 2, 'two families');
    my %seen;
    my @dupes;
    for my $f (@fams) {
        for my $p (keys %{ $CWF::Common::RUN_MARKER{$f}{phases} }) {
            push @dupes, $p if $seen{$p}++;
        }
    }
    is_deeply(\@dupes, [], 'no phase appears in more than one family')
        or diag("shared phases make run_marker_family_for_phase ambiguous: @dupes");
    is(scalar(run_marker_family_for_phase('implementation-exec')), 'changeset',
       'a workflow step maps to changeset, not to the plan type of the same stem');
};

subtest 'TC-2b: an unmapped phase is refused, not guessed' => sub {
    plan tests => 3;
    my (undef, $err) = run_marker_family_for_phase('rollout');
    is($err, 'unmapped_phase', 'a real workflow step outside both sets is unmapped');
    is(scalar(run_marker_family_for_phase('rollout')), undef, 'scalar context: undef');
    my (undef, $e2) = run_marker_family_for_phase(undef);
    is($e2, 'unmapped_phase', 'undef is unmapped, not a crash');
};

# ---------------------------------------------------------------------------
# TC-3/4/5 — marker grammar
# ---------------------------------------------------------------------------
subtest 'TC-3: serialise/parse round trip' => sub {
    plan tests => 5;
    my ($text, $err) = run_marker_text('273', 'implementation-exec', $RUN_A);
    ok(defined $text, 'serialised') or diag($err);
    my ($info, $perr) = parse_run_marker($text);
    ok(defined $info, 'parsed') or diag($perr);
    is($info->{task}, '273', 'task survives');
    is($info->{phase}, 'implementation-exec', 'phase survives');
    is($info->{epoch}, 1700000000, 'the epoch is split out of the run id, not re-parsed by callers');
};

subtest 'TC-4: a repeated key is malformed, never last-wins' => sub {
    plan tests => 2;
    my $text = "task=273\nphase=implementation-exec\nrun=$RUN_A\ntask=99\n";
    my ($info, $err) = parse_run_marker($text);
    is($info, undef, 'refused');
    # Last-wins here would let one appended line retarget a capture at task 99.
    is($err, 'malformed', 'and refused as malformed, not silently retargeted');
};

subtest 'TC-5: an unrecognised key is ignored (forward compatibility)' => sub {
    plan tests => 2;
    my ($info, $err) = parse_run_marker(
        "task=273\nphase=implementation-exec\nrun=$RUN_A\nfuture=whatever\n");
    ok(defined $info, 'a marker carrying a key this reader does not know still parses')
        or diag($err);
    is($info->{run}, $RUN_A, 'the known fields are unaffected');
};

subtest 'TC-5b: a legacy marker is distinguished from a malformed one' => sub {
    plan tests => 2;
    my (undef, $err) = parse_run_marker("task=273\nphase=implementation-exec\n");
    is($err, 'legacy', 'no run= field is a migration, not corruption');
    my (undef, $err2) = parse_run_marker("this is not a marker\n");
    is($err2, 'malformed', 'a non-grammar line is corruption');
};

# ---------------------------------------------------------------------------
# TC-6 — run-id charset
# ---------------------------------------------------------------------------
subtest 'TC-6: run-id charset refusals' => sub {
    my %bad = (
        'trailing newline' => "1700000000-1-abcdef01\n",
        'empty'            => '',
        'non-ASCII digit'  => "17000000\x{0661}0-1-abcdef01",
        'path separator'   => '1700000000-1-abcd/ef1',
        'short hex tail'   => '1700000000-1-abcdef0',
        'upper-case hex'   => '1700000000-1-ABCDEF01',
    );
    plan tests => scalar(keys %bad) + 1;
    for my $why (sort keys %bad) {
        my (undef, $err) = run_marker_text('273', 'implementation-exec', $bad{$why});
        is($err, 'bad_run', "rejected: $why");
    }
    # The trailing-newline case is the specific reason the pattern anchors
    # \A…\z rather than ^…$: under ^…$ it would pass, and the marker would then
    # carry a run id that forges a line break in every file it is written into.
    ok(defined scalar(run_marker_text('273', 'implementation-exec', $RUN_A)),
       'a well-formed id is still accepted (both sides of the edge)');
};

# ---------------------------------------------------------------------------
# TC-7 — the return-shape contract, in BOTH contexts
# ---------------------------------------------------------------------------
subtest 'TC-7: list and scalar context for every new sub' => sub {
    plan tests => 6;
    my ($guard, $base) = fresh_base();
    local $CWF::Common::SCRATCH_BASE = $base;

    my @ok = run_marker_text('273', 'implementation-exec', $RUN_A);
    is(scalar(@ok), 2, 'list context yields the pair');
    is($ok[1], undef, 'the reason half is undef on success');

    # The failure this branch exists for: without wantarray, `my $x = f() or ...`
    # binds the list COUNT (2 — always true) and the error branch never runs.
    my $scalar_ok = run_marker_text('273', 'implementation-exec', $RUN_A);
    like($scalar_ok, qr/\Atask=273\n/, 'scalar context yields the RESULT, not the count');

    my $scalar_fail = run_marker_text('273', 'implementation-exec', 'nope');
    ok(!defined $scalar_fail, 'scalar context yields undef on failure — so `or` fires');

    ok(defined scalar(run_ledger_path()), 'run_ledger_path in scalar context');
    ok(defined scalar(ledger_entry_text('agent-1', $RUN_A)), 'ledger_entry_text in scalar context');
};

# ---------------------------------------------------------------------------
# TC-8..TC-11 — lifetime
# ---------------------------------------------------------------------------
sub plant_marker {
    my ($parent, $family, $task, $phase, $run) = @_;
    my $base = $CWF::Common::RUN_MARKER{$family}{basename};
    write_file("$parent/$base", scalar(run_marker_text($task, $phase, $run)));
}

subtest 'TC-8/9/10/11: the lifetime bound, both sides' => sub {
    plan tests => 5;
    my ($guard, $base, $parent) = fresh_base();
    local $CWF::Common::SCRATCH_BASE = $base;
    my $now = 1_800_000_000;

    # TC-8 — inside the bound. A realistically slow MAP, not a fresh marker:
    # this is the side the bound must NOT break, and the side a one-sided test
    # would miss entirely.
    plant_marker($parent, 'changeset', '273', 'implementation-exec',
                 sprintf('%d-1-abcdef01', $now - 600));
    my ($info, $err) = read_run_marker('changeset', now => $now);
    ok(defined $info, 'a marker 10 minutes old is usable') or diag($err);

    # TC-9 — beyond it.
    plant_marker($parent, 'changeset', '273', 'implementation-exec',
                 sprintf('%d-1-abcdef01', $now - RUN_MARKER_TTL - 1));
    my (undef, $e9) = read_run_marker('changeset', now => $now);
    is($e9, 'expired', 'one second past the TTL is expired');

    # TC-10 — future-dated. A well-formed far-future epoch must not switch the
    # bound off; that is the one input that would disable the whole feature.
    plant_marker($parent, 'changeset', '273', 'implementation-exec',
                 sprintf('%d-1-abcdef01', $now + 3600));
    my (undef, $e10) = read_run_marker('changeset', now => $now);
    is($e10, 'expired', 'a future-dated marker is expired, not extra-fresh');

    # TC-11 — a pre-Task-273 marker: no epoch to bound at all.
    write_file("$parent/$CWF::Common::RUN_MARKER{changeset}{basename}",
               "task=273\nphase=implementation-exec\n");
    my (undef, $e11) = read_run_marker('changeset', now => $now);
    is($e11, 'legacy', 'an epochless marker is legacy, distinct from expired');

    unlink "$parent/$CWF::Common::RUN_MARKER{changeset}{basename}";
    my (undef, $e12) = read_run_marker('changeset', now => $now);
    is($e12, 'absent', 'no marker at all is absent, distinct from every refusal');
};

# ---------------------------------------------------------------------------
# Task 274 — the `rev` field and the TTL exemption
# ---------------------------------------------------------------------------
subtest 'TC-274a: `rev` round-trips, is validated, and is optional to readers' => sub {
    plan tests => 7;
    my $rev = 'a' x 40;

    my ($text, $err) = run_marker_text('274', 'implementation-exec', $RUN_A, $rev);
    ok(defined $text, 'serialised with a rev') or diag($err);
    like($text, qr/^rev=\Q$rev\E$/m, 'and the field is written');
    my ($info) = parse_run_marker($text);
    is($info->{rev}, $rev, 'it round-trips');

    # OPTIONAL TO WRITE: a caller with no revision omits the line rather than
    # writing a placeholder.
    my ($bare) = run_marker_text('274', 'implementation-exec', $RUN_A);
    unlike($bare, qr/^rev=/m, 'omitted when not supplied');

    # OPTIONAL TO READ: a pre-Task-274 marker still parses. The missing field
    # becomes a `no-rev` refusal at the one place that needs it, not a parse
    # failure everywhere.
    my ($old, $operr) = parse_run_marker($bare);
    ok(defined $old && !exists $old->{rev},
       'a marker with no rev parses, with no rev key') or diag($operr);

    # VALIDATED WHEN PRESENT, at both ends: it names a committed directory.
    my (undef, $werr) = run_marker_text('274', 'implementation-exec', $RUN_A, 'nothex');
    is($werr, 'bad_rev', 'a malformed rev is refused at write');
    my (undef, $rerr) = parse_run_marker(
        "task=274\nphase=implementation-exec\nrun=$RUN_A\nrev=nothex\n");
    is($rerr, 'malformed', 'and at parse');
};

subtest 'TC-274b: `ttl => exempt` waives the UPPER bound only' => sub {
    plan tests => 3;
    my ($guard, $base, $parent) = fresh_base();
    local $CWF::Common::SCRATCH_BASE = $base;
    my $now = 1_800_000_000;

    plant_marker($parent, 'changeset', '274', 'implementation-exec',
                 sprintf('%d-1-abcdef01', $now - RUN_MARKER_TTL - 1));
    my (undef, $default) = read_run_marker('changeset', now => $now);
    is($default, 'expired', 'the default read still refuses an expired marker');

    my ($info, $err) = read_run_marker('changeset', now => $now, ttl => 'exempt');
    ok(defined $info, 'the exempt read accepts it') or diag($err);

    # The future-dated refusal STANDS under exemption. Waiving both halves would
    # let a planted far-future marker name a committed directory with no bound.
    plant_marker($parent, 'changeset', '274', 'implementation-exec',
                 sprintf('%d-1-abcdef01', $now + 3600));
    my (undef, $future) = read_run_marker('changeset', now => $now, ttl => 'exempt');
    is($future, 'expired', 'a future-dated marker is still refused under exemption');
};

subtest 'TC-274c: the run-key composer and its recogniser agree' => sub {
    plan tests => 6;
    my $rev = 'ab12cd34ef56' . ('0' x 28);

    my ($key, $err) = CWF::Common::run_key($rev, 1_700_000_000);
    is($key, 'ab12cd34ef56-1700000000', 'composed from the rev12 and the epoch')
        or diag($err);
    like($key, $CWF::Common::RUN_KEY_RE, 'and it satisfies the recogniser');

    my (undef, $e1) = CWF::Common::run_key('nothex', 1);
    is($e1, 'bad_rev', 'a malformed rev is refused');
    my (undef, $e2) = CWF::Common::run_key($rev, 'soon');
    is($e2, 'bad_epoch', 'a non-numeric epoch is refused');

    # The recogniser admits a bare rev12 as well: keys recorded before Task 274
    # carry no epoch, and refusing them would make every previous round
    # unresolvable.
    like('ab12cd34ef56', $CWF::Common::RUN_KEY_RE, 'a pre-274 bare key still resolves');
    unlike('ab12cd34ef5', $CWF::Common::RUN_KEY_RE, 'but a short one does not');
};

subtest 'TC-11b: a marker naming the other family\'s phase is foreign, not malformed' => sub {
    plan tests => 1;
    my ($guard, $base, $parent) = fresh_base();
    local $CWF::Common::SCRATCH_BASE = $base;
    my $now = 1_800_000_000;
    # `design` is a plan phase; planted in the changeset marker it is well-formed
    # but not this family's.
    write_file("$parent/$CWF::Common::RUN_MARKER{changeset}{basename}",
               scalar(run_marker_text('273', 'design', sprintf('%d-1-abcdef01', $now))));
    my (undef, $err) = read_run_marker('changeset', now => $now);
    is($err, 'foreign_phase', 'refused by family membership, with its own token');
};

# ---------------------------------------------------------------------------
# TC-12..TC-17 — the ledger
# ---------------------------------------------------------------------------
subtest 'TC-13: agent_id charset is validated at write AND at lookup' => sub {
    my %bad = (
        'embedded space'   => 'agent one',
        'embedded newline' => "agent\nagent_id=other run=$RUN_B",
        'empty'            => '',
        'path separator'   => '../../etc/passwd',
    );
    plan tests => 2 * scalar(keys %bad) + 1;
    for my $why (sort keys %bad) {
        my (undef, $werr) = ledger_entry_text($bad{$why}, $RUN_A);
        is($werr, 'bad_agent_id', "write refuses: $why");
        my (undef, $rerr) = read_ledger_entry('/nonexistent', $bad{$why});
        # Refused BY RULE before the file is even opened — never compared as
        # arbitrary bytes against whatever happens to be in the ledger.
        is($rerr, 'bad_agent_id', "lookup refuses: $why");
    }
    ok(defined scalar(ledger_entry_text('agent_01-x.y', $RUN_A)),
       'a well-formed id is accepted (both sides of the edge)');
};

subtest 'TC-14: a duplicate agent_id makes the whole ledger malformed' => sub {
    plan tests => 2;
    my ($guard, $base, $parent) = fresh_base();
    local $CWF::Common::SCRATCH_BASE = $base;
    my $path = scalar(run_ledger_path());
    write_file($path, "agent_id=a1 run=$RUN_A\nagent_id=a1 run=$RUN_B\n");
    my (undef, $err) = read_ledger($path);
    # Appending is the only write this file admits, so a second line for an id
    # already present is the cheapest in-place identity swap available.
    is($err, 'malformed', 'a duplicate id is refused, not resolved last-wins');
    my (undef, $eerr) = read_ledger_entry($path, 'a1');
    is($eerr, 'malformed', 'and the lookup inherits the refusal');
};

subtest 'TC-17: oversize, non-regular and symlinked ledgers are refused' => sub {
    my ($guard, $base, $parent) = fresh_base();
    local $CWF::Common::SCRATCH_BASE = $base;
    my $path = scalar(run_ledger_path());

    my (undef, $absent) = read_ledger($path);
    is($absent, 'absent', 'an absent ledger is absent — distinct from unreadable');

    write_file($path, "agent_id=a1 run=$RUN_A\n" x 4000);
    my (undef, $over) = read_ledger($path);
    is($over, 'oversize', 'a ledger past the size cap is refused unread');
    unlink $path;

    mkdir $path or die $!;
    my (undef, $dir) = read_ledger($path);
    is($dir, 'unreadable', 'a directory at the ledger path is unreadable');
    rmdir $path;

    my $target = "$parent/elsewhere";
    write_file($target, "agent_id=a1 run=$RUN_A\n");
    if (symlink($target, $path)) {
        my (undef, $link) = read_ledger($path);
        is($link, 'unreadable', 'a symlinked ledger is never followed');
    }
    else {
        pass('symlinks unsupported on this filesystem — skipped');
    }
    done_testing();
};

subtest 'TC-20-unit: a readable ledger without this id is `unledgered`' => sub {
    plan tests => 2;
    my ($guard, $base, $parent) = fresh_base();
    local $CWF::Common::SCRATCH_BASE = $base;
    my $path = scalar(run_ledger_path());
    write_file($path, "agent_id=a1 run=$RUN_A\n");
    my ($run, $err) = read_ledger_entry($path, 'a2');
    is($run, undef, 'no entry');
    # `unledgered` must NOT collapse into the ledger-unreadable reasons: one is
    # a single reviewer with no start record (fail open, one line), the other is
    # the whole round's attribution being unavailable.
    is($err, 'unledgered', 'and it says so with its own token');
};

subtest 'TC-ledger round trip' => sub {
    plan tests => 3;
    my ($guard, $base, $parent) = fresh_base();
    local $CWF::Common::SCRATCH_BASE = $base;
    my $path = scalar(run_ledger_path());
    write_file($path, scalar(ledger_entry_text('a1', $RUN_A))
                    . scalar(ledger_entry_text('a2', $RUN_B)));
    is(scalar(read_ledger_entry($path, 'a1')), $RUN_A, 'first entry reads back');
    is(scalar(read_ledger_entry($path, 'a2')), $RUN_B, 'second entry reads back');
    my ($all) = read_ledger($path);
    is($all->{a1}{epoch}, 1700000000, 'each entry carries its own run epoch (compaction reads this)');
};

subtest 'TC-mint: a minted run id satisfies the contract it will be written under' => sub {
    plan tests => 3;
    my $id = mint_run_id();
    ok(defined scalar(run_marker_text('273', 'implementation-exec', $id)),
       'a minted id is accepted by the serialiser');
    my ($info) = parse_run_marker(scalar(run_marker_text('1', 'design', $id)));
    cmp_ok($info->{epoch}, '>=', time - 5, 'the epoch is now, not a constant');
    isnt(mint_run_id(), mint_run_id(), 'two mints in the same second differ');
};

# ---------------------------------------------------------------------------
# TC-34 — a symlinked scratch level refuses, and the READ path creates nothing
# ---------------------------------------------------------------------------
# O_NOFOLLOW protects the marker FILE; it does nothing about a symlink at an
# INTERMEDIATE level, which redirects the whole derived path. The scratch base
# sits under world-writable /tmp, so that level is reachable by any same-uid
# process — which is why the check runs base-before-parent, and why this case
# exists rather than being assumed from the file-level defence.
subtest 'TC-34: a symlinked scratch level is refused on the read path' => sub {
    my $dir  = File::Temp->newdir(CLEANUP => 1);
    my $real = "$dir/real-base";
    my $link = "$dir/linked-base";
    File::Path::make_path($real, { mode => 0700 });
    unless (symlink($real, $link)) {
        plan skip_all => 'symlink not supported on this filesystem';
        return;
    }

    plan tests => 6;

    local $CWF::Common::SCRATCH_BASE = $link;
    my (undef, $merr) = run_marker_path('changeset');
    is($merr, 'symlink_parent', 'run_marker_path refuses a symlinked base');
    my (undef, $lerr) = run_ledger_path();
    is($lerr, 'symlink_parent', 'run_ledger_path refuses it too');
    my (undef, $rerr) = read_run_marker('changeset');
    is($rerr, 'symlink_parent', 'and so does the marker reader');

    # THE CREATING PATH, which is the one that matters most for this threat.
    # A redirect at an intermediate level is followed by `mkdir`, and every
    # report the round writes then lands under attacker-chosen storage — while
    # every read-path check above still passes, because the derived path now
    # resolves consistently. Covering only the readers would leave the dangerous
    # half untested.
    my (undef, $serr) = CWF::Common::scratch_dir('273');
    is($serr, 'symlink_parent', 'scratch_dir refuses to CREATE through a symlinked base');
    ok(!-e "$link/../real-base/cwf" && !-d "$real/task-273",
       'and created nothing under the symlink target');

    # The readers must not CREATE anything either: a reader that mkdir'd its way
    # to the marker would manufacture the very parent it is meant to validate.
    my ($parent) = do {
        local $CWF::Common::SCRATCH_BASE = $real;
        CWF::Common::scratch_parent();
    };
    ok(!-e $parent, 'the read path created no directory');
};

# ---------------------------------------------------------------------------
# A well-formed value that is FALSE in Perl
# ---------------------------------------------------------------------------
# TC-7 exists to protect `my $p = run_marker_path($f) or ...`. That idiom breaks
# on any *valid* value that is false, not only on a bad return shape — and the
# marker is parsed from a file under a world-writable scratch parent, so the
# values reaching these subs are not limited to what mint_run_id produces.
#
# The finding this answers: no charset case used a falsy-but-well-formed value.
# The epoch is the one field where that is reachable, so it is asserted rather
# than argued.
subtest 'a zero epoch is well-formed, and every caller tests defined-ness' => sub {
    my $zero = '0-1-abcdef01';
    my ($info, $err) = parse_run_marker("task=273\nphase=design\nrun=$zero\n");
    ok(defined $info, 'a run id with epoch 0 parses') or diag($err);
    is($info->{epoch}, 0, 'and its epoch is the false value 0');
    ok(!$info->{epoch}, 'which is FALSE in boolean context — the trap');
    # The lifetime treats it as long expired rather than as "no epoch": the
    # branch is `defined`, so a 0 does not fall into the absent case.
    my ($guard, $base, $parent) = fresh_base();
    local $CWF::Common::SCRATCH_BASE = $base;
    plant_marker($parent, 'changeset', '273', 'implementation-exec', $zero);
    my (undef, $rerr) = read_run_marker('changeset', now => 1_800_000_000);
    is($rerr, 'expired', 'and it is expired, not mistaken for a missing epoch');
};

subtest 'an injected clock of 0 is honoured, not replaced by the real one' => sub {
    plan tests => 1;
    my ($guard, $base, $parent) = fresh_base();
    local $CWF::Common::SCRATCH_BASE = $base;
    plant_marker($parent, 'changeset', '273', 'implementation-exec', '0-1-abcdef01');
    # `now => 0` is the falsy-but-valid value for the OTHER side of the same
    # trap: with `$now_opt || time` the injected clock is silently discarded and
    # the real one used, so a test that pinned a time would quietly stop pinning
    # it. Here epoch 0 at time 0 is age 0 — inside the bound.
    my ($info, $err) = read_run_marker('changeset', now => 0);
    ok(defined $info, 'now => 0 is used as given, not swapped for time()')
        or diag("got refusal: $err");
};

# TC-35 (the fail-CLOSED run boundary) lives in t/artefacthelpers.t: it is a
# property of begin_review_run, not of this contract.

done_testing();
