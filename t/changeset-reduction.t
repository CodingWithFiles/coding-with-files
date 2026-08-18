#!/usr/bin/env perl
#
# t/changeset-reduction.t - Table tests for CWF::ChangesetReduction.
#
# The classifier is pure by design (c- D1/D6, Task 244): every input is a
# literal, no repository fixture, no git process. That is what makes the nine
# reason codes and — more importantly — their PRECEDENCE cheap enough to
# enumerate exhaustively. The end-to-end file (t/security-review-changeset.t)
# then only has to prove that real git facts reach this classifier intact.

use strict;
use warnings;
use utf8;

use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";

use CWF::ChangesetReduction qw(classify_wf_files render_block);

my $DIR = 'implementation-guide/1-feature-thing';

# Build the three arguments from a compact per-path spec, so a table row states
# only what it varies.
#   commits => arrayref of shas (absent => path unknown to history)
#   kind    => 'regular' (default) | 'missing' | 'other'
#   dirty / untracked => booleans
sub inputs {
    my ($ok, @spec) = @_;
    my (%commits, %kind, %dirty, %untracked, @cands);
    while (@spec) {
        my ($path, $s) = (shift @spec, shift @spec);
        push @cands, $path;
        $commits{$path}   = $s->{commits} if $s->{commits};
        $kind{$path}      = $s->{kind} // 'regular';
        $dirty{$path}     = 1 if $s->{dirty};
        $untracked{$path} = 1 if $s->{untracked};
    }
    return (
        history    => { ok => $ok, commits => \%commits },
        state      => { kind => \%kind, dirty => \%dirty, untracked => \%untracked },
        candidates => \@cands,
    );
}

# Classify a single path and return its record.
sub one {
    my ($ok, $path, $spec) = @_;
    my @r = classify_wf_files(inputs($ok, $path => $spec));
    is(scalar @r, 1, "one record for $path");
    return $r[0];
}

my $A = 'a' x 40;
my $B = 'b' x 40;
my $C = 'c' x 40;

# ---------------------------------------------------------------------------
# One row per reason code. The `|L| == 2` + clean-tree row (TC-U7) is the only
# one that omits; every other code supplies, because FR8 fails toward inclusion.
# ---------------------------------------------------------------------------

subtest 'TC-U1: unsafe-path — a path outside the safe character set' => sub {
    my $r = one(1, "$DIR/a\nb.md", { commits => [$A, $B] });
    is($r->{reason_code}, 'unsafe-path', 'code');
    is($r->{verdict}, 'supplied', 'supplied');
    is($r->{review_point}, undef, 'no review point');
};

subtest 'TC-U1b: unsafe-path — a control character other than newline' => sub {
    # e- TC-U10. A newline is the case that breaks the block open; a bare
    # control character does not, but it must still be refused, because the
    # guard's contract is a closed safe SET, not a blocklist of the one
    # character that happens to be dangerous today.
    my $r = one(1, "$DIR/a\x07b.md", { commits => [$A, $B] });
    is($r->{reason_code}, 'unsafe-path', 'code');
    is($r->{verdict}, 'supplied', 'supplied');
};

subtest 'TC-U2: not-regular-file' => sub {
    my $r = one(1, "$DIR/b-requirements-plan.md", { commits => [$A, $B], kind => 'other' });
    is($r->{reason_code}, 'not-regular-file', 'code');
    is($r->{verdict}, 'supplied', 'supplied');
};

subtest 'TC-U3: deleted — tracked but absent from the working tree' => sub {
    my $r = one(1, "$DIR/b-requirements-plan.md", { commits => [$A, $B], kind => 'missing' });
    is($r->{reason_code}, 'deleted', 'code');
    is($r->{verdict}, 'supplied', 'supplied');
};

subtest 'TC-U4: unresolvable-history — the collector could not read history' => sub {
    my $r = one(0, "$DIR/b-requirements-plan.md", { commits => [$A, $B] });
    is($r->{reason_code}, 'unresolvable-history', 'code');
    is($r->{verdict}, 'supplied', 'supplied');
};

subtest 'TC-U5: untracked' => sub {
    my $r = one(1, "$DIR/b-requirements-plan.md", { untracked => 1 });
    is($r->{reason_code}, 'untracked', 'code');
    is($r->{verdict}, 'supplied', 'supplied');
};

subtest 'TC-U6: never-authored — created but never written to' => sub {
    my $r = one(1, "$DIR/b-requirements-plan.md", { commits => [$A] });
    is($r->{reason_code}, 'never-authored', 'code');
    is($r->{verdict}, 'supplied', 'supplied');
};

subtest 'TC-U7: unchanged-since — the one omitting row' => sub {
    my $r = one(1, "$DIR/b-requirements-plan.md", { commits => [$A, $B] });
    is($r->{reason_code}, 'unchanged-since', 'code');
    is($r->{verdict}, 'omitted', 'omitted');
    is($r->{review_point}, $B, 'review point is L[1], the authoring commit');
};

