# Retrospective sign-off by privacy reviewer - Plan
**Task**: 325 (bugfix)

## Task Reference
- **Tracker ID**: internal-325
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/325-retrospective-sign-off-by-privacy-reviewer
- **Baseline Commit**: 4a8132ebc7a61caf01ac29b657b494fed26a5d1a
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Retrospective sign-off by privacy reviewer

**Why (intent):** The retrospective (j-) cannot sign off its own changes. At the squash,
closure counts j-'s bookkeeping (the CHANGELOG entry, the version bump in
`cwf-project.json`) as work no seal covers, so every task ends on an owner waiver
(Task 324 needed waiver 869cfb38). j- also writes prose (Actual Results, Lessons Learned,
CHANGELOG) that no reviewer reads for private data before it reaches main. One privacy
review at j- solves both: it checks j-'s text for private data and its seal signs off j-'s
changes.
**Explicit request:** "the retrospective sign off should include just one reviewer; the
privacy reviewer. that solves two problems; 1) accidental inclusion of private data, and
2) the sign off. make a bugfix task to do this"
**Scope widened by the owner (2026-12-16, at b-):** also fix the closure gate refusing
an agent close at the round limit (BACKLOG "Closure refuses an agent close at the round
limit"), found when this task's own b- review hit its limit.
**Useful?** Yes: without it, every task's close needs an owner waiver, and a waiver as
routine teaches the owner to sign without reading. The cost is one reviewer run per
task (minutes) plus a small extension of the seal chain. The alternative, excluding
CHANGELOG and `cwf-project.json` from the squash range, would leave j-'s text unreviewed.
- "just one reviewer; the privacy reviewer": one lens at j-, not the f-/g- MAP. A wider
  set would add cost without a requirement behind it.
- "1) accidental inclusion of private data": covered by that reviewer reading j-'s window.
- "2) the sign off": covered by that reviewer's round being a seal that closure counts.
**Existing code touched:** the seal chain and range specs (`.cwf/lib/CWF/Seal.pm`), the
round table (`.cwf/lib/CWF/WorkflowFiles.pm`), per-phase lens sets
(`.cwf/lib/CWF/TaskState.pm` `%PHASE_LENS_OVERRIDE`), the changeset and preserve helpers
(`security-review-changeset`, `review-report-preserve`), the squash check
(`checkpoints-branch-manager`), the retrospective docs (`retrospective-extras.md`) and
skill (`.claude/skills/cwf-retrospective/SKILL.md`, an owner patch), and their tests.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A task whose retrospective makes only the usual bookkeeping changes closes and
  squashes with no owner waiver.
- [ ] Every change j- makes is read by exactly one reviewer, the privacy reviewer, before
  the squash; no other lens runs at j-.
- [ ] A private-data finding at j- stops the close until it is resolved, as at the other
  reviewed phases.
- [ ] Work at j- that no privacy review covered still refuses the squash, with the owner's
  waiver as the route, as now.
- [ ] `prove -rQ t/` passes and `cwf-manage validate` is clean.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.3 h · b Requirements: 0.5 h · c Design: 0.75 h · d Implementation plan: 0.5 h
- e Testing plan: 0.4 h · f Implementation: 2 h · g Testing: 0.75 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 5.7 h
**Complexity**: Medium
**Dependencies**: Task 324's seal chain (on main at 4a8132eb); the existing changeset
privacy reviewer (`cwf-privacy-reviewer-changeset`, Task 317).

## Major Milestones
1. **Design agreed**: what j-'s privacy round reviews and how its seal joins the chain.
2. **Mechanism in place**: j- runs one privacy round; closure and the squash count its seal.
3. **Proven on this task**: Task 325's own retrospective closes without a waiver.

## Risk Assessment
### High Priority Risks
- **Scope creep in the seal mechanism**: Task 324's retrospective found each review round
  adding mechanism (+23,420/−6,149 lines in 323 without closing).
  - **Mitigation**: reuse the existing round, preserve and seal path unchanged; add a
    phase to it, not a new path. Size budget set in d-.
- **The retrospective skill is outside the sandbox**: `.claude/skills/` needs an owner patch.
  - **Mitigation**: write the patch to scratch at f- and stop for the owner to apply it.

### Medium Priority Risks
- **Bootstrap**: this task's own j- runs on the code it ships; a defect there blocks its
  own close.
  - **Mitigation**: g- tests the j- path end to end on a fixture before j- runs here.
- **A finding at j- with no later phase to fix it**: j- is the last phase.
  - **Mitigation**: settle the fix route (fix round at j-, or the owner) in design.

## Dependencies
- The changeset privacy reviewer agent and its capture hooks, unchanged.
- The owner, to apply the skill patch.

## Constraints
- One reviewer at j-: privacy only (owner's request).
- Waivers stay the owner's act; nothing here lets the agent waive.
- Single-developer, forward-only tooling (CwF scope).

## Open Decisions
- What window does j-'s privacy round review: only j-'s own changes since the last exec
  seal, or the whole task's text?
- Does j- join the existing exec chain (so its seal is the chain tip closure checks), or
  get its own chain?
- Do the f–j phase files written at j- (Actual Results, Lessons Learned) fall inside the
  window, and does the squash range then stop excluding them?
- How many rounds does j- allow, and what is the route at the limit?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No (~6 h).
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one concern, j-'s seal.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? No: mechanism and docs ship together.

0 of 5 signals: no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Goal met: j- is signed off by the privacy reviewer, and the closure gate closes a phase at its round limit (FR8). 1.8 active hours against 5.7 estimated.

## Lessons Learned
Folding FR8 in was right: f- and g- closed by agent close where b-, c- and d- had needed waivers.
