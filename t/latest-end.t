#!/usr/bin/env perl
# latest_end — the window's step 0, pure over constructed records (Task 302.3,
# parent c- D-C; parent e- TC-3.2–3.8, TC-3.11).
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(tap_utf8);

use CWF::TaskState qw(latest_end decline_reason_of @DECLINE_REASONS);
tap_utf8();

my ($L, $A, $B, $C, $W) = map { $_ x 40 } qw(1 a b c d);    # ladder tree, then ends

sub round { my (%r) = @_; return { kind => 'reviewed', round => 'terminal', letter => 'f', %r } }
sub waiver { my (%r) = @_; return { kind => 'waived', letter => 'f', %r } }
sub mark { return [latest_end(shift, phase => 'f', accept => 'mark', ladder => { f => $L, @_ })] }

subtest 'TC-3.8: a chain of ends advances to its tip' => sub {
    is_deeply mark([round(start => $L, end => $A), round(start => $A, end => $B)]),
              [$B, 'reviewed', 'f'], 'the end that is no other start';
    is_deeply mark([round(start => $A, end => $B), round(start => $L, end => $A)]),
              [$B, 'reviewed', 'f'], 'input order does not matter';
};

subtest 'TC-3.2: the mark accepts only terminal rounds and waivers with an end' => sub {
    is_deeply mark([round(start => $L, end => $A, round => 'partial')]),
              [undef, 'no-terminal-round'], 'PARTIAL is not a candidate';
    is_deeply mark([round(start => $L, end => $A, round => 'evidence-free')]),
              [undef, 'no-terminal-round'], 'no lens ran';
    is_deeply mark([waiver(start => $L)]), [undef, 'no-terminal-round'],
              'a <no end> waiver is never a candidate';
    is_deeply mark([waiver(start => $L, end => $W)]), [$W, 'waived', 'f'], 'a waiver with an end';
};

# Revised by Task 302.4 (TC-L3): another letter is looked at only as the mark.
subtest 'TC-3.3: the gate also takes PARTIAL; another letter is only the mark' => sub {
    my @r = (round(start => $L, end => $A, round => 'partial'));
    is_deeply [latest_end(\@r, phase => 'f', accept => 'gate', ladder => { f => $L })],
              [$A, 'reviewed', 'f'], 'partial accepted';
    is_deeply [latest_end([round(start => $L, end => $A)], phase => 'g', accept => 'gate',
                          ladder => { f => $L })],
              [undef, 'record-absent'], 'another letter never supplies the tip';
    # A g- round that step 0 narrowed from f-'s end chains from f-'s tip.
    my @fg = (round(start => $L, end => $A),
              round(start => $A, end => $B, letter => 'g', round => 'partial'));
    is_deeply [latest_end(\@fg, phase => 'g', accept => 'gate', ladder => { f => $L, g => $C })],
              [$B, 'reviewed', 'g'], 'a g- round narrowed from f-\'s end is the gate\'s tip';
    is_deeply [latest_end([round(start => $A, end => $B, letter => 'g')], phase => 'g',
                          accept => 'gate', ladder => { g => $C })],
              [undef, 'start-not-the-mark'], 'with no f- tip, the chain must start at g-\'s ladder';
    my @partial_f = (round(start => $L, end => $A, round => 'partial'),
                     round(start => $A, end => $B, letter => 'g'));
    is_deeply [latest_end(\@partial_f, phase => 'g', accept => 'gate', ladder => { f => $L, g => $C })],
              [undef, 'start-not-the-mark'], 'a partial f- round is no mark';
    # A --round waiver carries the waived round's own start and end (Decision 3).
    my @waived_f = (round(start => $L, end => $A, round => 'partial'),
                    waiver(start => $L, end => $A),
                    round(start => $A, end => $B, letter => 'g'));
    is_deeply [latest_end(\@waived_f, phase => 'g', accept => 'gate', ladder => { f => $L, g => $C })],
              [$B, 'reviewed', 'g'], 'a waiver of a partial f- round feeds g-\'s mark';
};

subtest 'TC-3.4: a waiver after a round is the tip' => sub {
    is_deeply mark([round(start => $L, end => $A), waiver(start => $A, end => $W)]),
              [$W, 'waived', 'f'];
};

