# Central template pool

## Index Entry
- **Summary**: One pool of workflow-file templates, with each task type selecting its subset by symlink, so a template's text exists in exactly one file.
- **Applies-to**: .cwf/templates/**
- **Applies-when**: a change adds, removes or edits a workflow-file template, or alters which files a task type receives.

## What it is

Every workflow-file template lives once, in `.cwf/templates/pool/`. A task type
is a **selection** over that pool, expressed as a directory of symlinks. For
which files each type selects, see
[Canonical Step Sets](../skills/task-type-inference.md#canonical-step-sets) —
the copy under test. Do not restate the counts here.

The abstraction is *selection, not specialisation*. A task type answers "which
files?" and never "what is in them", so adding a type costs a directory of
symlinks and changing a phase's wording costs one edit rather than five.

## Where it is realised

- `.cwf/templates/pool/*.template` — the single copies.
- `.cwf/templates/<task-type>/` — the per-type symlink sets.
- `CWF::WorkflowFiles::template_phase_entries` — the reader every **consumer of
  the phase set** goes through: status, enumeration, the subtask gate, the
  checkpoint anchor. It is not the only reader of these directories; see
  "Where it leaks".
  Until Task 261 a hand-maintained `%WORKFLOW_FILES` in
  `.cwf/lib/CWF/WorkflowFiles/V21.pm` held a second encoding of the same
  selection: the symlinks decided what landed on disk, the hash decided what
  every consumer could *see*, and landing either half alone wrote a file that
  status, enumeration and plan review were all blind to. The hash is gone —
  there is now one encoding, so there is nothing left to keep in agreement.
- `.cwf/scripts/command-helpers/task-workflow.d/create` — copies the selection
  and substitutes the `{{...}}` variables.

## Where it leaks

- **The type directories have four readers, and they do not agree.** Task 261
  gave the *phase set* one definition, but it did not make
  `template_phase_entries` the only code that lists these directories. The two
  template copiers each carry their own entry pattern (`template-copier-v2.1`
  twice, `template-copier-v2.0` once) and both are **looser** than the
  derivation's `<a-j>-<slug>.md.template`. The consequence is the shape Task 260
  was opened for, reached by a new route: a hand-created
  `a-task_plan.md.template` is copied into a task by the copier and then
  dropped by the derivation, so the file exists and nothing counts it.
  `CWF::Validate::Templates` reports it, but only when someone runs
  `cwf-manage validate` — not on the path that creates it. Reconciling the
  readers is a recorded backlog item; until then, the invariant this
  abstraction rests on is *documented*, not enforced at creation time.

- **Selection is no longer the whole story: one section is spliced.** Since
  Task 260, `template-copier-v2.1` replaces the `## Standing Requirements`
  anchor section of `b-requirements-plan.md.template` with the corresponding
  section of `.cwf/docs/conventions/standing-requirements.md`. So a created
  b-file is not a pure copy of a pool file, and the pool file alone no longer
  tells you what a task receives. This is deliberate — the four requirements
  have one definitional home, and it is not the template — but it is a genuine
  crack in "selection, not specialisation", and the next such splice should be
  argued for rather than assumed.

- **A type cannot vary a template's wording**, only its presence. The moment one
  task type genuinely needs different text in the same phase, the pool cannot
  express it and the choice is a new pool file with a new name — which brings
  back the duplication the pool exists to remove. No such case exists today; the
  constraint is stated so that when one arrives it is recognised as a design
  decision rather than absorbed as a copy.
- **Symlinks are a filesystem feature, and the install must preserve them.**
  The abstraction is not self-enforcing: a laydown that dereferenced them would
  silently restore per-type copies, and everything would still work until the
  first divergent edit.
- **Substitution is textual.** `{{taskNum}}` and friends are replaced by string
  matching, so a template is not validated against the variables the creator
  supplies; an unrecognised placeholder survives into the created file.
