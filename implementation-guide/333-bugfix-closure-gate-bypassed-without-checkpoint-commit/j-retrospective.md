# Closure gate bypassed without checkpoint commit - Retrospective
**Task**: 333 (bugfix)

## Task Reference
- **Tracker ID**: internal-333
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/333-closure-gate-bypassed-without-checkpoint-commit
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-22

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: as planned: both bugs, in one task
- **Outcome**: a plain `git commit` can no longer close a reviewed phase, or squash a task,
  over work the closure gate refuses. One made past the hook is not read as closed. A phase
  with nothing to review reads as closed, so `control` names the next one.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 333` on 2026-12-22 (advisory; see `.cwf/docs/glossary.md#active-hours`), with j- still open

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.0 | -0.3 |
| b Requirements | 0.7 | 0.3 | -0.4 |
| c Design | 1.0 | 0.4 | -0.6 |
| d Implementation plan | 0.7 | 0.3 | -0.4 |
| e Testing plan | 0.5 | 0.0 | -0.5 |
| f Implementation | 2.0 | 0.8 | -1.2 |
| g Testing | 1.0 | 0.2 | -0.8 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.0 | -0.5 |
| Unattributed | – | 0.0 | – |
| Total | 6.7 | 2.1 | -4.6 |

- **Variance**: about a third of the estimate, spread over every phase. Task 332 was also
  under its estimate (1.2 h against 1.9 h).

### Scope Changes
- **Additions**:
  - Squash commits and format downgrades are judged at commit time too. Without them, the
    same bypass was open one step later or by editing a header.
  - The round limit and `BACKLOG.md` are read as of the commit being judged. Otherwise a
    later waiver or a retired entry changed the answer for an earlier close.
- **Removals**: none
- **Impact**: 708 production edit-lines against 310 expected

### Quality Metrics
- **Test Coverage**: every refusal cause and accept rule has a case. One new test file; the
  suite is 3958 tests and passes
- **Defect Rate**: f-'s three rounds had 17, 12 and 7 findings. The most serious ones in
  rounds 2 and 3 came mostly from the previous round's fixes. g-'s round had none
- **Performance**: within NFR1. A plain commit takes 0.084 s longer, `control` 0.119 s; a
  checkpoint close shows no measurable change

### Overrides
None. No waivers.

**Agent closes**: b-, c-, d- and f- each closed at the round limit with fixes their own
rounds had not reviewed.
- b- (8 fixes), c- (3) and d- (7): f-'s rounds covered them.
- f- (6 fixes, 3 of them security): g-'s round covered them, and its security reviewer
  confirmed that the three security ones are closed.
- f- declined one minor finding, a tidier way to look up the phase letter. It would have
  stated a rule twice.

## What Went Well
- Every bypass was reproduced by a failing test before its fix
- Four of six reviewers found the same two holes in f-'s second round, independently
- Judging the would-be commit, not the working tree, covers `-a`, pathspecs, `--amend` and
  merges with one piece of code

## What Could Be Improved
- Round 1's fixes in f- were lists of wrong shapes (this comment style, that extra file),
  and the next rounds found the shapes the lists missed. Stating the one accepted shape
  ended it
- The implementation plan let a checkpoint commit with no phase file pass, against its own
  requirement, and three plan rounds did not notice
- The timing baseline was taken at another time than the after-run, and showed a 5 s
  slowdown that was not there

## Key Learnings
### Technical Insights
- A `commit-msg` hook cannot know which lines git will strip from the message, so it has to
  judge every subject the message could end up with
- A phase's close must be judged with the records of that commit; later events in the same
  chain otherwise reopen or reclose it

### Process Learnings
- For a security check, write what is accepted, not what is refused
- Time old and new code alternately, in one run, when the measure varies by more than the
  limit

### Risk Mitigation Strategies
- The two high risks (judging the wrong tree; refusing the helper's own commit) were each
  met by tests written first, and neither happened

## Recommendations
### Process Improvements
- None beyond the learnings above

### Tool and Technique Recommendations
- None

### Future Work
- "Closing a phase takes about 90 seconds, mostly repeated git calls" (in `BACKLOG.md`)

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-22
**Sign-off**: the maintainer, by merging

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Plans, results and review reports: this directory
- Per-phase commits: `bugfix/333-closure-gate-bypassed-without-checkpoint-commit-checkpoints`
