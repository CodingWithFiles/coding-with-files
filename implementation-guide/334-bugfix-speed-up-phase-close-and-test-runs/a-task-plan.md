# Speed up phase close and test runs - Plan
**Task**: 334 (bugfix)

## Task Reference
- **Tracker ID**: internal-334
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/334-speed-up-phase-close-and-test-runs
- **Baseline Commit**: 09afcf2e766a36cddeda992b195934c5ea23221b
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Make closing a phase, `cwf-manage validate` and the test suite finish much sooner, with every
check they make today still made.

**Why (intent):** every phase of every task waits on these. A close takes 84 to 96 s and most
of that is git calls whose answer was already known: in the trace saved from Task 333, 9,581
calls hold only 1,571 different ones.
**Explicit request:** "Closing a phase takes about 90 seconds, mostly repeated git calls";
"this might also involve speeding up our CI / validation tests"
**Useful?** Without it, a bugfix task of eight phases spends about 12 minutes waiting for
closes, plus about 2 minutes for each full suite run (Task 333 had five).
- "Closing a phase takes about 90 seconds, mostly repeated git calls": the cost recurs in
  every task and grows with the number of tasks in the repository, since `validate` reads them all.
- "this might also involve speeding up our CI / validation tests": the repository has no CI
  configuration, so this is read as the test suite (`prove`) and `cwf-manage validate`. The
  alternative is to leave three open backlog entries on test time as they are.

**Existing code touched:** the shared git helpers and the history and seal checks under
`.cwf/lib/CWF/`, `.cwf/scripts/cwf-manage`, and the slowest files under `t/`.

## Success Criteria
Measured on this machine, before and after, with nothing else running; the "before" figures
are recorded in b-.
- [ ] Closing a phase takes at most a third of the time it takes now
- [ ] `cwf-manage validate` takes at most a third of the time it takes now
- [ ] The full test suite, run in parallel, takes at most half the time it takes now
- [ ] `validate` prints the same lines and exit status as before on the same tree, for a clean
      tree and for trees with a violation of each kind
- [ ] No test case is lost: every subtest that runs today still runs and passes

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks; based on Task 333's measured 2.2 h):
- a Planning: 0.1 h · b Requirements: 0.3 h · c Design: 0.4 h · d Implementation plan: 0.3 h
- e Testing plan: 0.1 h · f Implementation: 1.0 h · g Testing: 0.3 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.1 h · **Total**: 2.6 h

**Complexity**: Medium
**Dependencies**: none outside the repository

## Major Milestones
1. **Baseline**: the time of a close, of each part of `validate` and of each test file is known
2. **Repeated work gone**: one run no longer asks git the same question again and again
3. **Suite balanced**: no single test file decides how long the parallel run takes
4. **Proof**: same output, same tests, new timings recorded

## Risk Assessment
### High Priority Risks
- **A remembered answer goes stale**: a gate that reuses an answer from before a commit, a
  checkout or a change of directory could let a phase close that should be refused.
  - **Mitigation**: remember only what cannot change within a run, or tie it to the exact
    commit it describes; test each gate across a commit made inside one process.

### Medium Priority Risks
- **A split test file loses cases**: moving subtests can drop one, or drop set-up it relied on.
  - **Mitigation**: compare the list of subtest names before and after.
- **Hidden shared state between tests**: more files running at once can expose tests that
  share a path or the real repository.
  - **Mitigation**: repeat the parallel run several times; fix the sharing, not the symptom.
- **Noisy timings**: Task 333 first read noise as a 5 s slowdown.
  - **Mitigation**: alternate old and new code, and measure with nothing else running.

## Dependencies
- None external. The saved trace and timing scripts from Task 333 are in scratch.

## Constraints
- Core Perl modules only, and the oldest git CwF supports
- No check is skipped, sampled or made optional to save time
- The files involved are hash-tracked, so each edit refreshes its hash in the same commit

## Open Decisions
- Where should an answer be remembered: in the shared git helper, or by each caller that repeats?
- Which answers are safe to remember for a whole run, and which only for one commit?
- Is one git process answering many questions worth it for the per-commit reads, once the
  repeats are gone?
- Does the close need everything `validate` does, given that nothing may be skipped, or can
  the independent parts run at the same time?
- How should the slowest test files be made shorter: split, cheaper set-up, or both?
- Should `prove -j` become the documented way to run the suite?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: no, a few hours
- [ ] **People**: no
- [ ] **Complexity**: no, two concerns: repeated git calls, and slow test files
- [ ] **Risk**: no; the one high risk is covered by tests
- [x] **Independence**: yes, the test files could be split separately

One signal, so no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All five criteria are met: a close takes 0.22 of the old time, `validate` 0.20 and the suite 0.41, with the
same output and no test lost. b- added a CPU target for the suite, 0.75; it came to 0.80 and the owner
accepted that.

## Lessons Learned
The risk ranked highest, a kept answer going stale, shaped the design; no such defect was found. What
review did find was its neighbour: a failed git call read as an answer.
