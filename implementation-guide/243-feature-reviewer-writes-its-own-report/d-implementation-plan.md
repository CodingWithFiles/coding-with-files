# Reviewer writes its own report - Implementation Plan
**Task**: 243 (feature)

## Task Reference
- **Task ID**: internal-243
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/243-reviewer-writes-its-own-report
- **Template Version**: 2.1

## Goal
Build **Alternative A** — capture-then-block re-emit — so a reviewer's full report reaches disk
and only a short acknowledgement reaches the parent's context. Owner decision O2 ("probe first")
is discharged: the D0 probe passed, so `review-report-write` is not built.

**Owner decision O1 re-answered (2026-08-17): ship all ten.** The plan family is in scope this
round, not staged. An earlier draft staged it; that would have reversed O1 by default-on-silence,
which is not a decision the implementation plan gets to take.

## Round one (completed)
The D0 probe ran in a fresh session: a `decision: block` **is** honoured for a backgrounded
subagent; `stop_hook_active` arrives **true** on the re-emit; the re-emit **replaces** the report
in the parent's tool result. Instrument torn down and verified gone. Record and deviations:
`implementation-guide/243-feature-reviewer-writes-its-own-report/f-implementation-exec.md`.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## The mechanism

Plan review collapsed this from an earlier draft built on a shape-matching predicate, a separate
block-budget sentinel and two guarded capture sites. That draft carried a hole that inverted the
feature's safety property (below). What replaces it needs **no new predicate, no new file, and no
new state**.

### Capture is monotonic

`capture_report` writes only when the result is not worse than what is already on disk:

- target **absent** → write;
- target present but classifies `error` (no valid `cwf-review` block) **and** the new message
  classifies non-`error` → write (a genuine correction);
- otherwise → **do not write**, and say so in the diagnostics log.

This single rule closes three things at once. The round-one destructive residual disappears: a
short re-emit classifies `error`, so it can never replace a report carrying a verdict. Task 162's
forced correction is *preserved* rather than subsumed — a corrected report is exactly the
upgrade case. And the sync-path collision D5 worries about is refused by the same rule.

It needs no `stop_hook_active`, no message-shape test, and no sentinel. `classify_message` is
already imported at
`.cwf/scripts/hooks/subagentstop-changeset-review-capture:55`.

### The block fires once, guarded by a field round one verified

Block when `stop_hook_active` is false **and** the capture succeeded. Round one measured
`stop_hook_active`: absent-or-false on the first stop, true on the re-emit. It was unsafe to use
as a loop guard *while it was the thing being measured*; that objection expired with the probe.
The existing code already guards on it at
`.cwf/scripts/hooks/subagentstop-changeset-review-capture:182`.

**Block only on a successful capture.** `capture_report` currently swallows every failure and
returns nothing, so the hook could otherwise block while instructing a reviewer to acknowledge a
path it never wrote. Its signature changes to return the written target or `undef`.

### The reason is conditional, and carries no forgeable token

One block, two texts, chosen by classifying the just-captured report:

- report has **no valid verdict** → the existing Task-162 text: re-emit a corrected report. The
  correction is then captured by the upgrade rule.
- report has a **valid verdict** → reply with the fixed acknowledgement line and nothing else.

### The return is an acknowledgement, not a verdict

The reviewer returns one fixed line — **not** `disposition:`/`report:`.

The disposition token was redundant and worse than redundant: the parent would be reading a
verdict typed by the party being attested, which is the anti-pattern `c-design-plan.md` D5 states
in its own words. `report:` was redundant on separate grounds — the parent constructs that path
itself, so a value that may only ever equal one you already computed carries no information.

Dropping it removes an entire class of work: no shape grammar, no token set, no accept/reject
table, no disagreement branch, and **no mandated placeholder rendering** across thirteen
documents. A literal `disposition: no findings` in a tracked doc was only forgeable because
something trusted that line. Nothing does now.

### The parent verifies from disk, always

`.cwf/scripts/command-helpers/security-review-classify --dir … --phase … --expect …` becomes the
**mandatory** REDUCE on every run, not a Fallback. It already emits one `<reviewer>: <token>` per
report plus `missing: <reviewer>` for every expected-but-absent one — which *is* the reconciler
`c-design-plan.md` D3/D4 and Data Flow step 7 ask for. Reuse it; do not demote it.

