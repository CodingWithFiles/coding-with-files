# Mechanical v2.2 pass over the phase files - Testing Execution
**Task**: 303.3 (chore)

## Task Reference
- **Tracker ID**: internal-303.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.3-mechanical-v22-pass-over-the-phase-files
- **Template Version**: 2.2
- **Review Anchor**: ddfbca633ea9ff9895a9a67e1ab5b9b23b7658ed
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [ ] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [ ] Verify test environment ready
- [ ] Execute test cases sequentially
- [ ] Record pass/fail for each test
- [ ] Document failures with reproduction steps
- [ ] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

Scratch leaf `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-303.3/` (`<leaf>`).
The history checks are in `<leaf>/g-checks.sh`. The base is `8a6ad547`, the commit
before Step 3.4.

### Functional Tests
| Test | Result | Evidence |
|---|---|---|
| TC-1 scripts refuse each cause (AC1) | PASS | `<leaf>/fixtures-run-3.out`: 19 runs. Each failing fixture exits non-zero and names its cause (census: shell-unsafe name, backtick path, unknown class, undetectable format, unreadable directory; rounds: roster, State lines, undecidable; gate: write exit, `writing`, `## Untouched`, open header-less, outside path). Each passing fixture exits 0. No `found:`/`options:`/`reason:` text is copied, and this repository was unchanged. |
| TC-2 census and pre-checks (FR1, FR3) | PASS | f- Steps 2–3: the held-back set is `1-chore-rollup`; only its record has `## Untouched`; `open-phase-rounds.pl` printed nothing and exited 0; no `header-less` item was open after Step 3.2. |
| TC-3 each commit touches only its step's paths (AC1, AC3) | PASS | Judgement `e012890a`: 274 paths, all under `.migrations/v2.2/`. Mechanical `63d363f8`: 1866 paths, exactly the 196 trees `--write` reported as written and their records; `mech-gate.pl` exited 0. FR2 commits `71e9886d` and `0ad3194b`: `open-task-dirs.md` only. No record at HEAD reads `writing`. `1-chore-rollup` is unchanged across the branch. |
| TC-4 no verdict line or fence added (AC3) | PASS | In the diff `8a6ad547..HEAD` outside 303's directory, 0 added lines match the fence grammar. 5 `**State**:`/`**Status**:` lines were added and 5 removed, with identical values (a zero multiset difference). |
| TC-5 FR2 list complete (AC2) | PASS | 122 rows: 79 top-level v2.1, 16 v2.1 subtasks, 24 top-level v2.0, 3 v2.0 subtasks. That is every directory the census reports below v2.2, and none of the 196 written trees has a row. Held-back rows carry no record path. The last commit touching `implementation-guide/` outside 303 is `63d363f8`, which precedes both FR2 commits. |
| TC-6 nothing reads further on (AC3) | PASS | `<leaf>/status-before.json` (taken before the write) and `<leaf>/status-after.json` are byte-identical (`cmp`). f- records no instruction-like text met. |
| TC-7 this repository moves only by fast-forward (NFR5) | PASS | The task branch's reflog shows the commits made here (f- records and phase checkpoints, each with no clone present) and the four `merge … Fast-forward` entries. The failure in f- Step 4 Attempt 1 records its `.out`, the clone's status, its remedy and its resume step. |
| TC-8 gates and test suite (AC4) | PASS | Validate passed immediately before each `--write` and after every fast-forward. `prove -rQ t/`: 171 files, 3546 tests, PASS after the mechanical commit. The one failure has its fix; nothing that blocks FR1 or FR2 is open. |

### Non-Functional Tests
- **Security (NFR4)**: PASS.
  - Each `--write` ran as its own Bash call under a permission prompt. `git grep`
    finds no allow rule naming the migration in `.claude/`, `.cwf/` or the project
    config.
  - Every scratch-script run printed hashes and passed `sha256sum -c` against the set
    recorded in f-.
  - `.cwf/security/script-hashes.json` is untouched on the branch, and no hash was
    recomputed.
- **Reliability (NFR5)**: PASS. The commits by kind are: records (`e012890a`), the
  migration's output, meaning trees plus their own records (`63d363f8`), the FR2 list
  (`71e9886d`, `0ad3194b`), and the subtask's own files (the rest). None mixes kinds,
  so each reverts on its own.
- **Performance (NFR1)**: none.

## Test Failures

None. The one failure during exec (f- Step 4, Attempt 1) was a scratch-script defect,
fixed and re-proven before the passing run.

## Coverage Report

Every refusal cause named in d- has a failing fixture run, and every AC has a recorded
check.

## Review: testing-exec

Run key: `cb3df5eaee78-1793024585`

### Security Review

**State**: no findings

Summary: testing-exec diff is task records only - a regenerated open-task list with fixed-wording rows, test results, review summaries and a waiver record; no code, shell or verdict-line surface added

### Best-Practice Review

**State**: no findings

Summary: testing record now has a failing run for every script refusal cause, each asserting a non-zero exit and its cause message, and every check ties to a named requirement; markdown-only diff, no code

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All of TC-1 to TC-8 and the NFR4 and NFR5 checks pass.

## Lessons Learned
See `j-retrospective.md`.
