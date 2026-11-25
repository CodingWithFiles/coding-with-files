<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 312.2
     Window start: 9fff7bcb5a6090fc44fcbd097850e736fa768a71   Run key: 9fff7bcb5a60-1795557068
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — the seven sites say "or the security exception", matching the glossary's one exception (Simple)

One minor finding: the new `raised` wording says "the security exceptions", but the glossary entry it points to defines a single exception. Everything else matches the project's conventions, and the changeset adds no code.

**Degradation.** The alignment set's header shows `defects: 1`: `central-template-pool` has a truncated `applies-when`. The visible part of that condition (template edits, which files a task type receives, phase-set handling) is not met: the e-/f- edits fill in task files, they do not change templates. The truncated remainder could not be judged, so the set is knowingly incomplete on that one entry.

**What I checked, by entry whose `applies-when` is met:**

- **`.cwf/docs/conventions/hash-updates.md`**
  - All six edited files that are recorded in `script-hashes.json` have their `sha256` refreshed in the same changeset, and no `permissions` value changed.
  - The five `SKILL.md` files and `t/limit-decision-units.t` are not recorded, so they correctly have no manifest edit.
- **`.cwf/docs/conventions/standing-requirements.md`**
  - The robustness agents' "correct > maintainable > performant" ordering is replaced by a citation of the shared rules' § "Standing requirements". That is the established entry point for agents, and it defers to the convention file.
  - The shared-rules security bullets follow from § "Applying the model" rather than redefining it.
- **`.cwf/docs/conventions/subagent-tool-selection.md`**
  - Both agent definitions change their prose and description only. The `tools:` grants are untouched.
- **`docs/conventions/cross-doc-references.md`**
  - The new agent citations use the intra-repo `` `path#anchor` `` form, and the new shared-rules and glossary references are markdown links.
  - Every target heading exists: `#standing-requirements`, `#applying-the-model`, and `dead-code-audit.md`'s `#caller-categories` and `#plan-time-heuristics`.
- **`.cwf/docs/conventions/tmp-paths.md`**
  - Scratch paths named in f- (`replay/`, `marker-state`, `handback-extract`) all sit under the per-task scratch directory.
- **Reuse**
  - The new TC-16 pins use the test file's existing `must_read_text` helper.
  - The plan-review.md edit leaves the step-back line as free text, which the helper already reads, so the helper needs no change.
  - The new `grade` glossary entry points to the shared rules for the grade line's form instead of copying it.

**Not applicable:**
- `perl.md`: the helper edit is comments and POD only, and the test file is outside `.cwf/`.
- `design-alignment.md`: nothing named is added, removed or renamed. `grade` is a glossary term, not an artefact name.
- Commits, worktrees, session hygiene, task numbering, context inheritance, phases and task nesting: the change does not touch them.

## Findings

1. **"The security exceptions" (plural) disagrees with the glossary's single "One exception"**

   The glossary `flag` entry's `raised` item (`.cwf/docs/glossary.md`, line 1375) defines one exception, which covers two cases: removing or weakening a security control, or reversing a fix made for a security finding. It also calls itself "the one statement of when to raise".

   Seven of the new sites instead say "one of the security exceptions":
   - the five `SKILL.md` `raised` lines (requirements-plan, design-plan, implementation-plan, implementation-exec, testing-exec);
   - `.cwf/docs/skills/plan-review.md` line 849;
   - the `cwf-record-finding-resolution` POD at line 332.

   A reader following the link to the glossary finds no list of several exceptions. Either use the glossary's wording ("or the security exception") or have the glossary name its two cases as exceptions. Cites `.cwf/docs/glossary.md`.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the new raised wording at seven sites (five skills, plan-review, the helper's help text) says "the security exceptions" while the glossary defines one exception; otherwise hashes, citations and reuse match conventions
```