# Block releases with known security issues - Plan
**Task**: 340 (feature)

## Task Reference
- **Tracker ID**: internal-340
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/340-block-releases-with-known-security-issues
- **Baseline Commit**: 4514bc7530decbd76be7b440db88b12f1104a38e
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
A release does not go out with a known security issue of medium or higher impact, and the known low-impact ones are disclosed.

**Why (intent):** Below the review-round limit, the agent can settle a security finding alone by deferring it to the backlog.
The owner accepts deferral, provided the issue does not then reach users in a release. Today nothing records how serious a
deferred issue is, and nothing looks at the backlog before a release.

**Explicit request:** (owner, 2026-12-24)
- "as long as a release doesn't have a known 'medium or higher impact' security bug then that ok"
- "if it's a low impact security issue it needs to be disclosed"
- "a release check"
- "can we use git? aka a pre-tag hook (or similar)?"
- "yes, start it as a feature task", agreeing this scope: a security impact on backlog entries; the release check, run by a
  git hook when a release tag is pushed; the fix for a reviewer whose finding count cannot be read; a one-off rating of the
  existing backlog; shipped to every project that uses CwF

**Useful?** Yes. The alternative, asking the owner about every deferred security finding, costs an interruption each time
and still leaves nothing to stop the release. The cost here is one more git hook, one more entry field, and a rating pass
over the existing backlog.
- "a release doesn't have a known 'medium or higher impact' security bug": costs a delayed release when one is open. The
  alternative is remembering to read over 200 backlog entries before each tag.
- "a low impact security issue … needs to be disclosed": costs a line in the release notes for each.
- "a release check": without it, a rating is a label nobody reads.
- "use git … a pre-tag hook (or similar)": a check that must be remembered gets skipped. Git has no pre-tag hook; the
  owner agreed the scope with a check at the push of the tag.
- The agreed scope: the unreadable-count fix is needed because a security finding nobody recognised never gets an entry
  for the check to see. The rating pass is needed because an unrated backlog tells the check nothing.

**Existing code touched:** the backlog format, its validator and `backlog-manager`; finding resolution
(`cwf-record-finding-resolution` and the closure gate behind it); the installed git hooks and the code that lays them
down; `BACKLOG.md`; the docs for each.

## Success Criteria
- [x] Publishing a release that has an open security issue of medium or higher impact, or one with no rating, is refused, and the refusal names each issue
- [x] Publishing a release whose only open security issues are low impact goes ahead once the owner confirms the ratings, and gives the owner the text to disclose them
- [x] A security finding cannot be deferred without leaving a rated issue that the release check sees, including where a reviewer's finding count cannot be read
- [x] A rating lowered, or a security issue removed without being fixed, since the last release is shown to the owner before the next one
- [x] Work that publishes no release is not slowed or refused
- [x] Every open security issue in this repo's backlog has a rating the owner has confirmed

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.2 h · b Requirements: 0.5 h · c Design: 0.4 h · d Implementation plan: 0.2 h
- e Testing plan: 0.1 h · f Implementation: 0.8 h · g Testing: 0.3 h · h Rollout: 0.1 h
- i Maintenance: 0.1 h · j Retrospective: 0.1 h · **Total**: 2.8 h

Task 339 took 1.7 h and Tasks 334 to 338 took 0.9 to 2.1 h. This one touches more places and rates the backlog.
**Complexity**: Medium
**Dependencies**: none outside the repo

## Major Milestones
1. **Issues carry a rating**, and deferring a security finding requires one
2. **The release check** refuses, or lists what to disclose, for a given release
3. **The check runs by itself** when a release is published
4. **The backlog is rated**, and the owner has confirmed it

## Risk Assessment
### High Priority Risks
- **The agent rates its own finding low**: the hole returns under a new name
  - **Mitigation**: the owner sees and confirms the ratings once per release, with lowered and removed ones marked
- **The rating pass blocks the next release**: several High entries look security-related and may rate medium or higher
  - **Mitigation**: that is the rule working. Report the blocking list to the owner as soon as it is known; fixing those entries is separate work

### Medium Priority Risks
- **The check refuses an ordinary push**: in CwF or in a project with its own tag names or hooks
  - **Mitigation**: act only on release tags; test branch pushes, other tags, tag deletion, and a project with a hook of its own
- **The check is taken for a hard barrier**: `--no-verify`, a release made on the hosting site, and a clone without the hooks all pass it by
  - **Mitigation**: state these limits where the check is documented
- **A security issue is never marked as one**: the check sees only entries that say so
  - **Mitigation**: finding resolution marks them where they arise; the rating pass covers the existing ones

## Dependencies
- The owner, to confirm the ratings and to push a tag in the live test

## Constraints
- Tagging and pushing tags stay with the owner; the agent does neither
- Perl core modules only, and the hook must work under the installed hook layout
- `BACKLOG.md` stays readable by projects that have no ratings in it

## Open Decisions
- What are the impact levels, and what does each mean, so that two people would rate the same issue alike?
- How is an entry marked as a security issue with no rating yet, as distinct from one that is not a security issue?
- How does the owner confirm the ratings, and is the confirmation kept, so that a repeated push does not ask again?
- Which tags count as releases, and how does a project with other tag names say so?
- What is "the last release" for finding lowered and removed ratings: the previous tag reachable from this one, or something else?
- Where does the disclosure go: text for the owner to paste, or a file in the repo?
- Which backlog does the check read: the released commit's, the current one, or both?
- Does the agent's harness need a deny for pushing past the hook?
- What happens when the check itself cannot run: refuse, or warn?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: the rating, the check and its hook, and finding resolution
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? Only the unreadable-count fix, which is small

One signal: no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
The success criteria are met, with one changed: an entry with no impact is not a security issue, so there is no
unrated issue for the check to refuse. A security finding cannot be deferred to such an entry.

## Lessons Learned
The rating pass did block the next release, as the risk list expected.