subtest 'TC-U8: changed-after — written more than once' => sub {
    my $r = one(1, "$DIR/b-requirements-plan.md", { commits => [$A, $B, $C] });
    is($r->{reason_code}, 'changed-after', 'code');
    is($r->{verdict}, 'supplied', 'supplied');
    is($r->{review_point}, $B, 'drift is anchored at L[1], not at L[-1]');
};

subtest 'TC-U9: uncommitted-modification' => sub {
    my $r = one(1, "$DIR/b-requirements-plan.md", { commits => [$A, $B], dirty => 1 });
    is($r->{reason_code}, 'uncommitted-modification', 'code');
    is($r->{verdict}, 'supplied', 'supplied');
    is($r->{review_point}, $B, 'drift anchored at the review point');
};

# ---------------------------------------------------------------------------
# Precedence. The codes are NOT mutually exclusive, so without a fixed order
# the output is implementation-dependent. TC-U11 is the highest-weight row in
# this file: if the |L| rule were allowed to win over the path guard, a forged
# record line could be injected into a block the reviewer trusts.
# ---------------------------------------------------------------------------

subtest 'TC-U10: unsafe-path beats not-regular-file' => sub {
    my $r = one(1, "$DIR/a\nb.md", { commits => [$A, $B], kind => 'other' });
    is($r->{reason_code}, 'unsafe-path', 'guard 1 wins over guard 2');
};

subtest 'TC-U11: unsafe-path beats the omitting rule (|L|==2, clean tree)' => sub {
    my $r = one(1, "$DIR/a\nb.md", { commits => [$A, $B] });
    is($r->{reason_code}, 'unsafe-path', 'guard 1 wins over guard 6/7');
    is($r->{verdict}, 'supplied', 'and it is NOT omitted');
};

subtest 'TC-U12: a symlink with |L|==2 and a clean tree is still supplied' => sub {
    my $r = one(1, "$DIR/c-design-plan.md", { commits => [$A, $B], kind => 'other' });
    is($r->{verdict}, 'supplied', 'guard 2 wins over the omitting rule');
};

subtest 'TC-U13: deleted beats unresolvable-history' => sub {
    my $r = one(0, "$DIR/b-requirements-plan.md", { commits => [$A, $B], kind => 'missing' });
    is($r->{reason_code}, 'deleted', 'guard 3 wins over guard 4');
};

subtest 'TC-U14: unresolvable-history beats untracked' => sub {
    my $r = one(0, "$DIR/b-requirements-plan.md", { untracked => 1 });
    is($r->{reason_code}, 'unresolvable-history', 'guard 4 wins over guard 5');
};

subtest 'TC-U15: |L|>2 with a dirty tree reports changed-after' => sub {
    my $r = one(1, "$DIR/b-requirements-plan.md", { commits => [$A, $B, $C], dirty => 1 });
    is($r->{reason_code}, 'changed-after', 'guard 6 wins over guard 7');
    is($r->{review_point}, $B, 'still anchored at L[1]');
};

subtest 'TC-U16: history not ok => every candidate supplied' => sub {
    my @r = classify_wf_files(inputs(0,
        "$DIR/a-task-plan.md"         => { commits => [$A, $B] },
        "$DIR/b-requirements-plan.md" => { commits => [$A, $B] },
        "$DIR/c-design-plan.md"       => { commits => [$A, $B] },
    ));
    is(scalar @r, 3, 'three records');
    is_deeply([map { $_->{verdict} } @r], [('supplied') x 3], 'none omitted');
    is_deeply([map { $_->{reason_code} } @r], [('unresolvable-history') x 3], 'all one code');
};

# ---------------------------------------------------------------------------
# Boundaries and the contract itself.
# ---------------------------------------------------------------------------

subtest 'TC-U17: empty candidate set returns the empty list, never undef' => sub {
    my @r = classify_wf_files(history => { ok => 1, commits => {} },
                              state   => { kind => {}, dirty => {}, untracked => {} },
                              candidates => []);
    is(scalar @r, 0, 'empty list');
};

subtest 'TC-U18: |L| of 1, 2 and 3 map to the three history codes' => sub {
    my @got = map {
        one(1, "$DIR/b-requirements-plan.md", { commits => [($A, $B, $C)[0 .. $_ - 1]] })->{reason_code}
    } (1, 2, 3);
    is_deeply(\@got, ['never-authored', 'unchanged-since', 'changed-after'], 'the |L| rule');
};

subtest 'TC-U19: a missing or unrecognised key croaks' => sub {
    # Named arguments lose arity checking, so a typo would otherwise pass
    # silently — and a silently-absent `history` reads as "no commits", which
    # would omit nothing rather than fail loudly.
    like(
        do { local $@; eval { classify_wf_files(state => {}, candidates => []) }; $@ },
        qr/history/, 'missing key names the key'
    );
    like(
        do { local $@; eval { classify_wf_files(history => {}, state => {}, candidates => [], typo => 1) }; $@ },
        qr/typo/, 'unrecognised key names the key'
    );
};

