# Re-check trusted tool-check layers when used - Retrospective
**Task**: 342 (feature)

## Task Reference
- **Tracker ID**: internal-342
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/342-re-check-trusted-tool-check-layers-when-used
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-25

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: the backlog entry, plus three things found on the way: damaged layers, slow layers and
  the order of the rules
- **Outcome**: a trusted layer that another account could have changed has no effect, and CwF's
  subagents are denied Bash while it, or a damaged one, is there. A layer can no longer make the hook
  run past its time limit and so let a call through.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 342` on 2026-12-25 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.1 | 0.0 | -0.1 |
| b Requirements | 0.15 | 0.3 | +0.15 |
| c Design | 0.25 | 0.2 | -0.05 |
| d Implementation plan | 0.15 | 0.1 | -0.05 |
| e Testing plan | 0.05 | 0.0 | -0.05 |
| f Implementation | 0.4 | 0.5 | +0.1 |
| g Testing | 0.15 | 0.2 | +0.05 |
| h Rollout | 0.05 | 0.0 | -0.05 |
| i Maintenance | 0.05 | 0.0 | -0.05 |
| j Retrospective | 0.15 | open when measured | – |
| Unattributed | – | 0.0 | – |
| Total | 1.5 | 1.4 without j | – |

- **Variance**: close to the estimate, which was scaled from the last task's actual hours. b- took
  twice its share: three rounds, and three decisions by the owner.

### Scope Changes
- **Additions**:
  - A damaged layer also denies, by the owner's decision. It left the subagents unbounded in the
    same way.
  - Slow content (FR8), by the owner's decision. A checked-in file of about 200 bytes held the hook
    until it was killed, and a killed hook allows the call.
  - The user's own rules are judged before the repository's.
- **Removals**: the folder that holds the file is not checked, by the owner's decision. The document
  says so.
- **Impact**: the alarm was replaced by a child process for each plugin. Production edit-lines were
  1044 against 650 expected, 480 of them removals.

### Quality Metrics
- **Test Coverage**: every state in each trusted layer, for three kinds of caller, on the real hook
- **Defect Rate**: one important defect in the code (the denial did not say that the repair is the
  user's), found in f-'s first round; none by the test phase
- **Performance**: 0.75 s at worst against a limit of 2.5 s; the old code took 30 s on the same input

### Code review
- **Waivers**: none.
- **Agent closes**: three. Each phase's last fixes were in the window of the next phase's first round:
  - b-, 9 fixes, reviewed in c-. Two were security findings.
  - c-, 2 fixes, reviewed in d-.
  - f-, 6 fixes, reviewed in g-, which found that one of them was incomplete.
- g- ended on a round with no findings, so no code change is unreviewed.
- One finding was declined, a minor one on `IO::Select`; the reason is in its report.

### Overrides
none

## What Went Well
- The entry warned that the obvious fix switches the protection off. Testing that case first, through
  the real hook, kept it from happening again.
- Reviewers tried their claims on the real hook, and the slow pattern was confirmed that way before
  anything was designed for it.
- One word, "unusable", for exposed and damaged layers removed the mixed cases from the design.

## What Could Be Improved
- The hook and seeder tests were written after the code. They had to be run on a copy of the old code
  to show that they can fail.
- A test claimed to cover a child that leaves its process group, and the child never left.
- The rule on who repairs a layer took three rounds, because each fix changed one of the places that
  state it. The text shared by all of them was changed last.
- One full test run failed because files were edited while it ran.

## Key Learnings
### Technical Insights
- `alarm` does not stop a Perl pattern that backtracks: the signal waits until the match ends. Only
  another process can stop it.
- A hook that is killed for taking too long allows the call, so for a fail-closed plugin the time
  limit is part of the protection.

### Process Learnings
- When a rule is stated in several outputs, look for the text they share before changing any of them.
- Do not edit the repository while the full test suite runs: some fixtures copy it.

### Risk Mitigation Strategies
- Removing a shared function in the same step as its last user kept the live hook working while it was
  being changed.

## Recommendations
### Process Improvements
None beyond the learnings above.

### Tool and Technique Recommendations
- `CWF::IO::call_in_child` for any code that must be stopped after a set time.

### Future Work
None from this task.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-25
**Sign-off**: the maintainer, by the fast-forward of `main`

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Checkpoints branch: `feature/342-re-check-trusted-tool-check-layers-when-used-checkpoints`
- Review reports: `plan-reviews/` and `changeset-reviews/` in this directory
