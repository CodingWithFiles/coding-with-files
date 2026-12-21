# History scan misses reused-content file names - Plan
**Task**: 332 (bugfix)

## Task Reference
- **Tracker ID**: internal-332
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/332-history-scan-misses-reused-content-file-names
- **Baseline Commit**: 0eceb2838af39e5298bd1e52325e5750c4b1c1e9
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Make the history scan judge every path name in history, and every content under every path
that holds it.

**Why (intent):** `cwf-privgrep history` skips a path when its content was already met under
another path. It then reports clean while a private term sits in a file name, and
`cwf-history-scrub` reports a rewritten repository as verified on the strength of that scan.
**Explicit request:** the backlog entry "History scan misses a file name whose content another
path already had" (UID `xCeyFOL9mzh2FvFMO7vTxg`): "read each blob once, but scan every distinct
path name. Test both a shared blob in one commit and a rename that keeps the content."
Widened by the owner, in answer to three questions:
- content is judged under every path that holds it, as a rule's scope or an accepted finding
  can cover one path and not another; this replaces the entry's "read each blob once";
- a submodule's path name is checked too;
- the staged and tree scans check it as well. Today the staged scan, and so the commit check,
  fails on any added or updated submodule, and the tree scan skips its name (asked in b-).

**Useful?** Without it a clean result cannot be trusted for file names, and each user needs a
path check of their own; one downstream project already runs one. The cost is a longer scan,
as copied and renamed files are judged more than once.
- "scan every distinct path name": the alternative is a separate path check by every user.
- "Test both a shared blob in one commit and a rename that keeps the content": two fixtures;
  without them the skip can return unseen.
- Content under every path: the alternative is a silent miss wherever a scope or an accepted
  finding covers only the first path.
- Submodule path names, in all three scans: the alternative is one kind of path name that is
  never checked, and a commit check no repository with submodules can use.

**Existing code touched:** the history, tree and staged scans in `.cwf/scripts/command-helpers/cwf-privgrep`, its
hash in `.cwf/security/script-hashes.json`, and the tests in `t/cwf-privgrep.t` and
`t/history-scrub.t`.

## Success Criteria
- [x] A private term in a file name is reported whatever other path has the same content:
  in one commit, after a rename, and in a tree a ref names directly
- [x] Content that is a finding under one path is reported there, even when a rule's scope or
  an accepted finding excuses the same content under another path
- [x] A private term in a submodule's path name is reported by every scan of git content
- [x] A commit that adds or updates a submodule with a clean name passes the commit check
- [x] A scrubbed repository that still holds such a name fails verification
- [x] A full scan of this repository's own history still finishes, with its time before and
  after recorded

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.3 h · c Design: 0.3 h · d Implementation plan: 0.3 h
- e Testing plan: 0.1 h · f Implementation: 0.4 h · g Testing: 0.2 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.2 h · **Total**: 1.9 h
**Complexity**: Low
**Dependencies**: None

## Major Milestones
1. **Reproduced**: failing tests show each miss
2. **Fixed**: those tests pass and the existing suite still does
3. **Measured**: scan time on this repository's history compared before and after

## Risk Assessment
### High Priority Risks
- **Scan time grows too much**: a history with many renames or copies judges the same content
  repeatedly
  - **Mitigation**: measure on this repository's history before settling the design

### Medium Priority Risks
- **New findings stop runs that used to pass**: a history scan or scrub may now report names it
  missed before
  - **Mitigation**: that is the purpose; say so in the CHANGELOG entry
- **The same finding is listed many times**, once per path
  - **Mitigation**: settle in requirements what the reader needs to see

## Dependencies
- None. The code changed by Task 331 is on `main`.

## Constraints
- Core Perl modules only
- A fixed number of git processes whatever the history's size, as the scan promises now
- A term in a file name is never printed
- The hash of a changed script is refreshed in the same commit

## Open Decisions
- May the same content be read from git once per path, or must each blob be read only once?
- Is a finding in content held by several paths listed once per path, or once with its paths?
- How is a submodule's entry named in a finding, given that it has no content to read?
- Do the staged and tree scans already check submodule path names? Answered in b-: no, and the
  owner put both in scope.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No, one loop and its twin
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

No signal is triggered, so no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All six success criteria are met; g- has the results. Submodule names and the failing commit check came from the owner's widening.

## Lessons Learned
The backlog entry described one symptom. Asking about each neighbour of it (content, submodules, the other scans) before b- kept the scope steady afterwards.
