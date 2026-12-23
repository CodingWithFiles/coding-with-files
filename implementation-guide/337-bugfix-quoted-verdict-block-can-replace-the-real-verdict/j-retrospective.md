# Quoted verdict block can replace the real verdict - Retrospective
**Task**: 337 (bugfix)

## Task Reference
- **Tracker ID**: internal-337
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/337-quoted-verdict-block-can-replace-the-real-verdict
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-23

## Executive Summary
- **Duration**: 0.9 active hours, estimated 1.2
- **Scope**: as asked, both backlog entries
- **Outcome**: a verdict block that a report quotes can no longer replace the reviewer's own. A report has a verdict only
  when it holds one block and nothing follows it. Any other report reads `error`, says why, and needs a new round

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 337` on 2026-12-23, with j- still open (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.3 | +0.2 |
| b Requirements | 0.2 | 0.1 | -0.1 |
| c Design | 0.2 | 0.1 | -0.1 |
| d Implementation plan | 0.1 | 0.1 | 0.0 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 0.3 | 0.2 | -0.1 |
| g Testing | 0.1 | 0.0 | -0.1 |
| j Retrospective | 0.1 | 0.0 | open |
| Unattributed | – | 0.0 | – |
| Total | 1.2 | 0.9 | -0.3 |

### Scope Changes
- **Additions**: capture had the same defect by another way. A clean later message could replace a kept report that read
  `error`. b-'s reviews found it, and it is fixed here
- **Removals**: none. The owner struck no requirement

### Quality Metrics
- **Test Coverage**: eleven test cases, all pass. 198 files, 4,229 tests
- **Defect Rate**: twelve minor findings in f-'s review, all fixed. None changed which reports have a verdict
- **Size**: 616 production lines against 330 expected, and the tracked files outside this directory are 48 lines shorter

### Code review that did not happen
- No waivers
- **Agent close**: b- closed at its round limit with nine fixes its own rounds had not seen, one of them a security fix
  (keep the first message that holds a block, whatever it reads as). c-'s rounds reviewed them, and f-'s security
  reviewer checked that fix in the code
- g- changed nothing under review, so no reviewer was launched there

## What Went Well
- The defect was shown first, on the unchanged code, both in the parser and in capture
- Reading all 4,381 preserved reports under both rules gave exactly the 18 differences that b- had predicted
- One rule for every reader let two functions and a child process go

## What Could Be Improved
- d-'s expected size counted the code but not the documents that repeated the old rule, which were most of the change
- d-'s search words missed a sentence that used "upgradeable". A reviewer found it
- Deleting tests as duplicates also deleted the only case of two blocks that agree. The next round caught it

## Key Learnings
### Technical Insights
- When untrusted text can hold a copy of a marker, no rule about order can say which marker is genuine. Refuse more than one
- An unchanged line in a diff starts with a space, so a block in it can still be read as one

### Process Learnings
- Before deleting a test as a duplicate, find the row that would fail in its place
- When a rule changes, search for its consequences as well as its name

### Risk Mitigation Strategies
- **Known limit**: when a reviewer writes no block that CwF can recognise and ends on a quoted one, the quoted one is read
  as its verdict. The report rules make this less likely; they do not remove it

## Recommendations
### Process Improvements
- None that needs a change to CwF

### Future Work
- None from this task. A reviewer that obeys injected text stays with its own backlog entry


## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-23
**Sign-off**: the maintainer, by merging

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Plans, results and review reports: this directory
- Per-phase commits: `bugfix/337-quoted-verdict-block-can-replace-the-real-verdict-checkpoints`
