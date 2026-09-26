# Central template pool

## Index Entry
- **Summary**: One pool of workflow-file templates, with each task type selecting its subset by symlink, so a template's text exists in exactly one file.
- **Applies-when**: a change adds, removes or edits a workflow-file template; alters which files a task type receives; or reads, passes on or acts on a task's phase set — this file carries the `phase_set` contract, and its consumers live under `.cwf/lib/` and `.cwf/scripts/`, not under `.cwf/templates/`.

`Applies-to` is deliberately **omitted**. It read `.cwf/templates/**`, which
stopped describing this file when the phase-set contract moved into it: a change
adding a twelfth consumer under `.cwf/lib/` was filtered out and never shown the
contract it had to honour. Per `alignment-review.md`, a glob must be a superset
of every file in which the convention could be violated, and where none can be
stated the field is omitted rather than narrowed — "a narrow-but-plausible glob
hides the convention silently and permanently".

## What it is

Every workflow-file template lives once, in `.cwf/templates/pool/`. A task type
is a **selection** over that pool, expressed as a directory of symlinks. For
which files each type selects, see
[Canonical Step Sets](../skills/task-type-inference.md#canonical-step-sets) —
the copy under test. Do not restate the counts here.

The abstraction is *selection, not specialisation*. A task type answers "which
files?" and never "what is in them", so adding a type costs a directory of
symlinks and changing a phase's wording costs one edit rather than five.

Since Task 285 the selection is the **default** phase set and what creation
**records**: the copier writes the names it copied into the new task's
`- **Phase Set**:` line, and `CWF::TaskLayout::resolve` prefers a well-formed
record to the type's current selection. The record is not a second encoding of
the selection, which is what `%WORKFLOW_FILES` was (below): it is a historical
fact about one task, written once from the selection, and never consulted to
derive any other task's set. It exists so that changing a type's selection
changes what *new* tasks receive and nothing else — the change Task 260 made
retroactively, by adding `b-` to three types, and which `resolve` still answers
for unrecorded tasks with its carve-out.

Since Task 286 that promise holds in both directions. Until then a record was
well-formed only if every name was in the type's *current* selection, so
removing a phase from a type turned every existing record naming it malformed,
and those tasks fell back to the new selection: the retroactive change again,
by the other route. **That leak is closed.** A record is now checked against the
format version's vocabulary (every name any type links to the pool), plus the
task's own recorded type, and never against a type's current selection. Whether
a record matches what its type gave *at creation* is a separate, exhaustive
check: `cwf-manage validate` replays git history (`CWF::PhaseSetHistory`) and
compares each record with the type's templates at the commit before the task
was created. A difference is a violation until the owner approves it. See
[recorded phase set](../glossary.md#recorded-phase-set).

## Where it is realised

- `.cwf/templates/pool/*.template` — the single copies.
- `.cwf/templates/<task-type>/` — the per-type symlink sets.
- `CWF::TaskLayout` — the **owner of the pair *(task directory, phase set)***,
  and what every consumer of the phase set now goes through: status,
  enumeration, the subtask gate, the checkpoint anchor. `resolve` answers what a
  directory's type expects, `compare` answers which of those files are really
  there. Since Task 265 a consumer asks the owner, not the backend; since Task
  285 `resolve` answers from the task's recorded phase set when it holds a
  well-formed one, and no consumer reads the record itself.
- `.cwf/scripts/migrations/record-phase-sets` — writes the record for tasks
  created before Task 285, through the same decision `cwf-manage validate`
  counts with, and (Task 286) the recorded-type header for tasks created before
  the copier wrote one.
- `CWF::PhaseSetHistory` — the history check `cwf-manage validate` runs: each
  record against its type's selection at the task's creation, read from git.
- `CWF::TaskLayout::version_vocabulary` — every name any type links to the pool,
  per format version: what a record is checked against on the status path.
- `CWF::WorkflowFiles::template_phase_entries` — the layer **below** the owner:
  the reader that turns a type's symlink directory into a phase set. It is what
  `TaskLayout::resolve` calls, not what consumers call. It is not the only reader
  of these directories; see "Where it leaks".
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

  Task 263 finished the copier's half. It held a *second* pattern of its own —
  a `/\.template$/` prefilter deciding which entries `classify_entry` ever saw,
  so an entry outside it was still dropped in silence. That is gone: every
  directory entry is now classified, and the refusal is the only gate.

  **One reader still diverges.** `template_phase_entries` derives names without
  testing that the entry is a symlink at all, so it counts a regular file the
  copier refuses — the residue that makes a refused phase permanent (below).
  Reconciling it remains a recorded backlog item.

  **Task 286 added two readers, one on each side of that line.**
  `CWF::WorkflowFiles::pool_linked_names_from_dir`, behind
  `CWF::TaskLayout::version_vocabulary`, is the strictest: it counts only an
  entry `classify_entry` accepts whose pool target exists, so a regular file in
  a type directory is in that type's phase set but **not** in the version
  vocabulary. `CWF::PhaseSetHistory::_historical_set` reads a type directory as
  committed (`git ls-tree`) through `phase_entry_name` alone, as loosely as
  `template_phase_entries`: history holds names, and a mode test there would
  re-judge the past by today's rule. So the three agree on a clean tree and
  disagree on exactly the entry the copier refuses; the vocabulary's strictness
  is the owner's rule ("the ones that link to the pool").

- **One entry per phase letter is a property of the set, and only two of the
  three readers enforce it.** Task 263 added `duplicate_phase_letters` beside
  `phase_entry_name` — the same single-definition move, one level up, because a
  per-entry predicate cannot see that two entries claim the same phase. The
  copier **aborts** on a collision (an ambiguous set makes a task the workflow
  could never judge complete) and `cwf-manage validate` reports it. The
  enumerator only *warns*: it must still return the full set, because an empty
  phase set reads as "terminal" to `CWF::SubtaskGate` and would open the gate
  it is meant to hold.

  **That last clause was the leak, and Task 264 closed it.** "An empty phase set
  reads as terminal" was true of every consumer, not just of a collision: a
  missing template directory, an unreadable one, and one holding no phase entry
  all produced the same empty arrayref, and `_blocking_phases` found nothing to
  block on and let the parent through. The enumerator was answering "I could not
  tell" in the same value it used for "there is nothing here".

  The set is now read through `phase_set`, which returns
  `{ determined => 0|1, files => ... }`. `determined => 1` never carries an
  empty list — the two are the same fact — and `files` is `undef` rather than
  `[]` when undeterminable, so a consumer that dereferences without checking
  crashes instead of quietly reading "no phases". The contract, including the
  full C1–C5 condition space, is stated once above
  `CWF::WorkflowFiles::phase_set_from_dir`; the `phase_set` wrappers point at it
  rather than restating it.

  Since Task 265 there is one consumer-facing owner, `CWF::TaskLayout`, and the
  wrappers below it are the two version backends. It pairs the set with a task
  directory — `resolve`, `compare`, and a stem-keyed iterator — so the type
  sniff, the version detection, the backend choice and the membership test are
  each written once rather than per consumer. `CWF::TaskState::phase_set`, which
  was a third wrapper adding only the version dispatch, was retired into it.

  `CWF::Validate::PerlConventions` enforces the boundary: a file under the scan
  roots that *calls* `get_workflow_files` is a violation; the exemptions and
  their reasons are in `%PHASE_SET_EXEMPT` and are not counted here, because a
  count restated away from the list goes stale the first time one is added.
  Without it the consumers that reach a version backend directly have no guard
  at all, since they never pass through the owner where the export list would
  catch them.

- **`status-aggregator-v2.0` is a live, deliberate exception to all of the
  above.** Task 265 made `CWF::TaskState::state_done` answer `undef` when there
  is nothing to measure against, and guarded every consumer **except** this one:
  an owner decision, on the grounds that v2.0 is deprecated and slated for
  removal, so guarding it would be work spent twice.

  The consequence is that the abstraction's central promise — a consumer reports
  "could not assess" rather than a confident wrong number — **does not hold on
  this path**. `:245` warns on an uninitialised value, `:254` renders `- %`, and
  `:368` emits `"progress": ` with nothing after the colon, which is malformed
  JSON to a machine consumer.

  **It is bounded by the router, not by the aggregator.** The exposure was
  briefly reachable from an ordinary v2.1 tree: `detect_version` returned `v2.0`
  for any invocation with no task argument, so a plain `/cwf-status` routed
  here, and this aggregator's walk has no format gate. Task 265 changed that
  default to `v2.1` — the correct default independently, since a whole-tree
  sweep spans both formats and only the v2.1 helpers ask the format question
  **per directory**, through `CWF::TaskLayout::resolve`.

  **What remains** is reachable only by *explicitly naming* a v2.0-format task
  whose type is unsupported. Measured, not assumed: that invocation still emits
  `{"progress": }`, while the same directory through the default emits
  `{"progress": null}`. `t/versionrouter.t` pins both halves.

  Recorded here because this section is what a reviewer is handed. The removal
  is BACKLOG's *Remove the v2.0 workflow-file format and its aggregator*, and
  the test characterises the defect rather than asserting it away.

- **A refusal is transient; what it cost the task used to be permanent.** The
  warning is printed once, at creation. The refused phase is still counted by
  `template_phase_entries`, so until Task 285 `CWF::TaskLayout` and
  `status-aggregator-v2.1` reported that task as missing a phase file for the
  rest of its life, with no record of why. **Closed for recorded tasks**: the
  copier records the set it actually copied, after refusals, so the refused
  phase is not in the task's phase set and is never missing. It stays open for
  a task created before the record existed, whose refusal the migration cannot
  tell from a lost file — it lists that task as an unexplained candidate rather
  than recording it. `copy_templates` also computes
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
