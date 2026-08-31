# Normalise copier phase filter, unique letters - Retrospective
**Task**: 263 (hotfix)

## Task Reference
- **Task ID**: internal-263
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/263-normalise-copier-phase-filter-unique-letters
- **Template Version**: 2.1
- **Retrospective Date**: 2026-08-31

## Executive Summary
- **Duration**: one calendar day (2026-08-31), ~2.3h of checkpoint wall time excluding the
  owner review pause between `g-` and `h-`. Estimated 0.5 days. On budget.
- **Scope**: delivered as asked, plus one thing the request did not name — the copier's
  *second* entry pattern. The user asked for the filter to be normalised to
  `phase_entry_name` and for a collision to be fatal. Normalising the filter turned out
  to require deleting the `/\.template$/` prefilter that Task 262 had left in place, which
  is why an entry the name gate rejects is now *reported* rather than silently skipped.
- **Outcome**: SC1–SC5 met, AC-A–AC-E met, `prove -r t/` 1657 tests PASS,
  `cwf-manage validate` OK. One defect I introduced in `f-` was caught by the `g-`
  security reviewer and fixed before the phase closed.

## Variance Analysis
### Time and Effort
- **Estimated**: 0.5 days, unphased.
- **Actual** (checkpoint-to-checkpoint):
  - Planning (a): 17:57 — start of record
  - Requirements (b): 10 min
  - Implementation plan (d): 10 min
  - Testing plan (e): 2 min
  - Implementation exec (f): 1h 44m
  - Testing exec (g): 12 min
  - Rollout (h): written after the owner review pause; ~15 min of work
- **Variance**: total accurate, shape unremarkable this time — unlike Task 262, where
  planning outweighed implementation. The reason is that Task 262 had already done the
  expensive part: *which of three disagreeing entry filters is the rule* was settled
  there, so this task inherited the answer and spent its time applying it.

The one genuinely slow stretch was `f-` at 1h44m, and it was slow for a reason worth
naming: half of it was the five-reviewer MAP and answering it, not writing code. The
production diff is 251 added lines across three files.

### Scope Changes
- **Addition — deleting the copier's `/\.template$/` prefilter.** Not in the request.
  Discovered at design time: with the prefilter in place, "normalise the filter to
  `phase_entry_name`" would have been cosmetic, because a mis-named entry would still be
  dropped one layer up, before the shared rule ever saw it. Folded in rather than
  backlogged, and it is the change that made TC-9's assertion invert.
- **Addition — the enumerator warning.** The collision check went into
  `CWF::WorkflowFiles` rather than the copier, so `template_phase_entries` (which status,
  the subtask gate and the changeset builder all reach) is no longer blind to a condition
  the copier now treats as fatal. `a-`'s medium risk "duplicate-letter check placed where
  only one consumer reaches it" named this in advance.
