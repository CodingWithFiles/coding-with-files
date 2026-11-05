# Shared review rounds for every reviewed phase - Testing Execution
**Task**: 302.6 (feature)

## Task Reference
- **Tracker ID**: internal-302.6
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: feature/302.6-shared-review-rounds-for-every-reviewed-phase
- **Template Version**: 2.2
- **Review Anchor**: 706669d01c66d89c6ffc4635cff5fed4488d79a2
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
`prove -rQ t/` at `706669d` (the f- checkpoint): 164 files, 3441 tests, PASS.
`cwf-manage validate`: OK (275 unmigrated v2.1 trees reported, not a violation).

| Test ID | Test Case | Where | Status | Notes |
|---------|-----------|-------|--------|-------|
| TC-1 | a round leaves a verifying record | `t/v22-rounds.t` (producer then preserve, per family) | PASS | |
| TC-2 | reviewed end kept until the sweep | `t/v22-rounds.t`, `t/task-state.t` | PASS | |
| TC-3 | a fix round sees its previous round | `t/v22-rounds.t` (previous_round, classify_report, producer lines) | PASS | |
| TC-4 | an edit after the round blocks closure | `t/v22-rounds.t` (closure per letter) | PASS | |
| TC-5 | every finding resolved before closure | `t/v22-rounds.t` (flags, owner, control in all five phases) | PASS | |
| TC-6 | the round limit | `t/round-limit.t` | PASS | |
| TC-7 | v2.1 tasks unchanged | v2.1 suites unchanged; `t/v22-rounds.t` v2.1 block; FR7 replay identical to HEAD (f-) | PASS | |
| TC-8 | every reviewed phase runs the same steps | `t/v22-rounds.t` (skills, agents, control) | PASS | |
| TC-9 | archive ref removed | `i-` | not run | i- |
| TC-10 | format v2.2 | `t/taskpath.t`, `t/template-copier-collision.t`, `t/phase-set-history.t`, `t/v22-rounds.t` | PASS | |
| TC-11 | the migration | `t/migrate-v21-to-v22.t` | PASS | |
| TC-12 | dry run over this repository | scratch clone at `706669d` | PASS, with a finding | below |
| TC-13 | deprecation notice | stderr-strip assertions (status walk, record helpers, capture hook, validate) | PASS | |

**TC-12** (scratch clone, removed afterwards; nothing in the working repository changed):
- Report mode: exit 0 in 60 s; 275 v2.1 trees reported, the v2.0 trees `not v2.1 (2.0)`.
- `--write`: exit 0 in 63 s; 197 trees written, 78 not written (open items).
- Judgement items: 202, all `the v2.1 closure gate refuses`: `round-end-unusable` 135,
  `evidence-free` 43, `disposition-unverified` 15, `undecidable-heading` 6,
  `post-round-change` 3. No header-less, unclassifiable or owner-record items.

### Non-Functional Tests
- **NFR1**: the producer's v2.2 steps are a verified-record read per lens; the round-2
  `t/v22-rounds.t` run (both families, two rounds each, producer and preserve) takes 18 s
  for its whole subtest set; this phase's own producer run over this repository took
  608 ms. The added time is within seconds.
- **NFR2/NFR4/NFR5**: asserted per class in TC-6, TC-10, TC-11.
- **NFR3**: checked at review (ten f- rounds; dispositions in f-).

## Test Failures

None failing. **TC-12 finding, for the owner**: 78 of this repository's 275 trees cannot
be migrated as built. Each holds a Finished phase that today's v2.1 closure gate refuses
(mostly `round-end-unusable` and `evidence-free`: phases closed before Tasks 274/302.4
introduced those records). The migration's only route for a closure item is "resolve it
under v2.1, or --exclude"; a reason does not resolve it. For Task 303 this means either
excluding 78 trees or deciding that a closure refusal on a phase already committed
Finished is resolvable by a reason. Reproduce: `.cwf/scripts/migrations/migrate-v2.1-to-v2.2`
in a clone, then read `implementation-guide/.migrations/v2.2/*.md`.

## Coverage Report

Every AC1–AC4 case maps to a passing test (f- Step 12); AC3's dry run is TC-12 above;
AC5 (TC-9) is `i-`'s.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**


## Review: testing-exec

Run key: `fdde77668e77-1791911533`

### Security Review

**State**: no findings

no findings: testing-exec changes only task workflow docs; no code, commands, env handling or injection-shaped text

### Best-Practice Review

**State**: no findings

no findings: the test results cite real prove, validate and dry-run evidence

## Actual Results
All planned tests pass; one review round, no findings.

## Lessons Learned
None new.
