# Judge precedent and solution size in reviews - Retrospective
**Task**: 349 (chore)

## Task Reference
- **Tracker ID**: internal-349
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/349-judge-precedent-and-solution-size-in-reviews
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-29

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: four of the entry's five changes, one of them in part. The owner dropped the fourth change, and the storage question from the second
- **Outcome**: every new task carries the rule that a solution is no more complex than its problem, whatever the precedent. The improvements reviewer asks what any extra is for. The trial shows no harm, and no measured gain on Task 322's design

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 349` on 2026-12-29 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.0 | -0.1 |
| b Requirements | 0.3 | 0.2 | -0.1 |
| c Design | n/a | n/a | n/a |
| d Implementation plan | 0.3 | 0.2 | -0.1 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 0.4 | 0.7 | +0.3 |
| g Testing | 0.2 | 0.1 | -0.1 |
| h Rollout | n/a | n/a | n/a |
| i Maintenance | n/a | n/a | n/a |
| j Retrospective | 0.2 | 0.0 (open) | – |
| Unattributed | – | 0.0 | |
| Total | 1.6 | 1.2 | -0.4 |

- **Variance**: only f- ran over. It held the trial, its second round of wording, and building and then removing the fourth change

### Scope Changes
- **Additions**: requirements reviews ask the size question too (the owner's choice)
- **Removals**, both by the owner:
  - The question "what does this store, and where else is it stored?"
  - The misalignment reviewer's check for a cause that outlasts its fixes. In the trial it named the known cause in 2 of 12 runs, over two wordings
- **Impact**: success criterion 4 (someone other than the author says that findings repeat, and the owner is asked) is not met. It went with that check, as criterion 5 allows

### Quality Metrics
- **Test Coverage**: AC1 to AC4 met; AC5 and AC6 dropped with the change they tested. Full suite: 206 files, 4,436 tests, all pass
- **Reviews**: b- two rounds, d- three, f- and g- one each. No waiver. b-, d- and f- closed on minor fixes, each reviewed in the next reviewed phase
- **Size**: 62 production edit-lines against 25 planned; see `g-`

### Overrides
None

## What Went Well
- Measuring first sized the problem: of 139 fix rounds in Tasks 323 to 348, 62 clearly repeated an earlier design fault and 22 perhaps did
- The trial tested instructions on past designs with known answers, before release. It stopped a check that would have cost a reviewer's time in every later round for little
- Old instructions were run as well as new. Without that, case A would have looked like a gain

## What Could Be Improved
- The fourth change was built in full, with 11 changed files and their tests, before the trial that ended it. A trial needs only the reviewer's text. It should come first
- Two pass marks were unclear until reports were judged against them (A and E)
- `b-` said that the owner had named each of the entry's changes. The owner had approved an entry that an earlier session wrote, and was right to ask where the storage question came from

## Key Learnings
### Technical Insights
- A model that is asked to look for a lasting cause finds one. Seven of twelve cause findings under the first wording were graded far above their weight; naming the particular known cause stayed rare
- "Name a smaller solution that keeps every stated constraint" is what stopped needless objections to a sound design

### Process Learnings
- An approved backlog entry shows that its goal is approved, not that the owner chose each part. Say who proposed what
- The trial's reviews found a real fault in shipped code that the task was not looking for

### Risk Mitigation Strategies
- Pass marks fixed before any instruction changed, blind judges, and one rewording before a miss goes to the owner

## Recommendations
### Process Improvements
- For a change to a reviewer's instructions, run the trial on the text alone, and build the plumbing only if it passes

### Tool and Technique Recommendations
- Keep past designs with a known fault as trial cases. `d-` names six by commit

### Future Work
In the backlog:
- "Make control and the closure gate judge the same round at the round limit"
- "Give a chore's plan reviewers the requirements review as the previous phase"

Not in the backlog, by the owner's decision: any replacement for the repeated-cause check. The author's own step-back is what remains.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-29
**Sign-off**: the maintainer, at merge

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- The measured rounds: `repeat-rounds.tsv` in this directory
- The per-phase commits: the task's checkpoints branch
