<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 312
     Window start: d6e1a762e8e63badf2ea172833edf6a0520c82ec   Run key: d6e1a762e8e6-1795509598
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — the four items are replaced by one "no compatibility path" constraint; AC10 is "TC-R* pass unchanged".
- improvements-2: applied — per-task factors are now FR1 point 7, and the AC requires the no-override sentence to be gone.
- improvements-3: applied — the existing convention is the default home under NFR3, and c- departs only with a reason.
- improvements-4: applied — the AC list now indexes each FR's own AC rather than restating it.
- improvements-5: applied — AC1 no longer needs 312.1; the template-copier fixture is the evidence.

## Inputs

- **Prior plan files:** I read `a-task-plan.md` in full.
- **Prior round:** I read `plan-reviews/requirements/d7191263a6cb-1795508444/improvements.md` whole. Its marker names the improvements lens. All five of its findings show as applied in the current file: NFR5 keeps the existing deviation note, the project route goes to the `.cwf.local` backlog entry, FR1 now holds points 1–6, NFR1 is n/a, and FR3 defines "live".
- **Changeset:** I listed its files. It contains only the diff of `b-requirements-plan.md`, with no code, so there was no other path to apply a changeset rubric to.
- **Source history:** I did not read the history for `docs/conventions/design-alignment.md`, because no finding below depends on it. Two cited paths were not supplied (path cap), and no finding needed them.
- **Code checked:**
  - `.cwf/docs/conventions/standing-requirements.md` (whole)
  - `t/plan-mechanical-check.t` TC-R*
  - `t/template-copier-standing-requirements.t`
  - the b-template
  - a `git grep` for live mentions: 23 files outside task dirs, CHANGELOG and BACKLOG
- **Tool note:** the Grep tool was not in my grant, so I searched with `git grep` through Bash.

The scope and the subtask split are owner decisions, and I leave them alone. The findings below cut requirements that the existing code already meets, or that the plan says twice.

## Findings

1. **NFR4 bullet 2, NFR5 bullet 1, AC5 and AC6 require behaviour of code this task does not change**
   - **What is wrong:** `plan-mechanical-check`'s comparison does not depend on the block's content. TC-R* runs it on a synthetic `$SR_BLOCK` and already checks that an edited block is reported as a deviation (TC-R2, TC-R12). An old R1–R4 block after the change is just another edited block. A task stating its own factors below the block (FR5) never touches the compared section. So all four items require what the comparison already does.
   - **Where:** NFR4 bullet 2, NFR5 bullet 1, FR5's AC, AC5, AC6.
   - **What to do:** Replace them with one constraint: "no compatibility path — the comparison and its code are unchanged; only the convention's text changes". Drop AC5 and AC6, or reduce them to "TC-R* pass unchanged".
   - **Trade-off:** the explicit ACs would catch a c- design that added an old-block allowance. The one constraint forbids that directly, and costs no new test cases (R3).

2. **FR5 reduces to one sentence of the definition, and the real edit it needs is missing**
   - **What is wrong:** nothing stops a task from stating its own factors in its own requirements today. What blocks it is the convention's own text: "There is no per-task and no per-project override" (`standing-requirements.md` line 22). FR5 never says to change that sentence. Instead it specifies behaviour that already holds (finding 1).
   - **Where:** FR5 and its AC.
   - **What to do:** Make it FR1 point 7: "the definition says a task may state other factors, with a reason, below the block; project-level factors are deferred to the `.cwf.local` entry". The no-override sentence must be rewritten to match. Keep the backlog-note clause.

3. **Open Decision 1 is already answered by the existing code**
   - **What is wrong:** `standing-requirements.md` already declares itself "the sole definitional home". It already has prose outside the spliced `## Standing Requirements` section (Why, See also), so FR1 points 3–6 can sit there and the spliced block stays short (NFR2). A new convention would add a file, a citation hop, an extra manifest entry, and a second Index Entry for the glossary and FR3 to keep in step. NFR3 says no new file unless it earns its place, and neither prior phase gives a reason that it does.
   - **Where:** Open Decisions, first bullet.
   - **What to do:** State the existing convention as the home, and leave c- to argue otherwise if it finds a reason. Or keep the decision open, but record this as the default under NFR3.
   - **Trade-off:** the existing file's name, "standing requirements", stops describing a model that also governs reviews and resolution (312.2–312.4). That costs some clarity. A rename is cheaper than a second file.

4. **The criteria are written twice, and the two copies already differ**
   - **What is wrong:** each FR carries an inline *AC*, and the Acceptance Criteria section restates it in shorter form. Each restatement has already lost a clause:
     - AC2 drops FR1's "exactly one file … every other mention cites it".
     - AC3 drops FR3's "describes them as Correct/Clear/Simple/Efficient" and its by-meaning rule.
     - AC4 drops "or that it covers what none does".

     A g- phase that checks the AC list will check the weaker copy.
   - **Where:** AC2, AC3, AC4, AC5 and AC9, against the inline ACs of FR1, FR3, FR4, FR5 and FR6.
   - **What to do:** Keep one copy. Either delete the inline ACs, or make each AC-list line a bare reference ("AC3: FR3's AC"). The template only needs the section to be there, not its content duplicated (R2).

5. **AC1 makes creating 312.1 part of 312's closure evidence, and AC9 already covers 312.1**
   - **What is wrong:** AC1's "a test fixture" already shows that a new task carries the new block. `t/template-copier-standing-requirements.t` copies the convention into a tempdir, so it exercises whatever text the convention holds. Adding "and 312.1 itself" ties the splice proof to creating the subtasks, which AC9 already requires on its own terms.
   - **Where:** AC1, and FR6's "the first of them is AC1's evidence".
   - **What to do:** Drop "and 312.1 itself" from AC1 and the matching clause from FR6. That gives one piece of evidence per criterion and no ordering link between them.

FR2, FR3's scope, FR4, NFR4 bullets 1 and 3, and FR6's backlog-overlap list each carry their own weight.

```cwf-review
state: findings
findings: 5
summary: several requirements re-specify behaviour of the unchanged, content-blind standing-block comparison; the per-task-factors rule is one sentence plus rewriting the convention's own no-override line; the existing convention is already the single home; acceptance criteria are duplicated and have drifted
```