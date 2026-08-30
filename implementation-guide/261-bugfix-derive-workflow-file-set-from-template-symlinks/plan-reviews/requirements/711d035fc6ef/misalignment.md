<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 261
     Plan revision: 711d035fc6eff9d260efe076c2dbf2fbe163f3b4   Run key: 711d035fc6ef
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- Third hand-maintained per-type set (`task-type-inference.md` § Canonical Step Sets): applied — FR1 now names it, records the decision to retain it (it carries inference semantics, and Assertion 3a already reconciles it against the symlinks), and AC1 is reworded to "machine-reconciled" rather than "does not exist".
- `discover_templates` already derives this and is unreferenced: applied — new FR8; see the improvements response.
- `.template` → `.md` suffix mapping missing from FR2's "identical": applied — stated in FR2.
- Fourth type-list encoding at `template-copier-v2.1:227`: recorded, not folded in — Constraints name it, out of scope pending an owner decision.
- Unknown-type fallback not preserved: applied — new FR4b makes it an explicit branch and separates it from FR4's loud cases.
- FR6 omits test-side callers: applied — FR6 now lists the six test files plus the fixture.

Read the plan, the alignment set (18 entries, `dropped: 0 defects: 0` — no degradation to declare), and the entries whose `applies-when` is met: `central-template-pool.md`, `hash-updates.md`, `perl.md`, `standing-requirements.md`, `design-alignment.md`, `cross-doc-references.md`, `glossary.md`. The plan already honours the Perl, hash-manifest and standing-requirements entries explicitly (Constraints, NFR4, verbatim R1–R4), and NFR3 correctly commits to updating the abstraction file. Findings below are about existing encodings and existing code the plan does not account for.

**1. FR1/AC1 is falsified by a third hand-maintained per-type set the plan never names.**
`.cwf/docs/skills/task-type-inference.md` lines 100–114 (`## Canonical Step Sets`) is a hand-edited table of step letters per task type, described in the file itself as "fixed and version-controlled here". `.cwf/docs/abstractions/central-template-pool.md` § "What it is" points at it as *the* statement of which files each type selects ("the copy under test. Do not restate the counts here"). So after this task there would still be two hand-maintained statements outside `.cwf/templates/<type>/`, and AC1 ("no second hand-maintained per-type list exists outside `.cwf/templates/<type>/`") cannot be met as written. FR7 touches only the *test* that reads that table, not the table. Fix: add an FR (or extend FR1) stating the disposition of `task-type-inference.md#canonical-step-sets` — derived, deleted-with-pointer, or explicitly retained as inference-rubric input with the reason — and reconcile AC1's wording with that decision. Alignment entry: `.cwf/docs/abstractions/central-template-pool.md`.

**2. The derivation FR1–FR4 describe already exists in-tree and is not referenced.**
`CWF::TemplateCopier::Core::discover_templates($base, $type)` (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/TemplateCopier/Core.pm:46`) already enumerates `.cwf/templates/<type>/`, reads each symlink and resolves it into the pool. The plan proposes an equivalent derivation with no mention of it, so the design will land a second implementation of the same read unless told otherwise. Three concrete consequences the requirements should state:
- Its behaviour **contradicts FR3**: it does `next unless -l $symlink_path` — a regular file where a symlink was expected is silently skipped, which is exactly the phase-loss FR3 forbids. Reusing it as-is defeats FR3; diverging from it leaves two derivations with different answers.
- Its missing/unreadable-directory handling (`exit 2` / `exit 3` with a named path) is an existing precedent for FR4's "loud outcome" and NFR2's message style; FR4 currently presents die-vs-fallback as open with no reference to it.
- Entry names are `<phase>.md.template` (`.cwf/templates/pool/`), while `get_workflow_files` returns `<phase>.md`. FR2's "same members and same order" is unachievable without a suffix mapping the plan never states; NFR4's "expected phase-file shape" only gestures at it.
Fix: add a requirement that the design states whether the derivation reuses, extends or supersedes `discover_templates`, and record the `.template` → `.md` mapping as part of FR2's definition of "identical".

**3. FR5/AC6 misses a fourth encoding of the task-type list.**
`.cwf/scripts/command-helpers/template-copier-v2.1:227` carries a hardcoded default `[qw(feature bugfix hotfix chore discovery)]` when `supported-task-types` is absent from config. FR5 traces `supported_types()` only through `CWF::Validate::Config` and `::Templates`. Since FR5's premise is "the canonical task-type list keeps a definition that cannot be widened", that literal is a second definition already, and AC6 as written would pass while it stands. Fix: name it in FR5 and state whether it is left alone (with reason) or made to defer to `supported_types()`.

**4. FR2/FR6 do not preserve the documented unknown-type fallback.**
`V21.pm:122` is `return $WORKFLOW_FILES{$task_type} || $WORKFLOW_FILES{feature}` — any unrecognised type silently gets the feature set. Under derivation an unrecognised type is an *absent directory*, which FR4 makes loud. That is a behaviour change for every consumer in FR6's list, and FR2 covers only the five known types, so nothing in the plan decides it. Fix: FR2 (or a new FR) must state whether the feature-fallback is preserved, dropped deliberately, or converted into FR4's loud path, and AC4 should say which of absent/unknown-type it covers.

**5. FR6's consumer enumeration omits the test-side callers it commits to.**
`get_workflow_files` / `supported_types` are also used by `t/workflowfiles-v21.t`, `t/validate-templates.t`, `t/checkpoint-anchor.t`, `t/subtask-gate.t` and `t/backlog-manager.t`, none listed. AC7 forbids weakening any test, so the ones that will actually need mechanical adaptation should be visible in the requirement rather than discovered mid-implementation. Fix: extend FR6's list, or state that it enumerates production consumers only and that the test surface is enumerated in the design.

Nothing in the plan diverges from the shell, tmp-path, worktree, session-hygiene or git-path conventions — their `applies-when` conditions are not met by this change.

```cwf-review
state: findings
summary: plan claims one source of truth for the per-type phase set but leaves a second hand-maintained copy (the task-type inference rubric table) and an existing symlink-reading derivation in the template copier unaddressed, plus an unpreserved unknown-type fallback
```