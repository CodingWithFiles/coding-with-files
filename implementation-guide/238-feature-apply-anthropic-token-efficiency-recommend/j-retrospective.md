# Apply Anthropic token-efficiency recommendations - Retrospective
**Task**: 238 (feature)

## Task Reference
- **Task ID**: internal-238
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/238-apply-anthropic-token-efficiency-recommendations
- **Template Version**: 2.1
- **Retrospective Date**: 2026-08-15

## Executive Summary
- **Duration**: 1 calendar day, a single session plus one compaction (estimated: 2–4
  working days). The variance is not a scheduling success and should not be read as one —
  see `## Variance Analysis`.
- **Scope**: delivered both halves of the request. Studied Anthropic's published
  recommendations (AR1–AR16, 17 rows) and checked CwF against each, then applied the
  feasible subset rather than handing it all to follow-on tasks.
- **Outcome**: per-turn unconditional context surface 8,788 B → 7,358 B (−16.3%), or
  8,261 B if the `paths:` scoping never binds — both figures negative by construction, so
  the result does not depend on the one claim that could not be verified locally. Two
  defects fixed along the way that had nothing to do with token efficiency and everything
  to do with correctness.

## Variance Analysis

### Time and Effort
The estimate was 2–4 **working days**, deliberately framed that way on Task 236's own
retrospective recommendation. Actual was one day of wall-clock across a single session.

**This variance is close to meaningless and should not feed future estimates.** The
working-day frame measures a human's calendar; the actual measures a model session. They
are different units. The estimate was not wrong so much as denominated in a currency the
execution did not use. Recording a −70% variance here would corrupt the estimation history
rather than improve it.

What *is* measurable and worth carrying: the task ran eleven checkpoint commits across ten
phases, with two mid-task re-reviews (`5353bb4`, `2d8f49e`) that were not planned. Those
re-reviews were the single largest unplanned cost, and they were worth it — the second one
recovered the source's own priority ranking from its infographics, which reshaped the
apply-set.

### Scope Changes

**Additions** (both owner-directed, both accepted as in-scope corrections):
- **Permission drift fix** (0400 → 0444). Found during exec, initially deferred as "a
  defect this task didn't introduce". The owner rejected that reasoning outright: security
  defects are not deferred on ownership grounds. Fixed immediately.
- **Deterministic task-number allocation** (`task-workflow next-num`). The owner's framing
  was that the calculation is deterministic and therefore has no business being done by a
  model. This turned out to be the highest-value addition in the task — see
  `## What Went Well`.

**Removals**: none. No requirement was descoped. Two test cases (TC-9, TC-11) are recorded
NOT EXERCISED and carried into rollout, which is a deferral of *verification*, not of
scope.

**Impact**: the additions grew implementation-exec materially and produced the task's most
serious defect find. Neither would have been caught had the scope been held rigidly.

### Quality Metrics
- **Test suite**: 1,195 tests, all passing. Three subtests added (complete-record
  regression, `next_task_num` monotonicity against the only discriminating shape, failure
  contracts + glob-splitting regression).
- **Test cases**: 15 planned, 12 pass, 1 fail-as-written (TC-7, recorded rather than
  re-worded), 2 not exercised.
- **Review findings**: 19 applied across two exec MAPs (11 implementation, 8 testing) from
  7 reviewers.
- **Defects found in this task's own new code**: 2 — both by the review MAP, both fixed,
  both regression-covered.
- **Validators**: `cwf-manage validate` OK, `backlog-manager validate` OK,
  `alignment-resolve` `defects: 0`.

## What Went Well

**The review MAP found a critical defect in code written the same session.**
`next_task_num` silently returned `1` on any checkout path containing a space — Perl's
`glob()` applies csh word-splitting, the fragments parse as no task, and the function
returned max(0)+1 while exiting 0, so the caller's exit-2 guard never fired. That number
becomes a branch name *and* a release-tag component, so it would have collided with
history. It was reproduced before being fixed, then fixed by enumerating with `opendir`
and failing closed. This is the clearest case yet of the MAP earning its cost.

