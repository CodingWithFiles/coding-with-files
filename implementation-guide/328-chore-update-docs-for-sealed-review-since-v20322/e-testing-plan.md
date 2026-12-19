# Update docs for sealed review since v2.0.322 - Testing Plan
**Task**: 328 (chore)

## Task Reference
- **Tracker ID**: internal-328
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/328-update-docs-for-sealed-review-since-v20322
- **Template Version**: 2.2

## Goal
Define test strategy and validation approach for Update docs for sealed review since v2.0.322.

## Test Strategy
### Test Levels
- **Unit**: `t/validate-config.t` for FR5's retired-key lookup. This is the only
  code-path change.
- **Integration**: `t/cwf-manage-section-refs-guard.t` (the Task 327 FR4c subtest) for
  the retired-block line in `cwf-manage validate` output.
- **Acceptance (docs)**: b-'s AC1–AC5. These are mechanical greps plus recorded reads,
  run in f- Step 6 and re-checked in g-.
- **Regression**: the full suite, `prove -rQ -j16 t/`. Several tests match doc or
  message text, for example `t/reviewer-report-contract.t` (TC-C7) and the section-ref
  guards, so the text edits are exercised there.

### Test Coverage Targets
- FR5: every case in AC4 and d- Step 2, both reported and not-reported.
- Docs: every item S1–S5, W1–W10, M1–M5, C1 and E1–E7 has one line in AC1's ledger.
- Regression: the whole suite green; no test disabled or weakened.

## Test Cases
### Functional Test Cases
- **TC-1 (FR5, reported)**: a config with a `workflow.closure` object.
  - **Given**: `{"workflow":{"closure":{"preserve-cutover-task":30}}}`.
  - **When**: `validate_config_hash` runs.
  - **Then**: `obsolete_keys` holds one entry with key `workflow.closure` and fix
    "remove the block"; no violation is added.
- **TC-2 (FR5, reported)**: a scalar `closure` (`true`) and a null `closure`.
  - **Then**: each is reported as in TC-1; no violation.
- **TC-3 (FR5, not reported)**: a `workflow` object without `closure`, a scalar
  `workflow` and an array `workflow`.
  - **Then**: no `workflow.closure` entry, no crash, no violation.
- **TC-4 (FR5, regression)**: the `source-management` and `trunk` cases already in
  `t/validate-config.t`.
  - **Then**: still reported as before.
- **TC-5 (FR5, integration)**: the Task 327 FR4c subtest's config, run through
  `cwf-manage validate`.
  - **Then**: the output names `workflow.closure` as retired, still shows no gate note,
    and the verdict line is unchanged.
- **TC-6 (AC2)**: AC2(a)'s grep and AC2(b)'s read list run over the live corpus.
  - **Then**: every hit is v2.1-marked or recorded in `f-`.
- **TC-7 (AC2s)**: for each of the six `cwf-plan-reviewer-*.md`, the caller-supplied
  inputs are listed before and after the change.
  - **Then**: each input still carries both protections.
- **TC-8 (AC3)**: each of (a)–(g) is checked by grep or a recorded read.
- **TC-9 (AC5)**: `git diff --stat <task baseline>..HEAD -- .cwf/scripts/command-helpers/cwf-claude-settings-merge`.
  - **Then**: the output is empty.

### Non-Functional Test Cases
- **Security**: `cwf-manage validate` is green after every hash refresh (NFR4). TC-7
  guards the reviewer agents' untrusted-input wording.
- **Reliability**: TC-3 covers malformed config shapes, which must not crash validate.
- **Performance and usability**: not applicable. There is no runtime change apart from
  one lookup, and the docs are judged by the review lenses.

## Test Environment
### Setup Requirements
- The tests build their own fixture repos, as the existing tests in both files do. No
  live config is touched.

### Automation
- `prove -rQ -j16 t/`, run in the background.
- `cwf-manage validate` after each milestone seal.

## Validation Criteria
- [ ] TC-1 to TC-5 pass, and failed first where the plan expects it.
- [ ] TC-6 to TC-9 are recorded in `f-` and re-checked in `g-`.
- [ ] The full suite and `cwf-manage validate` are green.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All planned checks passed: `prove -rQ -j16 t/` 193 files / 3903 tests, validate OK, AC2(a) 0 hits, AC5 no diff.

## Lessons Learned
Two suite failures before the hash refresh were stale hashes, not regressions; run the suite after the refresh, not before.
