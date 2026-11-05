# Route all file and process IO through CWF::IO - Testing Execution
**Task**: 303.1.2 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.2-route-all-file-and-process-io-through-cwfio
- **Template Version**: 2.2
- **Review Anchor**: 4453b31facd30d8a6d7cdc6d5526dd0f820c944b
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

Run at `4453b31f` (f- checkpoint). The environment matrix is set by the tests on their
child processes, so one run covers it. Baseline-first results are in f-, except the
three round-4 regression tests, run here against the pre-round-3 code (`0f7cd01b`): the
`t/active-hours.t` append/replace subtest (once its append moves mtime past a whole
second, as a live session's does), the `t/round-limit.t` ENOTDIR subtest and the
`t/validate-security.t` manifest-shape cases all FAIL there and PASS now.

### Functional Tests

| Test ID | Covered by | Status |
|---------|-----------|--------|
| TC-5 round trip (303.1) | `t/io.t`, `t/artefacthelpers.t` | PASS |
| TC-6 channels (303.1) | `t/io.t` init_script ×3 envs, pod_usage | PASS |
| TC-7 git (303.1) | `t/security-review-changeset.t`, planning-guard D3 non-ASCII root | PASS |
| TC-8 refusal before write (303.1) | `t/v22-rounds.t`, `t/migrate-v21-to-v22.t` (D10) | PASS |
| TC-9 gating hooks (303.1) | planning-guard D14, capture D14, bash-tool-check undecodable | PASS |
| TC-10 protections (303.1) | `t/io.t`, `t/artefacthelpers.t`, `t/apply-artefacts-read-failures.t` | PASS |
| TC-A prior-round summaries | `t/security-review-changeset.t` TC-A | PASS |
| TC-B deleted helpers | `git grep -w`: hits only ported subtest names (kept by AC5); `Common.pm` defines none of the three | PASS |
| TC-C spawn | `t/io.t` capture_cmd/run_quiet, `t/common.t` | PASS |
| TC-D reads | `t/io.t` reasons, `t/apply-artefacts-read-failures.t`, `t/validate-security.t` | PASS |
| TC-E shell paths | `t/shell-paths.t` ×5, `t/versionrouter.t`; no backtick/`qx`/`readpipe` outside rule-table regexes | PASS |
| TC-F init_script / hooks | `t/io.t`, the three hook tests | PASS |
| TC-G c- Validation cases | `t/io.t`, planning-guard D14, `t/alignment-resolve.t` A6, `t/tool-check-seed.t`, `t/cwf-claude-settings-merge.t` | PASS |
| TC-H stub classifier | `t/security-review-module.t` TC-H | PASS |
| TC-I 303.1.1 AC1 | `t/v22-rounds.t` | PASS |

The 22 files above: 854 tests, PASS.

### Non-Functional Tests
- **NFR1**: medians workflow-manager 13 ms (+9), context-manager 12 ms (+8),
  validate 7000 ms (+35). All under +50 ms.
- **Security / reliability**: `prove -j8 -rQ t/` PASS (167 files); `cwf-manage
  validate` OK.
- **Usability**: TC-D messages name the file and reason.

## Test Failures

None.

## Coverage Report

Every `CWF::IO` function and `$why` reason has a subtest in `t/io.t`.

## Review: testing-exec

Run key: `e78759380328-1792087727`

### Security Review

**State**: no findings

Summary: the testing-phase diff only changes a test's git-init failure message to show the decoded exit code (the spawn stays list-form with no shell) plus wf-file review metadata; it adds no injection, path or env risk and changes no production or hash-tracked file

### Best-Practice Review

**State**: no findings

Summary: the git-init failure message in the round-limit test now decodes the wait status to the real exit code with a right shift by 8, matching the Perl system-failure idiom; the other edits are review metadata only

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All PASS at `4453b31f`; round-4 regression tests shown to fail on `0f7cd01b`.

## Lessons Learned
The transcript test could not fail until its append crossed a whole second.