subtest 'TC-3.5: two unrelated ends are ambiguous' => sub {
    is_deeply mark([round(start => $L, end => $A), round(start => $L, end => $B)]),
              [undef, 'end-ambiguous'];
};

subtest 'TC-3.6: a later letter is never taken' => sub {
    my @r = (round(start => $L, end => $A), round(letter => 'g', start => $A, end => $B));
    is_deeply mark(\@r), [$A, 'reviewed', 'f'], 'g is ignored when re-entering f';
    is_deeply [latest_end([$r[1]], phase => 'f', accept => 'mark')],
              [undef, 'phase-too-new'], 'and named when it is all there is';
};

subtest 'the next letter chains from the previous tip' => sub {
    my @r = (round(start => $L, end => $A), round(letter => 'g', start => $A, end => $B));
    is_deeply [latest_end(\@r, phase => 'g', accept => 'mark', ladder => { f => $L, g => $C })],
              [$B, 'reviewed', 'g'], 'g started from f\'s tip';
    my @wide = (round(start => $L, end => $A), round(letter => 'g', start => $C, end => $B));
    is_deeply [latest_end(\@wide, phase => 'g', accept => 'mark', ladder => { f => $L, g => $C })],
              [$B, 'reviewed', 'g'], 'or from its own ladder, which is wider';
    is_deeply [latest_end([round(letter => 'f', start => $L, end => $A)], phase => 'g',
                          accept => 'mark', ladder => { f => $L })],
              [$A, 'reviewed', 'f'], 'a letter with no records falls back to the previous tip';
};

subtest 'TC-3.7: a start that is not the mark declines' => sub {
    is_deeply mark([round(start => $C, end => $A)]), [undef, 'start-not-the-mark'];
    is_deeply mark([round(start => undef, end => $A)]), [undef, 'start-not-the-mark'],
              'no start at all';
};

subtest 'TC-3.7: every decline token widens and is named' => sub {
    for my $tok (@DECLINE_REASONS) {
        next if $tok eq 'end-ambiguous' || $tok eq 'start-not-the-mark'
             || $tok eq 'phase-too-new' || $tok eq 'no-terminal-round';
        is_deeply mark([round(start => $L, end => $A, decline => $tok)]), [undef, $tok], $tok;
    }
    is_deeply mark([waiver(start => $L, end => $W, decline => '<duplicated>')]),
              [undef, 'record-field-invalid'], '<duplicated> maps into the set';
    is decline_reason_of('lens-mismatch'), 'record-field-invalid', 'reader reasons map';
    is decline_reason_of('who-knows'), 'record-field-invalid', 'unknown never maps to nothing';
    is_deeply mark([]), [undef, 'record-absent'], 'no record at all';
    is_deeply mark([round(start => $L, end => 'not-hex')]), [undef, 'no-terminal-round'],
              'an end that is not 40-hex is not a candidate';
};

subtest 'a declined record beside a usable one does not block it' => sub {
    is_deeply mark([round(start => $L, end => $A),
                    round(start => $A, end => $B, decline => 'record-absent')]),
              [$A, 'reviewed', 'f'];
};

# Counts every field read other than `letter`.
our @FIELD_READS;
{ package Counted;
  sub TIEHASH { bless {h => $_[1]}, $_[0] }
  sub FETCH   { push @main::FIELD_READS, $_[1] unless $_[1] eq 'letter'; $_[0]{h}{$_[1]} }
  sub EXISTS  { exists $_[0]{h}{$_[1]} } }

subtest 'TC-3.11: a later letter\'s record is not read past its letter' => sub {
    tie my %later, 'Counted', { letter => 'g', kind => 'reviewed', start => $L, end => $B };
    is_deeply [latest_end([round(start => $L, end => $A), \%later], phase => 'f',
                          accept => 'mark', ladder => { f => $L })],
              [$A, 'reviewed', 'f'];
    is_deeply \@FIELD_READS, [], 'no field of it was read';
};

# ---------------------------------------------------------------------------
# Task 303.5: only the latest round's chain is judged (e- LC-n). `latest` and
# `phase` are set by hand here; the builder that sets them is pinned in
# t/security-review-changeset.t.
# ---------------------------------------------------------------------------
my ($M, $P, $Q, $X, $Y, $Z) = map { $_ x 40 } qw(2 3 4 5 6 7);
sub latest { return round(@_, latest => 1) }
sub gate { return [latest_end(shift, phase => 'f', accept => 'gate', ladder => { f => $M, @_ })] }
sub mmark { return [latest_end(shift, phase => 'f', accept => 'mark', ladder => { f => $M, @_ })] }

