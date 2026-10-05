# collapse trunk branch config keys - Plan
**Task**: 296 (chore)

## Task Reference
- **Tracker ID**: internal-296
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/296-collapse-trunk-branch-config-keys
- **Baseline Commit**: 735f78e83914df4e6f3b206dba6a7fcd3bcbfc9a
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Collapse the two `cwf-project.json` keys that name the trunk branch into one.

**Why (intent):** A project that sets one key and not the other gets tagging and task
deletion against one branch and changeset review against another. An adopter whose trunk
is not `main` has no way to know there are two keys. The fix is wanted before the next
release.
**Explicit request:** "create a task to collapse these into one", for the BACKLOG entry
"Two config keys name the trunk branch: versioning.main_branch and trunk". That entry names
three deliverables: decide which key names the trunk; move `security-review-changeset` onto
the `CWF::Versioning` accessor (or the reverse); have `cwf-manage validate` flag the retired
key.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] Every CwF component that needs the trunk name resolves it from one configured value
      with one default chain; setting that value once moves all of them.
- [ ] A project still carrying the retired key is told so by `cwf-manage validate`, with
      the key to use instead. Its configured trunk is not silently ignored.
- [ ] Shipped docs name a single key for the trunk; no installed file documents the
      retired one except as retired.
- [ ] Tests show each reader (tagging, task deletion, changeset-review fallback) following
      the one key, and the retired key being reported. `prove -r t/` passes.
- [ ] The BACKLOG entry is retired to CHANGELOG under Task 296.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.3 h · b Requirements: 0.4 h · c Design: n/a · d Implementation plan: 0.4 h
- e Testing plan: 0.3 h · f Implementation: 1 h · g Testing: 0.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.3 h · **Total**: 3.2 h
**Complexity**: Low
**Dependencies**: None external.

## Major Milestones
1. **One key decided**: the surviving key, its default chain and the retired key's fate
   recorded in requirements.
2. **Readers unified**: all three readers resolve the trunk the same way.
3. **Retired key reported**: validate flags it; docs updated; tests green.

## Risk Assessment
### High Priority Risks
- **Risk 1**: Default chains differ today. `CWF::Versioning::main_branch` falls back to
  `main` only; the changeset-review fallback also tries `refs/remotes/origin/HEAD`. Picking
  one chain changes behaviour for the readers that used the other (e.g. delete or tagging
  on a `master` repo with no key set).
  - **Mitigation**: Make the chain an explicit requirement decision, and test a no-key repo
    for each reader.

### Medium Priority Risks
- **Risk 2**: An adopter's existing `trunk` setting stops taking effect after upgrade.
  - **Mitigation**: Validate reports the retired key with the replacement. Whether it is
    still honoured meanwhile is an open decision below.
- **Risk 3**: The trunk name is untrusted config text. Moving a reader onto a shared
  accessor must keep the existing `git check-ref-format --branch` validation and the
  never-bare-to-git rule (`Versioning.pm:74-77`).
  - **Mitigation**: Keep validation at the point of use; carry the existing malicious-trunk
    test (`t/security-review-changeset.t:530`) over to the surviving key.

## Dependencies
- None external. Touches `CWF::Versioning`, `security-review-changeset`, `cwf-manage`
  (validate), `.cwf/docs/skills/security-review.md`, and their recorded hashes.

## Constraints
- Core Perl only. Hashed scripts keep their recorded permission ceilings.
- The changeset-review trunk fallback is the third anchor tier, reached only when a task
  has neither a recorded Review Anchor nor a Baseline Commit, so its reach is narrow. That
  does not change the decision but bounds the behavioural risk.

## Open Decisions
- Which key survives: `versioning.main_branch` (has the shared accessor, used by two
  readers) or top-level `trunk` (matches the project's own term "trunk")?
- Does the surviving default chain include `refs/remotes/origin/HEAD`, for all readers or
  none?
- What does the retired key do after this task: still honoured with a validate warning,
  ignored with a warning, or a validate error?
- Does validate's report of the retired key count as a violation (non-zero exit) or a
  warning? CwF guides rather than hamstrings, which leans towards a warning.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one config surface.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? No: the readers and the
      validate check share one decision.

No signals triggered; no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All success criteria were met. Only two readers needed changing, because `tag_at` already
read `versioning.main_branch`. Active hours were 0.6 against 3.2 estimated.

## Lessons Learned
Check how many readers there really are before estimating. The BACKLOG entry said three.
