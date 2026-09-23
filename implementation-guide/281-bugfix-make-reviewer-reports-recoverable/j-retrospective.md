# Make reviewer reports recoverable - Retrospective
**Task**: 281 (bugfix)

## Task Reference
- **Task ID**: internal-281
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/281-make-reviewer-reports-recoverable
- **Template Version**: 2.1
- **Retrospective Date**: 2026-09-23
- **Review Anchor**: ce37eb96ecfc2d0de1e7f2e5fad7498f8f1b2b51

## Executive Summary
- **Duration**: 2.5 measured active hours against a 9.5 h estimate (see Time and Effort).
- **Scope**: the owner's "residual hardening" scope from `a-` held. The plan-family re-emit
  stayed excluded, and nothing was descoped. Review rounds added one new shared module,
  `CWF::DirWalk`.
- **Outcome**: all five success criteria are met.
  - A plan-family report handed back is captured (TC-1).
  - A capture with no verdict is never preserved as a report: its copy is headed
    `State: error`.
  - A `findings` report is placed in the task tree at hand-back, so no skippable step and no
    surviving scratch is needed.
  - An unrecorded report at the capture slot is moved aside and logged as a tamper. It
    classifies `error`, and the preserve helper refuses it as `source-untrusted`.
  - Five BACKLOG entries were retired with notes.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 281` on 2026-09-23 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.1 | -0.4 |
| b Requirements | 1 | 0.1 | -0.9 |
| c Design | 1.5 | 0.1 | -1.4 |
| d Implementation plan | 1 | 0.1 | -0.9 |
| e Testing plan | 0.5 | 0.0 | -0.5 |
| f Implementation | 3 | 1.4 | -1.6 |
| g Testing | 1.5 | 0.6 | -0.9 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 9.5 | 2.5 (includes an open phase) | -7.0 |

- **Variance**: every phase came in under its estimate.
  - The a–d figures (0.1 h each, with plan-review MAPs in b, c and d) are low enough to
    doubt. Only time on this branch counts, and waiting on reviewer subagents counts as a
    gap. Treat them as a lower bound, not as evidence that planning was cheap.
  - f and g together hold 2.0 h of the 2.5 h, over six review rounds and five fix passes.

### Scope Changes
- **Additions** (from review rounds, each owner-approved):
  - `CWF::DirWalk::in_dir`, a walk from a trusted anchor through real directories only,
    checked by dev:ino at every level. It replaced two earlier containment designs, both
    broken by review: a resolved-prefix check, then a task-dir identity check.
  - `atomic_write_text` sets the mode on the open handle (fchmod).
  - `read_regular` is the one non-blocking, no-follow reader. `read_context_block` is shared
    by three consumers, which closed a FIFO-hang class in the hooks.
  - The base-path denylist now covers `.claude` and `.git`, case-insensitively.
- **Removals**: none. Deferred to BACKLOG with owner approval:
  - the preserved-copy trust gap;
  - the scratch `.out` write binding;
  - the hook's unbounded reads;
  - excluding BACKLOG/CHANGELOG from the review cap;
  - the three remaining copies of `_task_tree_name`;
  - capture-log timestamps and rotation.
- **Impact**: f's changeset grew from 2163 to 2782 production lines. Every round was over the
  cap, so all six ran by owner decision rather than through the gated MAP.

### Quality Metrics
- **Test Coverage**:
  - Every AC and planned case has a named test (TC-1 to TC-21, plus TC-9b).
  - The suite went from 117 files and 2436 tests to 120 files and 2567 tests.
  - Five cases are owner-accepted fail-first exemptions (by construction).
  - The tests added in rounds 1–3 have no fail-first run (owner decision). Those added in
    rounds 4–5 all failed first.
- **Defect Rate**:
  - None escaped to `g`'s planned cases.
  - The review rounds found 2 defects in fix code the task itself introduced: round 3's
    first-second carve-out (a regression against `c-design-plan.md:253`) and round 4's
    case-sensitive denylist.
- **Performance**: NFR1 held. The hook path adds no subprocess, since the `findings` check
  classifies in-process.

## What Went Well
- **The new capture path proved itself live, in its own review rounds.**
  - Round 1 placed five `findings` copies at hand-back.
  - Every round classified `run-attribution: ok`.
  - No round was evidence-free, and no report was laundered.
- **Review rounds scoped to the fix diff converged.** Rounds 4, 5 and 6 each covered only
  the previous fixes (16, 10, then 7 files). Findings fell from four lenses, to one real
  issue, to none.
- **Deterministic helpers held.** Preserve ran before classify each round, so every round's
  reports reached the task tree even when a classify later refused.

## What Could Be Improved
- **Containment took three designs.** Each path-based check was a snapshot that a same-uid
  writer could invalidate. Only the per-level identity walk from the git root closed it. The
  design phase settled "contained under the task dir" without saying *how* it is enforced
  against a swap.
- **The late fixes were not reviewed by their own phase.** Step 11's fixes were committed
  into f after f's last round. g's changeset starts at f's checkpoint, so it could not see
  them. I told the owner g would cover them, which was wrong, and caught it before g's
  round. Three manual rounds were then needed. Task 280 recorded the same gap.
- **A fix regressed the design.** Round 3's fix for a first-second report left the plant in
  the slot, which blocked the genuine report. Round 4 caught it, but the fix had not been
  checked against the design's stated rule.
- **Hash churn.** Every edit to a hashed file needed a manual sha refresh (`setsha.pl`),
  over five fix passes.

## Key Learnings
### Technical Insights
- **Path checks are snapshots.** A path-based containment check is a snapshot. For an
  unsandboxed writer, check the identity of each directory as you enter it, starting from an
  anchor the adversary cannot move. `CWF::DirWalk` is now available to the rest of the code.
- **Set modes on the handle.** Setting a mode by path follows a swapped symlink. `chmod` on
  the File::Temp handle is the fchmod.
- **Guard every read in a hook.** A hook that reads a file without O_NONBLOCK and a
  regular-file check can be stalled by a FIFO.
- **Return (value, reason) pairs that are safe in scalar context.** A pair-returning function
  called in scalar context binds the last element, so failure can read as success.
  `wantarray` wrappers fixed four of them.

### Process Learnings
- **The estimate was 3.8× the measured figure.** It was sized in hours for the first time,
  per Task 280. The planning-phase measure looks under-counted, so neither side is reliable
  yet.
- **Review diffs scoped to the fixes converge, while full-changeset re-reviews do not.**
  Rounds 1–3 each re-reviewed the whole 2000+ line changeset and each found new issues.
  Rounds 4–6, over the fixes alone, converged.
- **The checkpoint anchor defines review coverage.** Anything committed into a closed phase
  after its last round is outside every later changeset.

### Risk Mitigation Strategies
- The `a-` risk "write-once conflicts with the monotonic upgrade" was handled by designing
  provenance and upgrade together. The Task 279 two-write tests stayed green.
- The risk that tests reach live scratch did not happen. Step 8 checked the live scratch
  parent, and it held no record or moved-aside file.

## Recommendations
### Process Improvements
- **Review post-round fixes before the checkpoint.** When fixes follow a phase's last review
  round, review the fix diff alone before the checkpoint commit, or record it as
  unreviewed. This is backlogged, since it recurs across Tasks 280 and 281.
- **Name the enforcement in the design.** A design that states a containment or provenance
  rule should say how it is enforced against a concurrent same-uid swap, not just what it
  contains.

### Tool and Technique Recommendations
- Use `CWF::DirWalk::in_dir` for any write from an unsandboxed hook to a path below the repo.

### Future Work
- The backlog entries named under Removals above, plus *Review fixes made after a phase's
  last review round reach the checkpoint unreviewed* (this retrospective).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-23
**Sign-off**: maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Plans: `a-task-plan.md` to `e-testing-plan.md`. Execution: `f-implementation-exec.md`,
  `g-testing-exec.md`.
- Preserved review reports: `changeset-reviews/implementation-exec/` (rounds 1–5) and
  `changeset-reviews/testing-exec/1f10e9962eda-1790160025/`.
- Checkpoints: 1537fa39 (d), 083cfd68 (e), 5f1e3f22, 1f10e996 (f), ce37eb96 (g); preserved
  on the checkpoints branch.