- **Removal**: none.
- **Impact**: three consumers, three dispositions — copier aborts, `validate` reports,
  enumerator warns and returns the full set. That asymmetry is the task's main design
  content and it is written down in three places (`h-rollout.md`, the abstraction doc,
  and the copier's rationale comment) precisely because it is not guessable.

### Quality Metrics
- **Test count**: 1604 → **1657** (+53). New file
  `t/workflowfiles-duplicate-phase-letters.t` (U-1..U-9, 146 lines);
  `t/template-copier-symlink-refusal.t` 42 → 76 assertions; `t/validate-templates.t`
  +3 cases; `t/workflowfiles-v21.t` +1 regression case.
- **Defect rate**: one defect escaped `f-` and was caught in `g-` (below). Zero escaped
  the task.
- **Diff**: 35 files changed (+3827/−59); production portion +251/−27 across
  `WorkflowFiles.pm`, `Validate/Templates.pm` and `template-copier-v2.1`.

## What Went Well
- **The risk register earned its place.** All three of `a-`'s medium risks fired, and all
  three had a mitigation that was actually followed: the enumerator got the check
  (risk 2), the shipped trees were verified collision-free before making the check fatal
  (risk 3), and the upgrade note landed in `h-rollout.md` exactly where the mitigation
  said it would. That last one only worked because `f-` **left its Deferral Check
  unticked** rather than declaring the phase clean.
- **The `g-` security review caught a real defect, in code I had written that morning.**
  I added a `croak` to `duplicate_phase_letters` for derived-`.md` input, reasoning it was
  caller error. The reviewer showed the argument is filesystem content, not a
  caller-chosen value — all three callers pass raw `readdir` output. A single planted
  file named `a-task-plan.md` would `die` inside `cwf-manage`'s one un-`eval`'d list
  expression and abandon the *entire* violation report, sha256 and permissions included.
  Verified empirically, removed, backlogged the wider fragility.
- **The `plan tests => N` count failing loud.** I miscounted at 69 against 68 actual. That
  is the plan count doing its only job, and it is an argument against `done_testing` in
  files that are edited across phases.
- **Bounding `$type` by shape at source** (`/\A[a-z][a-z0-9-]{0,31}\z/`, following
  `Backlog.pm`) rather than escaping at each of five sinks. One change, five sites.

## What Could Be Improved
- **I asserted two protections in comments that did not exist.** One said the deleted
  prefilter had been a backstop; it had never excluded anything the name gate admits. The
  other said an escape defended the `", "` separator; `_escape` only touches
  `[\x00-\x1f\x7f]`, so the *name bound* is the actual defence. Both were caught by
  review. A comment claiming a protection is worse than no comment, because the next
  reader stops checking.
- **My first abort-vs-refuse rationale did not discriminate.** It justified aborting on a
  collision by saying the task "could never be judged complete" — a consequence the
  refuse case shares exactly. A reader would have disproved it in one step and then
  reasonably "fixed" the inconsistency by making refusals fatal, reversing Task 262. The
  real discriminator is bounded vs unbounded damage, and it took a challenge to get there.
- **The plan put the `%_warned_dirs` guard inside the per-letter loop**, which would have
  reported the first colliding letter and silenced the rest. Caught during exec, not at
  plan review. Guard placement relative to a loop is the kind of thing plan review reads
  past.
- **Four `cwf-manage` test files went red mid-implementation** and cost time to diagnose
  before the cause — hashed sources edited ahead of the sha256 refresh — became obvious.
  Expected behaviour, but it looks identical to four regressions in the moment.

## Key Learnings
### Technical Insights
- **A guard that hostile content can trip is worse than the mistake it guards against.**
  The `croak` was defensible as an API contract and indefensible as a filesystem-facing
  check. The distinction that matters is not "is this misuse real" but "who controls the
  argument". All three callers pass `readdir` output, so the answer was: not the caller.
- **`die` inside an aggregating validator has blast radius far past its own check.**
  `cwf-manage` builds `my @all_violations = (...)` in one expression with no `eval`, so
  any validator that throws takes the whole report with it. That is older and wider than
  this task; backlogged.
- **Two-pass discovery beat a trailing check.** The classification loop has two `exit 2`
  paths of its own, which would have pre-empted a collision check placed after it — in
  exactly the mixed valid-plus-invalid case that most needs the collision reported.
- **An empty phase set is not a safe default.** Keeping the enumerator returning the
  *full* set on a collision matters because an empty `expected_files` reads as "terminal"
  to `CWF::SubtaskGate::_blocking_phases`, i.e. it opens the gate.

### Process Learnings
- **Leaving a Deferral Check box unticked is a working mechanism.** `f-` could not
  complete its own mitigation because the mitigation lived in a later phase. Recording it
  as *outstanding, not deferred* is what carried it across the boundary — a tick with a
  footnote would not have.
- **The second review pass is not redundant with the first.** `f-`'s five reviewers passed
  the `croak`; `g-`'s two caught it. Different lenses, different phase, different code in
  front of them.
- **Estimating a follow-on hotfix is easier than estimating its parent**, because the
  parent paid for the design. Worth remembering when a backlog entry says "half of this
  is done".

### Risk Mitigation Strategies
- Naming a mitigation with a **destination file** (`note the upgrade behaviour in
  h-rollout.md`) rather than an intention made it checkable at two later gates.
- Verifying the shipped trees are collision-free *before* making the check fatal turned a
  breaking change into a bounded one: no shipped configuration can trip it, asserted by
  TC-V15 against the real tree rather than by inspection.

## Recommendations
### Process Improvements
- When a comment claims a defence, the phase that writes it should name the line that
  implements the defence. Both of this task's false claims would have failed that test
  immediately.
- Prefer `plan tests => N` over `done_testing` in test files that will be edited by a
  later phase. The count is a cheap cross-check on "did I add what I thought I added".

### Tool and Technique Recommendations
- The empirical-verification habit (plant the file, run the real validator, read the real
  output) settled both the `croak` question and the refuse-vs-abort question in minutes.
  Neither was settleable by reading the code, because both turned on what a *caller*
  outside the diff does.

### Future Work
Four backlog entries recorded during this task:
- **An empty `expected_files` set reads as 'terminal' and disarms the subtask gate** —
  found at plan review, wider than this task's collision case.
- **A die in any validator silences the whole `cwf-manage` report** — the fragility the
  `croak` would have exercised; no live trigger remains.
- **One phase-letter definition, four independent inverse derivations** — the inverse of
  what this task unified.
- **A stray template-directory entry warns on every task creation, forever** — the
  day-one noise cost of widening the loop, accepted here and recorded.

Pre-existing and still open: `CWF::TemplateCopier::Core` remains dead production code
with a live test suite (already backlogged); the pool-hop containment gap; the review
verdict/summary contract gap.

## Status
**Status**: Finished
**Next Action**: Task complete — merge and tag are the maintainer's
**Blockers**: None
**Completion Date**: 2026-08-31
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md`, `b-requirements-plan.md`, `d-implementation-plan.md`,
  `e-testing-plan.md`; plan-review reports under `plan-reviews/`
- Execution: `f-implementation-exec.md`, `g-testing-exec.md`, `h-rollout.md`
- Changeset reviews: `changeset-reviews/implementation-exec/` (5 reports),
  `changeset-reviews/testing-exec/` (2 reports)
- Commits: `9aec5ec7` … `e95b3f43` on `hotfix/263-normalise-copier-phase-filter-unique-letters`
- Gates: `prove -r t/` Files=94 Tests=1657 PASS; `.cwf/scripts/cwf-manage validate` OK
