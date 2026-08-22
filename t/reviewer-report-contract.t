#!/usr/bin/env perl
#
# reviewer-report-contract.t - Contract consistency across all TEN reviewer
# agent definitions (Task 243).
#
# Task 243 moved the report contract out of ten near-identical per-file copies
# into one shared section, and changed what the contract SAYS: the verdict block
# is still the report's last element, but the reviewer's final message may be a
# short acknowledgement instead, and the parent never reads a verdict from
# anything a reviewer types.
#
# This file exists because that is the one property no other test level can
# check. A reviewer straddling two contracts — a stale local copy of the block
# mechanics alongside the shared pointer — is not a syntax error, not a hook
# failure, and not visible to any single-agent test. The only alternative is
# authoring discipline across ten files, which is what let the previous drift
# happen.
#
# The real .claude/agents/ tree IS read here, deliberately: the assertion is
# about the shipped definitions, so a fixture would assert nothing.
#
use strict;
use warnings;
use utf8;

use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::Common qw(changeset_reviewers);

my $ROOT   = "$FindBin::Bin/..";
my $AGENTS = "$ROOT/.claude/agents";
my $SHARED = "$ROOT/.cwf/docs/skills/cwf-agent-shared-rules.md";

# The roster comes from CWF::Common, not a second copy here (b-requirements-plan
# AC4.3: one owner, no second list). Both families spell the same five names, so
# one call covers ten definitions — and a reviewer added to the roster without a
# definition fails this file rather than being silently unchecked.
my @LENSES = changeset_reviewers();
my @ALL = ((map { "cwf-$_-reviewer-changeset" } @LENSES),
           (map { "cwf-plan-reviewer-$_" }      @LENSES));

sub slurp {
    my ($p) = @_;
    open my $fh, '<:encoding(UTF-8)', $p or return undef;
    my $c = do { local $/; <$fh> };
    close $fh;
    return $c;
}