# ---------------------------------------------------------------------------
# render_block. Pure string work; the block is DATA the reviewer reads, so its
# shape is part of the contract (security-review.md).
# ---------------------------------------------------------------------------

subtest 'TC-U20: render_block emits one record line per candidate' => sub {
    my @r = classify_wf_files(inputs(1,
        "$DIR/a-task-plan.md"         => { commits => [$A, $B] },
        "$DIR/b-requirements-plan.md" => { commits => [$A, $B, $C] },
        "$DIR/c-design-plan.md"       => { commits => [$A] },
    ));
    my $block = render_block($DIR, \@r);

    like($block, qr/^# changeset-reduction: v1 /m, 'opening marker');
    like($block, qr/^# changeset-reduction: end$/m, 'closing marker');
    like($block, qr/\Q$DIR\E/, 'task directory stated once in the header');

    like($block, qr/^# omitted a-task-plan\.md unchanged-since \Q$B\E$/m, 'omitted line');
    like($block, qr/^# supplied b-requirements-plan\.md changed-after \Q$B\E$/m, 'drift line');
    like($block, qr/^# supplied c-design-plan\.md never-authored$/m, 'full-inclusion line');

    # Basenames only (D5 amendment): the directory appears in the header, not
    # once per line.
    my @record = grep { m{^# (?:omitted|supplied) } } split /\n/, $block;
    is(scalar @record, 3, 'three record lines');
    is(scalar(grep { m{\Q$DIR\E} } @record), 0, 'no record line repeats the directory');

    ok($block =~ /\n\z/, 'block ends with a newline so a diff can follow it');
    is(scalar(grep { !/^#/ } split /\n/, $block), 0, 'every line is a comment line');
};

subtest 'TC-U21: render_block neutralises an unsafe task directory' => sub {
    my $block = render_block("bad\ndir", []);
    is(scalar(grep { !/^#/ } split /\n/, $block), 0,
       'an embedded newline cannot break out of the comment block');
};

subtest 'TC-U23: render_block neutralises an unsafe RECORD path' => sub {
    # The one input the path guard exists for is one this renderer is
    # guaranteed to see: `unsafe-path` candidates are still emitted as records
    # (verdict `supplied`). Sanitising only the header would leave the guard
    # doing nothing at the point it matters — a newline in the basename splits
    # the record line and leaves a bare, non-comment line inside a block the
    # reviewer reads as data.
    my @r = classify_wf_files(inputs(1, "$DIR/a\nb.md" => { commits => [$A, $B] }));
    is($r[0]{reason_code}, 'unsafe-path', 'precondition: a record IS produced');

    my $block = render_block($DIR, \@r);
    is(scalar(grep { !/^#/ } split /\n/, $block), 0, 'every line is still a comment line');
    unlike($block, qr/\n[^#]/, 'no line escapes the comment run');
};

subtest 'TC-U24: the defensive defaults actually fire' => sub {
    # Three branches every other case in this file walks around, because the
    # `inputs()` helper fills them in before the module ever sees them. A
    # default with no test is a default nobody has run.
    my $block = render_block(undef, undef);
    like($block, qr/^# changeset-reduction: v1 unknown-task-dir$/m,
         'an undefined task directory renders a placeholder from the safe set');
    like($block, qr/^# changeset-reduction: end$/m, 'and an undefined record list is empty');

    # kind absent entirely => 'regular', so the |L| rule still decides.
    my @r = classify_wf_files(
        history    => { ok => 1, commits => { "$DIR/b-requirements-plan.md" => [$A, $B] } },
        state      => { kind => {}, dirty => {}, untracked => {} },
        candidates => ["$DIR/b-requirements-plan.md"],
    );
    is($r[0]{reason_code}, 'unchanged-since', 'an absent kind defaults to regular');
};

subtest 'TC-U25: the header is scrubbed to the closed set, not merely to ASCII' => sub {
    # security-review.md tells the reviewer every field in this block comes
    # from a closed set. Printable-ASCII scrubbing would permit spaces, and
    # therefore prose, in the one field derived from a resolved path.
    my $block = render_block('imp guide/1-x "quoted"', []);
    like($block, qr/^# changeset-reduction: v1 [A-Za-z0-9._\/?-]+$/m,
         'spaces and quotes do not survive into the header');
};

subtest 'TC-U22: an empty record list still renders a well-formed block' => sub {
    my $block = render_block($DIR, []);
    like($block, qr/^# changeset-reduction: v1 /m, 'opening marker');
    like($block, qr/^# changeset-reduction: end$/m, 'closing marker');
};

done_testing();
