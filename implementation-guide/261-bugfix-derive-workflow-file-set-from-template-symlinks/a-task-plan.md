# Derive workflow file set from template symlinks - Plan
**Task**: 261 (bugfix)

## Task Reference
- **Task ID**: internal-261
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/261-derive-workflow-file-set-from-template-symlinks
- **Baseline Commit**: 4928fff7321a4c14c1047972b4776cfe71eded1d
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Derive workflow file set from template symlinks

**Why (intent):** The per-task-type workflow phase set is encoded twice, independently.
`.cwf/templates/<type>/` holds one symlink per phase into `../pool/` and decides **what
lands on disk** at task creation (read by `CWF::TemplateCopier::Core`). `%WORKFLOW_FILES`
in `.cwf/lib/CWF/WorkflowFiles/V21.pm:51` is a static hash literal, typed out per type,
and decides **what every consumer can see** — status aggregation, completeness percent,
plan-review step 0d enumeration, the retrospective status sweep, `CWF::SubtaskGate`,
`context-inheritance-v2.1`, `cwf-checkpoint-commit`. Both files' POD claims to be the
single source of truth for the same fact.

Divergence fails silently and in the worst direction: the copier writes a phase file that
no consumer enumerates, so a written wf file reads as "absent" to plan review, completeness
sums to 100% without it, and the retrospective status sweep passes with an unfinished
phase. Task 260 hit this for real — its design claimed that giving three task types a
requirements phase was "three symlinks, no code change". Plan review caught it; no test
did. Task 260 added an interim divergence detector
(`t/task-type-inference-rubric.t:164-192`, "Assertion 3b") which compares step letters
only, and recorded removal of the second encoding as this task.

