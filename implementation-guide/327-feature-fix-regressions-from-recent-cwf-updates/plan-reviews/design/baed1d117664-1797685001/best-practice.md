<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: design   Task: 327
     Window start: baed1d11766402fcbaf47b3e6ad81cbcb7c981fd   Run key: baed1d117664-1797685001
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; as misalignment-2: `closing_subject($num, $stem)` and `closing_stem($num, $subject)` in `CWF::TaskLayout`, four callers moved onto them, `delete` included; D5's lines recounted against NFR3 (Simple)

Best-practice review of `./implementation-guide/327-feature-fix-regressions-from-recent-cwf-updates/c-design-plan.md` (design, first round).

**What I checked**
- **Last phase's report for this lens.** The predecessor file is marked for this lens (best-practice, phase requirements). All three of its findings are applied in the b- changes in this window:
  - FR1a is now its own requirement.
  - "Raises the round limit" is no longer offered as a way out.
  - A Finished phase with no review rounds is stated to chain, and acceptance cases cover it.
- **The b- edits in the changeset.** They raise no new conflict with a best practice. The only other path in the window is this plan, so there was no code to apply a rubric to.
- **Sources applied.** All listed sources could be read. I applied:
  - From `~/analysis/software-design-best-practice/best-practice-analysis/`: `decisions.md`, `existing-systems.md`, `interfaces.md`, `simplicity.md`, `abstraction.md` and `validation.md`.
  - `~/analysis/perl-best-practices/best-practice-analysis/modules.md`.
  - `~/analysis/claude-code-best-practice/best-practice-analysis/claude-md-design.md`, for D6.
- **Sources not applied.** golang, postgres, agentic-saas, product-development and requirements were readable but do not bear on this design.
- **Code checked against the plan's claims:**
  - `./.cwf/lib/CWF/ActiveHours.pm` lines 275–304.
  - `./.cwf/scripts/command-helpers/cwf-checkpoint-commit` lines 100–215.
  - The `Complete … phase` matches in `.cwf/scripts`.
- **Plan-source histories.** I did not read them; this lens did not need them. The one that was not supplied (#3) did not matter, because I read the code directly.

**Where the plan is sound:**
- The decisions follow existing-systems.md: each fix goes where the wrong answer is produced, nothing is rewritten, and no new module, record type or config is added.
- Each D-decision states its trade-off and most name the alternative they rejected, as decisions.md asks.
- D3's rejection of `_write_seal` keeps one meaning per record type.
- D6 puts the pause rule in a `.claude/rules/` file with no path scoping, so it loads in every session. That matches claude-md-design.md § "Modular Rules with .claude/rules/".
- D3's assumption that a closing commit can be empty holds. The gate runs before `status_set` and the commit (lines 113–136), and a plan phase whose file already says Finished stages nothing new.

## Findings

1. **D5 plans to export a pattern that cannot be exported as it stands, and misses a third reader of it.**
   - **What the plan does.** D5 says the closing-subject pattern is "the one `CWF::ActiveHours::parse_boundaries` already uses; it is exported from there, not copied", so "one pattern serves both readers". The Existing-code list says the same.
   - **What the code does.**
     - The pattern is not a module-level name. It is a local `my $phase_re` built inside `parse_boundaries` from the task number (ActiveHours.pm line 286). A second local pattern matches the retrospective subject (line 287). There is nothing to add to `@EXPORT_OK`.
     - The comment above the sub (lines 277–278) says the subject is a contract with three parties: `cwf-checkpoint-commit` writes it (line 142), and ActiveHours and `task-workflow.d/delete` (line 325, its own copy) read it. With D5, `control` becomes a third reader, not a second.
     - The Validation item "closing subject pattern — each read in this phase" is left unticked, and the plan's own description of the pattern does not match the code.
   - **Which practices it conflicts with.**
     - `perl-best-practices/.../modules.md` §225, "Never make variables part of a module's interface": exporting the pattern as a variable would do exactly that.
     - `modules.md` §220, the Rule of Three, including its "when not": move code into a shared subroutine at the third use, or at the second when correctness depends on it. This is the third reader, and the subject decides when a phase counts as closed, which is a correctness question.
     - `software-design-best-practice/.../existing-systems.md` § "Study Three Similar Implementations Before Designing a New One": the delete reader was not considered.
   - **Fix.**
     - Name the shared routine and its argument, for example a function that takes the task number and a subject and returns the phase stem or undef.
     - Say which module it lives in. ActiveHours is a time-measurement module, so `control` depending on it for a subject format is a coupling to justify, or to move to a more neutral home.
     - Say whether `task-workflow.d/delete` moves to the routine in this task. The NFR3 cap of 80 added lines may decide that.
     - Recount D5's added lines against that cap.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the design plans to export the closing-commit subject pattern, but it is a regex local to one function and built per task number, and it misses the third existing reader, so it needs a named shared routine and a stated home
```