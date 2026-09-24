# fix context-manager inheritance path arg - Retrospective
**Task**: 282 (bugfix)

## Task Reference
- **Task ID**: internal-282
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/282-fix-context-manager-inheritance-path-arg
- **Template Version**: 2.1
- **Retrospective Date**: 2026-09-24
- **Review Anchor**: fcd52d3fcc292bed21b979170181c6daf838a115

## Executive Summary
- **Duration**: 2.4 active hours against a 9.5 h estimate (see Time and Effort).
- **Scope**: the defect was one helper refusing a task-path. The owner widened it at
  planning to a sweep of every task-path / task-num / task-id use, with no leftovers.
  Planning then added one branch producer (D13) and dead-code removal (D14).
- **Outcome**: success.
  - `inheritance` and `status` accept any task-id and refuse unresolved input without
    echoing it.
  - The terms are defined in the glossary, and the sweep record reads 333 hits, 0
    unmatched.
  - The subtask Branch field is correct; `source-management`, `TemplateCopier::Core` and
    `template-copier-v2.0` are gone.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 282` on 2026-09-24 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.1 | −0.4 |
| b Requirements | 1 | 0.3 | −0.7 |
| c Design | 1 | 0.3 | −0.7 |
| d Implementation plan | 1 | 0.2 | −0.8 |
| e Testing plan | 0.5 | 0.0 | −0.5 |
| f Implementation | 4 | 0.9 | −3.1 |
| g Testing | 1 | 0.2 | −0.8 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.6 (open) | +0.1 |
| Unattributed | – | 0.0 | – |
| Total | 9.5 | 2.4 | −7.1 |

- **Variance**: every phase reads well under estimate.
  - a–e were each run twice: once, then amended with the owner's plan-review decisions.
  - f ran four review rounds.
  - 0.9 h for f looks under-counted, as Task 281's did. Treat the figures as a lower
    bound, not evidence that the estimate was high.

### Scope Changes
- **Additions**:
  - The full sweep (owner, at planning), with a committed classification record so it
    can be checked rather than asserted.
  - D13: one element parser and one branch producer (`format_branch`). This folded in
    the subtask slug-extractor defect.
  - D14: `TemplateCopier::Core`, `t/templatecopier.t` and `template-copier-v2.0` were
    deleted.
  - `hierarchy --format=json` gained a `branch` key, so the retrospective reads the
    branch instead of composing it.
  - `inheritance` accepts `--task-num=`/`--task-path=`.
- **Removals**:
  - D12 (a `{task-id}` branch placeholder) was superseded by D13.
  - The e-plan's TC-4 refusal of a shared top-level task-num is not implemented. It
    needs a whole-tree scan on every inheritance call (~0.6 s), and it belongs to the
    collision-detector BACKLOG entry.
- **Impact**: the changeset grew to 85 non-task-doc files, with f + g at 2156 production
  lines, over the 2000 cap. That is what forced the manual review route in round 4.

### Quality Metrics
- **Test Coverage**: every AC has an automated or scripted TC; TC-18 is manual, as
  planned. There are two new test files and five extended ones.
- **Defect Rate**: none found after testing.
  - Review found real defects in each of rounds 1–4.
  - The ones that mattered: a raw echo moved rather than removed (round 4); refusal
    tests that passed without the check they named (round 4); fixes claimed tested that
    had no test (round 3).
- **Performance**: NFR1 passes.
  - The first cut was 9× slower on `inheritance`, because every call paid a whole-tree
    scan.
  - The fix (`resolve_num_first`) brought it within +2 ms of baseline.
- **Suite**: `prove -r t/` has 121 files and 2576 tests. One failure predates the task
  (`t/backlog-roundtrip-live.t`, already on BACKLOG). `cwf-manage validate` is OK.

### Code review that did not happen (Step 6a)
- **f — DISCHARGED**. Window `00a1f556e1716147fa99c1174a82b9c917ed2405`, phase f,
  2156 production lines, cap 2000, 122 files.
  - The owner chose the review route.
  - Round 4 read the round-3 fix commit (`f10cfc45..eb5785fb`), and all five lens
    sections carry `findings` with preserved reports. Round 3 had read f + g in full.
- **Unreviewed residue**: the fixes applied after round 4 (commit `120c2622`) were read
  by no reviewer. They are small and covered by tests.
  - This is the gap already on BACKLOG as "Review fixes made after a phase's last review
    round reach the checkpoint unreviewed" (Task 281).
  - This task is its second instance in a row.

## What Went Well
- **The sweep record** (`sweep-record.pl`, `sweep-compare.pl`, `sweep-classification.md`)
  turned "every use is right" into a count a reviewer can recheck. Each round's fixes
  moved it from 309 to 333 hits with 0 unmatched, so drift showed up as a number.
- **Plan review earned its cost.** Owner decisions 1–6 from the plan round produced
  D13/D14. Those removed two BACKLOG defects at their root, instead of patching the
  copier a third time.
- **Hash refreshes were pre-verified every time** (`hash-check.pl`, all OURS), across
  four refresh rounds with no foreign drift.
- **NFR1 was measured, not assumed**, against a baseline worktree. It caught a 9×
  regression that the functional tests could not see.

## What Could Be Improved
- **A fix claimed as tested with no test.** f's record said the round-2 fixes'
  "tests pass". Two of them (the control-character refusal and `Branch:` ordering) had
  no test. Round 3 found it.
- **A security fix moved the hazard instead of removing it.** Round 3's `/s` argv match
  stopped one raw echo but let a newline reach the `Invalid task type` echo. Round 4
  found it.
- **Refusal tests asserted "refused" but not why.** A later check refused the same
  input, so deleting the check under test left them green.
- **f's checkpoint put f's post-review fixes outside g's review window.** g's record had
  to correct f's, and round 3 had to run over f + g together at the owner's request.
- **Raw `git worktree add/remove` in g** for the NFR1 baseline, rather than the guarded
  EnterWorktree/ExitWorktree process. The planned baseline was recorded as it happened.
  No loss occurred, but it is the class `worktree-process.md` exists to prevent.

## Key Learnings
### Technical Insights
- **A resolver's cost must be judged per call site.** `resolve_any` is correct for
  one-shot helpers, but ruinous on the inheritance path, which runs every phase.
- **"No echo" is a property of every exit path, not one message.** Making argv parsing
  stricter changes which later message sees the raw value. Audit all input-bearing
  messages, not the one that was flagged.
- **A canonical-slug gate belongs at the producer of a command, not in `format_branch`.**
  Moving it would have blanked legacy dotted-slug ancestry (`…-v2.0`).
- **List-context-only parsers** (`parse_dirname`) are safe once every caller is list
  context. Making them context-sensitive reintroduces the trap.

### Process Learnings
- **A refusal test must pin the reason**, or it tests the nearest refusal, not the one
  it names.
- **"Tests pass" is a claim about named tests.** A fix without a test line is untested,
  whatever the suite says.
- **Fixes after the last review round are the review subsystem's blind spot.** Here that
  was round 2 → f's checkpoint, and round 4 → this retrospective.

### Risk Mitigation Strategies
- **Risk 2 (misclassification)**: mitigated by the committed classification record, as
  planned; no misclassified hit surfaced in review.
- **Risk 1 (interface break)**: mitigated by FR6 before/after comparisons. The one break
  (`parent_path` → `parent_num`) is owner-approved and goes in the CHANGELOG.

## Recommendations
### Process Improvements
- When a review finding is a no-echo or injection one, re-read every message on the
  changed input's path, not only the flagged one.
- Record fixes as "tested by <TC>" in the exec file, not "tests pass".

### Tool and Technique Recommendations
- Reuse the sweep-record approach for any rename or terminology task: a fixed search,
  a committed per-hit classification and a compare script.

### Future Work
- BACKLOG (added): a PreToolUse guard on skill-argument composition (D7). The
  `cwf-status` screen is model-applied because no script can sit before composition.
- BACKLOG (added): the freed-name tempfile form in three copier tests (7 sites).
- Existing, not duplicated: "Review fixes made after a phase's last review round reach
  the checkpoint unreviewed"; "Task-tree root differs across helpers in a linked
  worktree" (High); "Pass free-text descriptions by file, not on the command line";
  "Task creation does not detect task-identifier collisions (task-num or slug)".

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-24
**Sign-off**: Retrospective by the model; owner review before merge

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Task records: `a-`–`g-` files and `sweep-classification.md` in this directory.
- Review reports: `changeset-reviews/` (four implementation-exec rounds, one testing-exec
  round).
- Checkpoint commits: the `checkpoints/` branch for this task.
