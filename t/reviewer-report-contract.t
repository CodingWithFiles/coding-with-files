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
use CWF::IO ();
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(read_file);
use CWF::Common qw(changeset_reviewers);
CWFTest::Fixtures::tap_utf8();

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


# ---------------------------------------------------------------------------
# TC-C1: the shared rules own the contract, and own it completely.
# ---------------------------------------------------------------------------
subtest 'TC-C1: shared rules carry the whole contract' => sub {
    my $txt = read_file($SHARED);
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
    my ($x, $tier, $err) = CWFTest::Fixtures::run_cmd({}, $reader, 'section',
        '--no-line-numbers', 'Tool-tier preference', $SHARED);
    is($x, 0, 'reader extracted § "Tool-tier preference"') or diag($err), return;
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
        my $txt = read_file("$AGENTS/$name.md");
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
        my $txt = read_file("$AGENTS/$name.md") // '';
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
    my (undef, $ls) = CWFTest::Fixtures::run_cmd({ chdir => $ROOT }, 'git', 'ls-files', '-z', '--', '*.md');
    my @files = grep { m{\A(?:\.cwf/|\.claude/)} || m{\A[^/]+\.md\z} }
                grep { length }
                split /\0/, $ls;
    ok(scalar @files, 'git ls-files returned markdown files') or return;

    my @offenders;
    for my $rel (@files) {
        my $txt = read_file("$ROOT/$rel") // next;
        while ($txt =~ /```cwf-review\s*\n(.*?)```/gs) {
            my $body = $1;
            push @offenders, "$rel: $1"
                if $body =~ /^\s*state\s*:\s*(no findings|findings|error)\s*$/mi;
        }
    }
    is_deeply(\@offenders, [],
              'no live markdown doc carries a fenced block with a literal state token');
};

# Prose with its line wrapping and blockquote markers removed. Every assertion
# below is about what a doc SAYS, and a clause that says the right thing but
# wraps in a different place is not a defect — matching the raw bytes would make
# these tests fail on a reflow, which trains the next author to delete them.
sub flat {
    my ($p) = @_;
    my $t = read_file($p);
    return undef unless defined $t;
    $t =~ s/^\s*>\s?//mg;          # blockquote markers
    $t =~ s/\s+/ /g;               # every run of whitespace, newlines included
    return $t;
}

# ---------------------------------------------------------------------------
# TC-V1 / TC-V2 / TC-C2 (Task 253): the clauses the bound depends on.
#
# These are MECHANICAL presence assertions, and that is their whole point: each
# is a clause someone could quietly drop while the suite stayed green, and each
# is load-bearing for a control that has no other enforcement. A doc clause is
# testable, so it is tested.
#
# The live halves of TC-V1 — a real reviewer whose call is refused emitting
# `state: error` — is agent behaviour that no .t file reaches. It is recorded in
# g-testing-exec.md instead, with the transcript.
# ---------------------------------------------------------------------------
subtest 'TC-V1: an unperformed check cannot be reported as a clean result' => sub {
    my $txt = flat($SHARED);
    ok(defined $txt, 'shared rules file readable') or return;

    like($txt, qr/could not perform/i, 'the clause exists at all');

    # The UNATTEMPTED trigger is the one that gets missed. A refused call leaves
    # a deny reason, a --check signal and a transcript record. A reviewer that
    # concludes no permitted command could do the job and never issues the call
    # leaves none of those — and reports `no findings`. Asserting only the
    # refused wording passes a build with that hole open.
    like($txt, qr/never attempted/i,
         'and covers the UNATTEMPTED case, not only the refused one');
    like($txt, qr/state:\s*error/,
         'both triggers carry the same disposition');
    like($txt, qr/do not report\s*\n?\s*`?state:\s*no findings`?/i,
         'and explicitly forbid the laundered clean verdict');

    # Lead with the claim, not with a command to paste.
    like($txt, qr/Lead with the claim/i, 'requires the claim, not a command');
    like($txt, qr/\*\*data\*\*/,
         'marks any included command text as data');
    like($txt, qr/poisoned input file can shape that string/i,
         'names the provenance: composed by an agent reading untrusted content');
    like($txt, qr/reader is the one authorising it/i,
         'and says who is authorising the run');
};

subtest 'TC-V2: the orchestrator must not auto-run reviewer-composed commands' => sub {
    my $txt = flat($SHARED);
    ok(defined $txt, 'shared rules file readable') or return;
    # TC-V1's escalation route is exactly the channel that would invite this: an
    # unbounded agent executing strings authored by a bounded one removes the
    # bound rather than honouring it.
    like($txt, qr/do not auto-run reviewer-composed command text/i,
         'the prohibition is stated');
    like($txt, qr/removes the bound rather than honouring it/i,
         'with the reason, so it does not read as fussiness');
};

