# Exec phases refuse closure over unreviewed fixes - Testing Execution
**Task**: 302.4 (chore)

## Task Reference
- **Tracker ID**: internal-302.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.4-exec-phases-refuse-closure-over-unreviewed-fixes
- **Template Version**: 2.2
- **Review Anchor**: d1060d14183591f01ecaf5edfd3bcb6891e8d850
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready (fresh session after the owner ran `cwf-claude-settings-merge`: +1 grant, `cwf-record-finding-resolution`)
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

`prove -rQ t/`: 161 files, 3371 tests, PASS. `cwf-manage validate`: OK.

### Functional Tests

| Test ID | Covered in | Status | Notes |
|---------|------------|--------|-------|
| TC-4.1–4.8, 4.15, 4.20–4.24 | `closure-gate.t`, `security-review-changeset.t`, `cwf-record-*.t`, `workflow-manager-control.t`, `cwf-claude-settings-merge.t` (tagged by ID) | PASS | |
| TC-4.9 | `closure-gate.t` TC-4.1/4.4 subtest (real probe, both entry points) | PASS, deviation | Added here. See Test Failures. |
| TC-4.10 | same subtest: one more round clears it | PASS | Added here. |
| TC-4.11 | same subtest: partial round, then edit → exit 4 | PASS | Added here. |
| TC-4.12 | `closure-gate.t` "no run directory, no Run key", 275.1 TC-12 halt | PASS | |
| TC-4.13 | by composition: the over-cap exit 2 (`security-review-changeset.t`) and the halt refusing closure in every round shape (`closure-gate.t` 275.1 TC-12) | PASS | No end-to-end over-cap fix-round test: building one needs a >cap diff for a gate the halt already holds. |
| TC-4.14 | `closure-gate.t` TC-L5 D-E: failed, signalled, garbage, relative path | PASS | |
| TC-4.16, 4.17 | `closure-gate.t` TC-L5 D-I; `plan-mechanical-check.t` | PASS | |
| TC-4.18 | `closure-gate.t` TC-L5 D-J: all backlogged closes; entry removed refuses | PASS | Added here. |
| TC-4.19 | `closure-gate.t` "a launched lens not terminal refuses" | PASS | |
| TC-4.25 | `closure-gate.t` "a findings lens with no report refuses"; `security-review-changeset.t` TC-L4 report anchors | PASS | |
| TC-L1–L7 | tagged by ID in `common.t`, `artefacthelpers.t`, `report-preserve.t`, `task-state.t`, `latest-end.t`, `security-review-changeset.t`, `closure-gate.t`, `cwf-record-code-review-disposition.t`, `cwf-record-finding-resolution.t`, `plan-mechanical-check.t`, `workflow-manager-control.t` | PASS | `control`'s table fails on an unlisted combination. |
| Live `f-` | post-round edit → `cwf-set-status` exit 4 `post-round-change` → fix rounds → closed | PASS | Recorded in `f-`. |
| Live `g-` | this phase closes through finding resolution | See § Status | |

### Non-Functional Tests
- **Performance (NFR1)**: PASS by inspection. `closure_refusal` has one probe call site (`_probe_post_round`, `TaskState.pm` 2662). `finding_resolution_refusal` reads one `resolutions` file, and reads `BACKLOG.md` only when a `backlog` flag is present.
- **Security (NFR4)**: PASS. `--round` is refused with `--halt`, and the owner routes are unseeded (TC-4.21/4.22/4.24). The git location variables are pinned and scrubbed (TC-L5). A `raised` flag is sticky (TC-L6).
- **Usability (NFR2)**: PASS. TC-4.15: every class has a plain body with no jargon, and the probe-failure body says not to retry.
- **Reliability (NFR5)**: PASS. Every failure mode refuses or asks. Passing twins: TC-4.4, TC-4.10, TC-4.18.

**Owner-accepted residual (2026-10-11).** A raised flag can still be erased unseen, by `git rm -f` before any commit, or by a populated `.git` planted above the task dir. The owner accepted this: "on all reasonable grounds, has to be an accepted risk". It is documented in `.cwf/docs/skills/security-review.md` and at `known_to_git`.

## Test Failures

None failed. One deviation from the parent spec was found while adding TC-4.9.

- **TC-4.9 refuses with a different class when an earlier round exists.** Steps: round 1, then an edit, then round 2, then delete round 2's `round` file. The gate in `latest_end` skips the declined latest record and takes the tip from round 1. Content since round 1, including what round 2 reviewed, counts, so closure refuses as `post-round-change` (exit 4), not `round-end-unusable`. With no earlier round the class is `round-end-unusable`. It still fails closed: the fallback passes only if nothing changed since a verifiable round, and then that round covers everything. Test kept to the observed behaviour. No code change.
- **`cwf-record-finding-resolution` interpolation bug (live Step 8c).** Two refusal messages wrote `"$key's"`, which Perl reads as `$key::s`: compile warnings on every run, and the run key missing from the message. Fixed with `${key}`. The hash was refreshed and the mode restored to 0500. `t/cwf-record-finding-resolution.t` now asserts an empty stderr on success, which fails on the old code. The suite missed it because no test inspected the stderr of a successful run.

## Coverage Report

The parent's 25 cases and TC-L1–L7 are covered. Four of the eleven untagged parent cases (4.9, 4.10, 4.11, 4.18) had no end-to-end test and were added in `t/closure-gate.t` this phase. TC-4.13 is covered by composition only.


## Review: testing-exec

Run key: `a25a366c8404-1791740779`

### Security Review

**State**: no findings

Summary: the change fixes how the round key is printed in two error messages of the finding-resolution helper (the key is checked first and only ever printed), updates that helper's recorded hash to match the file, and makes the tests stop on a failed git unstage or file delete and say why

### Best-Practice Review

**State**: no findings

Summary: the run-key interpolation bug is fixed with braces and pinned by an empty-stderr test that fails on the old code; the git unstage step is now checked with correct system-status polarity and both unlink calls report their reason, resolving last round's findings

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All cases pass. Four end-to-end tests were added (TC-4.9, 4.10, 4.11, 4.18) and the helper's interpolation bug was fixed. The phase closed through finding resolution: round `85c96514e242-1791740627` had two `applied` flags, and fix round `a25a366c8404-1791740779` came back clean.

## Lessons Learned
Check stderr on a helper's successful runs. The live run surfaced a compile warning that the whole suite missed.
