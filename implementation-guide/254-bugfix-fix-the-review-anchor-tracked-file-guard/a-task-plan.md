# Fix the Review Anchor tracked-file guard - Plan
**Task**: 254 (bugfix)

## Task Reference
- **Task ID**: internal-254
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/254-fix-the-review-anchor-tracked-file-guard
- **Baseline Commit**: 34d70272f3763091a0043db8b2bbb6de5cea3ee3
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Fix the Review Anchor tracked-file guard

**Why (intent):** The `**Review Anchor**` mechanism shipped by Task 252 exists so each
phase's reviewers see only that phase's diff. It has never once fired. On Task 253 — the
first task run entirely after 252 merged — every reviewer fell back to `**Baseline
Commit**` and read the whole task, which is the pre-252 behaviour. That is not a
degradation anyone notices: nothing fails, no gate goes red, and the only diagnostic is a
`warn` on a checkpoint commit's stderr. Task 253's `f-` went over cap at 1150 production
lines and deferred its code review as a direct consequence. The mechanism is inert on
every host until this is fixed, and its inertness is invisible.

**Explicit request:** The user pointed at the BACKLOG entry
`Review Anchor is never written: the tracked-file guard makes Task 252 a no-op` (Priority
Very High, identified in Task 253 rollout) and said "ok, create a task to fix this". No
deliverable was named beyond the fix itself; the entry's own two mandates are carried in
as scope:

- "a test that fails against today's code: create the task dir, commit all ten templates,
  run a checkpoint, assert the next file carries an anchor"
- "a phase producing no anchor should be visible where the anchor is consumed — the
  changeset context block already reports the window and is read"

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A phase checkpointed in a task whose later wf files are **already committed** leaves
      the next phase's file carrying that phase's own anchor — i.e. the anchor is written
      regardless of how the target file reached git.
- [ ] Re-checkpointing an earlier phase after a later one has recorded its anchor does not
      move that anchor forward. (The property the current guard was reaching for survives.)
- [ ] The failing-first test exists: a test asserting the above fails against
      `main` at `34d7027` and passes after the change.
- [ ] A phase that produces no anchor is visible to a reader of the artefact that consumes
      it, not only on a stderr stream nobody reads.
- [ ] `prove -r t/` is green and `cwf-manage validate` reports no new violation.

## Original Estimate
**Effort**: 0.5 days
**Complexity**: Low
**Dependencies**: None — the fix is confined to `cwf-checkpoint-commit`, the
`CWF::TaskState` anchor accessors it calls, and the changeset helper that reports the
window.

## Major Milestones
1. **Reproduce**: a test that commits the full template set before checkpointing, and
   fails today.
2. **Correct the guard**: the refusal condition becomes true rather than assumed, and the
   existing `t/checkpoint-anchor.t` subtest that pins the false premise is rewritten.
3. **Surface the absence**: a missing anchor becomes legible where the window is reported.
4. **Verify on this task's own checkpoints**: this task's later phases carry real anchors.

## Risk Assessment
### High Priority Risks
- **Risk 1**: The fix passes its tests and is still inert on real hosts — exactly what
  happened to Task 252, whose 14 subtests all passed over a mechanism that did nothing.
  - **Mitigation**: The reproduction must mirror the real shape (all templates committed
    at the a-phase), and this task's own c/d/e/f/g checkpoints are the live proof: after
    the fix lands, each subsequent wf file must be observed to carry an anchor.
- **Risk 2**: Removing or loosening the guard lets a re-run overwrite an anchor with a
  later sha, anchoring a re-review *after* its own content — the failure the guard was
  written to prevent. Silent, and worse than the current bug.
  - **Mitigation**: Success criterion 2 pins it; a subtest must cover the re-checkpoint
    ordering explicitly, not just the happy path.

### Medium Priority Risks
- **Risk 3**: This task's own a-phase checkpoint reproduces the bug on itself (seven
  templates staged together), so its later phases review against the wide window.
  - **Mitigation**: Accepted knowingly for the a-phase; noted so a wide window on c/d/e
    is not misread as evidence the fix failed.

## Dependencies
- None external. Task 252 (anchor mechanism) and Task 253 (which surfaced the defect) are
  both merged to `main` at the baseline.

## Constraints
- Perl core modules only; `use utf8;` in every `.cwf/` Perl file.
- `cwf-checkpoint-commit` is a hash-registered script: `script-hashes.json` must be
  updated and its recorded permissions restored after editing.
- Anchor recording is best-effort by design — every failure path in `record_review_anchor`
  is a warning or a no-op, never an exit, because the phase has already been committed.
  That property is not to be traded away for better diagnostics.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Which of the BACKLOG entry's three scope options becomes the fix — drop the guard and
  rely on `anchor_set`'s single-key replacement, test for the presence of the
  `**Review Anchor**:` field instead of the file's tracked state, or constrain a-phase
  staging? The entry argues for the second; it is not yet chosen.
- Where does "no anchor" become visible — the changeset context block that already reports
  the window, the checkpoint helper's own output, or both? And is it a report or a gate?
- Does the standing checkpoint guidance ("run `git status`, stage untracked files so new
  ones are not missed") need amending, or does the chosen fix make it harmless? The BACKLOG
  entry names this instruction/mechanism conflict as the proximate cause.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: No — one guard condition, one test file, one diagnostic.
- [ ] **People**: No — single-author change.
- [ ] **Complexity**: No — two concerns (guard correctness, diagnostic visibility), both in
      the same call path.
- [ ] **Risk**: No — the risky part (re-checkpoint ordering) is pinned by a test, not
      isolated by a subtask.
- [ ] **Independence**: The diagnostic could ship separately, but it is three lines in the
      same code path; splitting it costs more than it saves.

**Verdict**: 0 signals triggered. No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met.

- [x] A phase checkpointed in a task whose later wf files are already committed leaves the
      next phase's file carrying that phase's own anchor — observed live at `4cd02b1`
      (`c-`→`d-`) and `0277de3` (`d-`→`e-`), the mechanism's first firings on any host.
- [x] Re-checkpointing an earlier phase does not move a recorded anchor — term 1 is
      write-once, pinned by subtest, and exercised in production when `f-` was
      re-checkpointed.
- [x] The failing-first test exists (`t/checkpoint-anchor.t`, red against `34d7027`).
- [x] A phase producing no anchor is legible in the artefact — the checkpoint now names the
      sha's source (`this phase's checkpoint` vs `inherited from <phase>`), which found two
      further defects within minutes.
- [x] `prove -r t/` 90 files / 1,471 tests green; `cwf-manage validate`: OK.

**Duration**: ~70 min against a 0.5-day estimate (−70%). The three Open Decisions resolved
as: field-presence test (option 2, as the BACKLOG entry argued) plus a successor-status
term; visibility in the checkpoint helper's own output as a **report**, not a gate; and the
`git status` staging guidance left unchanged because the chosen fix makes it harmless.

Seven BACKLOG entries recorded; full list in `j-retrospective.md`.

## Lessons Learned
- **Risk 1's mitigation is the transferable part of this task.** Requiring the fix to be
  observed working on *this task's own checkpoints*, not merely to pass tests, is what
  caught a defect the green suite could not see. Task 252 passed 14 subtests over a
  mechanism that did nothing.
- **Risk 3 was accepted correctly.** The a-phase reproduces the bug on itself, so `c-`/`d-`
  reviewed against the wide window — predicted here, and so not misread later as the fix
  failing.
- **The estimate was right about the fix and silent about the reviews.** For a defect whose
  subject is an invisible failure, the review rounds are the work; they changed the fix's
  shape twice and both times made it smaller.