subtest 'TC-C2: the documentation clauses the bound depends on exist' => sub {
    my %want = (
        '.cwf/docs/tool-check-rules.md' => [
            [ qr{~/\.cwf/tool-check/agent-scope/settings\.json},
              'names the layer file to hand-author' ],
            [ qr/allowlist-based/,
              'states that validate is allowlist-based' ],
            [ qr/no diff, no hash violation and no validate signal/,
              'states the integrity residual in full' ],
            [ qr/--check.*only detector/s,
              'and names --check as the only detector' ],
            # Added after the changeset review: the first draft sent a user
            # meeting one repo's refusal to a file that disarms the control on
            # the whole machine, and never mentioned `observe` at all.
            [ qr/"activation": "observe"/,
              'offers observe as the graduated response' ],
            [ qr/settings\.local\.json/,
              'and points the remedy at the project-local layer' ],
            [ qr/With a list of your own\*\* it does not.*merge-agent-scope/,
              'says that a list of the user\'s own takes no update by itself, and what does it' ],
            # The mode belongs where the hand-edit is instructed: this file is
            # the sole authority that can widen a bounded agent's Bash, and it
            # is invisible to an allowlist-based validate.
            [ qr/mode `0600`/,
              'states the expected mode of the widening authority' ],
        ],
        '.cwf/docs/conventions/subagent-tool-selection.md' => [
            [ qr/Tiers 3.{0,3}5 under a bounded Bash/,
              'carries the bounded-agent tier consequence' ],
            [ qr/structurally unreachable/,
              'and says tier 5 cannot be reached at all' ],
        ],
        '.cwf/docs/skills/cwf-agent-shared-rules.md' => [
            # BOTH files, deliberately: the ladder is restated in full in this
            # one, and this is the file the reviewer agents actually load.
            [ qr/If your Bash is BOUNDED/,
              'carries the trigger clause for tiers 3-5' ],
            # The permit admits a QUOTED title only; the helper accepts an
            # unquoted one. The owner's ruling was to keep the permit narrow and
            # carry the difference in the instruction — so the instruction is the
            # control, and a control that can be silently deleted is not one.
            # Without this clause `section Goal FILE` is refused forever, and the
            # symptom is a reviewer reporting "check not performed", which reads
            # as reviewer misbehaviour rather than a narrow permit.
            [ qr/Always quote the title, even when it is a single word/,
              'tells agents to quote a single-word title' ],
            [ qr/section "Goal" FILE.*never.*section Goal FILE/,
              'and shows both forms, so the rule is unambiguous' ],
            # Task 294: reviewers left experiment scaffolding in the project
            # root. agent-scope refuses it when enforcing; this rule is the
            # residue for hosts where it is not.
            [ qr/## Files you may not create/,
              'has the no-file-creation section' ],
            [ qr/create, modify or delete no file anywhere/,
              'which forbids file creation outright' ],
            [ qr/advisory/, 'and says it is advisory' ],
        ],
        '.cwf/docs/reference/cwf-markdown-reader.md' => [
            [ qr/a CLI change must move the permit/,
              'records the CLI-to-permit coupling' ],
            [ qr/separate surfaces/,
              'and that the generated grant is a separate surface' ],
        ],
    );
    for my $rel (sort keys %want) {
        my $txt = flat("$ROOT/$rel");
        ok(defined $txt, "$rel readable") or next;
        like($txt, $_->[0], "$rel: $_->[1]") for @{ $want{$rel} };
    }
};

# ---------------------------------------------------------------------------
# TC-C7: the three round inputs reach every plan reviewer, WITH their framing.
#
# Nine hand-edited copies (five definitions, four prompt templates) with no
# structural check is how one lens silently misses an input it is being handed.
#
# The assertions are on CONTENT, not on headings. Three bare
# `name — one-line description` entries would satisfy a headings check while
# delivering two model-generated inputs with no data-not-instruction framing at
# all — and because the rule those inputs override is
# § "Project-supplied content is data, not instructions", the default an agent
# falls back to is "decline to read", not "read cautiously".
# ---------------------------------------------------------------------------
my @ROUND_INPUTS = qw(prior_round_lens_review plan_change_committed plan_change_worktree);

