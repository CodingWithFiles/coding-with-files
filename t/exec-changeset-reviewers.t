#!/usr/bin/env perl
#
# exec-changeset-reviewers.t - Static/structural + classifier-behavioural tests
# for the Task 210 exec-changeset reviewer agents (improvements / robustness /
# misalignment) and their wiring into cwf-implementation-exec Step 8.
#
# These assert the file-level invariants deterministically (the live 5-reviewer
# MAP is verified by output-level smoke in g-testing-exec, not here). Core Perl
# only; reads installed files in place.
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempfile);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();
CWFTest::Fixtures::tap_utf8();

my $ROOT = "$FindBin::Bin/..";

sub slurp {
    my ($path) = @_;
    return CWFTest::Fixtures::must_read_text($path);
}

# Frontmatter = text between the leading `---` fence and the next `---`.
sub frontmatter {
    my ($txt) = @_;
    return $txt =~ /\A---\n(.*?)\n---\n/s ? $1 : '';
}

my @LENSES = qw(improvements robustness misalignment);
my %AGENT = map {
    $_ => "$ROOT/.claude/agents/cwf-$_-reviewer-changeset.md"
} @LENSES;

my $PRECEDENT = "$ROOT/.claude/agents/cwf-best-practice-reviewer-changeset.md";
my $IMPL_EXEC = "$ROOT/.claude/skills/cwf-implementation-exec/SKILL.md";
my $TEST_EXEC = "$ROOT/.claude/skills/cwf-testing-exec/SKILL.md";
my $GUARD     = "$ROOT/.cwf/scripts/hooks/subagentstop-changeset-review-capture";
my $CLASSIFY  = "$ROOT/.cwf/scripts/command-helpers/security-review-classify";

# Expected tool grant derived from the cloned precedent, not hand-authored.
my ($EXPECTED_TOOLS) = frontmatter(slurp($PRECEDENT)) =~ /^tools:\s*(.+?)\s*$/m;
ok($EXPECTED_TOOLS, "precedent exposes a tools: line ($EXPECTED_TOOLS)");

# ---------------------------------------------------------------------------
# TC-1: three agents exist, Bash-free (security-load-bearing).
# ---------------------------------------------------------------------------
subtest 'TC-1: three lens agents exist and are Bash-free' => sub {
    for my $lens (@LENSES) {
        my $name = "cwf-$lens-reviewer-changeset";
        ok(-f $AGENT{$lens}, "$name: file exists");
        my $txt = slurp($AGENT{$lens});
        my $fm  = frontmatter($txt);
        # Hard fail: no Bash token anywhere in the frontmatter (the tool grant).
        unlike($fm, qr/Bash/, "$name: frontmatter grants no Bash");
        my ($tools) = $fm =~ /^tools:\s*(.+?)\s*$/m;
        is($tools, $EXPECTED_TOOLS, "$name: tools match the cloned precedent");
        like($fm, qr/^effort:\s*high\s*$/m, "$name: effort: high");
        like($fm, qr/^name:\s*\Q$name\E\s*$/m, "$name: frontmatter name matches file");
        like($txt, qr/cwf-agent-shared-rules\.md/, "$name: shared-rules pointer present");
    }
};

