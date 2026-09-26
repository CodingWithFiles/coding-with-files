# delete-task refuses a task with no commits - Plan
**Task**: 284 (bugfix)

## Task Reference
- **Tracker ID**: internal-284
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/284-delete-task-refuses-a-task-with-no-commits
- **Baseline Commit**: f0863d26bd84f2e4fe3b1088018554d0751e8689
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
`/cwf-delete-task` can delete a task that has no commits yet, without weakening the
refusal to delete a task whose work is on main.

**Why (intent):** a task created a moment ago against the wrong number, type or
description, or abandoned on discovering the work is already done, is the most
likely reason to call `/cwf-delete-task` — and today it is refused outright. The
already-merged check (Check 8, `task-workflow.d/delete:198-207`) asks whether the
task branch is an ancestor of main; a branch with no commits sits on main's tip, so
the answer is trivially yes, and the refusal names the *previous* task's squash
commit as this task's. `--force` does not override Check 8, by design, so there is
no route through the skill at all.
**Explicit request:** clear backlog entry "cwf-delete-task cannot delete a task that
has no commits yet" (release-friction sweep, #1 of the shortlist). No further named
deliverables.

## Success Criteria
- [ ] A task created by `/cwf-new-task` with no commits on its branch is deleted by
  `/cwf-delete-task` (branch, directory and stack entry gone; exit 0).
- [ ] A task whose work has reached main is still refused, including a task
  fast-forwarded to main whose branch tip is main's tip.
- [ ] When the helper cannot tell which case it is in (git unreadable, baseline
  missing or unresolvable), it refuses rather than deletes.
- [ ] The refusal for a genuinely merged task names that task's own commit, never an
  unrelated one.
- [ ] Each of the above is covered by an automated test; `prove -r t/` is green.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.3 h · b Requirements: 0.3 h · c Design: 0.3 h · d Implementation plan: 0.2 h
- e Testing plan: 0.2 h · f Implementation: 0.5 h · g Testing: 0.3 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.2 h · **Total**: 2.3 h
**Complexity**: Low
**Dependencies**: None

## Major Milestones
1. **Discriminator settled**: the rule telling "no commits" from "merged" is chosen
   and shown correct against the fast-forwarded-merge case.
2. **Check 8 corrected**: the helper deletes a zero-commit task and still refuses a
   merged one.
3. **Tests**: both cases, and the cannot-tell refusal, are covered.

## Risk Assessment
### High Priority Risks
- **Risk 1: the backlog's suggested discriminator deletes merged tasks.** The entry
  proposes `git rev-list --count main..<task_branch> == 0`. That count is also zero
  for a finished task after `git merge --ff-only` — main's tip *is* the task's squash
  commit — so it would admit a merged task to deletion: the exact failure Check 8
  exists to prevent.
  - **Mitigation**: the discriminator is measured against the task's own recorded
    **Baseline Commit** (commits since baseline), not against main; a test covers the
    fast-forwarded-merge case explicitly.

### Medium Priority Risks
- **Risk 2: fail-open on "cannot tell".** Reordering Check 8 around the baseline read
  (today in Check 9) could let a missing or malformed baseline fall through as "no
  commits".
  - **Mitigation**: a missing, malformed or unreachable baseline refuses, as Check 9
    already does; tested.
- **Risk 3: a task branched from an earlier task's tip.** Strict-linear practice
  branches the next task from the prior task's tip; if that tip is merged, the new
  branch is an ancestor of main with zero commits of its own — the same case as the
  bug, and must be deletable.
  - **Mitigation**: covered by the baseline-relative rule; included in the tests.

## Dependencies
- `CWF::TaskPath`, `CWF::Common::capture_git`, `CWF::TaskStack::delete_check` (all
  existing; no changes expected).

## Constraints
- `--force` must continue not to override Check 8.
- Core Perl only; existing test harness (`prove -r t/`).
- `task-workflow.d/delete` is hash-recorded: its recorded sha256 is updated per
  `hash-updates.md`, and its mode restored to the recorded ceiling.

## Open Decisions
- Which discriminator separates "no commits" from "merged": commits since the
  recorded baseline, branch tip equal to baseline, or another? (Plan-time evidence
  rules out `main..branch`, per Risk 1.)
- Does Check 8 keep its current ancestry test and add an exemption, or is the test
  replaced by the discriminator outright?
- Should a zero-commit task still pass through Check 9 (unmerged work), or does Check
  8's answer make Check 9 moot for it?

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No — hours.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — one check in one helper.
- [ ] **Risk**: Are there high-risk components that need isolation? No — the risk is
  contained in one check and covered by tests.
- [ ] **Independence**: Can parts be worked on separately? No.

No signals triggered; no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 284
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met: a zero-commit task deletes (TC-1, TC-2, end to end);
a merged task is refused including fast-forwarded (TC-3, TC-4); "cannot tell"
refuses (TC-6–TC-9, TC-20, TC-21); the refusal cites the task's own commit (TC-3,
TC-4); `prove -r t/` green. Risk 1 materialised exactly as written. See
`j-retrospective.md`.

## Lessons Learned
The plan named the one open decision that mattered (the discriminator) and ruled out
the backlog's candidate; it did not name the harder invariant — that an empty answer
needs positive corroboration — which cost three review rounds.
