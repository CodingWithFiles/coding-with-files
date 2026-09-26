# status drops missing phase files, reports 100% - Retrospective
**Task**: 285 (bugfix)

## Task Reference
- **Tracker ID**: internal-285
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/285-status-drops-missing-phase-files-reports-100
- **Template Version**: 2.1
- **Retrospective Date**: 2026-09-26
- **Review Anchor**: 1f5a6da17ecfa09fa2eb39793065942fc92f260e

## Executive Summary
- **Duration**: 2.0 active hours measured against a 6 h estimate (see Time and
  Effort).
- **Scope**: The original request was to count a missing phase as 0% and list it.
  In planning round 2 the owner widened this: each task records its phase set at
  creation, and existing tasks are backfilled. In round 3 the backfill became a
  shipped migration, and validate reports tasks that have no record.
- **Outcome**: Success. A task missing a phase can no longer read 100%. All 289
  tasks here are recorded and measured against their own phase set, and every
  score in the tree is unchanged from baseline. Both source BACKLOG entries are
  retired.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 285` on 2026-09-26 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.0 | −0.5 |
| b Requirements | 0.5 | 0.4 | −0.1 |
| c Design | 1 | 0.4 | −0.6 |
| d Implementation plan | 0.5 | 0.4 | −0.1 |
| e Testing plan | 0.5 | 0.1 | −0.4 |
| f Implementation | 1.5 | 0.7 | −0.8 |
| g Testing | 1 | 0.0 | −1.0 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.1 (open) | −0.4 |
| Unattributed | – | 0.0 | – |
| Total | 6 | 2.0 | −4.0 |

- **Variance**: the measured figures are low for three planning rounds, five
  reviewers per plan phase and a 323-file exec phase. The metric counts active
  intervals in phase files and misses long single-session stretches. As in
  earlier tasks, read it as a lower bound, not as evidence the estimate was high.
  The g- figure of 0.0 is an artefact: most of g's work (the census, the
  cross-check, the full suite) ran during f.

### Scope Changes
- **Additions**:
  - A recorded phase set, written at creation (FR8) and read only by
    `TaskLayout::resolve` (FR11). The owner asked for this in round 2, so the
    score is judged against what a task was given rather than today's templates.
  - A backfill of existing tasks (FR12). In round 3 it moved from a script to be
    deleted to a shipped migration, `.cwf/scripts/migrations/record-phase-sets`,
    because CwF users will need it when they upgrade.
  - An FR15 validate line reporting tasks with no recorded phase set, in the
    owner's wording, later reworded to use "phase" terms.
  - Counting an unparseable phase as 0% (FR10, b- D2).
  - The Task 260 carve-out moved from SubtaskGate into `resolve` (FR13).
  - The review guard that stops a later phase's commit being accepted as the
    review anchor (the "too-new" guard) no longer follows the record (c- D2a,
    from a security review).
  - `--include` accepts task directory names, because this tree has three task-1s
    (owner decision during exec).
- **Removals**:
  - Warnings for off-set files stay in validate, not status (b- D1).
  - `StatusAggregator::Core` is left untouched; its deletion is a BACKLOG entry
    (D-B).
- **Impact**: roughly three times the originally planned code. Three planning
  rounds were needed before exec; each was a scope change from the owner, not
  rework.

### Quality Metrics
- **Test coverage**: every functional requirement (FR) has automated cases, and
  every malformed-record class has its own case. There are two new test files
  (`t/status-missing-phase.t`, `t/record-phase-sets.t`) and ten extended ones.
  The suite is 134 files and 2775 tests, all passing. TC-24b was verified by
  reading the code only (the branch cannot be reached from the command line).
- **Defects found before release**: three, by the exec changeset reviewers, and
  all fixed before the f- checkpoint:
  - the migration's untyped "explained" rule, which would have auto-recorded a
    feature task that had lost `b-`;
  - walk failures reported as symlink skips;
  - a newline getting past the writer's validation.
- **Performance**: status still runs no git (NFR1, TC-27d). Each `resolve` adds
  at most two `lstat`s and one bounded read of the plan file.

## Code review that did not happen
No phase carries a waiver, deferral or halt: the status walk prints no
`code review:` line.

There is one coverage gap, recorded in g-. The fixes made after the f- review
round were committed in the f- checkpoint, so they sit before g-'s review anchor
and **no changeset reviewer has read them**. They are tested (TC-29k and TC-29l,
the writer's newline case, and record_candidate's `explained` flag) but not
reviewed. The owner has been told. If a review is wanted, the diff is
0a38d24d..b3044571, code files only.

## What Went Well
- **Archaeology before design.** Measuring every task's git-derived set against
  its disk set, before choosing a rule, let the migration use one disk rule with
  git only as a one-off check. That check then matched 160 of 161 tasks.
- **The census as an acceptance gate.** Comparing every task's score before and
  after showed that exactly four tasks would move, and why. That made the
  owner's decision a one-line choice.
- **Stop points worked.** d- Step 12's "stop and ask on any unexplained
  candidate" fired on the four early tasks and was honoured. The owner, not the
  agent, decided.
- **The exec reviewers earned their cost.** The robustness reviewer's "explained
  is by name, not by type" finding would have silently weakened the subtask gate
  for feature tasks in any installing project.

## What Could Be Improved
- **The baseline run was contaminated.** Step 1's `prove -r t/` ran in the
  background while source edits began, so there is no clean baseline pass count.
  Red-first evidence had to be reconstructed later by stashing the changes.
  Background test runs should not overlap edits.
- **The claim that the review covered the fixes was wrong.** f- said g-'s review
  would cover the post-review fixes. It could not, because the checkpoint moves
  the anchor past them. This was caught at g-, but only by reading the helper's
  file count.
- **The well-formed rule tied records to current templates.** FR11's "every name
  in the type's current template set" was accepted in round 2 to satisfy a
  security finding. It refuses only the fail-closed edit (widening a record) and
  breaks every record when a phase is removed. Neither the plan reviewers nor I
  asked which direction the rule protected. The owner caught it after exec, and
  the fix is the next task.
- **The first backfill design ignored duplicate task numbers.** Task-number-only
  `--include` could not name one of three task-1s; this was found when the real
  run hit it.

## Key Learnings
### Technical Insights
- **Ask which direction a check refuses.** A validation rule on a
  membership-bearing record is worth its cost only if it refuses the direction
  that opens a gate. Checking "is this name in today's set" guarded the harmless
  direction.
- **A record is only self-contained if its validity is.** A per-task record
  checked against mutable global state has moved the dependency, not removed
  it. Self-referential checks belong in the hot path; historical ones (git at
  the task's reference commit) belong in validate.
- **The first commit that added a task's directory stands in for a missing
  Baseline Commit.** All 128 tasks here without a baseline could be checked that
  way, and 120 agreed exactly.
- **A fix changes what tests assume.** Three tests (TC-11, TC-11b, TC-223-5) and
  one fixture (taskcontextinference TC-9) had quietly depended on the defect.
  Each was rewritten with its reason recorded, not edited to pass.

### Process Learnings
- **Post-review fixes need their own review route.** Committing them in the
  same checkpoint puts them outside every later changeset. **This recurs**: Task
  284's CHANGELOG records the same gap, where it was closed by an owner-requested
  supplementary review. Two tasks in a row makes it a process defect, recorded in
  BACKLOG.
- **Owner-directed scope widening should re-run the plan phases.** Doing that
  here (rounds 2 and 3) cost planning time but gave an exec phase with no design
  surprises apart from the one the plans had wrong.

### Risk Mitigation Strategies
- Report-only by default, plus an unexplained-candidate stop, plus the census,
  kept the backfill of 289 files from changing any score without a human
  decision.

## Recommendations
### Process Improvements
- Add a rule to the exec skill: fixes made after the changeset review round go
  in a separate commit, and their diff is reviewed before the checkpoint (or
  reviewed in the next phase with the anchor held back).
- Add a question to plan-review robustness and security prompts: for each new
  validation rule, which direction does it refuse, and is that the direction
  that opens a gate?

### Tool and Technique Recommendations
- Scratch `census-all.pl`, `crosscheck.pl` and `firstadd.pl` are the evidence
  base for the next task (the historical check), and can be reused there.

### Future Work
- **Very High, next task:** "Make recorded phase sets self-contained: drop the
  current-template membership rule, add a git-history check" (BACKLOG, from c-
  D-D).
- **High:** "Fixes made after an exec changeset review reach the checkpoint
  unreviewed" (BACKLOG, this retrospective; second occurrence after Task 284).
- **Low:** "Delete the never-used CWF::StatusAggregator::Core and its test"
  (BACKLOG, from d- D-B).
- The phase/workflow-step terminology BACKLOG entry, recorded during planning.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-26
**Sign-off**: the maintainer, with Claude

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Plan reviews: `plan-reviews/{requirements,design,implementation}/`
- Exec review: `changeset-reviews/implementation-exec/d792e34adf31-1790425498/`
- Checkpoints: f- b3044571, g- 1f5a6da1; BACKLOG commits e190dffa, 2b78e3b9
