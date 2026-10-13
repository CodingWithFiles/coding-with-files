#!/usr/bin/env perl
# latest_end — the window's step 0, pure over constructed records (Task 302.3,
# parent c- D-C; parent e- TC-3.2–3.8, TC-3.11).
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";

use CWF::TaskState qw(latest_end decline_reason_of @DECLINE_REASONS);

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

done_testing;
