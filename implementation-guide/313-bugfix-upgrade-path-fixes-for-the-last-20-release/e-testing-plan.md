# upgrade path fixes for the last 2.0 release - Testing Plan
**Task**: 313 (bugfix)

## Task Reference
- **Tracker ID**: internal-313
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/313-upgrade-path-fixes-for-the-last-20-release
- **Template Version**: 2.2
- **Review Anchor**: 9936180cd2cfe6d1166a84ac35b7a2f538f99d06

## Goal
Define what g- runs to meet b-'s AC1–AC3: the two rehearsal legs (c- D1–D7, d-
Step 5), the full suite and validate on the final tree, and the FR1 table's fill.

## Test Strategy
### Test Levels
- **System**: the two rehearsal legs, run by hand on scratch installs (TC-2, TC-3).
- **Regression**: `prove -rQ t/` and `cwf-manage validate` on the final tree (TC-1).
- **Acceptance**: AC1–AC3 checked against the records (TC-4).

### Test Coverage Targets
- Every runbook step 1–7 is either run in a leg or recorded as a named deviation.
- Every a- success criterion has evidence, or "no evidence" (b- FR1).

## Test Cases
### Functional Test Cases
- **TC-1 Final tree green**
  - **Given**: the f- checkpoint, with every fix f- made.
  - **When**: `prove -rQ t/` (in the background) and `cwf-manage validate`.
  - **Then**: both pass; the FR1 table's `pending g-` results are filled from this
    run's named test files.
- **TC-2 Leg A (old updater, v2.0.308)**
  - **Given**: `src/` fetched and `rehearse-tip` set to the target (d- Step 3); a
    fresh `leg-a/` holding the built task 900 committed (d- Step 4).
  - **When**: the owner's starting install, the agent's seeding and first
    `validate`, the owner's `update rehearse-tip`, the agent's steps 1, 3, 5, 6,
    then step 7: report, judgement commit, the owner's closure reason commit and
    `--write`, the mechanical commit — each owner line preceded by its checks (d-
    Step 5).
  - **Then**: `validate` passes after the migration; the task stack holds 900
    before and after `update`; every stop is one the docs or a message names, and
    its remedy worked; the record has each step's source, runner, path and message.
- **TC-3 Leg B (new updater, 687cfb17)**
  - **Given**: a fresh `leg-b/`.
  - **When**: the owner's starting install at `687cfb17…`, the agent's open task
    (D4), seeding and first `validate`, the owner's `update rehearse-tip`, then
    steps 1, 3, 5, 6.
  - **Then**: `update` exempts the runtime files, keeps the stack, and prints the
    remaining steps in the runbook's order; `validate` passes after
    `fix-security`; the record as in TC-2.
- **TC-4 Acceptance**
  - **Given**: TC-1–TC-3 recorded.
  - **Then**: AC1 — the FR1 table complete, each criterion with evidence or "no
    evidence"; AC2 — each leg's record reaches its end condition and names its
    target sha, which equals the last commit outside 313's phase files; AC3 — the
    FR3 checks from f- show no disagreement left.

### Non-Functional Test Cases
- **Security (b- NFR4)**: every owner line in TC-2/TC-3 ran its checks first
  (refs, replace refs, git config and hooks, installed-code compare) and each
  result is recorded; no hash or permission was weakened; no terminal was emulated
  for the confirmation.
- **Usability (b- NFR2)**: a step with no named source is a TC-2/TC-3 failure.
- **Reliability (b- NFR5)**: a fix during a leg is committed, `src/` re-fetched and
  re-tagged, and both legs re-run from fresh installs; the record keeps the failed
  pass with its step, message and state.

## Test Environment
### Setup Requirements
- `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-313/rehearsal/`
  (`src/`, `leg-a/`, `leg-b/`), built per d- Steps 3–4.
- The owner's own terminal for every owner line (c- D6).

### Automation
- None added: the legs are run by hand, the suite by `prove`.

## Validation Criteria
- [ ] TC-1 passes on the final tree.
- [ ] TC-2 and TC-3 reach their end conditions on the target.
- [ ] TC-4: AC1–AC3 met.
- [ ] The non-functional checks above hold for every owner line.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
TC-1–TC-4 passed (g-). The security non-functional case changed with the g- owner
decision.

## Lessons Learned
A fixture whose lens carries no detail cannot show detail surviving a reseal. Build the
case the criterion names.