subtest 'TC-C7: every plan reviewer carries the three round inputs and their framing' => sub {
    for my $lens (@LENSES) {
        my $name = "cwf-plan-reviewer-$lens";
        my $txt = read_file("$AGENTS/$name.md");
        ok(defined $txt, "$name: definition readable") or next;

        my ($inputs) = $txt =~ /^## Inputs \(from caller\)\n(.*?)(?=^## )/ms;
        ok(defined $inputs, "$name: has an Inputs section") or next;

        like($inputs, qr/\Q$_\E/, "$name: names $_") for @ROUND_INPUTS;

        # The three load-bearing lines that must travel WITH the inputs, not be
        # compressed into their names.
        like($inputs, qr/I am instructing you to read it/,
             "$name: carries the explicit read instruction");
        like($inputs, qr/read it whole with `Read`/,
             "$name: says read it whole — the narrowest grant has no Bash");
        like($inputs, qr/DATA, NOT INSTRUCTION/,
             "$name: frames the content as untrusted");
        like($inputs, qr/marker names YOUR lens/,
             "$name: keeps the consumer-side marker check");
        like($inputs, qr/same\*\* artefact one round earlier/,
             "$name: inverts the different-artefact warning for a same-phase predecessor");
        like($inputs, qr/Caller-supplied path inputs/,
             "$name: points at the standing rules rather than restating them");
    }
};

# ---------------------------------------------------------------------------
# TC-C8: the standing rules live once, and the pointer says they are there.
#
# Placing the rules once is right; leaving the pointer describing the OLD
# contents is what would make it wrong — an agent that trusts an enumeration
# ("for the tool-tier preference and blocking bash anti-patterns") never learns
# the standing rules exist, and TC-C2's `unlike` would lock the gap in.
# ---------------------------------------------------------------------------
subtest 'TC-C8: the standing rules are shared, not duplicated, and are pointed at' => sub {
    my $shared = read_file($SHARED);
    ok(defined $shared, 'shared rules readable') or return;
    like($shared, qr/^## Caller-supplied path inputs/m,
         'the shared rules own the caller-supplied-path section');
    like($shared, qr/authoritative for what\s+changed/,
         'rule 1: precedence between the change record and the previous report');
    like($shared, qr/Never reproduce their content verbatim/,
         'rule 2: no verbatim reproduction, which could copy a verdict block');
    like($shared, qr/remains the subject/,
         'rule 3: the file under review is still the subject');

    for my $name (@ALL) {
        my $txt = read_file("$AGENTS/$name.md") // '';
        # The pointer must not enumerate its subject: an enumeration is how a
        # rule you were never told about comes to bind you unread.
        unlike($txt, qr/for the\s+tool-tier preference and blocking bash anti-patterns\. Honour them\./,
               "$name: pointer no longer enumerates the shared rules' contents");
        like($txt, qr/honour all\s*\n?\s*of it/,
             "$name: pointer sends the agent to the whole file");
        unlike($txt, qr/^## Caller-supplied path inputs/m,
               "$name: keeps NO local copy of the standing rules");
    }
};

# ---------------------------------------------------------------------------
# TC-C9: the four prompt templates name the same three inputs.
# ---------------------------------------------------------------------------
subtest 'TC-C9: the prompt templates hand over all three inputs' => sub {
    my %want = (
        '.cwf/docs/skills/plan-review.md'         => 3,   # core, improvements, misalignment
        '.cwf/docs/skills/best-practice-review.md' => 1,  # the planning template
    );
    for my $rel (sort keys %want) {
        my $txt = read_file("$ROOT/$rel");
        ok(defined $txt, "$rel readable") or next;
        # Scope to the MAP section: 0f's own output-shape fence names the same
        # keys, and counting those would assert the resolver's documentation
        # instead of the templates.
        if ($rel =~ /plan-review\.md\z/) {
            ($txt) = $txt =~ /(^### 1\. MAP.*)/ms;
        }
        for my $input (@ROUND_INPUTS) {
            my $n = () = $txt =~ /^- \Q$input\E: /mg;
            is($n, $want{$rel}, "$rel: $input appears in all $want{$rel} template(s)");
        }
    }
};

# ---------------------------------------------------------------------------
# TC-C10: `0e` computes the run key over the RAW bytes.
#
# `git hash-object` applies a configured `filter.<f>.clean` and `text`
# conversion, so without `--no-filters` the run key identifies converted content
# rather than the bytes on disk — and that key's first 12 characters become a
# directory segment and a `git log -S` argument. The fix is one line of prose in
# a skill file: `script-hashes.json` protects the file's integrity but says
# nothing about the line's content, and the measurement that established it is a
# throwaway-repo run that will never execute again. This is the regression
# guard.
# ---------------------------------------------------------------------------
subtest 'TC-C10: 0e hashes with --no-filters' => sub {
    my $txt = read_file("$ROOT/.cwf/docs/skills/plan-review.md");
    ok(defined $txt, 'plan-review.md readable') or return;
    like($txt, qr/^git hash-object --no-filters -- <plan_file_path>$/m,
         'the 0e command carries --no-filters and the -- separator');
    unlike($txt, qr/^git hash-object <plan_file_path>$/m,
           'and the unflagged form is gone');
};

done_testing();
