# Stop the test suite leaving temp files - Plan
**Task**: 346 (bugfix)

## Task Reference
- **Tracker ID**: internal-346
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/346-stop-the-test-suite-leaving-temp-files
- **Baseline Commit**: 5787d49e5ec6c9c9db460d063bb510d6f41eab23
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Stop the test suite leaving temp files

**Why (intent):** `/tmp` is commonly a tmpfs, held in memory. Each run of the suite leaves
about 200 scratch directories and 320 other entries there, and nothing removes them until a
reboot: tens of thousands of directories over a month of active development.
**Explicit request:** "the test suite leaves temp files behind […] make a quick bugfix task to address that"
**Useful?** Worth having: without it a developer clears the temp area by hand, and first
has to tell test leftovers from live scratch.
- "the test suite leaves temp files behind […] make a quick bugfix task to address that": the
  alternative is a clean-up command run now and then, which has to guess what is safe to
  delete; a test process knows what it made.
**Existing code touched:** `t/lib/CWFTest/Fixtures.pm`, and any test that relies on what it changes.

## Success Criteria
- [x] A full run of the suite leaves the temp area with the entries it had before
- [x] The suite's results are unchanged: the same tests run and pass
- [x] A test that starts leaving files is either cleaned up after or fails

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.1 h · c Design: 0.2 h · d Implementation plan: 0.1 h
- e Testing plan: 0.1 h · f Implementation: 0.2 h · g Testing: 0.1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.1 h · **Total**: 1.0 h
**Complexity**: Low
**Dependencies**: none

## Major Milestones
1. **Leakers known**: each leftover traced to the test file that made it (done while planning)
2. **Fix in place**: a full run leaves nothing
3. **Kept that way**: a test covers it

## Risk Assessment
### High Priority Risks
- **Deleting something live**: the leftovers sit beside real scratch, including review reports.
  - **Mitigation**: a test process may remove only what is named after a directory it made itself.

### Medium Priority Risks
- **A test depends on where its temp files go**: moving them could change a result.
  - **Mitigation**: compare the full suite before and after.

## Dependencies
- None.

## Constraints
- Core Perl modules only.
- No change to shipped code: the scratch path stays independent of `$TMPDIR` (`tmp-paths.md`).
- A killed test process cannot clean up; that stays a known limit.

## Open Decisions
- Is the cleaning done once for every test, or in each test that leaks?
- How does a test process tell its own leftovers from another's?

## Decomposition Check
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no
- [ ] **Risk**: no
- [ ] **Independence**: no

No signals: one task.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The three criteria are met: nothing is left, the same tests pass, and a test that leaves something behind fails.

## Lessons Learned
One directory listing before and after a run was enough to name each file that left something.
