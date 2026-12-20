# Drop inert Write deny rules for run records - Plan
**Task**: 329 (hotfix)

## Task Reference
- **Tracker ID**: internal-329
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/329-drop-inert-write-deny-rules-for-run-records
- **Baseline Commit**: 9417d9c334c609201a3833ff17cb68f6d0e4a93e
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, j-retrospective.md

## Goal
Drop inert Write deny rules for run records

**Why (intent):** Claude Code prints six warnings each session start, one per generated
`Write(**/plan-reviews/*/<name>)` / `Write(**/changeset-reviews/*/<name>)` deny rule
(`<name>` ∈ blank, discarded, migrated): "never matches · use Edit(...)". The rules do
nothing, and every one already has an `Edit(...)` twin with the same path, so the
run records stay protected; the warnings are noise in every CwF project (Task 322
introduced them).
**Explicit request:** "do this as a hotfix task" — the fix proposed before it: drop the
`Write(...)` run-record denies from the generator, adjust the test that pins them,
re-run the settings merge, and make sure settings files that already hold them lose
them.
**Useful?** Yes: six warnings at every session start in every CwF install, cost about
an hour. The alternative (leave them) keeps the noise and teaches owners to ignore
settings warnings.
- "do this as a hotfix task": hotfix phase set (a, b, d, e, f, g, h, j).
**Existing code touched:** `.cwf/lib/CWF/Privacy.pm` (`run_record_denies`),
`.cwf/scripts/command-helpers/cwf-claude-settings-merge` (CwF-owned deny recognition),
`t/trust-files.t`, `t/cwf-claude-settings-merge.t`, `.cwf/docs/skills/security-review.md:699`,
`.cwf/security/script-hashes.json`, and the generated `.claude/settings.json`.

**Out of scope:** the other `Write(...)` denies (trust files, transcripts, owner-route
scripts). Claude Code does not warn about them; changing them is not asked for.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A fresh settings merge writes no `Write(...)` deny for a run record, and every
      run-record `Edit(...)` deny is still written.
- [ ] A settings file that already holds the six `Write(...)` run-record denies loses
      them on the next merge; user-owned denies are untouched.
- [ ] Claude Code starts in this repo with none of the six "never matches" warnings.
- [ ] The run records stay unwritable by the file tools (the `Edit(...)` denies remain).
- [ ] `prove -rQ t/` passes; `cwf-manage validate` is clean.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.2 h · b Requirements: 0.2 h · c Design: n/a · d Implementation plan: 0.2 h
- e Testing plan: 0.2 h · f Implementation: 0.3 h · g Testing: 0.3 h · h Rollout: 0.1 h
- i Maintenance: n/a · j Retrospective: 0.3 h · **Total**: 1.8 h
**Complexity**: Low
**Dependencies**: None

## Major Milestones
1. **Generator fixed**: run-record denies are `Edit(...)` only.
2. **Old entries removed**: the merge recognises the retired `Write(...)` entries as CwF's
   and drops them.
3. **Repo settings regenerated**: `.claude/settings.json` rewritten by the merge (the
   owner runs it: the file is write-protected for the agent).

## Risk Assessment
### High Priority Risks
- **Retired entries orphaned**: the merge owns a deny only if its text matches a
  CwF-generated rule (`is_cwf_owned_deny`). Dropping the `Write(...)` text from the
  generator alone would make existing copies look user-owned, so they would never be
  removed and the warnings would persist in every existing install.
  - **Mitigation**: the merge keeps recognising the retired text as CwF-owned (to
    remove it) without writing it again; tested on a settings file seeded with them.

### Medium Priority Risks
- **Protection lost**: if Claude Code's warning were wrong, dropping `Write(...)` would
  open the run records to the Write tool.
  - **Mitigation**: the warning is Claude Code's own and names the `Edit(...)` form as the
    one that applies; g- checks, in a fresh session, that the warnings are gone and that
    the `Edit(...)` denies are present. A Write-tool probe of a protected path is not run
    (it would act against a deny rule).

## Dependencies
- The owner runs `cwf-claude-settings-merge` (`.claude/settings.json` is sandbox
  write-protected for the agent) and restarts Claude Code to observe the warnings.

## Constraints
- Hash-tracked files changed (`Privacy.pm`, the merge helper) refresh their
  `script-hashes.json` entries in the same commit.
- Ownership-by-shape stays the rule: no sidecar or provenance record is added.

## Open Decisions
- None open — the fix and its scope were agreed with the owner before the task; how the
  merge recognises retired entries is an implementation detail for d-.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — one generator, one recogniser
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All five success criteria met (evidence in g-, TC-1 to TC-9). The "probe not run"
mitigation was replaced by b- AC7: a Write-tool probe of a path with no real record, which
was refused.

## Lessons Learned
The high risk named here (orphaned entries) was the real design problem; the generator
change alone would have left the warnings in every existing install.
