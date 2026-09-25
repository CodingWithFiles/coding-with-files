<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 283.2
     Plan revision: 4d95ad42513ae7be98be115e7f23cfc51628882a   Run key: 4d95ad42513a-1790337914
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- Three definitions of the expected set: applied — one definition (validated manifest keys) for the install, `validate` and FR11; FR13 names `_githooks_violations` as the check it extends.
- Project's own unmarked hook at the stub path: applied — a new `conflict` status, never `sha256`/`modified`; a file carrying the dispatcher line is `ok`.
- NFR3 splice: applied.

Misalignment review: 283.2 requirements plan, round 3

I checked the current plan, the worktree diff, the alignment set and last round's report. The only change since then is the worktree edit, which adds FR13 and the *missing* and *modified* states. I also read `CWF::Validate::Security::_githooks_violations` (L199–274), `CWF::GitHooks` (`load_template_hashes`, `template_refusal`, `cwf_part_refusal`, `hooks_path_is_githooks`) and `cwf-apply-artefacts` `_hooks_templates` (L1048–1076).

Both of last round's findings are fixed in the file:
- *stranded* is now defined by `hook_kind` plus executable, dispatched or excluded.
- FR12 is now per hook.

The alignment set has one defect (`central-template-pool`, applies-when truncated), and that entry does not bear on this plan. 4 of the 8 in-scope source paths were not supplied because of the path cap. My findings did not depend on them.

Findings:

1. **FR13 and NFR3 add a third way to work out CwF's hook template set, and do not name the check they extend.** Where: FR13 ("the expected set comes from the template entries in `script-hashes.json`") and NFR3 ("FR11 and `validate` (FR13) judge CwF's hook copies with one function").
   - What is wrong:
     - Two versions already exist. The install's `_hooks_templates` builds the expected set by listing `.cwf/templates/install/githooks/` (the stub, plus each `1N-cwf-*` part under a dispatched `.d`), then checks each file against the manifest. `validate`'s `_githooks_violations` starts from what is present in `.githooks/`: it checks only files that carry the stub marker or have a CwF part name.
     - FR13 derives the set a third way, from manifest entries. NFR3 unifies FR11 with `validate`, but leaves the install out. So the install and `validate` could disagree about what "every CwF hook copy" means.
     - The plan never names `_githooks_violations` as the check FR13 changes. It reads as though a new function is being added beside it.
   - What to do: name `_githooks_violations` as the check being extended (it already emits the `sha256` violation FR13 keeps). Also require that the expected set has one definition, shared by the install's `_hooks_templates`, `validate` and FR11. If the manifest is the deliberate source rather than the template directory, say why, and say that the install moves to it too.

2. **FR13's "the stub for every hook" does not say what happens to a project's own unmarked hook at `.githooks/<hook>`.** Where: FR13, and FR11's *missing* state.
   - What is wrong: `_githooks_violations` checks only files carrying the stub marker, and its comment says it does this so "a project that already kept its own hooks in .githooks/ gets no false sha256 violations". FR13's acceptance says only that "a project's own parts" are never checked. It says nothing about an unmarked file where CwF's stub is expected. Under FR13 and FR11 that file would count as *missing* or *modified*. That quietly drops a design decision 283.1 recorded.
   - What to do: state which state such a file produces, and add an acceptance case for it.

3. **Minor, from the edit: the NFR3 bullets have been spliced together.** The sentence "Today the manager test is private to the install script; a second copy of it is a defect" now sits under the FR13 bullet, straight after "A second copy is a defect". Move it back under the hooks-state bullet it belongs to.

No overlap or reinvention anywhere else. FR3a, FR12 and the *stranded* definition reuse `cwf_part_refusal`, `hook_kind` and 283.1's movability test as they are.

Paths:
- /home/matt/repo/coding-with-files/implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.2-bugfix-task-stack-rule/b-requirements-plan.md
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Security.pm
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/GitHooks.pm
- /home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/cwf-apply-artefacts

```cwf-review
state: findings
summary: the new validate check for missing CwF hook copies works out the expected hook set from the hash manifest, while the install lists the template directory and the existing validate check starts from what is present, giving three definitions that can disagree; it also drops the existing rule that a project's own unmarked hook in .githooks is never flagged
```