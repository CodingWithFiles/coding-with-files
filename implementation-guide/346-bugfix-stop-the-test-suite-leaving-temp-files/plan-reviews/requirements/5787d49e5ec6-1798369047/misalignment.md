<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 346
     Window start: 5787d49e5ec6c9c9db460d063bb510d6f41eab23   Run key: 5787d49e5ec6-1798369047
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; the checkout's own scratch directory is never cleaned by a test, and the open backlog task is named (Correct)
- misalignment-2: applied — minor; clean-up code that the change makes redundant is removed (Simple)

I read the requirements plan against the alignment set, `t/lib/CWFTest/Fixtures.pm`, the tests' existing clean-up code and `BACKLOG.md`.

**Degradation:** the alignment set reports `defects: 1` (`central-template-pool`, `applies-when-truncated`) and `dropped: 0`. That entry covers template and phase-set changes, which this plan does not make, so nothing was lost here.

**What aligns**
- **`.cwf/docs/conventions/tmp-paths.md`:** it applies. The plan names the scratch base correctly, and its constraint that the base stays independent of `$TMPDIR` matches the "Sandbox alignment" section. "Temp area" is a new term, but it is defined where it is used and does not clash with "scratch base" or "scratch parent".
- **`.cwf/docs/conventions/standing-requirements.md`:** it applies. The trade-off is stated in its terms. I did not compare the standing block word for word with its source.
- **Shared module:** every `t/*.t` file mentions `CWFTest::Fixtures`, so FR1's "a test file under `t/`" can be met in one existing place. The task plan already names that file.

## Findings

1. **Overlap with an open backlog task is not stated, and it covers the one place where FR1 is risky**

   Where: FR1 and Constraints. `BACKLOG.md:3672`, "Test isolation guard: a test must not be able to write into the live scratch dir" (High), covers tests that write into the CwF checkout's own scratch parent, which is also under `/tmp/claude-<euid>`. FR1 asks for everything a test or its child programs made in the temp area to be removed, so read literally it includes files made in that live parent. The existing helper refuses that case: `scratch_leaf` (`t/lib/CWFTest/Fixtures.pm:132-138`) dies for the checkout itself, because its parent holds live review markers, the ledger and capture records. AC1 compares "names" without giving a depth, so a top-level comparison would not show a file added inside that parent.

   Fix: add one constraint. The checkout's own scratch parent is never cleaned by a test process, and preventing writes there belongs to that backlog task. Say in AC1 what depth is compared. If the owner wants both done here, that is a scope decision for them.

   Grade: Correct, minor

2. **Existing clean-up code is not acknowledged, so a second mechanism could be added beside it**

   Where: FR1 and Constraints. The suite already removes scratch it made, in at least two ways. `scratch_leaf` records each parent and an `END` block removes them (`Fixtures.pm:130-144`). `t/best-practice-resolve.t:41-53` has its own `END` block that unlinks reported `.out` files and their directories. Neither this plan nor the task plan mentions them; the task plan only names `Fixtures.pm` as a file to change. A general clean-up that meets FR1 would repeat both.

   Fix: add a constraint that the change extends the existing `Fixtures.pm` clean-up, and that per-test clean-up it makes redundant is removed. The design can decide how.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: the plan does not mention the open backlog task on tests writing into the live scratch directory, nor the scratch clean-up the shared test fixtures already do, so it risks unclear scope and a duplicate mechanism
```