subtest 'FR1: only the latest chain' => sub {
    is_deeply gate([round(start => $P, end => $Q), latest(start => $M, end => $X)]),
              [$X, 'reviewed', 'f'], 'LC-1: an older chain cut off from the mark is not judged';
    is_deeply gate([(map { round(start => $M, end => $_) } $P, $Q, $Y), latest(start => $M, end => $X)]),
              [$X, 'reviewed', 'f'], 'LC-2: K rounds from the mark: the latest one\'s end';
    is_deeply gate([round(start => $M, end => $A), latest(start => $M, end => $B, decline => 'tree-absent')]),
              [undef, 'tree-absent'], 'LC-3: a declined latest round refuses with its reason';
    is_deeply gate([latest(start => $M, end => $X), waiver(start => $X, end => $Y),
                    round(start => $Y, end => $Z, round => 'partial')]),
              [$Z, 'reviewed', 'f'], 'LC-4: a newer round reached through a waiver is the tip';
    is_deeply mmark([latest(start => $M, end => $X), waiver(start => $X, end => $Y)]),
              [$Y, 'waived', 'f'], 'LC-5: an over-cap waiver after the latest round';
    is_deeply mmark([latest(start => $M, end => $X), waiver(start => $Q, end => $P)]),
              [$X, 'reviewed', 'f'], 'LC-6: a superseded waiver on a side chain';
    is_deeply gate([round(start => $A, end => $B), round(start => $C, end => $P),
                    latest(start => $P, end => $Q, round => 'partial'),
                    waiver(start => $P, end => $Q, latest => 1)], f => $C),
              [$Q, 'reviewed', 'f'], 'LC-7: 303 g- shape, the round waiver of the latest round';
};

subtest 'FR2: walk edge cases' => sub {
    is_deeply gate([latest(start => $M, end => $X), round(start => $X, end => $X)]),
              [$X, 'reviewed', 'f'], 'LC-8: a self-loop after L is skipped';
    is_deeply gate([round(start => $M, end => $X), latest(start => $X, end => $X)]),
              [$X, 'reviewed', 'f'], 'LC-8: L itself a self-loop is judged';
    is_deeply gate([latest(start => $P, end => $X), round(start => $Q, end => $P),
                    round(start => $M, end => $P)]),
              [$X, 'reviewed', 'f'], 'LC-9: the back walk tries every branch';
    is_deeply gate([latest(start => $M, end => $X), round(start => $X, end => $Y),
                    round(start => $X, end => $Z)]),
              [undef, 'end-ambiguous'], 'LC-10: a fork after L';
    is_deeply gate([round(start => $X, end => $Y), latest(start => $Y, end => $X)], f => $X),
              [$X, 'reviewed', 'f'], 'LC-11: a revert to the mark';
    is_deeply gate([latest(start => $M, end => $X), round(start => $X, end => $Y),
                    round(start => $Y, end => $X)]),
              [undef, 'end-ambiguous'], 'LC-12: a revisit of an end';
    is_deeply gate([round(start => $M, end => $B, round => 'partial'), latest(start => $M, end => $M)]),
              [$M, 'reviewed', 'f'], 'LC-13: older work from L\'s own start is off the chain';
};

subtest 'FR5/FR6: refusals' => sub {
    is_deeply gate([latest(start => $P, end => $X)]), [undef, 'start-not-the-mark'],
              'LC-21: a chain reaching neither mark nor ladder';
    my @e = (round(letter => 'e', start => $L, end => $A), latest(start => $P, end => $X));
    is_deeply [latest_end(\@e, phase => 'f', accept => 'gate', ladder => { e => $L, f => $M })],
              [undef, 'start-not-the-mark'], 'LC-22: with an earlier mark, never the mark\'s kind';
    is_deeply gate([round(start => $M, end => $A),
                    latest(start => $A, end => $B, decline => 'reports-uncorroborated')]),
              [undef, 'reports-uncorroborated'], 'LC-24: L declined beside an older terminal chain';
    is_deeply gate([round(start => $M, decline => 'record-absent'), latest(start => $M, end => $X)]),
              [$X, 'reviewed', 'f'], 'LC-26: an aborted older round is not judged';
    my @p = (latest(start => $M, end => $X, round => 'partial'));
    is_deeply mmark(\@p), [undef, 'no-terminal-round'], 'LC-27: a partial L, no waiver';
    is_deeply mmark([@p, waiver(start => $M, end => $X, latest => 1)]), [$X, 'waived', 'f'],
              'LC-27: with the current waiver of it';
    is_deeply mmark([@p, waiver(latest => 1, decline => 'digest-unverified')]),
              [undef, 'digest-unverified'], 'LC-27: with that waiver declined';
    my @ef = (round(letter => 'e', start => $L, end => $A), latest(start => $A, end => $X, round => 'partial'));
    is_deeply [latest_end(\@ef, phase => 'f', accept => 'mark', ladder => { e => $L, f => $M })],
              [undef, 'no-terminal-round'], 'LC-28: never the earlier letter\'s tip';
};

