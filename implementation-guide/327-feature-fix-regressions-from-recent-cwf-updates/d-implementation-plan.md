# Fix regressions from recent CwF updates - Implementation Plan
**Task**: 327 (feature)

## Task Reference
- **Tracker ID**: internal-327
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/327-fix-regressions-from-recent-cwf-updates
- **Template Version**: 2.2

## Goal
Implement Fix regressions from recent CwF updates following the approved design and requirements.

## Trade-offs
- **Spends / buys**: buys Correct (four regressions closed, one gate made stricter);
  spends little Simple (two small shared helpers) and Efficient (one extra git log per
  `control` call at a phase end).
- **Expected size**: about 65 production lines added (NFR3 cap 80; D5 ~25 with its two
  context paths, squash check and seal-order rule); about 90 deleted (FR4).
- **Existing code (from a-)**: see c-.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/TaskLayout.pm` — D7: `checkpoint_subject($num, $stem)` and
  `checkpoint_stem($num, $subject)` beside `review_token_of` (~224); exact form
  `Task <num>: Complete <stem, hyphens as spaces> phase` only.
- `.cwf/lib/CWF/Seal.pm` — D5: `phase_closed($task, $letter)` after `tip` (~681).
  `$task`, not a context, on purpose: `task_context` dies for a v2.1 task.
  - Context: `task_context($task, start => 0)` when `seals_judge` holds; for v2.1,
    `locate` + `_origin` give the same `lower`/`rootless` pair. An `uncommitted` refusal →
    not closed.
  - Range: `lower..HEAD`, or HEAD alone when rootless, so the task's first commit (a-'s
    checkpoint commit) is in it; `git log --first-parent -z --format=%H%x00%s`, newest
    first.
  - Own seals: `records($ctx, chain_of($letter), level($ctx->{root}))` filtered to
    `phase eq $letter`; none for v2.1 or for a phase with no chain (a, e, h, i:
    `chain_of` undef, `records` not called).
  - Squash, once, before the walk: the task's origin commit (already computed) closes
    every phase when its subject is not a checkpoint subject, `_squash_mark` names this
    task, and no other first-parent commit of the task (subject `Task <num>: `) is newer
    in the range. During a task, a-'s checkpoint commit or a later seal fails this, so
    a hand-made first commit never reads as the squash.
  - Walk newest first:
    - an own seal before any match → not closed;
    - a commit whose `checkpoint_stem` is this phase's stem → a match. For a phase with
      a chain under `seals_judge`, it closes the phase only if an own seal is older
      than it in the walk, so a hand-made subject on an unreviewed phase does not.
      For v2.1 and chain-less phases, the match alone closes it.
    - A git failure dies.
- `.cwf/lib/CWF/TaskState.pm`
  - D1: `limit_decision` / `_limit_decision` accept `closed_under_old_rule`; step 6
    (~3557) returns the owner cause `flags` "<lens>-<n> is flagged applied in g-; no later
    phase reviews the fix" for any `applied` g- flag, or only a security one when
    `closed_under_old_rule` is set.
  - `owner_question` (~3137): the agent-close line ends "…commit the phase
    (cwf-checkpoint-commit), then apply the fixes as the next phase's work".
  - FR4b: delete lines ~205–272 (the cutover block), the `preserve_cutover_unconfigured`
    export (~87) and the POD reference to `_configured_cutover` (~3221).
- `.cwf/lib/CWF/Validate/Workflow.pm` — D1: `_agent_close_violation` (~365) passes
  `closed_under_old_rule => 1`.
- `.cwf/scripts/command-helpers/workflow-manager.d/control` — D4, in order, for a
  Finished phase: `phase_closed` (a die → `ask-user` with its cause); if closed, skip the
  round checks. Then the existing checks (a waiver at the tip already falls through:
  `_round_count` supersedes the older rounds). Finished branch (~181): closed →
  `continue` + the existing next-phase line (the three no-successor lines keep
  `ask-user`); not closed → `continue` / "commit the phase (cwf-checkpoint-commit)". The
  comment at ~115 names the new step; the 302.4 split stands.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` — D3: before `privacy_fix` (~106)
  and the gate, refuse when `phase_closed` names a commit ("'<letter>' is already closed
  by <sha7>", route "commit any later edit to this phase with the current phase's work";
  exit 4; nothing written). `phase_closed` runs in the gate's eval-or-refuse form: a die
  → exit 4, "the closed-phase check could not run: <cause>". Otherwise the gate would refuse a plan phase's
  re-close first (its status change is plan-chain work) with a route that reopens it.
  The subject comes from `checkpoint_subject` (~142); `git commit --allow-empty` (~201).
- `.cwf/scripts/command-helpers/security-review-changeset` — D2: `measure_and_exit`
  (~2020) first, when `seals_judge`: `task_context`, `tip($ctx, 'exec')`, the f- seals on
  its walk; start = the oldest's `start`, end = the newest's `end`. A die → warn and exit
  1. No f- seal → the existing Review Anchor path, unchanged.
- `.cwf/lib/CWF/ActiveHours.pm` — D7: `parse_boundaries` (~286) uses `checkpoint_stem`; the
  legacy `$retro_re` stays local.
- `.cwf/scripts/command-helpers/task-workflow.d/delete` — D7: ~325 uses `checkpoint_stem`.
- `.cwf/scripts/cwf-manage` — FR4b: delete the gate-note loop (~1470–1498) and the
  `use CWF::TaskState ();` line (~37), whose only user is that loop.

