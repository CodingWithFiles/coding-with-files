# Re-review reviewer-driven fixes in exec phases - Plan
**Task**: 302 (feature)

## Task Reference
- **Tracker ID**: internal-302
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/302-re-review-reviewer-driven-fixes-in-exec-phases
- **Baseline Commit**: 22c09cc31dbf7a867e31ce2aef2d3baeb0bee967
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Re-review reviewer-driven fixes in exec phases

**Why (intent):** an exec-phase review round reads `[anchor, worktree)`. Fixes applied in
response to its findings land in the same checkpoint commit, and that commit becomes the next
phase's `**Review Anchor**` — so the fixes sit behind the anchor and no reviewer ever reads them.
`g-` fixes are worse off still: `j-` runs no review. The root cause is the one Task 276 found:
CwF records a review window's start and never its end, so it cannot tell "what the round read"
from "what was committed".

**Explicit request:** "we need to make sure that whenever, during the exec phases, that we make
fixes due to the result of reviewer feedback that we re-review the newly created fixes".
Extended by the owner at the end of planning (2026-10-08): "this task should implement the same
re-review process for d- that we are planning for f- and g-". **d- only** — not b- or c-.
Why d-: it is the last reviewed plan phase; `e-` has no review and `f-`'s window starts after
d-'s checkpoint, so d-'s post-review edits are otherwise never reviewed.

**Scope decided by the owner (2026-10-08):** this task implements the **whole** BACKLOG entry
"Implement the review-window mechanism: one producer, recorded ends" (UID
`hcd6RDBmjgh2ql0RxXbsZA`) **plus** the in-phase re-review of fixes. The entry's specification is
`implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/c-design-plan.md`,
Key Decisions D1–D4, D6, D7, D9, Interface Design and Adversarial Cases — that file is
authoritative over the backlog body. **Excluded, restated because an exclusion cut to a pointer
reads as permission**: D5 (subtask end adoption) and D8 (manual attestation, `--attest`) stay in
the deferred entry "Adopt a subtask's review end, and record a manual attestation" and are **not**
built here.

