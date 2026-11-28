# pre-release clean-up and version bump - Plan
**Task**: 314 (chore)

## Task Reference
- **Tracker ID**: internal-314
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/314-pre-release-clean-up-and-version-bump
- **Baseline Commit**: 967db700994523179efbc1609aad2311763255ac
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
pre-release clean-up and version bump

**Why (intent):** The owner will tag the last 2.0 release after this task. Its patch
number is the last completed task, so it will be `v2.0.314`. What the release ships, the
CHANGELOG and the user-facing docs, should read correctly and name that version wherever
they promise something "until the next minor release".
**Explicit request:** "a 'clean up and version bump' chore task, and we know it will be
v2.0.314, right? so we can update the docs as such if necessary". The owner approved
this scope (session, 2026-11-28):
1. Fix the three CHANGELOG headings mangled by slug derivation: Task 313 ("last 20
   release"), Task 311 ("majorminor", and it names the bug rather than the fix),
   Task 310 ("cwf init").
2. Update the stale `last_released` example in `README.md`.
3. Make the four "until the next minor release" statements concrete (removed in v2.1;
   `v2.0.314` is the last release that has them): `versioning-standard.md:40`,
   `state-tracking.md:201`, `state-tracking.md:207`, `glossary.md:1569`.
4. Add the same version to the backlog entry "Remove the Task 306 old-name aliases at
   the next minor release".
5. Record a backlog entry for the root cause of item 1 (CHANGELOG titles derived from
   the task directory slug).
6. Version bump: `last_released` becomes `v2.0.314`.

**Useful?** Yes, it costs well under an hour. The alternative is shipping the last 2.0
release with headings that misstate Tasks 311 and 313, and docs that leave adopters to
work out which release a deprecated name dies in.
- Item 1: the headings are what release notes are read from; Task 311's states the bug as the outcome.
- Item 2: cosmetic, but it is the only stale version number in a release-facing doc.
- Item 3: adopters on 2.0 need the version they must leave the old names by; "next minor" makes them work it out.
- Item 4: keeps the 2.1 removal task's trigger exact.
- Item 5: without it the next directory-derived title repeats the fault.
- Item 6: needed for the tag; done by the j- phase's existing version-bump step, at no extra cost.

**Existing code touched:** none. Only docs (`CHANGELOG.md`, `README.md`, three files
under `.cwf/docs/`), `BACKLOG.md` and `cwf-project.json`. The heading generator
(`resolve_task_title_from_dir` in `backlog-manager`) is deliberately not changed: item 5
defers it to the backlog.

## Success Criteria
- [ ] Every CHANGELOG heading for Tasks 310, 311 and 313 reads as the task's own commit title, with no dropped dots or hyphens, and Task 311's describes the fix
- [ ] No release-facing doc says "next minor release" without naming the version; each names v2.1 as the removal and `v2.0.314` as the last release with the old name
- [ ] The README's `last_released` example is a 2.0 version
- [ ] The backlog holds an entry for the slug-derived CHANGELOG title fault, and the Task 306 alias entry names v2.1 and `v2.0.314`
- [ ] After j-, `versioning.last_released` is `v2.0.314`; `cwf-manage validate` and `prove -rQ t/` pass

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.2 h · b Requirements: 0.2 h · c Design: n/a · d Implementation plan: 0.1 h
- e Testing plan: 0.1 h · f Implementation: 0.3 h · g Testing: 0.2 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.1 h · **Total**: 1.2 h
**Complexity**: Low
**Dependencies**: Task 313 merged to `main` (done, `967db700`).

## Major Milestones
1. **CHANGELOG and docs corrected**: items 1–3.
2. **Backlog updated**: items 4–5.
3. **Version recorded**: item 6 at j-; gates green.

## Risk Assessment
### High Priority Risks
- **Another task completes before the tag**: the tag would be `v2.0.315`, and every doc naming `v2.0.314` would be wrong.
  - **Mitigation**: The owner tags straight after this task. j- restates that the docs pin `v2.0.314`.

### Medium Priority Risks
- **A hand-edited CHANGELOG heading diverges from backlog-manager's model of the entry** (it keys blocks by task and title), so a later `changelog --task=N` call duplicates or refuses.
  - **Mitigation**: Retitle through `backlog-manager changelog --task=N --title-file=…`, not by hand.
- **A "next minor release" statement elsewhere is missed**.
  - **Mitigation**: g- re-runs the repo-wide search over release-facing docs.

## Dependencies
- `backlog-manager` (`changelog`, `add`, `modify`) for CHANGELOG and BACKLOG edits.
- `cwf-version-bump` in j-.

## Constraints
- Tagging, pushing tags and creating the release stay with the owner.
- Historical version references (`v1.1.307 is the last release that reads…`) are correct as they stand; leave them alone.
- Removing the Task 306 aliases is 2.1 work, out of scope here.
- Removing the leftover `.claude/worktrees/` is local housekeeping outside the repo's content, out of scope here (offered to the owner separately).

## Open Decisions
- What wording do the four "until the next minor release" statements take: follow the existing `v1.1.307` phrasing, or another form? (requirements)
- What should Task 311's corrected heading say: the commit subject, or a shorter form? (requirements)

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No, about an hour.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No. One concern, release-facing text.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? Yes, but each is a one-line edit; splitting costs more than it saves.

One signal is borderline; no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 314
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
