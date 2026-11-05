# status view onto the walker - Testing Execution
**Task**: 289.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.3-status-view-onto-the-walker
- **Template Version**: 2.2
- **Review Anchor**: 53b44c643cce2cc7f251989432ee3f6b91ba4d34
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready (not root; `permissions_enforced` true)
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps (none)
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

Run at `53b44c64`. Both versions throughout. **The permission cases ran: none was
skipped** (`prove -v` shows no skip in `t/status-aggregator-walker.t`). Each
non-guard case's red run is recorded in f-.

### Functional Tests
| Test ID | Test Case | Where | Status | Notes |
|---|---|---|---|---|
| TC-1 | AC6 valid trees byte-identical | walker.t #1 | PASS | 104 literals, both versions |
| TC-2 | AC3 broken tree stops the view | walker.t #2 | PASS | self-loop at `-1`, dup-siblings at `0` and `-1` |
| TC-2b | FR2 breach below the displayed depth | walker.t #6 | PASS | added in f- (deviation); under `alarm` |
| TC-3 | AC4 v2.1 linked phase file not read | walker.t #3 | PASS | |
| TC-4 | AC4 v2.0 timestamps | walker.t #4 | PASS | |
| TC-5 | S3 wording, shared | taskpath.t TC-15b | PASS | stderr line pinned byte for byte |
| TC-6 | S6 `list` lstat, no fallback | workflowfiles-v20.t #9 | PASS | |
| TC-7 | AC4 v2.0 `--workflow` | walker.t #5 | PASS | |
| TC-8 | AC1 report and carry on (`0000`, `0400`) | walker.t #7, #8 | PASS | `--depth=-1`/`0`, `--limit=1`, task-id `10` |
| TC-9 | AC1 withheld path | walker.t #9 | PASS | `(unprintable task path)`, JSON `[null]` |
| TC-10 | AC2 unreadable root (`0000`, `0400`) | walker.t #10, #11 | PASS | none, `2`, slug `b`, JSON |
| TC-11 | S4 unreadable level during resolution | walker.t #12 | PASS | exit 2 |
| TC-12 | S2 named task unreadable | walker.t #13 | PASS | resolved, as e- expected |
| TC-13 | S2 named task not walked | walker.t #14 | PASS | `HideDuringWalk` shim (f- deviation) |
| TC-14 | AC5 clamps, stdout and stderr separately | walker.t #15 | PASS | no 0x1B or 0x9B in either stream |
| TC-15 | S5 warning wording | walker.t #16 | PASS | |
| — | unrecognised exception exits 255 | walker.t #17 | PASS | added after the f- robustness review |

- `prove -r t/`: 145 files, 2927 tests, green.
- `cwf-manage validate`: OK.

### Non-Functional Tests
- **Regression (parent AC10)**: script `<scratch>/task-289.3/ac10.pl`.
  - **Method**: a scratch clone of `53b44c64`, run under this tip's `.cwf/`, then
    with `.cwf/` checked out from 289.1 (`c4c8dea5`). Three runs each.
  - **Checked before comparing**: every exit is 0, stdout is non-empty, and the
    three runs are byte-stable.

  | Command | Exits (new / old) | stdout bytes | stdout | stderr |
  |---|---|---|---|---|
  | `workflow-manager status` | 0 / 0 | 18646 | identical | identical |
  | `… status --depth=-1` | 0 / 0 | 19297 | identical | identical |
  | `… status --depth=-1 --format=json` | 0 / 0 | 45431 | identical | identical |
  | `cwf-manage validate --verbose` | 0 / 0 | 1653 | identical | identical |

  - **No difference to name**: this repository holds no unknown Status, so S5's
    wording change does not show.
  - **First run**: validate exited 1 on both sides with 94 permission-ceiling
    violations, the fresh clone's 0700/0600 against recorded 0500/0400. It also
    flagged `cwf-markdown-reader`'s integrity check, which follows from its mode.
    There were no sha256 violations. The script now runs `cwf-manage fix-security`
    in the clone (never in this repository) before each side; all four commands
    then exit 0, and the table above is that run.
- **Performance (parent AC11)**, median of 3 wall times:

  | Command | 289.1 `.cwf/` | this tip | Change |
  |---|---|---|---|
  | status (depth 0) | 1.059 s | 1.095 s | +3.4% |
  | status `--depth=-1` | 1.120 s | 1.122 s | +0.2% |
  | status JSON | 1.107 s | 1.138 s | +2.8% |
  | validate | 5.634 s | 4.992 s | −11% |

  - Depth 0 now walks the whole tree (FR1, FR2). It costs about 36 ms on a
    299-task tree, within run-to-run noise.
  - Validate is outside this change, so its difference is noise.
- **Security (NFR4)**: TC-3, TC-4, TC-7, TC-9 and TC-14 pass. Every fixture link
  points inside its temp directory.
- **Usability (NFR2)**: TC-5 pins the shared wording; TC-8 matches it in the report.
- **Reliability (NFR5)**: TC-2, TC-2b, TC-8 and TC-10 to TC-13 pass, plus the 255
  case. No run exits 0 over a partial or empty answer.

## Test Failures

None at `53b44c64`.

## Coverage Report

Every b- AC (AC1–AC7) and every case c- added beyond b- has a passing named case
(table above). There is no line-coverage tool in this project.

AC7 (`build_tree`, `natural_cmp` deleted): `grep -rn` over `.cwf` and `t` finds
nothing.

## Review: testing-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: no findings

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned case (TC-1 to TC-15), plus TC-2b and the exit-255 case, passes on
both versions. The permission cases ran. `prove -r t/` is green at 2927 tests and
validate is OK.

Parent AC10: byte-identical across all four commands, with every exit 0. Parent
AC11: the status view is within 0–3.4% of 289.1.

## Lessons Learned
A fresh `git clone` lands at umask modes above the recorded ceilings, so a comparison
clone must be clamped with `fix-security` (in the clone only) before `validate` output
means anything. Checking exits and non-empty output before comparing caught it.
