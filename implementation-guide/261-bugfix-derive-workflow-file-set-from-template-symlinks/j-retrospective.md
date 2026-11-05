# Derive workflow file set from template symlinks - Retrospective
**Task**: 261 (bugfix)

## Task Reference
- **Task ID**: internal-261
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/261-derive-workflow-file-set-from-template-symlinks
- **Template Version**: 2.2
- **Retrospective Date**: 2026-08-30

## Executive Summary
- **Duration**: ~3.5 hours wall clock, single session (16:12–19:41, 2026-08-30), against an
  estimate of 1 day — roughly 60% under.
- **Scope**: Delivered as requested and deliberately narrowed twice by owner decision. The
  static `%WORKFLOW_FILES` hash, `V21.pm`'s duplicate POD claim, and
  `TemplateCopier::Core::discover_templates` are all deleted; `.cwf/templates/<type>/` is now
  the only hand-maintained statement of the per-type phase set. Withdrawn in flight: FR5, the
  consumer recovery policy (FR6a/D6), and the missing-type-directory validator category.
- **Outcome**: Success against every stated success criterion — but **the defect class this
  task was opened to close survives by a second route** (the copier's filter is looser than
  the derivation's), and that route was ruled out of scope by design decision D7. This is the
  honest headline, and it is recorded rather than smoothed.

## Variance Analysis

### Time and Effort
- **Estimated**: 1 day overall (the plan did not estimate per phase).
- **Actual**, from commit timestamps:
  - Planning (a): ~1 min (16:12–16:13)
  - Requirements (b): ~9 min (16:13–16:22)
  - Design (c): ~14 min (16:22–16:36)
  - Implementation plan (d): ~9 min (16:36–16:45)
  - Testing plan (e): ~2 min (16:45–16:47)
  - Owner-decision rework (3 commits): ~75 min (16:47–18:41)
  - Implementation exec (f): ~48 min (18:41–19:29)
  - Testing exec (g): ~12 min (19:29–19:41)
- **Variance**: Under by ~60%. The estimate's stated reason for "Medium" complexity — that
  this converts a function which cannot fail into one which can — was the right thing to be
  worried about, and it was the requirements/design phases that absorbed it, not exec. The
  single largest block of elapsed time was not any workflow phase: it was the ~75 minutes of
  **rework after owner decisions**, which rewrote three plan files in place. That is a real
  cost and it is invisible in a per-phase estimate.

### Scope Changes
- **Additions**:
  - Control-character escaping in `CWF::Validate::Templates` violation records. Not planned —
    surfaced by the f-phase security reviewer once the validator began printing untrusted
    filesystem input into agent-read output, then found half-done by the g-phase reviewer and
    completed (the symlink *target* was the carrier that had been missed).
  - Documentation correction sweep: `central-template-pool.md`, `DESIGN.md`,
    `task-type-inference.md`, `workflow-overview.md`, `CWF-PROJECT-SPEC.md` (2 sites),
    `SubtaskGate.pm`, `V20.pm`. Deleting a symbol that six documents described as the single
    source of truth made these mandatory, not optional.
  - `changeset-reviews/**` added to `exclude-paths.review` alongside `plan-reviews/**`.
- **Removals**:
  - **No memo/cache** — owner decision. `stat` on every call; the staleness of a cached set
    within a run was judged worse than the cost.
  - **The task-type list stays explicit** — owner decision. `supported_types()` remains a
    literal `@SUPPORTED_TYPES`; deriving it from directory names would sweep in `pool/` and
    `install/` and make config validation self-referential. The plan named the type set and
    the file set as two separate questions and that framing held.
  - **Warn, not throw; FR5 withdrawn; D6 handed to a successor** — owner decision. The
    derivation `carp`s once per directory and returns empty rather than dying.
  - **D7 put the live task-creation path out of scope**, which is why the copier-filter
    finding below is recorded rather than fixed.
- **Impact**: The removals kept the change to one function and its callers. They also mean
  this task is a *partial* close of its own defect class — see Future Work.

### Quality Metrics
- **Test Coverage**: Suite grew 1556 → 1560 tests across 91 files, all passing. New cases:
  TC-2/3/4/6/6a/7/8 in `t/workflowfiles-v21.t`, TC-12 and TC-12a in `t/validate-templates.t`.
  One assertion retired in place with its reason (Assertion 3b, Task 260's interim divergence
  detector) — plan-authorised, and both g-phase reviewers independently accepted it as not a
  weakening.
- **Defect Rate**: Five test files failed mid-exec. Four were stale sha256 entries — the
  integrity signal working correctly, resolved by the manifest refresh in the same commit per
  `hash-updates.md`. The fifth was a **real regression introduced by this task's own planning
  phase** and is the most valuable single finding of the task (see below).
- **Performance**: Not measured, and deliberately so — the no-memo decision made per-call
  `stat` cost an accepted constraint rather than a target. The plan's "measure before
  choosing" mitigation was overtaken by the owner choosing directly.

## What Went Well
- **The named deliverable landed exactly as stated.** Three hand-maintained encodings became
  one: `%WORKFLOW_FILES` (53 lines), V21's POD block (15 lines), and
  `discover_templates` (52 lines) are gone. Adding a phase to a task type really is one
  `ln -s` now, and `workflow-manager status 261 --workflow` listing the eight-phase bugfix set
  derived from `.cwf/templates/bugfix/` is the end-to-end proof, not an inference.
- **The FR2 migration check was designed not to defeat itself.** The pre-change literal was
  recovered from git (`git show 4928fff7:…`) and compared against the derived output for all
  five types, order included — identical. It was deliberately *not* landed as a fixture,
  because a golden list committed to `t/` would have re-created the very second encoding the
  task existed to delete. Getting this right required noticing that the obvious test is the
  wrong test.
- **The plan review caught two plan defects that would have failed in exec.** The plan's path
  literal was `'/../../templates'` — correct for `Common.pm`, off by one for `V21.pm`'s depth;
  FR2 could not have passed against it. And the plan's code sketch contradicted its own step
  text on stripping `.template`. Both were found by reading the plan against the tree rather
  than trusting it.
- **The changeset review earned its cost twice over.** 25 findings across 7 reviewers,
  19 fixed in phase. The two that mattered most were both about *this task's own work being
  half-finished in a way the tests did not show*: the `_escape` fix that covered the entry name
  but not the symlink target, and the test asserting that fix which scanned only `entry-name`
  violations while being named as though it scanned every printed field. A passing test that
  reads broader than it is remains the failure mode worth hunting.
- **Refuting my own claim was treated as a finding, not an embarrassment.** TC-17's inspection
  showed `security-review-changeset` does **not** fail open on an empty phase set — it
  over-supplies (the anchor falls back and widens the window; the derived exclusion class
  empties, so more files are supplied). That claim had been asserted in three artefacts. The
  BACKLOG entry was corrected immediately, because it would otherwise have sent its
  implementer to a helper where the correct action is to change nothing.

## What Could Be Improved
- **This task did not fully close the class it was opened for, and that needs to be said
  plainly.** The copier's filter (`\.template$` plus `-l`) is looser than the derivation's
  `\A([a-j]-[a-z-]+)\.md\.template\z`. `template-copier-v2.1` will still write
  `a-task_plan.md.template` into a task and the derivation will drop it — a file on disk that
  nothing enumerates, which is the Task 260 shape reached by a new route. `Validate::Templates`
  reports it, but only when someone runs `cwf-manage validate`; the path that *creates* the
  file has no runtime signal for the partial-drop case. D7 ruled the live task-creation path
  out of scope, which is a defensible decision, but the consequence is that the goal's promise
  — divergence can no longer fail silently — is only true on one side of the boundary.
- **The phase-e checkpoint committed a failing test, and I introduced it.** A `###` sub-heading
  inside a BACKLOG entry body collides with the heading-tree level reserved for entry metadata
  (`Task-Type`, `Priority`, `Identified in`), so the serialiser dropped four blank lines and
  `t/backlog-roundtrip-live.t` went red. It was committed at phase e and would have reached
  main. **The suite was not run at the planning checkpoints** — only at exec — which is exactly
  how it survived five commits. Planning phases that mutate live project files (BACKLOG.md is
  the obvious one) are not test-neutral and should not be treated as such.
- **Two artefacts still carry a claim now known to be false.** `b-requirements-plan.md` FR4 and
  `c-design-plan.md` D4 both state that `security-review-changeset` fails open. The BACKLOG was
  corrected; the plan files were not, because correcting them requires re-entering
  `/cwf-requirements-plan` and `/cwf-design-plan`, which is an owner decision rather than a
  unilateral exec-phase edit. Left standing, they are a trap for anyone reading the task's
  reasoning later.
- **Rework after owner decisions cost more than any single phase and is unbudgeted.** Three
  commits between 16:47 and 18:41 rewrote decisions back through b, c, d and e. The decisions
  themselves were right and cheap to make; propagating each one across the plan set was the
  expense. The plan's `## Open Decisions` block named all seven of these questions correctly —
  they were simply answered after the plans were written rather than before.
- **`a-task-plan.md` shipped with a duplicated `## Decomposition Check` section** (the filled-in
  one followed by the raw template block). Cosmetic, but it survived a full plan review round.

## Key Learnings

### Technical Insights
- **A golden-list test can re-create the encoding you just deleted.** The migration check has to
  be a one-shot comparison against history, not a committed fixture. This generalises to any
  "delete the second copy" refactor: assert equivalence against the *past*, not against a new
  constant.
- **Deleting a symbol is a documentation change with a code component.** Six documents claimed
  `%WORKFLOW_FILES` was the single source of truth. Grepping for the symbol name found the
  code; finding the prose required grepping for the *claim*.
- **Escaping untrusted input is not done until every printed field is covered.** The entry name
  was the obvious carrier; the symlink target was the easier one, needing no odd filename. A
  half-applied escape with a test named as though it were whole is worse than no escape, because
  it retires the suspicion.
- **Warn-and-return-empty is a real contract, not a soft option.** It required a
  `%_warned_dirs` guard keyed on directory *and* type so a loop over tasks does not emit the
  same warning hundreds of times — a detail the "just `carp`" framing hides.

### Process Learnings
- **Estimation was pessimistic in the right direction but wrong about where the risk sat.** The
  risk register correctly identified ordering, the new failure mode, and `supported_types()`
  coupling. All three were settled in requirements/design at low cost. The unregistered risk —
  rework churn from late decisions — was the actual time sink.
- **The suite is a gate for exec phases and nothing else, and that is a gap.** BACKLOG.md and
  CHANGELOG.md are live project files with a live round-trip test. Any phase that writes them
  can go red.
- **"Recorded, not fixed" is doing real work as a category.** Six findings went there, each with
  a stated reason: owner decision, out of scope by D7, or test churn beyond blast radius. That
  is a defensible use of the category; the risk to watch is it becoming a disposal chute.

### Risk Mitigation Strategies
- **Effective**: treating list *order* as contract and asserting it in full before deleting
  anything; separating the type-set question from the file-set question; disclosing the
  `SubtaskGate` fail-open path in FR4/D4 *before* exec, so both exec reviewers could recognise
  it as owned rather than re-raise it.
- **Unexpected**: the reviewer refuting a claim the task itself had made three times. Worth
  generalising — reviewers are a check on the task's *assertions*, not only on its diff.
- **Early warning that proved valuable**: Task 260's Assertion 3b. It was built as an interim
  detector for exactly this divergence, it flagged the problem, and it was retired here with its
  reasoning recorded rather than left asserting a tautology. The interim-detector-with-a-named-
  successor pattern worked end to end.

## Recommendations

### Process Improvements
- **Run `prove -r t/` at planning checkpoints that touch live project files**, not only at exec.
  The phase-e failure is the evidence; the cost is ~77 seconds.
- **Answer the `## Open Decisions` block before writing b/c/d/e, not after.** This task wrote
  five plan files, then took four owner decisions, then rewrote them. Surfacing the decisions
  at the end of phase a — where they were already correctly enumerated — would have removed the
  single largest time block.
- **When exec refutes a claim made in a plan file, treat correcting that file as task work**, not
  as an optional follow-up. Currently the exec phase can only flag it, because plan files belong
  to their own skills — which is right, but it means a known-false statement can ship.

### Tool and Technique Recommendations
- The **historical-comparison migration check** (recover the pre-change literal from git, compare,
  do not commit it) is worth naming as a standard technique for encoding-deletion refactors.
- The **warn-once guard keyed on the full lookup identity** is worth reusing wherever a
  per-item filesystem read sits under a loop over tasks.

### Future Work
- **Correct FR4 in `b-requirements-plan.md` and D4 in `c-design-plan.md`** to state that
  `security-review-changeset` over-supplies rather than fails open, leaving `CWF::SubtaskGate`
  as the one genuine fail-open site. Requires `/cwf-requirements-plan 261` and
  `/cwf-design-plan 261`. **Owner decision — not taken unilaterally.**
- **Close the copier route** — backlog entry *"Task creation silently skips a non-symlink
  template entry"*, which now carries the pattern-disagreement table, both directions of
  divergence, and the proposed `phase_entry_name` filter as its step 2. This is the entry that
  finishes what Task 261 started.
- **The unknown-type fallback and the status denominator gap** — backlog entries
  *"Unrecognised task type falls back to the feature phase set silently"* and *"Task status
  silently drops phases from both numerator and denominator"* hold the withdrawn FR6a/D6
  analysis.
- **Duplicate-letter invariant is now enforced by nothing.** `%WORKFLOW_FILES` guaranteed one
  entry per letter implicitly; `security-review-changeset:775`'s comment "Letter ordering IS the
  array index" now rests on an unenforced assumption. Folded into the copier backlog entry.
- **Test-scaffolding consolidation** (`make_fixture` vs `create_templates_tree`; nine copies of
  the `warnings_from` idiom) — real R3 points, declined here as churn beyond blast radius.

## Status
**Status**: Finished
**Next Action**: Task complete — suggest merge to main
**Blockers**: None identified
**Completion Date**: 2026-08-30
**Sign-off**: Retrospective completed by the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning set: `a-task-plan.md` … `e-testing-plan.md` (this directory)
- Execution: `f-implementation-exec.md`, `g-testing-exec.md`
- Plan reviews: `plan-reviews/{requirements,design,implementation}/` — 15 reviewer reports
- Changeset reviews: `changeset-reviews/{implementation-exec,testing-exec}/` — 7 reviewer reports
- Baseline commit: `4928fff7321a4c14c1047972b4776cfe71eded1d`
- Phase checkpoints: `53f3e7dc` (a) … `0ca23d4b` (g), preserved on the checkpoints branch
- Final state: 50 files changed (+4334/−221); `prove -r t/` 91 files / 1560 tests PASS;
  `cwf-manage validate` OK