# ---------------------------------------------------------------------------
# TC-C1: the shared rules own the contract, and own it completely.
# ---------------------------------------------------------------------------
subtest 'TC-C1: shared rules carry the whole contract' => sub {
    my $txt = slurp($SHARED);
    ok(defined $txt, 'shared rules file readable') or return;
    like($txt, qr/^## Report contract/m, 'has the Report contract section');
    like($txt, qr/```cwf-review/, 'spells the verdict block once, here');
    like($txt, qr/monotonic/i, 'states that capture is monotonic');
    like($txt, qr/acknowledgement/i, 'covers the acknowledgement re-emit');
    like($txt, qr/only when asked|Never send it\s*unprompted/i,
         'forbids an unprompted acknowledgement');
};

# ---------------------------------------------------------------------------
# TC-C1a: the withheld-Bash rule, consolidated by Task 249.
#
# Five near-identical agent-body copies became one clause here. TC-C2 proves
# the copies are gone; absence is not the property that matters. A Bash-less
# reviewer must still be told, in text it loads, that the markdown-reader is
# out of reach AND what to use instead — the substitute is the fail-safe half,
# the part that keeps the reviewer working rather than merely stopping it
# asking.
#
# The section body comes from cwf-markdown-reader, not a regex: `^## ` inside
# a fenced block is not a heading, and this file carries fenced blocks in
# § "Report contract". Scraping it by hand here would reinvent the parser the
# very section under test tells agents to use.
# ---------------------------------------------------------------------------
subtest 'TC-C1a: the withheld-Bash rule survives, in its tier entry' => sub {
    my $reader = "$ROOT/.cwf/scripts/command-helpers/cwf-markdown-reader";
    # Fail, do not skip. This subtest is the ONLY positive gate on what the
    # surviving clause says — the five copies it replaced are gone and
    # exec-changeset-reviewers.t dropped its assertion, so a skip here silently
    # retires the check rather than reporting it. A clamped exec bit is a live
    # operational concern in this repo (recorded permissions are a ceiling and
    # `cwf-manage fix-security` clamps to it), which is exactly the condition
    # under which a skip_all would look like a pass.
    ok(-e $reader, "reader present: $reader")            or return;
    ok(-x $reader, "reader executable (a clamped bit must redden, not skip)")
                                                          or return;

    # List form, no shell: $reader and $SHARED both derive from $FindBin::Bin,
    # so a checkout under a path containing a space would otherwise reach the
    # helper as the wrong argv and redden this gate for an environmental
    # reason rather than a real regression.
    open my $rfh, '-|', $reader, 'section', '--no-line-numbers',
                                 'Tool-tier preference', $SHARED
        or do { fail("cannot run reader: $!"); return };
    my $tier = do { local $/; <$rfh> };
    close $rfh;
    is($? >> 8, 0, 'reader extracted § "Tool-tier preference"') or return;
    ok(length $tier, 'the section is non-empty') or return;

    # Every assertion below is anchored to the CLAUSE, not merely scoped to the
    # section. Section scope is not enough: tier 1 of this same section already
    # reads "Built-in tools — Read … Grep, Glob", so a bare /Read.*Grep/ over
    # $tier is satisfied by text the clause does not own and would stay green
    # with the substitute deleted. A test that cannot fail is testing nothing.
    # Bounded at the next numbered tier, blank line, or end. Without the
    # numbered-item bound the capture runs on into tiers 3-5, and tier 4's
    # "never as substitutes for Read/Grep/Glob" satisfies the substitute
    # assertions from outside the clause — verified by mutation: deleting
    # "use Read/Grep" from the clause left those assertions green until this
    # bound was added.
    my ($clause) = $tier =~ /(If your grant omits Bash.*?)(?=\n\s*\d+\.\s|\n\s*\n|\z)/s;
    ok(defined $clause,
       'the clause lives inside § "Tool-tier preference"') or return;

    like($clause, qr/\bRead\b/,  'the clause itself names Read');
    like($clause, qr/\bGrep\b/,  'the clause itself names Grep');
    like($clause, qr/do not ask for Bash/i,
         'the clause forbids asking for the tool');
    # Whitespace-tolerant: the clause is hard-wrapped in the source, so an
    # exact-space pattern would fail on a re-flow rather than on a real edit.
    like($clause, qr/primary\s+and\s+correct\s+path/,
         'the clause keeps the convention\'s framing: not a degraded fallback');
};

# ---------------------------------------------------------------------------
# TC-C2: every reviewer points at the shared rules and keeps no local copy.
#
# A local fenced cwf-review block is the specific drift this catches: it reads
# as authoritative to the agent following it, and nothing updates it when the
# shared contract changes.
# ---------------------------------------------------------------------------
subtest 'TC-C2: ten definitions, one contract' => sub {
    for my $name (@ALL) {
        my $txt = slurp("$AGENTS/$name.md");
        ok(defined $txt, "$name: definition readable") or next;
        like($txt, qr/cwf-agent-shared-rules\.md/, "$name: points at the shared rules");
        like($txt, qr/^## Report contract/m, "$name: has a Report contract section");
        unlike($txt, qr/```cwf-review/,
               "$name: keeps NO local copy of the verdict block");
        # Task 249: same treatment, same guard. All ten are checked, not just
        # the five that carried a copy — a definition that grows one later is
        # the regression, whichever definition it is.
        unlike($txt, qr/Bash is intentionally withheld/,
               "$name: keeps NO local copy of the withheld-Bash paragraph");
    }
};

# ---------------------------------------------------------------------------
# TC-C3: no definition still promises the RETIRED contract.
#
# Two retired promises, both of which the parent used to act on:
#   - "the block is the last thing you write" — false once the acknowledgement
#     is the last message.
#   - a `disposition:` line — the design where the reviewer typed its own
#     verdict, which made the party under review the author of its verdict.
# ---------------------------------------------------------------------------
subtest 'TC-C3: retired promises are gone' => sub {
    for my $name (@ALL) {
        my $txt = slurp("$AGENTS/$name.md") // '';
        unlike($txt, qr/last thing you (?:write|emit)/i,
               "$name: does not promise the block is the last thing written");
        unlike($txt, qr/\bdisposition\s*:/i,
               "$name: does not emit a disposition line");
        my ($fm) = $txt =~ /\A---\n(.*?)\n---\n/s;
        unlike($fm // '', qr/cwf-review/,
               "$name: description no longer advertises the verdict block");
    }
};

# ---------------------------------------------------------------------------
# TC-C4: no LIVE doc carries a bare literal verdict line.
#
# `state: findings` on its own inside a cwf-review fence is a forgeable gate
# token: a reviewer reading it can copy it out as its own verdict, and it reads
# as authoritative rather than as an example. Placeholders (`state: <...>`) and
# prose mentions are fine; a fenced block with a literal token is not.
#
# Scope is the LIVE doc tree — the files an agent is pointed at while working.
# `implementation-guide/` is deliberately excluded: those are completed task
# records, an audit trail of what past rounds actually wrote, and editing them
# to satisfy a present-day rule would falsify the record. They are also not an
# input to anything — the classifier reads only `<reviewer>-review-output-*.out`
# under the scratch dir, never a tracked markdown file.
# ---------------------------------------------------------------------------
subtest 'TC-C4: no literal verdict token in a fenced block in live docs' => sub {
    # Filter in Perl, not with a git pathspec: git's `*.md` matches at any
    # depth, so a pathspec list reads as scoped while in fact selecting the
    # whole tree — which is how this test first passed for the wrong reason.
    my @files = grep { m{\A(?:\.cwf/|\.claude/)} || m{\A[^/]+\.md\z} }
                grep { length }
                split /\0/, `cd '$ROOT' && git ls-files -z -- '*.md'`;
    ok(scalar @files, 'git ls-files returned markdown files') or return;

    my @offenders;
    for my $rel (@files) {
        my $txt = slurp("$ROOT/$rel") // next;
        while ($txt =~ /```cwf-review\s*\n(.*?)```/gs) {
            my $body = $1;
            push @offenders, "$rel: $1"
                if $body =~ /^\s*state\s*:\s*(no findings|findings|error)\s*$/mi;
        }
    }
    is_deeply(\@offenders, [],
              'no live markdown doc carries a fenced block with a literal state token');
};

done_testing();