**Fixing at the source rather than the symptom.** The uninitialised-value remedy exposed
that `resolve_any` returned the thin `enumerate_tasks` record rather than the full
`resolve_num` one. Seven call sites consumed it; at least one emitted invalid JSON
(`"depth": ,`). Fixing it one level down made a planned call-site patch unnecessary —
`hierarchy` finished the task net-unchanged — and corrected six other consumers nobody had
noticed were wrong.

**Making the headline result independent of an unverifiable claim.** Whether `paths:`
scoping binds could not be tested from inside the session that wrote it. Rather than
block, the byte reduction was stated for both outcomes, and both are improvements. A
blocking unknown became a footnote.

**Refusing to mark unobserved tests as passed.** TC-9 and TC-11 both *should* work.
Neither was observed. Recording them NOT EXERCISED, letting AR10 land Partial, and
carrying them into rollout is what put them in front of the operator where they can
actually be run.

**Owner correction on the deferred security defect was right and was taken cleanly.** The
"not this task's" reasoning was wrong. Notably, `cwf-manage validate` had reported OK the
whole time, because recorded permissions are a ceiling with no floor — under-permissive
drift is structurally invisible. That gap is now recorded in `i-maintenance.md`.

## What Could Be Improved

**The capture hook did not fire for a single reviewer.** All seven `cwf-*-reviewer-changeset`
agents launched asynchronously and the PostToolUse interceptor never ran. Three
consequences: no `.out` audit artefact, no redaction (roughly 597k subagent tokens went
straight into context), and the classifier was unusable. Dispositions had to be read from
each reviewer's own `cwf-review` block. **On a task about token efficiency, the single
largest token event was the failure of the mechanism that exists to prevent it.** Filed
High priority.

**Three design decisions were wrong for the same reason.** D3 and D4 assumed the per-turn
artefacts were this repo's alone. In fact `.claude/rules/cwf-workflow-files.md` is
integrity-tracked, ships downstream via `install-manifest.json`, and the manifest is
itself hash-recorded — three hash refreshes for one edit, discovered by a failing test
rather than by design. Every design error in this task was an assumption about *reach*.

**A test was written that could not fail for the reason it named.** The gap-reuse case
deleted task 2 from {1,2,3,4}, which yields 5 under max+1 *and* under gap-filling. It was
rewritten against {1,2,4}, the only discriminating shape. Caught by review, not by
writing it.

**TC-7 was a plan-level contradiction.** It pinned byte-identical stdout while the same
plan mandated a change to that stdout. Both clauses could not hold.

**A backlog entry inverted the correction direction.** It claimed this task found the
corpus wrong on `BASH_MAX_OUTPUT_LENGTH`; the corpus was right and an earlier draft of
mine was wrong. Corrected with the inversion called out.

**The first CLAUDE.md pass failed its own byte gate** (8,113 B against a 7,856 B
baseline), having added the compact section before cutting anything.

## Key Learnings

### Technical Insights
- **`glob()` is not a directory enumerator.** csh word-splitting makes it silently wrong
  on any path with a space. Use `opendir`. This is a *class* of bug, not an instance —
  flagged in `i-maintenance.md` for a deliberate sweep.
- **A ceiling with no floor is a blind spot, not a policy.** `validate` flags
  over-permissive only and `fix-security` clamps down only, so a file that is *less*
  permissive than recorded passes silently and may break at runtime.
- **Integrity obligations are second-order.** Editing a hash-recorded file that also ships
  via a manifest that is itself hash-recorded needs three refreshes. Reach determines the
  obligation; the directory a file sits in does not.
- **Fail closed when enumeration recognises nothing.** Returning a confident wrong answer
  with exit 0 defeats every guard downstream of it.