# ---------------------------------------------------------------------------
# TC-2: report contract delegated, bp-input absent.
#
# Task 243 moved the verdict-block mechanics into
# .cwf/docs/skills/cwf-agent-shared-rules.md § "Report contract" — one copy for
# all ten reviewers instead of ten near-identical ones. What each definition
# must still carry is the POINTER; a fenced block of its own would mean the
# reviewer is following a local copy that can drift from the shared one.
#
# Task 249 applied the same treatment to the withheld-Bash paragraph. Its
# assertion is NOT here: @LENSES is a hardcoded three, and the paragraph was
# deleted from five definitions. The guard lives in t/reviewer-report-contract.t,
# which derives all ten from CWF::Common::changeset_reviewers() — one owner,
# no second list. Adding it here would have gated three of the five edited
# files while reading as though it gated all of them.
# ---------------------------------------------------------------------------
subtest 'TC-2: report contract delegated, no {bp_context_file}' => sub {
    for my $lens (@LENSES) {
        my $name = "cwf-$lens-reviewer-changeset";
        my $txt  = slurp($AGENT{$lens});
        like($txt, qr/Report contract/, "$name: report-contract section present");
        unlike($txt, qr/```cwf-review/,
               "$name: no local copy of the verdict block (shared rules own it)");
        unlike($txt, qr/\{bp_context_file\}/,
               "$name: no {bp_context_file} input (dropped from the clone)");
    }
};

# ---------------------------------------------------------------------------
# TC-13: {alignment_set_file} is present for misalignment and ABSENT for the
# other lenses. The per-lens split matters: an input every lens carries is an
# input three of them have no use for, and the Task 237 wiring is only correct
# if exactly one column takes it.
# ---------------------------------------------------------------------------
subtest 'TC-13: {alignment_set_file} only where it belongs' => sub {
    for my $lens (@LENSES) {
        my $name = "cwf-$lens-reviewer-changeset";
        my $txt  = slurp($AGENT{$lens});
        if ($lens eq 'misalignment') {
            like($txt, qr/\{alignment_set_file\}/, "$name: takes the alignment set");
        } else {
            unlike($txt, qr/\{alignment_set_file\}/, "$name: does not take the alignment set");
        }
    }
    # The security and best-practice reviewers are outside @LENSES and must also
    # be untouched by this wiring.
    for my $other (qw(security best-practice)) {
        my $p = "$ROOT/.claude/agents/cwf-$other-reviewer-changeset.md";
        unlike(slurp($p), qr/\{alignment_set_file\}/,
               "cwf-$other-reviewer-changeset: does not take the alignment set");
    }
    # And the SKILL must hand it to exactly one reviewer.
    my $skill = slurp($IMPL_EXEC);
    # Ends at the roster line, which directly follows the MAP bullets and has
    # stayed put. It used to end at `**Classify`, which Task 277 renamed when
    # preservation moved ahead of the classify — a step-name terminator makes
    # this assertion silently locate nothing on the next reordering.
    my ($map) = $skill =~ /\*\*MAP \(launch in parallel\)\*\*(.*?)\*\*The roster is the value you launched/s;
    ok($map, 'MAP region located');
    my @with = $map =~ /^- (\w[\w-]*):.*\{alignment_set_file\}/mg;
    is_deeply(\@with, ['misalignment'],
              'the SKILL passes {alignment_set_file} to misalignment alone');
};

# ---------------------------------------------------------------------------
# TC-14: discovery-by-grep is gone from both misalignment reviewers, and both
# name the procedure doc rather than restating it.
# ---------------------------------------------------------------------------
subtest 'TC-14: conventions are enumerated, not discovered by grep' => sub {
    my %f = (
        changeset => "$ROOT/.claude/agents/cwf-misalignment-reviewer-changeset.md",
        plan      => "$ROOT/.claude/agents/cwf-plan-reviewer-misalignment.md",
    );
    for my $which (sort keys %f) {
        my $txt = slurp($f{$which});
        unlike($txt, qr/Grep the codebase for existing[^.]*conventions/,
               "$which: the grep-to-discover-conventions instruction is gone");
        like($txt, qr/alignment-review\.md/,
             "$which: names .cwf/docs/skills/alignment-review.md as the procedure");
        like($txt, qr/applies-when/,
             "$which: told to discriminate on applies-when");
    }
};

# ---------------------------------------------------------------------------
# TC-3: implementation-exec Step 8 lists six reviewers, no stale 2-reviewer text.
# ---------------------------------------------------------------------------
subtest 'TC-3: impl-exec Step 8 names six reviewers' => sub {
    my $txt = slurp($IMPL_EXEC);
    # Scope the stale-string checks to the Step 8 region (per the TC-DOCS precedent).
    my ($step8) = $txt =~ /(\*\*Step 8.*?)\*\*Step 9\*\*/s;
    ok($step8, 'Step 8 region located');
    for my $name (qw(
        cwf-security-reviewer-changeset
        cwf-best-practice-reviewer-changeset
        cwf-improvements-reviewer-changeset
        cwf-robustness-reviewer-changeset
        cwf-misalignment-reviewer-changeset
        cwf-privacy-reviewer-changeset
    )) {
        like($step8, qr/\Q$name\E/, "Step 8 names $name");
    }
    unlike($step8, qr/Two independent reviewers/i,
           'no stale "Two independent reviewers" text');
    unlike($step8, qr/\(0, 1, or 2 calls\)/,
           'no stale "(0, 1, or 2 calls)" count');
    like($step8, qr/\(0 to 6 calls\)/, 'MAP count updated to 0 to 6 calls');
};

# ---------------------------------------------------------------------------
# TC-4: testing-exec Step 8 lists EXACTLY its three reviewers (FR4; privacy from
# Task 317), and records the privacy section on every direct-record path.
# ---------------------------------------------------------------------------
subtest 'TC-4: testing-exec runs three reviewers, no other lens names' => sub {
    my $txt = slurp($TEST_EXEC);
    like($txt, qr/cwf-security-reviewer-changeset/, 'testing-exec keeps security reviewer');
    like($txt, qr/cwf-best-practice-reviewer-changeset/, 'testing-exec keeps best-practice reviewer');
    like($txt, qr/cwf-privacy-reviewer-changeset/, 'testing-exec runs the privacy reviewer (Task 317)');
    for my $lens (@LENSES) {
        my $name = "cwf-$lens-reviewer-changeset";
        unlike($txt, qr/\Q$name\E/, "testing-exec does NOT name $name anywhere");
    }
    unlike($txt, qr/two-reviewer MAP|Two independent reviewers|\(0, 1, or 2 calls\)/,
           'no stale two-reviewer text');
    my ($onmain) = $txt =~ /(If `main`.*?proceed to Step 9)/s;
    like($onmain // '', qr/## Privacy Review/, 'on main: the privacy section is recorded');
    like($txt, qr/`## Security Review` and `## Privacy Review` `no findings` \(`no findings: empty changeset`\)/,
         'an empty changeset: the privacy section is recorded');
    like($txt, qr/`privacy` → `## Privacy Review`/, 'the classifier map names the privacy section');
};

# ---------------------------------------------------------------------------
# TC-5: SubagentStop guard matcher directive still scopes only the security
# reviewer (the three new advisory reviewers were not added to its allowlist).
# ---------------------------------------------------------------------------
# Task 239 inverted this case: the hook CAPTURES for all five changeset
# reviewers, so its matcher names all five. Task 243 widened it again to the
# five plan reviewers, and moved the block gate from a single agent type to a
# FAMILY — capture serves both families, the re-emit serves only the changeset
# one (the plan REDUCE reads every report's prose either way, so an
# acknowledgement there would cost a turn and save nothing).
subtest 'TC-5: matcher covers all twelve; block stays changeset-family' => sub {
    my $txt = slurp($GUARD);
    my ($matcher) = $txt =~ /^#\s*cwf-hook-matcher:\s*(.+?)\s*$/m;
    ok(defined $matcher, 'matcher directive present');
    my @named = split /\|/, ($matcher // '');
    is(scalar @named, 12, 'matcher names all twelve reviewers');
    for my $lens (@LENSES, 'security', 'best-practice', 'privacy') {
        ok(scalar(grep { $_ eq "cwf-$lens-reviewer-changeset" } @named),
           "matcher covers cwf-$lens-reviewer-changeset (changeset family)");
        ok(scalar(grep { $_ eq "cwf-plan-reviewer-$lens" } @named),
           "matcher covers cwf-plan-reviewer-$lens (plan family)");
    }
    like($txt, qr/\$BLOCK_FAMILY\s*=\s*'changeset'/,
         'the block decision is gated on the changeset family alone');
    # An ASSIGNMENT, not a mention: the hook's comment names the retired
    # constant to explain what replaced it and why, which is worth keeping.
    # What must not survive is a live second gate alongside the family one.
    unlike($txt, qr/\$BLOCKING_AGENT_TYPE\s*=/,
           'the retired single-agent block gate is gone, not left alongside');
};

# ---------------------------------------------------------------------------
# TC-6 / TC-7: degradation paths wire ALL FIVE sections (the 2->5 regression).
# The Step 8 prose names all five `## <Lens> Review` headings on the on-main
# branch, and the four security+lens sections on the empty-changeset branch
# (best-practice's empty path is "no changeset to review"). Heading coverage is
# the regression guard: a future collapse back to two would drop a heading.
# ---------------------------------------------------------------------------
my @HEADINGS = (
    '## Security Review', '## Best-Practice Review', '## Improvements Review',
    '## Robustness Review', '## Misalignment Review', '## Privacy Review',
);
subtest 'TC-6: on-main branch names all six sections' => sub {
    my $txt = slurp($IMPL_EXEC);
    my ($onmain) = $txt =~ /(If `main`.*?proceed to Step 9)/s;
    ok($onmain, 'on-main clause located');
    like($onmain, qr/no findings: on main/, 'on-main uses the "on main" reason');
    for my $h (@HEADINGS) {
        like($onmain, qr/\Q$h\E/, "on-main names $h");
    }
};
subtest 'TC-7: empty-changeset branch records security + four lens sections' => sub {
    my $txt = slurp($IMPL_EXEC);
    # Helper #1 count-0 clause drives the security + four lens "empty changeset" records.
    my ($empty) = $txt =~ /(\*\*exit 0, count 0\*\*:[^\n]*)/;
    like($empty // '', qr/no findings: empty changeset/, 'empty-changeset reason present');
    for my $h ('## Security Review', '## Improvements Review',
               '## Robustness Review', '## Misalignment Review', '## Privacy Review') {
        like($empty // '', qr/\Q$h\E/, "the empty-changeset branch records $h");
    }
    like($txt, qr/every one of the six sections is always emitted/, 'the invariant counts six');
    # Best-practice's own empty-input path stays distinct (its own message).
    like($txt, qr/no changeset to review/, 'best-practice empty path is "no changeset to review"');
};

# ---------------------------------------------------------------------------
# Behavioural via the shared classifier.
# ---------------------------------------------------------------------------
sub classify {
    my ($input) = @_;
    my (undef, $out) = CWFTest::Fixtures::run_cmd({ stdin => $input }, $CLASSIFY);
    $out =~ s/\n\z//;
    return $out;
}
sub block { my ($s) = @_; return "```cwf-review\nstate: $s\n```\n"; }

# TC-8: a well-formed verdict block in the shape the new agents document parses
# clean (proves the copied block is wired to the shared classifier).
subtest 'TC-8: new-agent verdict block parses to its token' => sub {
    is(classify("Reasoning prose about the diff.\n\n" . block('no findings')),
       'no findings', 'no findings block -> no findings');
    is(classify("Found a duplicated helper.\n\n" . block('findings')),
       'findings', 'findings block -> findings');
};

# TC-9: error isolation across five independent outputs — one malformed does not
# affect its siblings (each section is classified independently).
subtest 'TC-9: error isolation across five classified outputs' => sub {
    my @outs = (
        block('no findings'),                       # security
        block('no findings'),                       # best-practice
        "prose only, no verdict block at all\n",    # improvements (malformed)
        block('findings'),                          # robustness
        block('no findings'),                       # misalignment
    );
    my @tok = map { classify($_) } @outs;
    is_deeply(\@tok,
        ['no findings', 'no findings', 'error', 'findings', 'no findings'],
        'one malformed output classifies as error; the other four are unaffected');
};

# The one validate run TC-10 and TC-VALIDATE read. Neither asserts its exit code:
# it covers the live repo, so it flips on unrelated in-flight state (placeholder
# phase Statuses, transient perm/hash drift), noise and not a property of this
# change. Their unlike checks are the assertions; the check for a verdict guards
# against a validate that dies early passing them vacuously, and the die here
# against one that never ran. (Task 211)
my ($VALIDATE_RC, $VALIDATE) = CWFTest::Fixtures::run_cmd({}, "$ROOT/.cwf/scripts/cwf-manage", 'validate');
die "cannot run cwf-manage\n" if $VALIDATE_RC < 0;

# ---------------------------------------------------------------------------
# TC-10: cwf-manage validate is clean for the three new hashed agents.
# ---------------------------------------------------------------------------
subtest 'TC-10: cwf-manage validate clean for the new agents' => sub {
    like($VALIDATE, qr/validate: OK|\d+ violation\(s\) found/,
         'cwf-manage validate ran to a verdict');
    for my $lens (@LENSES) {
        unlike($VALIDATE, qr/cwf-$lens-reviewer-changeset/,
               "no integrity violation names cwf-$lens-reviewer-changeset");
    }
};

# ---------------------------------------------------------------------------
# TC-VALIDATE (AC8): cwf-manage validate reports no integrity violation for the
# changed script (or its agent) — the same-commit hash refresh is consistent.
# ---------------------------------------------------------------------------
subtest 'TC-VALIDATE: no integrity violation for the changed script + agent' => sub {
    like($VALIDATE, qr/validate: OK|\d+ violation\(s\) found/,
         'cwf-manage validate ran to a verdict');
    unlike($VALIDATE, qr{security-review-changeset},
           'no integrity violation names the changed helper');
    unlike($VALIDATE, qr{cwf-security-reviewer-changeset},
           'no integrity violation names the migrated agent');
};

# ---------------------------------------------------------------------------
# Task 223: the over-cap deferred-docs contract. Both exec SKILLs review docs
# on exit 2 (never record it as a flat error) and emit a first-class
# `**State**: deferred` code-review section; security-review.md is the DRY home.
# ---------------------------------------------------------------------------
my $SECREVIEW = "$ROOT/.cwf/docs/skills/security-review.md";
my $HELPER223 = "$ROOT/.cwf/scripts/command-helpers/security-review-changeset";

# TC-223-A/B/C, as revised by Task 275.
#
# WHAT CHANGED AND WHY IT IS NOT A WEAKENING. These three used to assert that
# each exec SKILL emits `## Changeset Review — Code (Deferred)` itself on an
# over-cap breach. That automatic write was the defect: the deferral barred
# ROUND_COMPLETE, so the checkpoint inherited the previous anchor instead of
# advancing it, so the next phase's window was wider and breached again — a loop
# whose only exit was another deferral. The SKILL now records a HALT through the
# helper and stops, and authors no such markdown at all. So the assertions
# invert: the heading must be ABSENT from the skill text, and the halt call must
# be present.
subtest 'TC-223-A: impl-exec Step 8 exit-2 halts code review, reviews docs' => sub {
    my $txt = slurp($IMPL_EXEC);
    my ($step8) = $txt =~ /(\*\*Step 8.*?)\*\*Step 9\*\*/s;
    ok($step8, 'Step 8 region located');
    # Task 324: an over-cap range simply has no seal, so nothing is recorded.
    like($step8, qr/\*\*Record nothing\.\*\*/, 'records nothing on a halt');
    unlike($step8, qr/cwf-record-code-review-disposition/, 'and no halt recorder');
    like($step8, qr/\bSTOP\b/, 'and stops for the owner to pick a route');
    # The heading STRING still appears — inside the instruction forbidding it —
    # so the assertion is on the payload the auto-write used to emit, which has
    # no reason to be in skill text at all now that the helper writes it.
    unlike($step8, qr/\*\*State\*\*: deferred/,
           'the SKILL authors no disposition markdown — one authoring path, and'
         . ' it is the one that can compute the digest');
    # NO REVIEWER RUNS ON A BREACH — not even on the docs. The doc-scoped split
    # made a partial round fill the same five sections a whole one fills, so the
    # only thing saying the code was never read was a record elsewhere in the
    # file; and it left the phase with no route out but a hand-run review.
    unlike($step8, qr/doc lines|docs-abs-path|docs not separable/,
           'no doc-scoped branch survives — there is nothing to parse');
    like($step8, qr/NO reviewer is launched/,
         'and the instruction says so in as many words');
    unlike($step8, qr/exit 2.{0,80}record those same four sections as `error`/s,
           'exit 2 is not a flat error either');
};

subtest 'TC-223-B: testing-exec Step 8 exit-2 halts code review, reviews docs' => sub {
    my $txt = slurp($TEST_EXEC);
    my ($step8) = $txt =~ /(\*\*Step 8.*?)\*\*Step 9\*\*/s;
    ok($step8, 'Step 8 region located');
    # Task 324: an over-cap range simply has no seal, so nothing is recorded.
    like($step8, qr/\*\*Record nothing\.\*\*/, 'records nothing on a halt');
    unlike($step8, qr/cwf-record-code-review-disposition/, 'and no halt recorder');
    unlike($step8, qr/\*\*State\*\*: deferred/,
           'and authors no disposition markdown');
    unlike($step8, qr/doc lines|docs-abs-path|docs not separable/,
           'no doc-scoped branch survives here either');
    unlike($step8, qr/exit 2.{0,80}record `## Security Review` `error`/s,
           'exit 2 is no longer a flat error');
};

subtest 'TC-223-C: security-review.md owns the shared over-cap contract' => sub {
    my $txt = slurp($SECREVIEW);
    like($txt, qr/### Over-cap: the phase stops, and no reviewer runs/,
         'shared section present (DRY home)');
    like($txt, qr/\*\*Nothing is recorded\*\*: no halt record, no disposition/,
         'records nothing: the range simply has no seal (Task 324)');
    like($txt, qr/the stop may not be skipped by concluding that the changeset "looks fine"/,
         'and states that the stop is not discharged by self-assessment');
    # The withdrawal is recorded WITH its reasons rather than simply removed.
    # A later reader meeting a doc-scoped split in the git history should find
    # why it was taken out, not have to re-derive it.
    like($txt, qr/Why the docs are no longer reviewed separately/,
         'and records why the doc-scoped split was withdrawn');
};

# TC-223-D: the confirmation-line self-contract, now inverted.
#
# WHY THIS ASSERTION FLIPPED. Task 223 added a SECOND confirmation line on a
# breach, so "exactly one confirmation line" became a false statement and this
# test existed to keep it out of every surface. Task 275 withdrew the doc-scoped
# artefact, so there is once again exactly one line on every exit — and the
# statement is not merely permitted but load-bearing, because a caller that
# still looks for a second line will sit waiting for one that never comes.
subtest 'TC-223-D: the one-confirmation-line contract is stated again' => sub {
    for my $path ($HELPER223, $SECREVIEW) {
        my $txt = slurp($path);
        (my $short = $path) =~ s{.*/}{};
        like($txt, qr/one confirmation line/i, "$short: states the single-line contract");
        unlike($txt, qr/wrote <D> doc lines|docs-abs-path/,
               "$short: and documents no second line");
    }
    for my $path ($IMPL_EXEC, $TEST_EXEC) {
        my $txt = slurp($path);
        (my $short = $path) =~ s{.*/}{};
        unlike($txt, qr/wrote <D> doc lines|docs-abs-path/,
               "$short: parses no second line");
    }
};

done_testing();