**Explicit request:** "`Derive %WORKFLOW_FILES from the template symlinks, deleting the
second encoding`; ok, create a **bugfix** task for this." The named deliverable is the
backlog entry of that title: derive `%WORKFLOW_FILES` from the symlink directories and
delete the static hash, leaving one source of truth, so that adding a phase to a task type
really is one `ln -s`.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] The per-type phase set is stated in exactly one place in the tree; no second
      hand-maintained copy of it remains that a reader could edit independently.
- [ ] Adding or removing a phase for a task type, by changing only the template symlinks,
      changes what every consumer enumerates — demonstrated end-to-end for at least one
      type, with no other file edited.
- [ ] The set reported for each of the five current task types is unchanged from the
      baseline, byte-for-byte in order and membership (full filenames, not step letters).
- [ ] Every failure mode the new derivation can reach — the per-type directory absent,
      unreadable, or empty; an unknown task type — has a defined, tested outcome, and none
      of them silently reports a plausible-but-wrong set.
- [ ] `prove -r t/` passes and `cwf-manage validate` is clean.

## Original Estimate
**Effort**: 1 day
**Complexity**: Medium — the change is small, but it converts a function that cannot fail
into one that can, and it sits under the whole helper suite.
**Dependencies**: None external. All within `.cwf/lib/` and `t/`.

## Major Milestones
1. **Constraints fixed**: failure posture, cache posture, root resolution and V20's
   treatment settled as requirements/design decisions.
2. **Single source**: derivation lands, static hash deleted, the five current sets
   verified identical to baseline.
3. **Gate repointed**: the interim detector (Assertion 3b) either becomes redundant and is
   retired with its reasoning recorded, or is restated as the derivation's own test — not
   left asserting a tautology.

## Risk Assessment
### High Priority Risks
- **Ordering change**: `%WORKFLOW_FILES` lists are hand-ordered a→j; a `readdir` is
  unordered. Consumers that render progress or pick a "next" phase may depend on order.
  - **Mitigation**: treat order as part of the contract, not an accident — assert the
    derived list equals the current literal list in full (order included) for all five
    types before deleting anything.
- **A failure mode where none existed**: `get_workflow_files` currently cannot fail and is
  called by every status/enumeration path. Filesystem derivation gives it a failure mode,
  and a wrong-but-plausible empty set is worse than a die.
  - **Mitigation**: decide fail-closed vs frozen-fallback explicitly in requirements; make
    a silent empty set impossible.
- **`supported_types()` is derived from the same hash's keys** and feeds
  `CWF::Validate::Config` (canonical type list) and `CWF::Validate::Templates`. Deriving
  types from directory names would sweep in `pool/` and `install/`, which are not task
  types, and could make config validation self-referential.
  - **Mitigation**: treat the type set and the per-type file set as two separate questions;
    do not assume one answer covers both.

### Medium Priority Risks
- **Tests and installed projects may not have a template tree in reach.** `get_workflow_files`
  takes only `$task_type` — the module has no repo-root parameter today, and fixtures
  (`t/lib/CWFTest/Fixtures.pm:45`) call it from temp dirs.
  - **Mitigation**: root resolution is an explicit design decision, and the fixture call
    sites are part of the change's blast radius, not an afterthought.
- **Per-call `stat` cost**: every helper depends on this module, several in loops over tasks.
  - **Mitigation**: measure before choosing; a per-process cache is cheap but makes the
    result stale within a run.

## Dependencies
- Nothing external. Touches `.cwf/lib/CWF/WorkflowFiles/V21.pm` and its consumers, plus
  `t/`. Hash-recorded files require a sha256 refresh in the same commit.

## Constraints
- Perl core modules only; `use utf8;` in every file.
- The observable phase set for the five current types must not change — this is a
  refactor of where the fact lives, not a change to the fact.
- `V20.pm` describes a historical file format; changing it is a separate question and needs
  an argued answer, not an assumed one.
- Hash-recorded scripts stay at their recorded permissions; recorded modes are a ceiling.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- What happens when `.cwf/templates/<type>/` is missing, unreadable, or empty — die
  (fail closed), or fall back to a frozen list, or return empty? `get_workflow_files`
  cannot fail today, so this is a new contract either way.
- How does the module learn the repo root, given `get_workflow_files($task_type)` takes no
  root and is called from temp-dir fixtures — a new parameter, `CWF::Common::find_git_root`,
  or an injectable override?
- Is the derived set cached per process, or `stat`ed on every call?
- Does `supported_types()` also become directory-derived, or does the canonical type list
  stay stated explicitly (and if directory-derived, what excludes `pool/` and `install/`)?
- Is the derived list's **order** part of the contract, and if so what defines it — sorted
  step letter, or something else?
- Does `V20.pm` change, or is it explicitly frozen as a historical format?
- What becomes of Task 260's interim detector (Assertion 3b) once the two encodings are
  one — retired, or restated as the derivation's own round-trip test?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — no, ~1 day.
- [ ] **People**: Does this need >2 people working on different parts? — no.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? — no; one concern (where the
      per-type phase set lives), with several decisions inside it.
- [ ] **Risk**: Are there high-risk components that need isolation? — the risks are
      concentrated in one function, so isolating them buys nothing.
- [ ] **Independence**: Can parts be worked on separately? — no; deleting the hash and
      landing the derivation must be one change or the tree is inconsistent between them.

**Result**: 0 of 5 signals triggered. No decomposition.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met. The per-type phase set is stated in exactly one place
(`.cwf/templates/<type>/`); `%WORKFLOW_FILES`, V21's duplicate POD claim, and
`discover_templates` are deleted. Symlink-only change demonstrated end-to-end via
`workflow-manager status 261 --workflow`. FR2 confirmed the five sets byte-for-byte identical
to baseline, order included. Every new failure mode (directory absent/unreadable/empty,
unknown type) has a defined, tested outcome. `prove -r t/` 91 files / 1560 tests PASS;
`cwf-manage validate` OK.

Estimate 1 day; actual ~3.5 hours. All seven `## Open Decisions` were answered — four by
owner decision (no memo, explicit type list, warn-not-throw, D7 scope) — but they were
answered *after* b–e were written, costing ~75 minutes of plan rework.

## Lessons Learned
The risk register was accurate about ordering, the new failure mode, and the
`supported_types()` coupling; all three were settled cheaply in requirements/design. The
unregistered risk — rework churn from decisions taken after the plan set was written — was
the actual time sink. Enumerating the open decisions was not enough; they needed answers
before b.

The decomposition check (0 of 5) held: this was correctly one task. Note this file shipped
with a duplicated `## Decomposition Check` block that a full plan-review round did not catch.