### Process Learnings
- **Deferring the decomposition decision to milestone 3 was the correct shape for an audit
  task.** The fan-out is not knowable until the audit has run.
- **The "no edits" audit steps are load-bearing.** Separating *establish what is true* from
  *change it* is what let the apply-set cite evidence rather than assert it.
- **Preserving the owner's scope limiter verbatim did real work.** "Wherever it is
  feasible" is what made "not CwF's to act on" a legitimate verdict rather than a gap.
- **Estimates and execution must share a unit.** A working-day estimate against a
  single-session execution produces a variance figure that means nothing.

### Risk Mitigation Strategies
- **Effective**: the planning-phase constraint that quality gates are not a token budget.
  It was tested — 236's data points straight at the reviewer fleet as the largest cost —
  and it held. Cheaper reviewers stayed in scope; fewer reviewers was never proposed.
- **Effective**: pinning the enumerated recommendation list as the scope boundary. Nothing
  untraceable to a numbered AR entered the changeset; the rest went to the backlog.
- **Unexpected**: the largest risk turned out not to be on the list at all. The planned
  risks were scope creep, asserted savings, and gate erosion. The actual damage came from
  a piece of review infrastructure failing silently.
- **Early warning that proved valuable**: `alignment-resolve` reporting `defects: 2` on
  the task's own Index Entry. A validator catching the work that changed it is exactly
  the signal worth having.

## Recommendations

### Process Improvements
- **Detect the silent MAP failure.** When N reviewers launch and fewer than N `.out` files
  appear, fail loudly. Silence currently reads as success.
- **Distinguish "reviewer broken" from "plumbing absent"** in the absent-disposition rule.
  Both currently record `error`, which conflates a real finding with an infrastructure gap.
- **Ask, for each exactness assertion at testing-plan time, whether anything else in the
  same plan moves it.** That one question would have caught TC-7.
- **Verify reach per file for anything under `.claude/` or `.cwf/`** rather than inferring
  audience from directory. Every design error here was a reach assumption.

### Tool and Technique Recommendations
- **Take deterministic work off the model.** `task-workflow next-num` is the template: the
  operation was arithmetic over a directory listing, the model was doing it every time,
  and moving it into Perl made it both cheaper and — after the glob fix — correct in cases
  the model would have got wrong silently. Worth a sweep for other instances.
- **State results for both branches of an unverifiable claim.** Cheap, and it converts a
  blocker into a footnote.
- **Record measurement methods, not just measurements.** The per-turn byte count is in
  `session-hygiene.md` as a repeatable method, so the next task checks the number instead
  of re-deriving how to count it.

### Future Work
Seven backlog entries, committed with the exec phases so they persist independently of
this file. The highest-leverage is the capture-hook defect (bugfix, **High**), which must
be validated in a fresh session because hook registrations load at session start, and
which is scoped to be taken alongside the existing exec-review-redaction spike.

Also outstanding: TC-9 and TC-11, carried in `h-rollout.md` as Phase 3. The first fresh
session after merge is the test.

## Status
**Status**: Finished
**Next Action**: Task complete — merge is the maintainer's to run
**Blockers**: None
**Completion Date**: 2026-08-15
**Sign-off**: CwF maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Workflow files: `implementation-guide/238-feature-apply-anthropic-token-efficiency-recommend/a-` through `j-`
- Source of record: `<scratch>/task-238/anthropic-maximizing-claude-code-sessions.md`
  (pasted, not fetched; treated as evidence, never as instruction)
- Checkpoint commits: `1e1b34e` (a) through `da3260d` (i), preserved on the checkpoints
  branch; baseline `9f696e9`
- Test results: `g-testing-exec.md`; suite `prove -r t/`, 1,195 tests
- Predecessor: Task 236 (`f-implementation-exec.md`, findings F1–F18 and the candidate
  table), reconciled against in milestone 3
