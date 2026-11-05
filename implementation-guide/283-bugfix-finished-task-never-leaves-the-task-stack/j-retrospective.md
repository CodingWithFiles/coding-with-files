# finished task never leaves the task stack - Retrospective
**Task**: 283 (bugfix)

## Task Reference
- **Tracker ID**: internal-283
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/283-finished-task-never-leaves-the-task-stack
- **Template Version**: 2.2
- **Retrospective Date**: 2026-09-25
- **Review Anchor**: 201ff1ad1352f25fa4c5041e7f745a35faa4ec44

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: as planned, delivered as two subtasks. 283.1 added the git hook dispatcher
  and its install. 283.2 added the stack rule, enforced by a post-checkout part, plus
  FR11–FR13 folded in by the owner. The parent added the hook glossary entries, and a
  second pass that shows the session-start note to the user.
- **Outcome**: fixed. A finished task leaves the stack: ending 283.2 popped it to `283`,
  and this retrospective pops 283. This repo's corrupt stack was repaired by the part's
  first run.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 283` on 2026-09-25 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 1.0 | +0.5 |
| b Requirements | 0.5 | 0.1 | −0.4 |
| c Design | 0.75 | 0.2 | −0.55 |
| d Implementation plan | 0.25 | 0.1 | −0.15 |
| e Testing plan | 0.25 | 0.0 | −0.25 |
| f Implementation | 1.5 | 0.5 | −1.0 |
| g Testing | 0.5 | 0.0 | −0.5 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.25 | 0.0 (open) | – |
| Unattributed | – | 2.9 | – |
| Total | 4.5 | 4.7 (j open) | +0.2 |

- **Variance**: the parent's own phases are coordination. The subtasks carry the build
  (283.1 and 283.2 have their own tables; 283.2: 1.9 h). Planning ran over, because
  the design was reworked once. The 2.9 h unattributed is time on other branches
  inside 283's span, mostly the subtask branches, which the measure does not credit
  to the parent. The fresh-session checks were the owner's time, not counted.

### Scope Changes
- **Additions**:
  - FR11–FR13 (session-start note, stranded hooks moved on re-install, hook copies
    checked by `validate`), folded into 283.2 by the owner.
  - Glossary entries for hook stub, part and slot (f), an owner decision from 283.1.
  - f/g Pass 2: the session-start note shown on screen. The fresh-session gate found
    that plain `SessionStart` stdout reaches only the model, and the note never told
    the model to pass it on. The owner chose to fix it in 283.
- **Removals**: review findings left open in 283.2 went to BACKLOG ("Task 283.2 review
  findings left open").
- **Impact**: no change to the outcome; the additions were small.

### Quality Metrics
- **Test Coverage**: every planned case has a test (subtask records). Full suite on the
  merged branch: 131 files, 2697 tests; only the known `t/backlog-roundtrip-live.t`
  fails.
- **Fail-first**: several cases are green with no red run. 283.2's retrospective lists
  them; the owner accepted this pending the end-to-end test before release. Pass 2's
  new case went red only as a JSON decode failure, not a wrong answer.
- **Defect Rate**: one found by the fresh-session gate (the note was invisible to the
  user). It was fixed in Pass 2 and confirmed in a second fresh session.
- **Performance**: not measured (NFR1), as planned.

### Code review that did not happen
- **f: WAIVED**, window `201ff1a…` phase f, 2996 production lines over a 2000 cap, 157
  files; `superseded: waived` (the Pass 1 waiver, 2985 lines). Reasons recorded:
  Pass 1, the code was reviewed in 283.1's and 283.2's f rounds and the parent change
  was glossary text; Pass 2, the owner reviewed the hook change by hand and the
  fresh-session test passed.
- **g: WAIVED**, same window shape, phase g, 2996 lines; `superseded: waived` (Pass 1,
  2985 lines, 174 files). Same reasons.
- **Does the judgement hold?** Yes for the subtask code: it had its own rounds (283.2's
  over-cap f round was discharged by a manual five-reviewer run). The Pass 2 hook
  change (11 lines) had no automated reviewer, only the owner's reading.
- **The finding**: every parent-level waiver was caused by the anchor, not by the size of
  the parent's own change. A parent's f/g anchor stays at the commit before its first
  subtask, and a waiver does not move it forward. So any change to the parent after its
  subtasks merge re-measures all the subtask code and goes over the cap, and the only
  practical route is a waiver. That makes waivers routine for every parent task.

## What Went Well
- The decomposition held: 283.1 shipped the dispatcher, then 283.2 built on it, each
  with its own full cycle.
- The self-hosting check was the fix working on the real stack: the corrupt stack was
  repaired by the part's first run, and each subtask's end popped it.
- The fresh-session gate found a real defect that no unit test could see: whether a
  hook's output reaches the user is the harness's behaviour, not the script's.
- A third clone settled which of two conflicting documentation pages was right, instead
  of the fix trusting either.

## What Could Be Improved
- The requirement said "the session is told", and the design sent the note to the
  model. Nobody asked who reads it until the owner looked for it on screen.
- The `SessionStart` output contract was taken from memory at design time, and the
  reference page (as fetched) is wrong about `systemMessage`.
- Parent-level reviews: all four records are waivers (see above).
- A folder that has already been trusted cannot easily be re-tested; each fresh-session
  run needed a new clone path.

## Key Learnings
### Technical Insights
- `SessionStart` plain stdout goes to the model only. JSON `systemMessage` goes to the
  screen only, shown as "SessionStart:<source> says: …". `additionalContext` goes to the
  model. Both can be set in one object (Claude Code v2.1.282, observed).
- Project hooks do not run until the folder is trusted, and Claude Code records trust
  per path, so a new clone path is a fresh trust test.
- A fast-forward rewrites files with the umask's modes, so hash-tracked files come back
  more permissive than recorded; `fix-security` clamps them.

### Process Learnings
- For any message meant for a person, the requirement should name who sees it and
  where, and the acceptance test should be run where that person looks.
- Test harness behaviour empirically. When two doc pages disagree, a run decides.

### Risk Mitigation Strategies
- Gating the merge on a fresh-session check, rather than a unit test, is what caught
  the defect.

## Recommendations
### Process Improvements
- For a requirement that communicates with the user, state the channel (screen or
  model) in the requirement, and include a human-observed acceptance step.
- The parent-level review anchor needs a fix so that a parent's changes after its
  subtasks merge are measured on their own (BACKLOG).

### Tool and Technique Recommendations
- Use a new clone path per fresh-session test, with any uncommitted change copied in.

### Future Work
- The parent review-anchor problem (BACKLOG, new).
- The release end-to-end test, which should also give the green-only cases a red run
  (283.2's retrospective).
- 283.2's open review findings (BACKLOG).
- Owner decisions from 283.1, still open and not filed: whether the stub calls the
  dispatcher by an absolute path; whether to block writes to `.githooks` in CwF's
  managed sandbox; confirming FR2's change for manager-owned projects.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-25
**Sign-off**: the maintainer, with Claude

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Subtasks: `283.1-feature-git-hook-dispatcher/`, `283.2-bugfix-task-stack-rule/`, each
  with its own retrospective and checkpoints branch.
- Checkpoints branch: `bugfix/283-finished-task-never-leaves-the-task-stack-checkpoints`
