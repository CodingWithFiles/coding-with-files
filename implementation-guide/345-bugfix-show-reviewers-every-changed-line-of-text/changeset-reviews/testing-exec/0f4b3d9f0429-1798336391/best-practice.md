<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 345
     Window start: 0f4b3d9f0429287789be315377385ae44d3ac2a0   Run key: 0f4b3d9f0429-1798336391
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: declined — minor; real, but the behaviour tested is the same and the fix opens another round; remains: TC-345-19 writes its waiver and reads the end tree by hand where two test helpers would do (Simple)
- step-back: no — the finding is about the case restored in this round, not about a fix that keeps breaking; reversal: none

# Best-practice review: task 345, testing-exec changeset (second round)

## What I checked

**Prior round.** I read its best-practice report whole; its marker names this lens. Its one finding was that TC-345-16c repeated two helpers from its own file. That is fixed: the case now uses `commit_bytes` and `source_artefact`. The property under test, a marked line shown as text from a subdirectory, is still asserted. `source_artefact` returns the disposition text on a miss, so a failure still shows its cause.

**Sources read**
- `~/analysis/perl-best-practices/best-practice-analysis/`: testing-debugging, modules, regular-expressions, variables, subroutines, documentation, naming-conventions, error-handling, code-layout.
- `~/analysis/software-design-best-practice/best-practice-analysis/`: existing-systems, simplicity, validation, abstraction.
- `~/analysis/agentic-saas-platform-go-postgres-bulma-llm-best-practice/best-practice-analysis/`: testing-conventions, pitfalls.
- Searched, not read whole: `~/analysis/claude-code-best-practice/best-practice-analysis/coding-best-practices.md`, which has nothing on test structure.
- Not opened: the claude-code explainers, the golang, postgres, requirements and product-development sets, and the remaining files of the sets above. I listed the four sets but not the explainers directory. This diff is two Perl test files, so I judged them not applicable. No read failed.

**TC-345-19 (new, `./t/security-review-changeset.t`, lines 3940-3971).** I read it against the helper's code and did not run it.
- It tests an error path and asserts the specific decline (perl testing-debugging.md, 232).
- It has a control. The same repository and arguments take the credit first, and only the `git --numstat` failure differs in the second run. This meets "Watch Every New Guard Fail" in testing-conventions.md.
- `probe-failed` can also come from the end probe, but that uses `cat-file`, which the stub leaves alone. The stub matches only `--numstat` calls that name the waived end. The assertion therefore covers the measurement step.
- `$ENV{PATH}` is localised and set in one statement (variables.md, 53 and 54).
- The comments give reasons that are not visible in the code: why rollout, why a feature task, and why each phase file must exist (documentation.md, 95).

## Findings

1. **The new credit test hand-writes what two existing test helpers do**

   Location: `./t/security-review-changeset.t`, TC-345-19, lines 3942, 3956-3957 and 3959.

   - **Waiver record:** the test loads `CWF::TaskState` and calls `code_review_disposition_set` twice, for a halt and then a waiver. `CWFTest::Fixtures::sealed_disposition($path, $kind, %opt)` (`./t/lib/CWFTest/Fixtures.pm`, line 563) loads the module, calls the same setter and supplies a reason. Its header says tests other than those about tampering or an absent digest use it.
   - **The halt is not needed:** the setter checks transitions only when a record already exists, so a waiver can be written first. `t/task-state.t` does this in several places.
   - **End tree:** line 3959 extracts the end with its own regex. `end_of($stdout)` (line 3649, same file) does this with an anchored pattern.

   Sources: `~/analysis/perl-best-practices/best-practice-analysis/modules.md` (220, duplicated code belongs in a subroutine) and `~/analysis/software-design-best-practice/best-practice-analysis/existing-systems.md` ("Match the Existing Pattern Unless a Requirement Rules It Out").

   Suggested change: replace the `require` and both setter calls with `CWFTest::Fixtures::sealed_disposition($exec, 'waived', window => $w)`, and use `my $tip = end_of($first)`. This removes two lines. It loses the halt-then-waive order an owner's waiver normally follows, which this case does not assert. The behaviour tested is unchanged, so this alone does not justify another round.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the new test for a declined over-cap credit writes its waiver record and extracts the end tree by hand, though two existing test helpers already do both; the test itself is sound, with a control and a specific assertion, and the earlier round's finding is fixed
```