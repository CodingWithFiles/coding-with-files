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

- **The type directories have more than one reader, and they still do not all
  agree.** Task 261 gave the *phase set* one definition, but it did not make
  `template_phase_entries` the only code that lists these directories.

  Task 262 closed the worked example. `template-copier-v2.1` no longer carries
  its own entry test: it calls `CWF::Validate::Templates::classify_entry`, the
  same predicate `cwf-manage validate` uses, and **refuses** an entry that fails
  it — named on stderr, left out of the task. So a hand-created
  `a-task_plan.md.template` is no longer copied into a task and then dropped by
  the derivation; the creating path now reports it.

  **Two readers survive, and this is not enforced everywhere.** `template-copier-v2.0`
  keeps its own looser pattern — deliberately, as the frozen v2.0 path.
  `template_phase_entries` derives names without testing that the entry is a
  symlink at all, so it will still count a regular file the copier refuses.
  Reconciling those two remains a recorded backlog item.

- **A refusal is transient; what it costs the task is permanent.** The warning is
  printed once, at creation. The refused phase is still counted by
  `template_phase_entries`, so `CWF::TaskState::expected_files` and
  `status-aggregator-v2.1` report that task as missing a phase file for the rest
  of its life, with no record of why. `copy_templates` also computes
  `nextAction` from the already-filtered queue, so refusing `c-` makes the b-file
  point straight at `/cwf-implementation-plan`, closing over the gap silently.
  Half of this predates Task 262 — a non-symlink was skipped without a word and
  had the same downstream effect. What that task *added* is the wrong-target
  class: those entries used to be copied, so copier and derivation agreed;
  refusing them makes the two disagree where they previously did not.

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
