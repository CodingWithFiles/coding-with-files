# Normalise copier phase filter, unique letters - Plan
**Task**: 263 (hotfix)

## Task Reference
- **Task ID**: internal-263
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/263-normalise-copier-phase-filter-unique-letters
- **Baseline Commit**: 0559af71220890c6421515d7e2d324637e61e640
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, j-retrospective.md

## Goal
Normalise copier phase filter, unique letters

**Why (intent):** Two invariants that consumers already rely on are not enforced at the
point that produces the phase set.

1. *One definition of a phase entry name.* `CWF::WorkflowFiles::phase_entry_name`
   (`\A([a-j]-[a-z-]+)\.md\.template\z`) is the single definition, but
   `template-copier-v2.1:270` still opens with its own looser `\.template$` test. Since
   Task 262 the two no longer *disagree in outcome* — the looser test admits an entry and
   `classify_entry` then refuses it — but a second pattern for "is this entry addressed
   to us" is exactly the divergence Task 261 set out to remove, and it is the thing that
   has drifted twice already.
2. *One entry per phase letter.* `%WORKFLOW_FILES` (removed) guaranteed this structurally;
   `phase_entry_name` does not. `security-review-changeset:775` carries the standing
   comment "Letter ordering IS the array index", which now rests on an invariant nothing
   checks. Two `d-*` templates in one type directory produce a task whose phase ordering
   is decided by the slug, silently.

**Explicit request:** "ok normalise the copier to use `\A([a-j]-[a-z-]+)\.md\.template\z`"
and "enforce it, if the the templates or copier gets a collision on the `[a-z]-.*`
grouping then raise an error and exit. create a hotfix task for this."

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

**Goal/why tension to surface (owner decision, see Open Decisions):** the request names
`exit` for the collision case, and the backlog entry names "the existing `exit 2` posture"
for the name mismatch. Task 262 *deliberately* chose warn-and-continue for a bad entry
(AC3: "one bad entry must not abort creation", pinned by
`t/template-copier-symlink-refusal.t`). A literal reading of "normalise the filter"
therefore collides with a decision taken one task ago. The collision check has no such
conflict — a duplicate letter is a property of the *set*, not of one entry, and no
partial task can be correct in its presence.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] **SC1**: No source file other than `CWF::WorkflowFiles::phase_entry_name` decides
      whether a directory entry is a phase template for the v2.1 path. A grep for
      `\.template` patterns across `.cwf/scripts/` and `.cwf/lib/` returns the single
      definition plus the deliberately-frozen v2.0 copier, and nothing else.
- [ ] **SC2**: A task-type template directory holding two entries with the same phase
      letter cannot produce a task. The attempt fails with a `[CWF] ERROR:` naming the
      letter and both entries, a non-zero exit, and no partially-populated task directory
      left behind.
- [ ] **SC3**: The same duplicate-letter condition is reported by `cwf-manage validate`,
      so it is discoverable before anyone tries to create a task.
- [ ] **SC4**: Task 262's behaviour on a *single* malformed entry is unchanged or changed
      only by an owner decision recorded in this file — the existing
      `t/template-copier-symlink-refusal.t` cases either still pass or are retired with
      the reason written down.
- [ ] **SC5**: `prove -r t/` is green and `cwf-manage validate` reports no violations
      against the real repository tree.

## Original Estimate
**Effort**: 0.5 days
**Complexity**: Low
**Dependencies**: None external. Builds directly on Task 261 (`phase_entry_name` as the
single definition) and Task 262 (`classify_entry` shared with the copier).

## Major Milestones
1. **Single filter**: the v2.1 copier's discovery loop no longer carries a pattern of its
   own; entry admission goes through the shared definition.
2. **Collision gate**: a set-level duplicate-letter check exists in one place and is
   reached by both the phase-set producer and the copier.
3. **Pinned**: tests cover the duplicate-letter refusal and the retained/retired
   single-entry behaviour; backlog entry updated to its true state.

## Risk Assessment
### High Priority Risks
- **Regressing Task 262's warn-and-continue.** Filtering entries through
  `phase_entry_name` *before* `classify_entry` runs restores the exact silent-drop bug
  262 fixed — the mis-named entry disappears with no message. This is the most likely way
  to implement the request wrongly.
  - **Mitigation**: treat "which pattern admits an entry into the loop" and "what happens
    to an entry that fails the shared rule" as two separate decisions (OD-1, OD-2). Keep
    `t/template-copier-symlink-refusal.t`'s existing cases as the regression alarm and do
    not weaken them to make a new implementation pass.

