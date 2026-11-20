# cwf-init fails on symlinked rules and base-path - Testing Execution
**Task**: 310 (bugfix)

## Task Reference
- **Tracker ID**: internal-310
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/310-cwf-init-fails-on-symlinked-rules-and-base-path
- **Template Version**: 2.2
- **Review Anchor**: 69582445e965718446eaf196510d999e09a90bf6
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

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| AC1 | `prove -rQ t/` at 69582445 | all pass | Files=178, Tests=3739, PASS | PASS | includes every TC in e- |
| TC-B1–B8, B3a–x, U1–U5 | `t/cwf-apply-artefacts.t` | pass | 70 tests, PASS | PASS | B3s–t added in f- round 4, B3u–v in g- round 1, B3w–x in g- round 2 |
| TC-G1–G7 | `t/gitattributes-entry.t` | pass | PASS | PASS | |
| TC-V1, TC-V2 | `t/versioning.t` | pass | PASS | PASS | |
| AC2 | `cwf-manage validate` | OK | `[CWF] validate: OK` | PASS | run after the owner edit |
| AC3 | `t/security-review-changeset.t`, the ReportPreserve tests, `t/fence-converged-sites.t` | pass unchanged | PASS in the full run | PASS | |
| FR6 | TC-B1 and TC-G1 against `aa981283` | fail | both `not ok` | PASS | see below |
| D6 | `SKILL.md:72` owner edit | new wording once, old wording gone | new 1, old 0 | PASS | owner ran `skill-md-72.pl` (sha256 `a74902de…ff9d`) |

### FR6 baseline proof
The two new test files were run against `aa981283`'s code in a detached worktree, which
was then removed. Script: `fr6-baseline.sh` in the task scratch dir. Output:

```
not ok 34 - TC-B1: installed layout passes, three runs, idempotent
ok 35 - TC-B2: own checkout with matching file is accepted
not ok 50 - TC-B4: separate roots, symlinked source, absent destination
not ok 8 - TC-G1: the template config gets the default entry, silently
not ok 9 - TC-G2: a custom base-path is used, not the default
not ok 10 - TC-G3: no cwf-project.json gets the default entry, silently
not ok 11..15 - TC-G4 (all five token cases)
not ok 16 - TC-G5: a rejected value with a newline writes no entry, one clean line
not ok 17 - TC-G6: the config is read from git_root, not the cwd
not ok 18 - TC-G7: the default matches CWF::ReportPreserve::_task_tree_name
```

The TC-G4 line is condensed from five lines; `fr6-baseline.out` has each one.
All of TC-G1–G7 fail at the base. TC-B2 passes there, as expected: a checkout layout
already worked before the fix.

### Non-Functional Tests
- Security, for `cwf-apply-artefacts`:
  - The load-time validator refuses any artefact `source`, `dest`, `container`,
    `files` key or marker that is not printable ASCII, and shows it escaped, before
    any step runs. Tests: TC-B3p, TC-B3q, TC-B3r, TC-B3s, TC-B3u (line-additive
    `dest`) and TC-B3x (`container`, both markers).
  - An embedded-block `container` is held to the dest allowlist, so `../x` is
    refused and nothing is written outside the repo (TC-B3w).
  - Both `schema_version` messages are escaped: TC-B3t (source) and TC-B3v
    (installed).
  - A digest is never echoed (TC-B3o).
  - Nothing is written until every listed file passes (TC-B3m).
- g- round 1 fix: the printable-ASCII check moved from the rules-bundle step into the
  load-time validator, which now covers every strategy. The step's own copy could no
  longer be reached, so it was removed. `t/cwf-apply-artefacts.t` passes (68 tests),
  and so do the install suites. `cwf-manage validate` is OK, with the hash refreshed.
- g- round 2 fix (the owner chose to fix now): `container` was never validated, a
  gap older than this task. It is now checked with `source` and `dest`, and the
  markers are checked as printable. `t/cwf-apply-artefacts.t` passes (70 tests).

## Test Failures
None.

## Coverage Report
Every FR2/D4 refusal cause has its own case (TC-B3a–l), each asserting exit code, message
and an unchanged `.cwf-rules`. Every base-path outcome and warning token is covered
(TC-G1–G5).

## Review: testing-exec

Run key: `2f9e303d56e1-1795185979`

### Security Review

**State**: no findings

Summary: the embedded-block container is now held to the write allowlist and the printable check at manifest load, and both markers are checked as printable, so every manifest field that reaches a path or a message is validated before any step runs

### Best-Practice Review

**State**: no findings

Summary: the embedded-block container is now held to the dest allowlist and markers to printable ASCII at manifest load, and both new tests try refused and control-byte values, checking exit code, escaped output and that nothing is written

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The fix passes the full suite, and its new tests fail against the pre-fix code. The
owner's `SKILL.md` edit is in place, and `cwf-manage validate` is OK.

## Lessons Learned
Captured in `j-retrospective.md` § Key Learnings.

## Review: Owner Choice (Waived)

**State**: waived

round-2 container/marker fix was reviewed in round 3 with no findings from security or best-practice

```text
round 2f9e303d56e1-1795185979 digest-of-round ff0b9f44c04d
digest 61c34635e148
```
