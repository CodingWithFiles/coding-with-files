<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 281
     Review anchor: 1f10e9962edad99eef92ed75f611264368d82a1e   Run key: 1f10e9962eda-1790160025
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Scope.** The changeset has one in-scope file: the new `implementation-guide/281-bugfix-make-reviewer-reports-recoverable/g-testing-exec.md`. The other file, `j-retrospective.md`, was excluded as a derived stub. The change is a test-results record, with no code in it.

**Sources.** I listed all five source directories with Glob. I read in full the ones that bear on a test-results record for a Perl codebase:
- `/home/matt/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md` (PBP 229–241)
- `/home/matt/analysis/golang-best-practice/best-practice-analysis/testing-requirements.md` (general test philosophy only)
- `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/workflow-patterns-implementation.md`
- `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/coding-best-practices.md`

The postgres and Go-language-specific material has no bearing on this diff: there is no database and no Go. Every listed path could be read.

**What checks out:**
- The TC-1, TC-2 and TC-4 exemptions match what `e-testing-plan.md:17-18,112` names. TC-2 is a regression case, which is a legitimate exemption.
- Each case has a named test, and the error paths (tamper, untrusted, diverged, FIFO, symlink) are covered. That fits PBP 232/233 (test error paths and unlikely inputs).
- "No coverage tool" goes against PBP's `Devel::Cover` pointer, but it is forced by the project's core-modules-only constraint, so I don't count it as a finding.
- The TC-11 change is explicitly marked as owner-approved.

**Findings:**

1. **Five cases are recorded "by construction" where the plan requires a recorded fail-first.** These are TC-10, TC-11 (the oversize half), TC-12, TC-18 and TC-21 (g-testing-exec.md table rows). The plan requires fail-first to be recorded for TC-3 and TC-5…TC-21 (`e-testing-plan.md:112`), and its only exemptions are TC-1, TC-2 and TC-4. The stated reason is that these guard against the new mechanism misfiring, so pre-change code cannot fail them. That is plausible, but it amounts to five new, unplanned exemptions. They are not listed under "Changed in `f` by the review rounds, owner-approved", which lists only TC-11's append-failure half and the added cases. PBP 232/234 (`testing-debugging.md` § "Write test cases that fail") says a test that passes before the change does not show it targets the change. Either list these five as exemptions with their reasons alongside the owner-approved changes, or record how each was shown not to be vacuous (for example, a mutated build that makes it red).

2. **No fail-first status is recorded for the cases added in response to review.** These are: scalar-context cases, marker-failure removing the emptied record, the FIFO cases, the task-dir/tree swaps, the reaped scratch dir, TC-9b and `t/dirwalk.t`. Several of them fix defects that earlier rounds reported. The scalar-context branch and the marker-write failure were reported by the implementation-exec best-practice and robustness verdicts in the changeset context. PBP 234 (`testing-debugging.md` § "Add new test cases before you start debugging") matches the project gate: write a failing test that reproduces a reported bug, then fix it. These are the cases where fail-first evidence matters most, and the record gives only a bullet list with no red/exempt column. Add them to the table with their fail-first result.

**Other lenses (not tied to a best-practice source):**
- The AC2 paragraph ends "This phase's round is below", but nothing follows it. `Actual Results` is still a placeholder and Status is `Testing`. This is presumably to be filled in after this round.
- The NFR1 timing claim ("timings are unchanged") records no figures. The plan allows this, so I did not raise it as a finding.

```cwf-review
state: findings
summary: test record shows five planned fail-first cases as "by construction" without listing them as owner-accepted exemptions, and gives no fail-first result for the tests added to fix review-reported defects
```