# task tree rules, resolution, gate and delete - Testing Execution
**Task**: 289.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.2-task-tree-rules-resolution-gate-and-delete
- **Template Version**: 2.2
- **Review Anchor**: c2d0e68163159046570d3ef22b9833bc2aaf7640
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results
Run at `c2d0e681` (the f- checkpoint). `prove -r t/`: 144 files, 2908 tests, PASS.
Not run as root. Every permission case ran: `prove -v` over the six files that hold
them shows no skip directive. Each non-guard case's red run is recorded in `f-`.

### Functional Tests
| Test ID | File | Status | Notes |
|---|---|---|---|
| TC-1.1 (AC1) | `t/task-workflow-delete-containment.t` | PASS | 8 blockers: refused (exit 1), the blocker named, everything unchanged |
| TC-1.2 (AC1) | same | PASS | Symlinked target: exit 65 (a task-shaped link). `000`/`r--`: exit 1 at resolution. Missing / not a directory: exit 1, no match |
| TC-1.3 (AC1, guard) | same | PASS | Also a write-protected subdirectory is fully removed (exec review) |
| TC-1.4 / 1.6 / 5.4 (AC1, AC7) | same | PASS | Swap modes replace, link, task, die, dup and chmod: exit 2, directory kept, "kept", no "rerun" |
| TC-1.5 (AC6) | same | PASS | No 0x1B; `l?[2J` shown |
| TC-2.1 (AC9) | `t/taskpath.t` | PASS | |
| TC-2.2 (AC9) | same | PASS | A guard: `01` already resolved to nothing |
| TC-2.3 (AC9, guard) | same (TC-6) | PASS | |
| TC-2.4 (guard) | `t/backlog-structure.t` | PASS | `0` and `10.0` are now refused (f- deviation) |
| TC-3.1 – 3.5 (AC2, AC6, FR3) | `t/taskpath.t` | PASS | |
| TC-3.6 (AC10, guard) | same | PASS | The live tree passes the check |
| TC-4.1 (AC11) | `t/validate-perl-conventions.t` | PASS | |
| TC-4.2 (AC3) | `t/hooks-broken-tree.t` | PASS | 12 hooks on `valid` |
| TC-4.3 (S1) | `t/taskpath.t` | PASS | The traps in `_descend`, `resolve_num`, `enumerate_tasks`, Consistency (both), Workflow and PhaseSetHistory, and `cwf-manage` (exit 65) |
| TC-5.1 (AC3) | `t/broken-tree-entry-points.t` | PASS | Five entry points: exit 65, the banner, empty STDOUT |
| TC-5.2 (AC3) | same | PASS | The integrity line precedes the banner (merged streams) |
| TC-5.3 (AC3) | same | PASS | A prefix-named breach: exit 65 |
| TC-5.5 (AC3) | same | PASS | Below an unreadable directory: reported as unreadable, not 65 |
| TC-5.6 (AC3) | `t/hooks-broken-tree.t` | PASS | Each hook's own code on `dup-siblings` (the git part exits 1, its own error path). Write guard: `tree:broken`, no entry named. Observe logs the token |
| TC-5.6, stack-top | `t/taskcontextinference.t` | PASS | Both inference catch-alls rethrow |
| TC-5.7 (AC13) | `t/broken-tree-entry-points.t` | PASS | `zero-top` exits 65; after `git mv` and the `**Task**:` edit, `hierarchy` exits 0 and `validate` is not 65 |
| TC-6.1 (AC4) | `t/subtask-gate.t` | PASS | Its symlinked phase file is a guard |
| TC-6.2 (AC5) | same | PASS | |
| TC-6.3 (AC6) | same | PASS | |
| TC-6.4 (AC5) | `t/taskpath.t` | PASS | |
| TC-6.5 (AC8) | same | PASS | |
| TC-6.6 (AC5) | `t/phase-set-history.t`, `t/record-phase-sets.t` | PASS | Exit 3 |
| TC-6.7 (AC4) | `t/taskcontextinference.t` | PASS | |
| TC-6.8 (FR8, guard) | existing suites | PASS | |
| TC-7.1 (FR6, guard) | `t/cwf-apply-artefacts*.t` | PASS | Unchanged |

### Non-Functional Tests
- **AC12 / NFR1 (parent TC-P1/TC-P2)**: a scratch `git clone` of this branch's tip
  under `<scratch>/task-289.2/ac10/`. The same commands ran under this branch's `.cwf/`
  and under 289.1's (`git checkout c4c8dea5 -- .cwf`), three runs each. STDOUT,
  STDERR and the exit code were compared byte for byte:

  | Command | Output | Median 289.1 | Median 289.2 |
  |---|---|---|---|
  | `workflow-manager status` | identical (18,646 B) | 1.05 s | 1.09 s |
  | `workflow-manager status --format=json` | identical (43,818 B) | 1.05 s | 1.07 s |
  | `cwf-manage validate --verbose` | identical (31,147 B, exit 1 both) | 5.06 s | 4.41 s |
  | `task-context-inference` | identical (150 B) | 3.89 s | 1.73 s |

  The clone's `validate` exits 1 under both trees with the same 95 violations: a
  clone's file modes are git's, not the recorded ones. The outputs are identical,
  which is the AC. Inference is faster: enumeration is one walk instead of a
  re-resolution per level. No slowdown to explain.
  - A first attempt used `/usr/bin/time`, which is not installed here. Every command
    failed silently, and an empty-equals-empty "IDENTICAL" came out. It was
    discarded and re-run with a Perl timer that checks exit codes and output sizes.
- **Security (NFR4)**: covered by the link, dot-named, swap, prefix-name, ESC and
  dangling-root cases, and by TC-5.6's name-free reason. Fixture links point inside
  their temp directories.
- **Usability (NFR2)**: banner and S7 wording by string match (TC-3.3, TC-5.1, TC-1.4).
- **Reliability (NFR5)**: the repository-unchanged assertions of TC-1.1/1.2 and the
  positive allow of TC-1.4.

## Test Failures
None in the suite.

**Owner step, done.** From commit 4 (`98dee7cb`), `cwf-manage validate` reported one
violation: the tracked installed copy `.githooks/post-checkout.d/10-cwf-task-stack`
differed from its template, which had gained the trap line. It was surfaced, not
smoothed. `cwf-manage update` refuses in this source repo (no `.cwf/version`), and a full
`cwf-apply-artefacts` run is not clean here (Task 283.1 E5). So the owner copied the
template over the tracked copy in their own terminal: `cp` onto the existing file, which
keeps its 0700. `validate` is then OK. The refreshed copy is committed with this phase.

## Coverage Report
Every AC (AC1–AC13) has at least one named case above. New test files:
- `t/task-workflow-delete-containment.t`;
- `t/hooks-broken-tree.t`;
- `t/broken-tree-entry-points.t`;
- the shims `t/lib/CWFTestShim/DeleteSwap.pm` and `BrokenTreeAt.pm`.

The suite grew from 2874 to 2908 tests.

## Review: testing-exec

### Security Review

**State**: no findings

A documentation-only changeset. The open hook-copy violation is reported as an owner step, not worked around. The report was not preserved: there were no findings.

### Best-Practice Review

**State**: no findings

The testing record follows the Perl testing guidance. The report was not preserved: there were no findings.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned cases pass, AC12 is byte-identical, and `cwf-manage validate` is OK after
the owner refresh.

## Lessons Learned
Coverage of duplicate numbers in past commits was lost with the fixture that held them;
backlogged in the retrospective.
