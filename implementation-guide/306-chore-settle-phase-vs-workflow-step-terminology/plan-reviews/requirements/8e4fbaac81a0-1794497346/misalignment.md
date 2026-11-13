<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 306
     Window start: 8e4fbaac81a0683710c686a95af193da8611dbeb   Run key: 8e4fbaac81a0-1794497346
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — FR6 requires one shared stem-to-grouping definition replacing `%PHASE` ×2 and `%WF_STEP`; FR5's `control` allowlist comes from `CWF::TaskLayout`/`CWF::WorkflowFiles`.
- misalignment-2: applied — FR6 maps a letter to its stem through the task's own layout before the grouping rule; the refused-letter list is stated as the v2.1+ layout.

Misalignment review of `/home/matt/repo/coding-with-files/implementation-guide/306-chore-settle-phase-vs-workflow-step-terminology/b-requirements-plan.md` (requirements), round 3.

**Prior round.** The marker names misalignment. All four round-2 findings are applied in the current file:
- FR9 drops the upgrade special cases and cites the template-pool precedent.
- The link pairs are a constant in `CWF::Validate::Templates`.
- FR6 matches `*` and `?` against a fixed stem list and builds no regex from the input.
- NFR4 is narrowed: the renamed docs are recorded under their new paths and the old paths are not recorded.

**What I checked.** These alignment entries apply here: the glossary, `docs/conventions/design-alignment.md`, `hash-updates.md`, `standing-requirements.md`, `cross-doc-references.md`, `wf-phase.md` and `central-template-pool.md`. The set header shows one defect: `central-template-pool` has a truncated `applies-when`. I treated that entry as applicable because FR9 follows its link precedent. The changeset holds only task docs and empty files, so no code rubric applied. 2 of 17 source histories were supplied, and neither of my findings depends on one that was not.

I checked FR5–FR7 against the code. FR7's single resolver is a sound consolidation: three readers of `wf_step_config` exist today, in `CWF::Versioning`, `CWF::Validate::Config` and `CWF::TaskState`. NFR3 correctly names `declared_rules` as the alias precedent.

## Findings

1. **FR5 and FR6 require phase lists that the code already has, without saying to reuse them.**
   - The known stems are already a literal set: `%WF_STEP` in `.cwf/scripts/command-helpers/security-review-changeset`, around lines 314–321.
   - The grouping list is already copied twice: `%PHASE` in `alignment-resolve` (line 99) and in `best-practice-resolve` (line 65).
   - Stem derivation is already owned by `CWF::WorkflowFiles::phase_entry_name` / `phase_stem_of`, which the glossary's `## phase stem` names as the single pair. The per-layout phase names come from `CWF::TaskLayout`.

   FR6's "fixed, code-defined list of known stems" and FR5's new `control` allowlist ("a phase-file name valid for the task's layout") would add a fourth and fifth copy.
   *Fix*: FR6 should require one shared stem-to-grouping definition that both resolvers and `security-review-changeset` use, replacing the existing copies. FR5 should name `CWF::TaskLayout` / `CWF::WorkflowFiles` as the source of the `control` allowlist (R3; `design-alignment.md` single source of truth).

2. **FR6's "phase letter" ignores the glossary's rule that letters are not stable.** `## phase stem` says letters differ across format versions (v2.0's `f-` is rollout, v2.1's is implementation-exec), and that lookups are keyed on the stem for that reason. FR6's refused-letter list (`a`, `e`, `h`, `i`, `j`) assumes the v2.1+ mapping without saying so.
   *Fix*: state which layout maps a letter to a stem: the v2.1+ layout, or the task's own layout through `CWF::TaskLayout`. A letter should be turned into a stem before the grouping rule runs.

```cwf-review
state: findings
findings: 2
summary: the new phase-glob stem list and the workflow-manager control allowlist would add more copies of stem and grouping lists the code already holds (changeset helper, both resolvers, WorkflowFiles/TaskLayout) instead of one shared definition; a phase letter is accepted without saying which format version's letter-to-stem mapping applies
```