<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 312
     Window start: d7191263a6cb402d7eba20fd4fb2e32b0ab7c05d   Run key: d7191263a6cb-1795508444
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — owner decision (2026-11-24): task-level factors now; project-level ones depend on "Add a .cwf.local/ override root for shipped artefacts", which is named in FR5 and FR6.
- misalignment-2: applied — NFR5 keeps the existing non-blocking finding and its upgrade note.
- misalignment-3: applied — FR3 cites the design-alignment.md audit and names the glossary entry and the Index Entry summary.

Misalignment review of `/home/matt/repo/coding-with-files/implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/b-requirements-plan.md` (requirements).

What I checked: the alignment set (18 entries, `defects: 1`, where `central-template-pool`'s applies-when is truncated; that entry still applies here through the splice leak). I also read `.cwf/docs/conventions/standing-requirements.md`, `.cwf/docs/workflow/phases/design.md`, the comparison in `plan-mechanical-check` (`standing_requirements_check`), `CWF::Common::standing_requirements_path`, and the BACKLOG entries the plan touches. The changeset holds only task plan files and BACKLOG.md, so there is no code to apply a changeset rubric to. The supplied history for `.cwf/docs/workflow/phases.md` does not bear on this lens: the plan cites it only for status values.

What is sound: FR1 gives one home and every other mention cites it. FR6 cites the existing goal-ownership rule. FR3 keeps design.md's priority list and states it is subordinate, as design.md does today. FR2 keeps the existing guarantees: splice, compare, hash-track. All of this matches the existing conventions.

## Findings

1. **FR4's project override duplicates an existing backlog design that the plan does not reference.** FR4, the third user story ("set my own weights without editing a hash-tracked shipped file") and the third Open Decision all describe what the BACKLOG entry "Add a .cwf.local/ override root for shipped artefacts" already designs. That entry came out of Task 260, which needed exactly this override for the standing requirements, and it rejected three placements with reasons: a `.local.md` file in the shipped tree, `docs/conventions/`, and a `*.local.md` rule. `CWF::Common::standing_requirements_path` (`.cwf/lib/CWF/Common.pm:1529-1562`) is the single resolution point kept for that override. FR7 lists the backlog entries 312 absorbs but leaves this one out, and the Open Decision treats the surface as unexplored, so c- risks reopening options that were already rejected. Fix: name that entry in FR4 and FR7. Then put the choice to the owner as a decision: absorb it, depend on it, or limit FR4 to the per-task case and leave project weights to it. Do not drop the "project" half: it is in the request.

2. **NFR5 and the fourth Open Decision restate behaviour the comparison already has.** `standing_requirements_check` is documented as "a finding, never a gate" (`.cwf/scripts/command-helpers/plan-mechanical-check:517-519`), so it cannot fail closed. Its deviation text already says that a CwF upgrade revising the shipped text fires the check on b-files written before the upgrade (`:594-597`). Fix: state NFR5 as "keep the existing non-blocking deviation finding and its upgrade note". Narrow the Open Decision to whether that wording needs changing for this particular change, so c- does not design a new mechanism.

3. **FR3 does not cite the project's rename/removal audit or name the glossary.** R1–R4 are names that other artefacts refer to, so `docs/conventions/design-alignment.md` applies: it is the single-source-of-truth and rename audit checklist. The plan uses its own grep AC instead. The live set is already easy to list: 20 files, including Perl (`.cwf/lib/CWF/Common.pm`, `plan-mechanical-check`, `template-copier-v2.1`), three tests, `DESIGN.md`, `task-type-inference.md`, `workflow-overview.md`, both skill files and the convention's own Index Entry summary. The glossary entry `standing requirement` (`.cwf/docs/glossary.md:976`) is the canonical definition of the term FR2 redefines, and FR3 does not mention it. Fix: have FR3 cite design-alignment.md's audit and name the glossary entry and the convention's Index Entry summary explicitly. Those are where the old wording would persist without an identifier grep catching it.

```cwf-review
state: findings
findings: 3
summary: project-set weights repeat the backlogged .cwf.local override design and its single resolution point; the pre-change-task requirement restates the existing non-blocking deviation note; the rename lacks the audit checklist and glossary entry
```