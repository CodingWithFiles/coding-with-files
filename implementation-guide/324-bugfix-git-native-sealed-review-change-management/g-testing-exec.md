# Git-native sealed review change management - Testing Execution
**Task**: 324 (bugfix)

## Task Reference
- **Tracker ID**: internal-324
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/324-git-native-sealed-review-change-management
- **Template Version**: 2.2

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
| Test ID | Where | Status | Notes |
|---------|-------|--------|-------|
| TC-1–6 | `t/seal.t` (pure) | PASS | |
| TC-7–14 | `t/seal.t` (git) | PASS | TC-11 signs with an ssh test key |
| TC-15 | `t/seal-closure.t` | PARTIAL | A re-run after the seal landed returns that seal (robustness-6); regeneration from captures and the tampered-round refusal have no case |
| TC-16 | `t/seal-closure.t` | PASS | |
| TC-17 | — | NOT RUN | No case; the mechanism it relies on (a later baseline leaves the old seals off the walk) is TC-18's |
| TC-18 | `t/seal-closure.t` | PASS | Added at g-: only the Baseline line changes; the cause is asserted |
| TC-19–22 | `t/seal.t`, `t/seal-closure.t` | PASS | |
| TC-23, 24, 26 | `t/seal.t` | PASS | |
| TC-25 | `t/seal-closure.t` | PASS | Added at g-: the committed file is under the new exclusion; the cause is asserted |
| TC-27 | `t/seal.t`, `t/seal-closure.t` | PASS (amended) | Untracked work below the top level now refuses (owner decision, f- round 1); e- still says it does not. Squash refusal case added at g- |
| TC-28–32 | `t/seal.t`, `t/seal-closure.t` | PASS | |
| TC-33 | `t/seal-closure.t` | PASS | Added at g- |
| TC-34, 35 | `t/seal-closure.t` | PASS | |
| TC-36 | `t/trust-files.t`, `t/cwf-claude-settings-merge.t` | PASS | Neither half had a case; both added at g- |
| TC-37 | `t/security-review-changeset.t` (TC-CAP1–4) | PASS | |

### Non-Functional Tests
- **NFR2**: the refusal cases assert a cause and a route (`t/seal.t` closure and waive; `t/seal-closure.t` TC-20, TC-30).
- **NFR3**: code since the Baseline (`.cwf/lib`, `.cwf/scripts`): 900 added, 4,688 deleted, net 3,788 deleted. ≥2,000 net met; ≤300 added not met (f- deviation).
- **NFR4**: TC-9, 11, 13, 33 pass. **NFR5**: TC-30, 34 pass.

### Acceptance checks
- **FR7b sandbox**: `touch ~/.gitconfig` → `Read-only file system`. No allowed-signers file is configured (signing is off here), so that half was not run.
- **FR7e docs**: `.cwf/docs/skills/security-review.md` § "Residual risks, stated plainly" states the default-level convention, the in-repo code risk with the plain-git pre-waive commands, review seals signed in the agent's session, and the environment bound.
- **FR10**: at j-, once the checkpoints branch exists.
- **FR11**: retired terms remain only in the kept v2.1 and migration readers (TaskState anchor, marker and review-anchor readers, `cwf-history-scrub`, producer anchor steps, ReportPreserve's v2.1 label, `checkpoint-commit.md`'s pre-seal description). One stale use is in a skill: the `cwf-testing-exec` gotcha says "the anchor knows it"; `.claude/skills` is outside the sandbox, so it goes to the owner.
- **This task's closure**: f- closed through the owner's waiver seals (58b7c4f9, a1cc0d82), the live FR5/FR8 run.

### Fixes made at g-
- Dead code slice D's sub search missed: the refusal constants with no reader (`REFUSAL_EVIDENCE_FREE` … `REFUSAL_LIMIT_NEEDS_OWNER`, eleven), `%REFUSE_VOCABULARY` and `$_refuse_on_states_cache`; the `refuse-on-states` test (TC-47, which passed only because its round had an unflagged finding) and its helpers in `t/closure-gate.t`.
- Stale text: `TrustFiles.pm`'s transcript reason, `IO.pm`'s `OwnerDialog` mention, `plan-round-resolve`'s `refuse-on-states` comment.
- `t/closure-gate.t`: a redeclared `$why` warning; unused `$CHECKPOINT`, `$SENTINEL_REASON`.
- Round 1 (`a1cc0d82f7d3-1797418957`): security and privacy clean; best-practice 2 findings, both applied — TaskState's stale taxonomy comment, and TC-25/TC-18 made to fail when their property breaks.
- Round 2 (`1dae3f05c388-1797419414`): security and privacy clean; best-practice 1 finding, applied — TC-25/TC-27 match the code path in the cause, since the committed `.gitignore` alone also refuses.
- Round 3 (`95d7301ae76e-1797419503`): all three lenses clean.

### Size against plan
- **Expected size**: 4500 (d-)
- **Measured size**: 7208 production edit-lines (f-, f184354..0bc26ff)
- **Outcome**: over
- **Reason**: bought: three fix rounds on slice A, then slice D's deletions. The measured range starts at a recorded anchor v2.2 no longer writes (the `--measure` deviation in f-).

## Test Failures
None.

## Coverage Report
Branch list per e-: every case above except TC-17 and part of TC-15.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
`prove -rQ -j16 t/`: 190 files, 3,863 tests, all pass; `cwf-manage validate` clean.

## Lessons Learned
A grep for the names of removed rules catches dead code that a search for unused subs misses.
