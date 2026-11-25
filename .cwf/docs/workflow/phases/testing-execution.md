# Testing Execution

> Part of the [Phases](../phases.md) reference.

**File**: `g-testing-exec.md`

**Purpose**: Execute the test plan, record test results, and document failures with reproduction steps.

**Focus on**:
- Executing test cases from testing plan file (e-testing-plan.md) sequentially
- Setting up test environment as specified
- Recording PASS/FAIL status for each test case
- Documenting test failures with reproduction steps
- Measuring and recording test coverage
- Executing non-functional tests (performance, security, etc.)

**Avoid**:
- Changing the test plan (update testing plan file if needed)
- Skipping test cases without documentation
- Marking tests as passing when they fail
- Moving to rollout before all tests pass

**Key Questions**:
- What tests from the plan have been executed?
- What were the actual test results (PASS/FAIL)?
- Were any test failures encountered? What are the reproduction steps?
- What is the test coverage achieved?
- What remains to be tested?

**Structure**: Defined in workflow file template (`.cwf/templates/pool/`).

**Size against plan**: run `.cwf/scripts/command-helpers/cwf-exec-size --task-num=<num>`
before this phase's review round and paste its block under `### Size against plan`. It
compares f-'s production edit-lines, counted as the review cap counts them, with d-'s
`**Expected size**`. The outcome is `over` when measured exceeds 1.5 × expected; the
factor is provisional, set from one data point, and later retrospectives revisit it.
For `over`, replace the reason slot with one line: `bought:` and what the excess bought,
or `estimate:` and why the estimate was wrong. Neither outcome blocks the phase.

**Checkpoint Commit**: See `.cwf/docs/skills/checkpoint-commit.md`. Stage: `g-testing-exec.md`

**Transition Triggers**:
- **Primary → Rollout**: All tests pass, coverage targets met
- **Alternative → Implementation Execution**: Test failures require bug fixes
- **Alternative → Testing Planning**: Test plan proves insufficient
- **Alternative → Design**: Tests reveal fundamental design flaws
- **Blocked**: Test environment issues prevent execution
