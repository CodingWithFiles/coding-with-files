# Keep launch ledger readable on reviewer resume - Retrospective
**Task**: 348 (bugfix)

## Task Reference
- **Tracker ID**: internal-348
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/348-keep-launch-ledger-readable-on-reviewer-resume
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-28

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: as planned: the reader, the clearing of old lines, the reported cause, and the documents
- **Outcome**: resuming one reviewer no longer turns off late-report checks for all of them, and a ledger that cannot be read is no longer reported as a missing hook

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 348` on 2026-12-28 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.0 | -0.1 |
| b Requirements | 0.2 | 0.2 | 0.0 |
| c Design | 0.3 | 0.1 | -0.2 |
| d Implementation plan | 0.3 | 0.1 | -0.2 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 0.4 | 0.2 | -0.2 |
| g Testing | 0.2 | 0.1 | -0.1 |
| h Rollout | n/a | n/a | – |
| i Maintenance | n/a | n/a | – |
| j Retrospective | 0.2 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 1.8 | 0.6 | -1.2 |

- **Variance**: about a third of the estimate. The code change is a few lines, and tests and edits were drafted while the plan reviews ran

### Scope Changes
- **Additions**: the rule for clearing old lines, which the backlog entry did not mention. Without it, clearing a launch line would have left the resume line to read as the launch
- **Removals**: none

### Quality Metrics
- **Test Coverage**: every acceptance criterion has a test case; the full suite has 206 files and 4436 tests, all passing
- **Defect Rate**: none found by the tests after the change

### Overrides
- The owner waived the last requirements round (`80ecfd93`), which had raised one choice: whether to keep the rule that clearing never changes a reviewer's run. The owner kept it. The judgement still looks right: the rule cost one more pass over the lines, and it fixed a security finding

### Code review that did not happen
- The waiver above
- **c-**, agent close, one minor fix. The d- rounds then covered it
- **f-**, agent close, two minor fixes. The g- round covered both, with no findings

## What Went Well
- Taking the first line is simpler than comparing runs, and it covers a resume in a later round too
- The security review of f- found a glossary passage that the change had made false, though no code was wrong

## What Could Be Improved
- Most findings in d- and f- were prose that still described the old rule. The search used the old terms, and the prose said it in other words

## Key Learnings
### Technical Insights
- A fail-open control that turns itself off on an ordinary event is off in practice. Refusing the whole file for a repeated line protected against a planted line, and gave anyone who could plant one a way to turn the check off

### Process Learnings
- When a rule changes, read every passage about the thing the rule governs, not only those that match the old wording

## Recommendations
### Process Improvements
- None that needs a new gate

### Future Work
- None from this task. Two open backlog entries, "Decide whether ledger-absent should gate phase closure" and "Record run-attribution as a parsed field and refuse closure unless it is ok", name the old set of values and will need the new ones when they are taken up

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-28
**Sign-off**: the maintainer, on merge

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Plans, reviews and results: this directory
- Checkpoint history: `bugfix/348-keep-launch-ledger-readable-on-reviewer-resume-checkpoints`