subtest 'FR7: window, gate and mark agree' => sub {
    my $g = sub { [latest_end(shift, phase => shift, accept => 'gate', ladder => shift)] };
    is_deeply $g->([round(letter => 'e', start => $P, end => $Q),
                    latest(letter => 'e', start => $L, end => $A),
                    latest(start => $A, end => $B)], 'f', { e => $L, f => $M }),
              [$B, 'reviewed', 'f'], 'LC-30: the mark is the previous letter\'s latest-chain tip';
    is_deeply $g->([latest(letter => 'e', start => $L, end => $A, decline => 'tree-absent'),
                    latest(start => $M, end => $B)], 'f', { e => $L, f => $M }),
              [$B, 'reviewed', 'f'], 'LC-31: a refusing earlier letter, L from the ladder';
    is_deeply $g->([latest(letter => 'e', start => $L, end => $A, decline => 'tree-absent'),
                    latest(start => $P, end => $B)], 'f', { e => $L, f => $M }),
              [undef, 'tree-absent'], 'D6: no mark reached: the earlier letter\'s refusal';
    my $ph = sub { { letter => $_[0], kind => 'reviewed', phase => 1, decline => 'record-field-invalid' } };
    is_deeply $g->([$ph->('b'), latest(letter => 'c', start => $L, end => $A),
                    latest(letter => 'd', start => $P, end => $B)], 'd', { b => $L, c => $L, d => $M }),
              [undef, 'start-not-the-mark'], 'LC-32: c\'s tip clears b\'s reason';
    is_deeply mmark([$ph->('f'), latest(start => $M, end => $X)]), [undef, 'record-field-invalid'],
              'LC-33: a phase decline on the current letter declines the credit';
    is_deeply [latest_end([round(letter => 'd', start => $L, end => $A), $ph->('e')], phase => 'f',
                          accept => 'mark', ladder => { d => $L, e => $L, f => $M })],
              [undef, 'record-field-invalid'], 'LC-34a: no current records: the decline\'s reason';
    is_deeply [latest_end([round(letter => 'd', start => $L, end => $A), $ph->('e'),
                           round(start => $A, end => $B)], phase => 'f',
                          accept => 'mark', ladder => { d => $L, e => $L, f => $M })],
              [$B, 'reviewed', 'f'], 'LC-34b: an unflagged letter from the older tip closes';
    for my $f (round(start => $A, end => $B), latest(start => $A, end => $B)) {
        is_deeply $g->([round(letter => 'd', start => $L, end => $A), $ph->('e'), $f], 'f',
                       { d => $L, e => $L, f => $M }),
                  [$B, 'reviewed', 'f'],
                  'LC-34b, gate: the mark kept across the decline is the gate\'s too'
                  . ($f->{latest} ? ' (flagged)' : '');
    }
    is_deeply gate([$ph->('f'), waiver(latest => 1, decline => 'digest-unverified')]),
              [undef, 'record-field-invalid'], 'LC-35: the phase reason, not the waiver\'s';
};

subtest 'FR8: today\'s rule when nothing is flagged' => sub {
    is_deeply [latest_end([round(letter => 'd', start => $L, end => $A),
                           round(letter => 'e', start => $A, end => $B, round => 'partial'),
                           round(start => $A, end => $C)], phase => 'f',
                          accept => 'mark', ladder => { d => $L, e => $L, f => $M })],
              [$C, 'reviewed', 'f'], 'LC-38: an earlier letter with no candidate is skipped';
};

done_testing;