### Supporting Changes
- `.claude/rules/cwf-owner-questions.md` — D6 paragraph.
- FR1 texts: `.cwf/docs/glossary.md` ("agent close", "round limit"),
  `.cwf/docs/skills/checkpoint-commit.md` § "At the round limit",
  `.cwf/docs/skills/plan-review.md` step 7, `.cwf/docs/abstractions/wf-phase.md` (~52,
  "carries fixes" → "leaves its fixes to"), the "At the round limit" paragraph of the five
  reviewed-phase skills (`.claude/skills/cwf-{requirements-plan,design-plan,
  implementation-plan,implementation-exec,testing-exec}/SKILL.md`, Edit tool), and
  `.cwf/docs/skills/security-review.md`'s `note agent-closed` text if it disagrees.
- FR4a: `.cwf/docs/skills/security-review.md` § "The vintage rule, and its limit"
  (~1187–1200): the cutover description goes.
- `.cwf/security/script-hashes.json` — sha256 refreshed for every edited file it lists,
  in the same commit.
- `BACKLOG.md` / `CHANGELOG.md` — FR6: retire under Task 327 "Agent close refuses on the
  fixes it is meant to carry", "Exec size check reads the retired Baseline start", "Dead
  cutover keys and cache after Task 324", "workflow-manager control prints ask-user after
  g- is Finished with nothing open", "cwf-manage validate suggests a later
  preserve-cutover-task than the documented rule".
- Tests: see Step 2.

- **Deletes**: REVIEW_PRESERVE_CUTOVER, REVIEW_ROUND_BINDING_CUTOVER, CUTOVER_DEFAULT, _configured_cutover, cutover_unconfigured, preserve_cutover_unconfigured, _cutover_cache

## Implementation Steps
### Step 1: Setup
- [ ] Baseline: `prove -rQ -j16 t/` and `cwf-manage validate` green at HEAD.

### Step 2: Tests first (each fails before its change)
- [ ] `t/tasklayout.t`: `checkpoint_subject` round-trips through `checkpoint_stem` for every
  stem; `Task N: Complete retrospective notes` and another task's subject → undef.
- [ ] `t/seal.t`: `phase_closed` — checkpoint commit → closed; a- whose checkpoint commit
  is the task's first commit → closed; e- (no chain) → closed by its checkpoint commit
  alone; an own seal newer than it → not; another phase's newer seal → still closed; a
  waiver alone → not; a g- subject-only commit with no own seal → not; the subject only
  on a side branch → not; a squashed task → every phase closed; a hand-made
  non-checkpoint first commit followed by an unreviewed Finished c- or g- → not closed;
  v2.1 task with a
  checkpoint commit → closed; uncommitted → not.
- [ ] `t/limit-decision-units.t`: g- non-security `applied` at the limit → owner `flags`
  with the new text; with `closed_under_old_rule` → `agent-close`; withdrawn and
  `declined` → `agent-close`; security `declined` still refused.
- [ ] `t/workflow-manager-control.t`: Finished and closed → `continue` / `Next phase:`;
  Finished, not closed → `continue` / "commit the phase"; agent close → checkpoint
  commit → `continue` / `Next phase:` (phase In Progress before the close, too); waive →
  `control` with the phase In Progress (no owner question) → checkpoint commit →
  `control` (`Next phase:`); a
  reviewed phase with no own seal → "commit the phase", and `cwf-checkpoint-commit`
  refuses with the gate's cause; a- and e- Finished and closed chain; j- closed → "Task
  complete" `ask-user`; a squashed task's Finished j- → "Task complete" `ask-user`; a
  g- subject-only commit with no own seal → no `continue` / `Next phase:`; a git
  failure in `phase_closed` → `ask-user`. Existing TC-13 and
  v22-rounds cases still pass.
- [ ] `t/checkpoint-commit-staging.t`: a close with nothing to stage commits (empty);
  a second close is refused with "is already closed by", exit 4, nothing written, on a
  plan-chain phase (b-), on an unreviewed one (a-) and on a squashed task's j-; a
  `phase_closed` failure → exit 4, "could not run"; after a hand-made non-checkpoint
  first commit, an unreviewed phase's first close is allowed.
- [ ] `t/exec-size.t`: f- seals give start and end; a superseded f- seal is ignored; no
  f- seal → Review Anchor; neither → "anchor missing"; seal walk failure → exit 1.
- [ ] `t/task-workflow-delete-merged.t`: a `Task N: Complete retrospective notes` commit is
  listed as non-checkpoint.
- [ ] FR4c: a config setting both cutover keys still validates (in
  `t/cwf-manage-section-refs-guard.t`, replacing TC-2.5..2.10, lines 234–313).
- [ ] Remove the cutover fixtures: `t/lib/CWFTest/ValidateTree.pm` 27–29,
  `t/cwf-manage-phase-set-history.t` 57–64.

### Step 3: Core implementation
- [ ] D7 → D5 → D3 → D4 → D1 → D2, each green before the next.
- [ ] FR4b deletions; the mechanical check sweeps the Deletes line.

### Step 4: Documentation
- [ ] FR1 texts, FR4a, D6; c- prose already uses "checkpoint commit".
- [ ] Hash refresh; FR6 retirements via `backlog-manager retire --task=327`.

### Step 5: Validation
- [ ] `prove -rQ -j16 t/` and `cwf-manage validate` green (D1's evidence: no historical g-
  phase turns red).
- [ ] Production lines added ≤ 80 (`cwf-exec-size` at g-).
- [ ] The two one-off text checks are e-'s (NFR5).

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
All of FR1–FR6 in this task; nothing deferred.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Steps executed in f-; the review fixes added the subject read-back's failure path and two
local `require`s.

## Lessons Learned
None.