*(Amended at 302.6's `c-`, owner decisions 2026-10-13.)* Subtask 302.6, first a chore that gave
`d-` fix rounds their previous round, was deleted and re-created as the feature "Shared review
rounds for every reviewed phase". For tasks in a new wf-file format, **v2.2**, every reviewed
phase (`b-`, `c-`, `d-`, `f-`, `g-`) records, keeps and diffs its review rounds the same way,
closes under the same rules, and stops for the owner after a configurable number of rounds
(default 3). This **reverses the 2026-10-08 "d- only — not b- or c-" for v2.2 tasks**; v2.1
tasks, 302 and its subtasks among them, keep the rules above, through a path that is deprecated
and dropped at the next large release. 302.6 also builds the v2.1 → v2.2 migration that a CwF
upgrade runs: code does the deterministic part and the agent resolves only the judgement items
it lists. Running that upgrade on this repo is top-level task 303 (`BACKLOG.md` UID
`O7ezr1E_MNIJkfVYvw1klQ`), after 302 closes. Format upgrades happen between top-level tasks:
once the template pool is v2.2, 302 takes no new subtasks. Detail: 302.6's `a-`/`b-`/`c-`.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] An exec phase (`f-` or `g-`) whose content changed after its last terminal review round
      cannot close until that change has itself been reviewed (or waived on the record); the
      change can no longer reach a later anchor unread.
- [ ] The implementation plan (`d-`) cannot close while it differs from what its last plan
      review read, other than by the review record itself, until a further review round has
      read the difference.
- [ ] The re-review covers only what changed since the content the previous round actually read
      — not the whole phase again — so a fix round stays well under the review cap.
- [ ] Every content-state a reviewer read is recoverable afterwards: for any terminal round a
      reader can name exactly what that round was shown.
- [ ] Every degraded path (missing, unverifiable or tampered record) yields a **wider** window,
      never a narrower one, and names its reason in-band; a test drives each reason.
- [ ] `workflow-manager status --workflow` / the retrospective report, per phase, how much content
      was reviewed vs waived, with unverifiable records counted rather than dropped.
- [ ] The three BACKLOG entries this build subsumes are retired under this task.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 1 h · b Requirements: 2 h · c Design: 4 h · d Implementation plan: 3 h
- e Testing plan: 2 h · f Implementation: 16 h · g Testing: 4 h · h Rollout: 1 h
- i Maintenance: 0.5 h · j Retrospective: 1 h · **Total**: 34.5 h
**Complexity**: High
**Dependencies**: Task 276 `c-design-plan.md` (the specification); `CWF::TaskState`,
`security-review-changeset`, `cwf-checkpoint-commit`, `cwf-record-code-review-disposition`,
`status-aggregator-v2.1`.

## Major Milestones
1. **What was reviewed is recorded**: every review run produces an identity for the content it
   showed, and that content survives garbage collection.
2. **The window starts where review stopped**: a review measures from the last recorded end, and
   every failure to use that end widens instead.
3. **Ends advance only on a real disposition**: a terminal round or a waiver records an end; a
   halt, discharge or deferral does not.
4. **Fixes are re-reviewed in-phase**: post-round changes block closure until reviewed, in both
   exec phases.
5. **Auditable**: status and retrospective report reviewed vs waived coverage.

## Risk Assessment
### High Priority Risks
- **A narrowing defect is silent.** Every bug in this area that narrows the window still produces
  a valid sha and a well-formed diff, so tests pass while code goes unreviewed.
  - **Mitigation**: the three pure-function seams Task 276 D6 names (window-start resolution,
    end-tree build, mark-advance predicate) are tested on constructed inputs, including a test
    that step 0 **does** advance, not only that it declines.
- **Recording the wrong end.** A tree built anywhere other than at measurement time names content
  no reviewer saw (Task 276 D1's central constraint).
  - **Mitigation**: one producer; every other helper transcribes with corroboration; a stray
    `git write-tree` is a reviewable defect named in `d-`.
- **`.gitattributes` clean filters make tree identity filter-dependent** (Task 276 D2, open).
  - **Mitigation**: the mandatory fallback travels with it — refuse to build a tree when a clean
    filter is configured (`clean-filter-configured`).

### Medium Priority Risks
- **The fix/re-review loop does not terminate**: a fix round finds new issues whose fixes need
  another round.
  - **Mitigation**: settled as an open decision below, not left to the operator's patience.
- **Retiring the Task-194 `git add -N` sweep** removes code with signal handlers and an `END`
  restore; a partial removal leaves the real index dirty.
  - **Mitigation**: `d-` declares the deletions so `plan-mechanical-check` sweeps for stray
    references.
- **The skill prose for the two exec phases drifts** from the enforced gate.
  - **Mitigation**: the gate is in code (closure refusal); prose only explains it.

## Dependencies
- The Task 276 design file, read as the specification.
- Subsumed entries, retired here: "Implement the review-window mechanism: one producer, recorded
  ends"; "A re-run within a phase re-reviews the whole phase, because the anchor never moves";
  "security-review-changeset --wf-step=testing-exec misses tracked-file changes on
  re-execution".
- No external or team dependencies.

## Constraints
- Perl core modules only; POSIX tools; `-z` git path output.
- Allowlist seed stays `cwf-record-code-review-disposition --halt:*` only — any new always-run
  disposition route is a security-posture change needing its own decision.
- Every changed hash-recorded file gets its `script-hashes.json` refresh in the same commit.
- The temp index never touches the real index; it lives under `CWF::Common::scratch_dir`.
- **D5 and D8 are not built** (see Goal).

## Open Decisions
- What bounds the fix → re-review loop: a round count, owner escalation after the first re-review
  with findings, or something else?
- Which lenses re-review a fix delta — the phase's full MAP (five in `f-`, two in `g-`) or a
  narrower set scaled to the delta?
- What counts as a post-round change for the gate: any non-excluded content since the last end,
  or something narrower? (The current phase's wf file must not trip it by recording the round.)
- Does `j-` gain anything, given `g-` fixes currently reach no later review — or does the in-phase
  gate in `g-` close that on its own?
- How is the `.gitattributes` neutralisation achieved, or is the refuse-on-clean-filter fallback
  the shipped behaviour (Task 276 D2, explicitly open)?
- Where do recorded ends live as gc roots — confirm the `refs/cwf/` keepalive shape measured in
  the backlog entry, and its sweep point.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: Will this take >1 week? Yes — ~35 active hours.
- [ ] **People**: Does this need >2 people working on different parts? No — single developer.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes — end production (D2/D3),
      window start (D4/D6), mark advance (D1/D7), in-phase gate, audit (D9).
- [x] **Risk**: Are there high-risk components that need isolation? Yes — a security control
      whose failures narrow silently.
- [x] **Independence**: Can parts be worked on separately? Yes — Task 276 records D3 as
      independently shippable and D1 before D4.

**Four signals triggered.** Subtasks are strongly recommended; the decision is put to the owner.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All seven success criteria met through 302.1–302.6; see j-.

## Lessons Learned
None new; see j-.
