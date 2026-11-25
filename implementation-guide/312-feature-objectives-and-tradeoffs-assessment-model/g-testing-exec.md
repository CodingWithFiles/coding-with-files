# Objectives and tradeoffs assessment model - Testing Execution
**Task**: 312 (feature)

## Task Reference
- **Tracker ID**: internal-312
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/312-objectives-and-tradeoffs-assessment-model
- **Template Version**: 2.2
- **Review Anchor**: e688543bfc847388c21b5e7135836bc15fd78841
- **Reviewers launched**: security,best-practice

## Goal
Run e- TC-1–TC-10 against f- (checkpoint `e688543b`), then create subtasks 312.1–312.4
(c- DD7).

## Test Results
Checks run by `<scratch>/task-312/tc.sh`; suite by `prove -rQ t/`.

| TC | Check | Actual | Status |
|----|-------|--------|--------|
| TC-1 | one definition, points 1–7 | block carries 1–3; `## Applying the model` (1 heading) carries 4–7; "no per-task and no per-project override" count 0 | PASS |
| TC-2 | new task gets new block | `t/template-copier-standing-requirements.t` passes (TC-A byte comparison) | PASS |
| TC-3 | nothing ranks the old way | sweep hits only `t/plan-mechanical-check.t` 267–270, 378 | PASS |
| TC-4 | design-priority list retired | no `Testability →`, `Design Priorities`, R1/R4 in `phases/design.md`, the skill or the c- template; Purpose line re-pointed | PASS |
| TC-5 | backlog dispositions, subtasks | 5 "Task 312:" notes; subtasks — see below | PASS |
| TC-6 | spliced section ≤ 22 lines | 18 | PASS |
| TC-7 | no new parts | d- lists none; f- added none | PASS |
| TC-8 | security not weakened | no diff to `.claude/agents/` or `security-review.md`; FR1.6 bullet present; hashes re-recorded, validate OK | PASS |
| TC-9 | no compatibility path | the only `+/-` line in `plan-mechanical-check`/`template-copier-v2.1` is the one comment | PASS |
| TC-10 | suite and validators | see Actual Results | PASS |

### Subtasks (c- DD7)
312.1–312.4 created with `task-workflow create` after the suite passed. Each b- carries
the new block (`**Useful** —` present in all four); each a- Goal quotes its 312 a- §
Goal item and cites what it inherits.

**Deviation:** no subtask branches were checked out. Created now, they would fork from
before this g- commit; each subtask creates its branch from 312's HEAD when it starts.
The task stack stays on 312.

## Pass 2 Results
Re-run after 312.1–312.4 closed and were fast-forwarded into this branch (HEAD
51b6c230), to clear the subtask blocker.

| Check | Actual | Status |
|-------|--------|--------|
| Subtasks | `workflow-manager status 312 --workflow`: 312.1–312.4 each 100%, every phase Finished | PASS |
| TC-10 suite | First run FAIL: 5 tests in `t/cwf-manage-fix-security.t` and `t/cwf-manage-phase-baseline.t`. That run started before the permission repair below, and their fixtures copy the working tree. Both files passed once the repair was done. Second full run: Files=180, Tests=3793, PASS | PASS |
| TC-10 validators | `cwf-manage validate` OK after `fix-security` cleared 4 permission-only drifts from the checkout (no sha256 mismatch); `backlog-manager validate` clean | PASS |
| Size against plan | `cwf-exec-size --task-num=312`: `no comparison: d- missing`. 312's d- predates the `## Trade-offs` slot that 312.1 added. | n/a |

TC-1–TC-9 are not re-run. They inspect 312's own change, and the subtasks' changes
were each tested in their own g-.

## Review: testing-exec

Run key: `b1a4f0f863ff-1795619649`

### Security Review

**State**: no findings

Summary: only the wording of a refusal message changed; the step-back check still requires the yes/no verb and some text, the new hash matches the file at its recorded 0500 mode, and security findings still cannot be declined

### Best-Practice Review

**State**: no findings

Summary: the changelog and the step-back refusal message now say the helper checks only the verb and some text, matching its code, comment and POD; the hash is refreshed for the edited helper

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
`prove -rQ t/`: Files=179, Tests=3774, PASS. `cwf-manage validate` OK;
`backlog-manager validate` clean. TC-1–TC-10 PASS.

## Lessons Learned
Clear permission drift before starting the suite: fixtures copy working-tree modes.
