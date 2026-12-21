# add refs and identity options to history scrub - Retrospective
**Task**: 331 (feature)

## Task Reference
- **Tracker ID**: internal-331
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/331-add-refs-and-identity-options-to-history-scrub
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-21

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: both options as asked, plus fixes to older gaps the work exposed
- **Outcome**: `cwf-history-scrub rewrite` can scrub chosen refs and redact author, committer and
  tagger lines, and `verify` checks more than it did. Tested on fixtures only; the first real run is
  the downstream project's.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 331` on 2026-12-21 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.4 | 0.3 | -0.1 |
| b Requirements | 0.7 | 0.4 | -0.3 |
| c Design | 0.7 | 0.3 | -0.4 |
| d Implementation plan | 0.6 | 0.2 | -0.4 |
| e Testing plan | 0.4 | 0.1 | -0.3 |
| f Implementation | 2.0 | 0.5 | -1.5 |
| g Testing | 1.0 | 0.2 | -0.8 |
| h Rollout | 0.1 | 0.1 | 0 |
| i Maintenance | 0.1 | 0.0 | -0.1 |
| j Retrospective | 0.4 | 0.0 (still open when measured) | -0.4 |
| Unattributed | – | 0.0 | – |
| Total | 6.4 | 2.2 | -4.2 |

- **Variance**: about a third of the estimate, although the code came out at twice its expected size.
  Hours were overestimated and lines underestimated.

### Scope Changes
- **Additions**:
  - A detached `HEAD` is rewritten like a ref (owner decision in b-).
  - Every `verify` fails on a missing or malformed report or map (owner decision in b-).
  - A symbolic `HEAD` follows its branch's new name; `verify` scans ref names and object headers; an
    inherited `GIT_DIR` is ignored. Reviews in f- and g- found these. The first two let private text
    pass as verified, and the third could have made `--refs-from` delete refs in another repository.
- **Removals**: none.
- **Impact**: `verify` can now fail a DEST that passed before, on runs without the new options too.

### Quality Metrics
- **Test Coverage**: every planned case passes, TC-5 as amended in g-. Full suite: 193 files, 3932
  tests. No case makes git itself fail, so three fixed messages are not exercised.
- **Defect Rate**: reviews raised 93 findings, 72 on the plans and 21 on the code. 24 were graded
  important, 6 of those on the code.
- **Performance**: not measured. Each distinct name and address is redacted once.

### Reviews not completed
- No waiver. b-, c-, d- and f- were closed at the three-round limit with fixes their own rounds had
  not re-reviewed (5, 5, 5 and 4). Each was in the next reviewed phase's changeset: c-, d-, f- and g-.
- g- closed on a clean second round.

### Overrides
none. One finding was declined, in c-: an early stop on a term inside a longer word in an identity.
`verify` already fails on it, at the cost of one wasted run on a disposable clone.
The code is over its expected size (344 changed production lines against 160); g- gives the reason.

## What Went Well
- Recording the unchanged tool's output before touching it made "same as before without the options" a
  test, not a claim.
- Reviews were worth their cost here: every important finding on the code was a way for private text
  to pass, or for the wrong repository to be changed.
- Running a planned test case showed the plan wrong: git refuses an `a>b` name in any run.

## What Could Be Improved
- Four phases ran to the round limit. Plan reviews mostly raised small points: 53 of their 72
  findings were minor.
- The same gap was fixed three times: `HEAD`'s name, then ref names, then every object header. The
  first fix should have asked what else `verify` never reads.
- The size estimate was half the result.
- An unmeasured size breakdown went into f- and had to be corrected.

## Key Learnings
### Technical Insights
- `git clone --mirror` makes a `HEAD` detached at a branch's tip symbolic, so `HEAD`'s state must be
  read from the origin, not the clone.
- `git fsck` accepts a commit header with a standard name and any value, so a header can be skipped
  only on its value.
- Redaction replaces whole words, while the scan also finds a term inside one. Every place the tool
  writes text therefore needs a scan afterwards.
- An inherited `GIT_DIR` redirects every later git call, so a tool that writes must drop it first.

### Process Learnings
- When a check misses one input, list every input it does not read before fixing that one.

### Risk Mitigation Strategies
- Working only in a fresh clone meant that every stop could be blunt: discard DEST and run again.

## Recommendations
### Process Improvements
- For a tool that vouches for something, have c- list what the check reads and what it does not.

### Future Work
- In the backlog, High: "History scan misses a file name whose content another path already had". Fix
  it before relying on `verify` for file names.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-21
**Sign-off**: the maintainer

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Per-phase commits: branch `feature/331-add-refs-and-identity-options-to-history-scrub-checkpoints`
- Review rounds: `plan-reviews/` and `changeset-reviews/` in this directory
