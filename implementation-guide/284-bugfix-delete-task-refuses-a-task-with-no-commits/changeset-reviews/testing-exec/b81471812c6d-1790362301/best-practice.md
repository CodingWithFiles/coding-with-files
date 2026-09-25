<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 284
     Review anchor: b81471812c6d401c7f9427aed5d67afdff6b19ae   Run key: b81471812c6d-1790362301
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 (no red for review-found regressions): applied — the record now states they were reproduced by reviewers against uncommitted intermediate code, not by these tests.
- 2 (records disagree on the tip cross-check's coverage): applied — g records the correction to f's round-4 claim; the check stays untested.
- 3 (NFR1 asserted, not measured): applied — measured, 0.010 s on this repository.

I found three divergences. All are advisory. The changeset is one new file, `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/g-testing-exec.md` (`j-retrospective.md` was left out as a derived stub). No source code changed in this window.

**Sources used.** The source list has five directories. Only the testing guidance applies to a test-results record:
- `/home/matt/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md` (PBP 229, 232–234)
- `/home/matt/analysis/golang-best-practice/best-practice-analysis/testing-requirements.md` (its language-neutral coverage and requirements-driven sections)
- `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/workflow-patterns-implementation.md` (the fix-plus-test pattern)

The postgres directory, the Go-specific material and the claude-code explainers don't bear on this record. I listed them all; none was unreadable.

**Consistent with the sources:**
- The Red-first section records TC-1 and TC-2 failing against the unfixed helper. That meets PBP 234.
- Refusal cases outnumber the happy path and each checks that state is left intact (PBP 232, 233).
- Each acceptance criterion and NFR maps to named cases (the Go doc's requirements-driven testing).
- Reusing the full-suite run from the implementation checkpoint is sound, because only workflow docs changed in this window.
- No coverage tool is used. PBP suggests Devel::Cover, but it is not a core module, and the project allows core modules only. That is a project constraint, not a divergence.

**Findings:**

1. **Red evidence exists only for the originally reported bug, not for the regressions found in review.** TC-14, TC-17 and TC-19 guard fail-opens that the security reviewer reproduced against earlier code (`f-implementation-exec.md` rounds 1–3). PBP 234 says to write a test that fails before fixing each reproduced bug. PBP 232 adds that "a test that passes before you write the fix is testing the wrong thing." The Red-first section of `g-testing-exec.md` only covers TC-1 and TC-2, so nothing shows these three regression tests fail when their fix is taken out. Either record that red, or say it was never checked.

2. **The testing record contradicts the implementation record about coverage.** `f-implementation-exec.md` round 4 says the post-round edits are "hardening, each covered by a test". `g-testing-exec.md` § Coverage Report says the tip-tree cross-check (added in round 4) is "Not exercised by a case". The cross-check is a fail-closed guard on the only path that allows a delete. PBP 232 says most faults live on error paths, and the Go doc's meaningful-coverage list includes security-critical code. So this untested guard matters, and the two records need reconciling. Either add a case that forces the history walk and the trunk tip to disagree, or correct the round-4 claim. The same applies, less seriously, to `capture_git` returning -1/-2 (fork failure, signal), which also has no test.

3. **NFR1 is listed as a non-functional test but was not tested.** The Performance line rests on the design doc's roughly 0.01 s estimate and adds two `rev-parse` calls without measuring anything. Go testing-requirements § "Requirements-Driven Testing Approach" asks for a test that checks each requirement. Either measure it or mark NFR1 as not verified at this phase. This is minor.

```cwf-review
state: findings
summary: the testing record claims red only for the original bug, not for the review-reproduced fail-open regressions; it says the round-4 tip cross-check is untested while the implementation record claims every hardening edit has a test; performance NFR asserted, not measured
```