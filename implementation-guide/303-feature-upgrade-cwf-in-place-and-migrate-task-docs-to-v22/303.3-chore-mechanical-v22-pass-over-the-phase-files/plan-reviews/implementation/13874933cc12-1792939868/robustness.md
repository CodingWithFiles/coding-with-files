<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 303.3
     Window start: 13874933cc1237857ac3b0ca2f37048864d3885c   Run key: 13874933cc12-1792939868
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied. On a stop, write.out is kept as write-<n>.out and f- is committed alone before any re-run of Step 4.2; a mech-gate.pl fixture shows it refuses an uncommitted f-.

Robustness review of the 303.3 implementation plan (`/home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.3-chore-mechanical-v22-pass-over-the-phase-files/d-implementation-plan.md`), round 3. One finding is still open.

**What I checked:**
- The plan as it stands now.
- Last round's robustness report and the changeset. The changeset holds only this plan file, so no code rubric applied.
- The migration's tree loop and `plan_task` in `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` (lines 63–353).
- `migrate_owner_record` and `migrate_round_record` in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm` (lines 4440–4509). Both work only on the bytes they are given; the file path is used only to identify the record, so rebuilding the expected bytes after `--write` gives the same result.
- The parent d- Step 1.10 gate rule.

**Last round's three findings are fixed:**
- `format-lines-check.pl` now rebuilds each phase file in `plan_task`'s order (`migrate_review_blocks`, then `migrate_owner_record`, both only where `keeps_rounds` holds, then `template_version_lines`). `migrate_round_record` is applied only to `round` records. Step 1.2 has passing fixtures for an owner record and for moved review blocks.
- The strict State/Status/fence rule now applies only outside migration commits and to `open-task-dirs.md`.
- The Step 4.2 call ends its hash check with `|| exit 1`, so neither `--write` nor the gate runs after a failed check.

**New finding:**

1. **Recording a stop in f- makes every retry of the write refuse.** Location: the paragraph under "Implementation Steps" (a stop after Step 4.2 is recorded in f-), read with Step 3.4 and the Step 4.3 remedies.
   - Parent d- Step 1.10 lets the gate pass only if no changed tracked file anywhere lies outside the written trees. Step 3.4 commits f- for exactly that reason ("so the gate sees no bookkeeping").
   - On a stop, the plan writes `write.out` and `git status` into f-. Most Step 4.3 remedies then re-run Step 4.2. At that point f- is a changed tracked file outside the written trees, so `mech-gate.pl` refuses every retry.
   - None of the remedies covers this cause, so the task stalls on its own record of the stop.
   - Recording later is not an option: the retry overwrites `<leaf>/write.out`, so the evidence must be captured before it.
   - Fix: copy each stop's `write.out` into the leaf under a numbered name, and commit f- alone (this subtask's directory only, as Step 3.4 does) before any re-run of Step 4.2. Say so once in that paragraph, and add a dirty-f- case to the `mech-gate.pl` fixtures or state that the gate refuses it.

The remaining steps are sound for robustness: failure handling, stop-before-commit ordering, remedy coverage of the script's branches (lines 127–165), and fail-closed scratch scripts with negative fixtures.

```cwf-review
state: findings
summary: recording a stopped write in the subtask's exec file leaves a changed tracked file outside the migrated trees, so the gate refuses every retry the remedies call for; commit that file alone before re-running and keep each run's output under its own name
```