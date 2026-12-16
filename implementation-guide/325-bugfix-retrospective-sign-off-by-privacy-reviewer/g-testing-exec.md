# Retrospective sign-off by privacy reviewer - Testing Execution
**Task**: 325 (bugfix)

## Task Reference
- **Tracker ID**: internal-325
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/325-retrospective-sign-off-by-privacy-reviewer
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

## Round-3 fixes carried from f-
f- closed at its round limit (agent close); its round-3 fixes are made here, so this
phase's round reviews them:
- the mode rule is strict again: a bookkeeping path offends unless its new mode is
  `100644` or it is deleted;
- one `_is_bookkeeping` predicate serves `bookkeeping_offenders` and closure's j route;
- tests: a pre-existing symlink retargeted in the range, a file under a `CHANGELOG.md`
  directory routed to revert, and `work_specs`'s refusal.

## Review round 1 (`1164f5aabc0f-1797429290`)
Security and privacy clean. Best-practice found three minor issues, all applied:
- `List::Util::any` for the two yes/no tests;
- one `_book_names` list builds both the bookkeeping pathspecs and `_is_bookkeeping`'s
  exact match;
- the CHANGELOG-directory test anchors on the full route.

## Review round 2 (`533396a69c14-1797429553`)
Security and privacy clean. Best-practice found one minor issue, declined: a `require
CWF::Versioning` in `chain_specs` that it called redundant. `bookkeeping_offenders`
relies on it to load the module it calls next.

## Review round 3 (`fa92bcb46583-1797429737`), at the round limit
The owner's skill patch (Step 9a, a pointer) was committed here: it is not
bookkeeping, so j- could not carry it. Security and privacy clean. Best-practice found
two minor issues, both applied by a second owner patch, by the owner's choice, and
the owner's waiver covers it:
- Steps 9 and 9a no longer restate what the j checkpoint stages; Step 9 says the round
  commits the version bump;
- the Success Criteria gain a line for the privacy round.

## Test Results

### Functional Tests
All in `t/retrospective-round.t` unless named.

| Test ID | Test Case | Status | Notes |
|---------|-----------|--------|-------|
| TC-1 | Lens set: j family, `['Privacy']` either side of 318; another lens fails a j seal; a task-1 f round recording Privacy passes | PASS | |
| TC-2 | The j window holds CHANGELOG, j-, the config; no code | PASS | real producer |
| TC-3 | Every offender and clean case in e-, plus symlink, executable, new symlink, directory masquerade, retargeted symlink; unreadable range dies; a failing j seal fails only itself | PASS | `differs_beyond_version` subtest: duplicate key last-wins pinned |
| TC-4 | Round rules through j as f/g (missing lens, error, report absent) | PASS | j seals go through the same `_round_problem`; t/seal-closure.t covers the fixtures |
| TC-5 | Post-seal after a j review seal and a j waiver, both gates; no j seal refuses at both; refusal names § Privacy round first, the anchor exists | PASS | three doc entry points read and lead to the round |
| TC-6 | j findings route to the owner and hold the squash; the agent cannot flag j | PASS | stricter than planned (recorder refuses `--phase=j`) |
| TC-7 | At the limit: `applied` → control and closure both close; `raised` → same owner text and the waiver line; below → `fix`; a newer failing round does not close the tip | PASS | live too: f- closed this way |
| TC-8 | Docs name j's window, the bookkeeping rule, the owner route, the limit decision; `cwf-manage validate` OK | PASS | |
| AC3 | This task's own j- runs the privacy round | Pending | j-, after the skill patch |

### Non-Functional Tests
- **Size (NFR3, ≤150 net added production lines): FAIL.** Since the baseline,
  `.cwf/lib` and `.cwf/scripts` gain 220 lines and lose 31: 189 net. Docs: 80 added,
  23 deleted. Plan expected about 90; three review rounds added the mode check, the
  exact-name predicate, `work_specs`, the newest-round guard, the index check and the
  encoder-free comparison. Each closed a finding, none is speculative. For the owner
  at j-.
- **Reliability**: an unreadable j range fails that seal only (TC-3); every refusal
  names its route (TC-5, TC-7).
- **Security**: TC-3 and TC-5 fail closed; paths print escaped (`_show`/`printable`).
- **Validate on closed v2.2 tasks with no j rounds** (302.6–324): `cwf-manage validate`
  OK on this repo.

### Size against plan
- **Expected size**: 180 (d-)
- **Measured size**: -
- **Outcome**: no comparison: measurement failed: anchor missing

## Test Failures
NFR3 size, above. No functional failure.

## Coverage Report
Full suite `prove -rQ -j16 t/` after the round-3 fixes: 191 files, 3874 tests, PASS.
`cwf-manage validate`: OK.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All functional cases pass; full suite 191 files, 3874 tests. NFR3 failed. Three rounds; the second skill patch waived by the owner.

## Lessons Learned
Owner patches to `.claude/skills` belong before g-'s last round, or they need a waiver.