### Medium Priority Risks
- **Widening the loop admits ordinary files.** Dropping the `\.template$` prefilter and
  classifying every directory entry (as `validate` does) means a stray `README` or an
  editor backup in a type directory now produces a refusal message on every task
  creation.
  - **Mitigation**: OD-1 decides this explicitly; if it lands, check the real
    `.cwf/templates/*/` tree for such entries first so the change is not noisy on day one.
- **Duplicate-letter check placed where only one consumer reaches it.** Putting it inside
  the copier leaves `template_phase_entries` — the enumerator the status, subtask-gate and
  changeset builder use — still blind, which is the "Task 260 shape" this repo has already
  been bitten by.
  - **Mitigation**: OD-3 fixes the location before implementation; SC1/SC3 test both
    consumers, not just the copier.
- **Fatal check breaks an existing installation.** A user's tree with a duplicate letter
  today would start failing task creation on upgrade.
  - **Mitigation**: verify the shipped `.cwf/templates/*/` sets are collision-free
    (they are, by inspection of the symlink sets) and note the upgrade behaviour in
    `h-rollout.md`.

## Dependencies
- `CWF::WorkflowFiles::phase_entry_name` — the single definition being adopted.
- `CWF::Validate::Templates::classify_entry` — already applies that definition; the
  copier's per-entry gate since Task 262.
- `t/template-copier-symlink-refusal.t` (TC-1..TC-5) and `t/validate-templates-classify-entry.t`
  — the existing behavioural pins.
- Backlog entry "Task creation silently skips a non-symlink template entry" — this task
  closes its remaining two sub-parts (step 2 and the duplicate-letter check).

## Constraints
- Perl core modules only; `use utf8;` in every `.cwf` Perl file.
- `template-copier-v2.0` is deliberately frozen and out of scope — it keeps its own
  pattern by prior decision.
- Recorded permissions are an upper bound; restore edited scripts to their **recorded**
  mode, not a bumped one.
- Any change to a hashed script requires the manifest to be updated through the normal
  route — never by smoothing a mismatch away.

## Open Decisions
- **OD-1 — What admits a directory entry into the copier's discovery loop?** Replace
  `\.template$` with a `phase_entry_name` test (mis-named entries vanish silently again),
  or drop the prefilter entirely and classify every entry as `validate` does (mis-named
  entries are refused loudly, but so is any unrelated file)?
- **OD-2 — On a name mismatch, does the copier warn-and-continue (Task 262's AC3) or
  `exit 2` (the backlog entry's wording, echoed by the user's "raise an error and
  exit")?** Does the user's `exit` instruction apply to the collision case only, or to
  both?
- **OD-3 — Where does the duplicate-letter check live** so that the copier,
  `template_phase_entries` and `cwf-manage validate` all reach it exactly once?
  `classify_entry` is per-entry and structurally cannot see a collision.
- **OD-4 — What is the letter grouping?** The user wrote `[a-z]-.*`; `phase_entry_name`
  admits only `[a-j]`. Confirm the check keys on the captured `[a-j]` letter.
- **OD-5 — Do `t/template-copier-symlink-refusal.t` TC-4 and TC-5 survive?** They were
  written provisional on OD-1; the answer follows from OD-1 and OD-2 rather than being
  chosen independently.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: No — under a day.
- [x] **People**: No — one worker, one subsystem.
- [x] **Complexity**: Two concerns (entry admission, set-level uniqueness), both in the
      same call path and sharing the same predicate. Below the 3+ threshold.
- [x] **Risk**: The one real risk (regressing 262) is mitigated by existing tests, not by
      isolation.
- [x] **Independence**: The two parts *could* be split, but the collision check needs the
      normalised filter's captured letter, so splitting adds a handoff for no gain.

**Verdict**: 0 of 5 signals argue for decomposition. Proceed as a single hotfix.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
SC1–SC5 all met. SC1 with one clarification worth recording: a `\.template` grep across
`.cwf/scripts/` and `.cwf/lib/` returns four extra hits beyond the single definition and
the frozen v2.0 copier, and none is a competing admission rule for the v2.1 path —
`TemplateCopier/Core.pm` is dead production code (already backlogged),
`TemplateRefs.pm` builds a pool inventory, and `SectionRefs.pm` parses doc path operands.
Different questions, not a divergence.

Estimate 0.5 days, actual ~2.3h of checkpoint time in one day.

## Lessons Learned
All three medium risks fired, and naming each mitigation with a **destination** rather
than an intention is what made them checkable later. The one that mattered most —
"note the upgrade behaviour in `h-rollout.md`" — belonged to a phase that had not run
yet when the risk was realised, so `f-` carried it forward as an unticked Deferral Check
box instead of declaring itself clean. That is the mechanism that stopped it evaporating.