**This is the fail-closed half, and the earlier draft dropped it.** Under Alternative A the short
return becomes the happy path, so a Fallback that runs only "when the full report arrives" would
never run — silently retiring the `capture-absent` detector for every reviewer. Absence of
evidence must never read as a clean review.

## Files to Modify

- **`.cwf/scripts/hooks/subagentstop-changeset-review-capture`** — monotonic capture;
  `capture_report` returns the target or `undef`; block gated on capture success; conditional
  reason. **Deletes** `$BLOCKING_AGENT_TYPE` and the security-only gate. The `$REEMIT_REASON`
  invariant comment at `:70-77` is **rewritten**, not left: it asserts a non-interpolating
  literal, and the acknowledgement text interpolates a marker-derived path.
- **`.cwf/scripts/hooks/posttooluse-changeset-review-capture`** — **retired**, per D5. Its
  condition is already discharged: round one found this build backgrounds every `Agent` call. Its
  capture job is redundant (SubagentStop fires however the parent's call returned) and its
  redaction job is what this task replaces. Retiring also removes its non-atomic,
  symlink-following `open(my $fh, '>', $target)` write.
- **`.cwf/lib/CWF/Common.pm`** — `reviewer_from_agent_type` gains a second anchored grammar for
  `cwf-plan-reviewer-<name>` (D7). `review_report_path` needs no change. **No**
  `is_two_line_return` — that predicate died with the disposition line.
- **`.cwf/scripts/command-helpers/security-review-classify`** — `O_NOFOLLOW` reads; a report path
  that is a symlink is `error`, never read, never `no findings` (D9). Last-valid-block-wins in
  **file mode only**, stdin mode left strict (D4).
- **Plan family (O1)** — a **separate** run marker file per family (sharing
  `changeset-review-run` is a collision, not a widening); the phase enum widened in the hook's
  `read_run_marker`; a stale-report sweep in `.cwf/docs/skills/plan-review.md` step 0 mirroring
  `.cwf/scripts/command-helpers/security-review-changeset:306-318`; the REDUCE reading reports
  from disk.
- **`.cwf/docs/skills/plan-review.md`** — fail-closed rewrite of Failure Handling, **both**
  `.cwf/docs/skills/plan-review.md:166` (some fail — currently smoothed) and
  `.cwf/docs/skills/plan-review.md:167` (all fail — currently proceeds to checkpoint commit).
  Independent of transport; in scope regardless.
- **Ten agent definitions** under `.claude/agents/` — each currently instructs "end your response
  with a single fenced `cwf-review` block … the block is the last thing you write", and
  advertises it in `description:`. Under Alternative A the final message is the acknowledgement.
  **No reviewer may straddle two contracts at any runnable commit.** Replace the per-file copy
  with a reference to the shared rules.
- **`.cwf/docs/skills/cwf-agent-shared-rules.md`** — the contract in one place (NFR2), including
  D8's report layout. The block is still the report's last element; the acknowledgement is a
  separate later message, produced **only** when the hook's reason asks for it, never unprompted.
- **`.claude/skills/cwf-implementation-exec/SKILL.md`**,
  **`.claude/skills/cwf-testing-exec/SKILL.md`** — classifier-over-disk is the normal path; the
  sync/async branch goes with the retired hook.
- **`.cwf/docs/glossary.md`** — *run marker* updated from singular (D6); **writer marker** added
  as a distinct term, since *provenance* is taken (D5).
- **`.cwf/security/script-hashes.json`** — `sha256` refresh for every edited recorded file.
- **`t/`** — coverage per below.

## Implementation Steps

Ordering note, since an earlier draft got this wrong: `.cwf/docs/conventions/hash-updates.md`
requires the hash refresh in the **same commit** as the edit, and hooks load at session start, so
an intermediate commit is never live. S1–S5 therefore land as **one commit**; the step order is a
build order, not a rollback order, and carries no safety claim of its own.

- [ ] **S1 — Monotonic capture + `capture_report` returning its target.** Tests first: absent →
      write; error-on-disk + valid-new → write; valid-on-disk + short-new → **refuse**;
      valid-on-disk + valid-new → refuse. That third case is the round-one residual.
- [ ] **S2 — Block once on `!stop_hook_active`, gated on capture success; conditional reason.**
      Deletes `$BLOCKING_AGENT_TYPE`; rewrites the stale invariant comment.
- [ ] **S3 — Retire `posttooluse-changeset-review-capture`**: file, `script-hashes.json` entry,
      registration.
- [ ] **S4 — `security-review-classify`**: `O_NOFOLLOW`, symlink → `error`, last-block-wins in
      file mode.
- [ ] **S5 — Plan family**: second agent-type grammar, per-family run marker, widened phase enum,
      `plan-review.md` sweep + fail-closed rewrite. Hash refresh; working modes restored to
      **recorded** values, never bumped.
- [ ] **S6 — Contract, ten agent definitions, two SKILLs, glossary**, landing together so no
      reviewer straddles two contracts.
- [ ] **S7 — Live verification in a fresh session.** A real MAP whose results arrive as
      acknowledgements. `prove` is a regression gate, not evidence.

## Risks

- **A reviewer that ignores the re-emit** returns its full report — today's behaviour. Degrades
  to the status quo, not a blocked phase. Do not engineer this away.
- **Capture failure** ⇒ no block, reviewer's full report reaches the parent. Fail-open holds and
  the loss is visible: every refusal and every failure writes an `append_diagnostic` line, so a
  silent reversion to the 40–60k status quo is not possible.
- **`stop_hook_active` is undocumented harness surface.** Round one confirmed it for *this*
  build; re-confirm after a harness upgrade. Booked, with an owner, per round one's
  promote-the-spike's-findings item.
- **Extra sampled turn per reviewer, every run.** Ten reviewers, one block each. Cheap against
  40–60k characters of parent context, but the saving must be measured **net** at S7, not
  asserted gross.
- **`agent_id` is not used at all** in this design, so the validation question it raised
  disappears with the sentinel.

## Test Coverage
`e-testing-plan.md` is still round-one scoped — it describes the probe's arming sentinel and
teardown. **It needs a round-two rewrite before S7**, covering the monotonic-capture table, the
block-once gate, the conditional reason, the mandatory disk reconcile, and the plan family. Do
not read the current file as this round's plan.

## Validation Criteria
- [ ] A real MAP returns acknowledgements to the parent, not full reports — measured **net** of
      the re-emit turns
- [ ] Every report lands on disk and classifies identically to today
- [ ] A short or verdict-less re-emit **never** replaces a report carrying a verdict
- [ ] A verdict-less first report still gets its Task-162 correction
- [ ] An absent report is `capture-absent`, never `no findings`; a symlinked path is `error`
- [ ] No subagent is ever trapped; every failure path allows and exits 0
- [ ] `prove -r t/` green, `cwf-manage validate` OK, hashes refreshed in the same commit

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [x] **Complexity**: 3+ concerns? Transport, plan-family extension, contract propagation.
- [ ] **Risk**: needs isolation? No — the capture rule is monotonic by construction.
- [x] **Independence**: separable? `plan-review.md`'s fail-closed rewrite, and the plan-family
      extension, are both separable.

Two signals. Not decomposing: the contract must land atomically across ten definitions (S6), so
splitting the families into separate tasks would leave reviewers straddling two contracts at a
runnable commit — the one thing `c-design-plan.md` forbids. The separable parts are sequenced
inside this task instead.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

All ten reviewers, per O1 re-answered. Nothing staged.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 243 (round-two rewrite), then /cwf-implementation-exec 243
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Round one: probe complete, Alternative A selected. Round two: pending.

## Lessons Learned
- The first round-two draft reached for new mechanism — a predicate, a sentinel, a budget, a
  two-line grammar — where a constraint on an existing operation was enough. Making capture
  *monotonic* did the work of all four and closed a forgery hole the added mechanism had opened.
  When a design needs a guard, first ask whether an existing write can simply refuse.
- Round one planned the whole feature and then implemented a probe. The cheaper order was probe
  first, plan second: the probe deleted a named deliverable and three design decisions.
