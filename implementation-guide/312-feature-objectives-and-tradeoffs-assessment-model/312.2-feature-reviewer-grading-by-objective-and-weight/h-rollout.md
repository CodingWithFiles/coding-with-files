# Reviewer grading by objective and weight - Rollout
**Task**: 312.2 (feature)

## Task Reference
- **Tracker ID**: internal-312.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.2-reviewer-grading-by-objective-and-weight
- **Template Version**: 2.2
- **Review Anchor**: 7034a10eccfb835d5ef7db90882b4148934a8f64

## Goal
Define deployment strategy and rollout plan for Reviewer grading by objective and weight.

## Deployment Strategy
### Release Type
- **Strategy**: In-repo release by fast-forward. This subtask fast-forwards into the parent
  312 branch, and 312 reaches `main` as one squashed commit, by owner action only.
- **Rationale**: The change is prose and a POD/message update to one helper. There is
  nothing to stage gradually. Reviewers read the shared rules and glossary at run time,
  so the change takes effect on the next review in any checkout at that commit. The two
  robustness agent bodies take effect in sessions started after it (agent definitions are
  session-cached).
- **Rollback Plan**: Revert the f- commit (`ada30ed7`) on the parent branch before 312
  closes, or revert 312's squash on `main` afterwards. Both are one `git revert`, and the
  hash manifest goes back with the files.

### Pre-Deployment Checklist
- [x] Code review completed: f- two rounds, g- three rounds, every finding flagged
- [x] All tests passing: `prove -rQ t/` Files=179, Tests=3780, PASS (g- TC-16)
- [x] Security review: no findings in any round; the security files have no diff (TC-14)
- [x] Performance: one grade line per finding (TC-12); no parser reads it (TC-4)
- [x] Documentation: the shared rules, glossary, plan-review.md and skill `raised` lines updated in f-
- [x] Monitoring: see below; there is no service to monitor
- [x] Rollback: one revert; the hash refresh is inside the reverted commit

## Rollout Plan
### Stage 1: Parent branch
- **Scope**: Fast-forward `feature/312-…` to this branch at j-.
- **Duration**: Until 312.1 and 312.4 finish on top of it.
- **Success Metrics**: 312.1's and 312.4's own plan reviews carry `Grade:` lines and no
  hash or validate violation appears.

### Stage 2: Parent closure
- **Scope**: 312's re-run g- and retrospective.
- **Success Metrics**: 312's g- passes with this subtask's edits in place.

### Stage 3: Main
- **Scope**: Owner fast-forwards `main` to 312's squash. Not run by the agent.
- **Monitoring**: Reviews in later tasks.

## Monitoring
### Key Metrics
- **Grading**: the share of findings in later rounds that carry exactly one valid grade
  line (TC-2's count, using `grade-count` or its successor).
- **Security grading**: `security:`-keyed findings graded other than `important`. This is
  the follow-up "Check that security-keyed findings are graded important".
- **Raised flags**: owner `ask-user` stops that cite the security exception. The rule's
  ambiguity is the follow-up "Make the security exception in the raised flag rule
  unambiguous".

### Alerting
- No automated alerting. `cwf-manage validate` catches hash drift in the edited, tracked
  files at every checkpoint commit.

## Rollback Plan
### Triggers
- Reviewers stop reading the shared rules, or grade lines break a parser.
- A security finding is graded down and then declined on the strength of the grade.
- `cwf-manage validate` reports sha256 drift in any file this task edited.

### Procedure
1. **Immediate**: Stop starting new review rounds on the affected branch.
2. **Rollback**: `git revert` the f- commit, or 312's squash once it is on `main`.
3. **Communication**: Record the revert in the active task's phase file and in BACKLOG.md.
4. **Analysis**: Re-run the 312.2 replay fixtures (hashes in f- Step 0) against both arms.

## Success Criteria
- [x] Deployment plan defined (fast-forward into 312)
- [x] Monitoring defined for grading and the two follow-ups
- [x] Rollback is one revert
- [ ] Fast-forward into 312 done (j-, Step 12)

## Status
**Status**: Finished
**Next Action**: /cwf-maintenance
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
