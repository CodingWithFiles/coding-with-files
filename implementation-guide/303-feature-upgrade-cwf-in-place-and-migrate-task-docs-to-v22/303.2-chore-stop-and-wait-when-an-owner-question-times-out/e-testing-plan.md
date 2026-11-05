# Stop and wait when an owner question times out - Testing Plan
**Task**: 303.2 (chore)

## Task Reference
- **Tracker ID**: internal-303.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.2-stop-and-wait-when-an-owner-question-times-out
- **Template Version**: 2.2
- **Review Anchor**: 138e2b642ac88fe76931cf57bd66ea441c061eb9

## Goal
Define test strategy and validation approach for Stop and wait when an owner question times out.

## Test Strategy
### Test Levels
- **Unit**: `t/owner-question-rule.t` (the drift checker, on the repo and on fixture
  copies); `t/posttooluse-owner-question-stop.t` if the hook ships (d- Step 5a).
- **Integration**: `t/cwf-manage-update-end-to-end.t` (every shipped rule linked after
  an update); `t/cwf-claude-settings-merge.t` if `PostToolUseFailure` is added.
- **System (owner, live session)**: the FR5 probe (d- Step 5); `/context` in a fresh
  session; if the hook ships, a timed-out question actually stops the session.
- **Regression**: `prove -rQ t/`; `cwf-manage validate`.

### Test Coverage Targets
- Every b- AC has at least one case below; every d- Step 2 failure mode has a fixture
  case that fails and names the file.

## Test Cases
### Functional Test Cases
- **TC-1 — repo passes (AC2, FR4)**
  - **Given**: the tree after Steps 1–3
  - **When**: `check_tree($REPO_ROOT, \%SITES)`
  - **Then**: no failures; every listed file holds at least its count of the short form
- **TC-2 — rule file missing (AC3)**
  - **Given**: a fixture copy without `.claude/rules/cwf-owner-questions.md`
  - **When**: the checker runs
  - **Then**: one failure naming the rule file
- **TC-3 — short-form section missing, empty, duplicated (AC3)**: three fixture
  variants; each fails naming the rule file and the condition
- **TC-4 — a site loses its copy (AC3)**: remove one short form from a file listed with
  N sites; fails naming that file (N−1 < N)
- **TC-5 — wrapped short form matches (AC3)**: re-wrap one site's copy over two lines
  with extra spaces; no failure
- **TC-6 — empty site list (AC3, NFR5)**: `check_tree` with `{}` fails
- **TC-7 — unreadable listed file (NFR5)**: a fixture file at mode `0000` fails naming
  it (skipped when running as root)
- **TC-8 — rule file cap (NFR2)**: a 16-line fixture rule file fails
- **TC-9 — rule file content (AC1)**: the rule file states every FR2 clause: stop and
  end the turn; no recommended/default pick; the four no-answer cases; decline is an
  answer; only the owner's message or the question tool's result is a reply. Checked by
  reading, recorded in g-
- **TC-10 — every rule linked after update (AC1)**: the generalised e2e assertion
  passes, and the listed set is non-empty
- **TC-11 — unregistered edit caught (AC3, AC6)**: on a scratch copy, edit the rule
  file without a hash refresh; `cwf-manage validate` reports the sha256 mismatch.
  Then discard the copy
- **TC-12 — only the short form added (AC5)**: `git diff` of each ask-site file against
  the baseline shows only added short-form lines
- **TC-13 — hook probe (AC4)**, owner, per d- Step 5: answered, declined, timed out,
  denied; g- records which event fired for each and the payload shape
- **TC-14 — hook unit (AC4), if 5a**: unanswered stops with a cause-naming
  `stopReason`; answered and declined print nothing, exit 0; garbage stops; an
  unloadable module (fixture `PERL5LIB`) stops
- **TC-15 — hook live (AC4), if 5a**, owner: the shipped hook registered, a question
  left to time out, the session stops
- **TC-16 — merge registration, if `PostToolUseFailure`**: a directive naming it
  registers under that event, not `Stop`
- **TC-17 — 5b path**: if the hook cannot see the case, the BACKLOG.md entry exists
  and names what a hook would need
- **TC-18 — loaded in a fresh session (AC1)**, owner: `/context` lists
  `cwf-owner-questions.md`

### Non-Functional Test Cases
- **Performance (NFR1)**: TC-14 times the hook over 20 runs; each under 100 ms
- **Security (NFR4)**: `cwf-manage validate` OK with the rule file registered at `0400`
  (and the hook at `0500`); TC-11; probe copy and log deleted (g- records it)
- **Usability (NFR2)**: TC-8; the short form is one sentence
- **Reliability (NFR5)**: TC-6, TC-7; TC-14's internal-failure case

## Test Environment
### Setup Requirements
- Fixture copies under `File::Temp` dirs, built with `CWFTest::Fixtures`; IO through
  `CWF::IO`
- TC-13, TC-15, TC-18 need the owner and a fresh Claude Code session

### Automation
- `prove -rQ t/` runs TC-1–8, 10, 14, 16; the rest are recorded by hand in g-

## Validation Criteria
- [ ] TC-1–TC-12 and TC-18 pass; TC-13 recorded; TC-14–16 or TC-17 by the probe's result
- [ ] `prove -rQ t/` passes; `cwf-manage validate` OK

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1–15 and TC-18 passed; TC-16 and TC-17 N/A. NFR1 measured as fastest of 5 (f- robustness-1).

## Lessons Learned
TC-15 omitted its precondition (Remote Control off); two attempts were lost to it.
