# Reviewer grading by objective and weight - Retrospective
**Task**: 312.2 (feature)

## Task Reference
- **Tracker ID**: internal-312.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.2-reviewer-grading-by-objective-and-weight
- **Template Version**: 2.2
- **Review Anchor**: 7034a10eccfb835d5ef7db90882b4148934a8f64

## Summary
Each reviewer lens now grades every finding with one line, `Grade: <Useful|Correct|Simple|Efficient>, <important|minor>`. Simple, Efficient and removing touched code are in every non-security lens's scope. The robustness agents defer to the model for the ordering. The `raised` flag is narrowed to important, truly ambivalent findings, plus a security exception. Step-back lines name any reversal of an earlier fix. A blind A/B replay over four fixtures measured the effect: 15 of 17 test cases pass, and the two unmet ones went to backlog with the owner's decision.

## Time and Effort
**Measured by:** `cwf-active-hours 312.2` (advisory; j- still open)

| Phase | Estimate | Actual | Variance |
|---|---|---|---|
| a–e plans | – | 0.9 | – |
| f- exec | – | 0.4 | – |
| g- testing | – | 0.5 | – |
| h–j | – | 0.0 | – |
| unattributed | – | 0.1 | – |
| **Total** | ~10 | 2.0 | −80% |

The estimate was a single figure (a- § "Decomposition Check"), so only the total has a variance. Active hours exclude the wall-clock time spent waiting on the 20-agent replay arms and the owner's re-run session.

## What Went Well
- The replay was declared before the baseline arm ran (fixtures hashed, rubric fixed), so no scoring choice could follow the data.
- Blind classification with arm labels and grades stripped kept the FR4 comparison honest.
- `replay-verify` checked fixture and input hashes before every run, the probe and the re-run included.
- The owner's suggestion to run the re-run in a git worktree kept two sessions from sharing one working tree.

## What Could Be Improved
- The first changed arm was shallow: 4 of 20 reviewers read the shared rules, against 20 of 20 at baseline, with the same model and prompts. The cause was never found. That cost a probe, a second 20-agent arm and an owner round-trip.
- TC-11's expected answer rested on a reading of the `raised` exception that the wording does not force. The test cases should have been checked against the rule text before the arm ran.
- I first wrote g-'s baseline per-fixture counts and the TC-14 sub-counts from memory, and they were wrong. I caught and fixed them before the review. Tables must come from a command run in the same turn.
- g-'s three review rounds all refined the reproduction text of two backlog entries. Writing complete fixtures (every grade, warn and silent cases, an expected answer) the first time would have saved two rounds.

## Key Learnings
- A run where most reviewers skipped the shared rules says nothing about the rules. Profile reads and tool calls per arm before scoring.
- Under the declaration rules, a session started after the f- commit lets robustness back into the comparison. That decided TC-6 (3 vs 2).
- A security grade is advisory. The `security:` key, not the grade, is what routes a security finding.

## Recommendations
- Follow-ups in BACKLOG.md: "Make the security exception in the raised flag rule unambiguous" and "Check that security-keyed findings are graded important".
- For future replays, add a per-arm depth gate (rules read, tool calls) to the declaration, so a shallow arm is re-run by rule rather than by an owner decision.

## Status
**Status**: Finished
**Next Action**: Fast-forward into the 312 branch, then /cwf-task-plan 312.1
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Delivered as above. The test results are in g- § "Test Results". Reviews: b–d agent-closed at the round limit, f- two rounds, and g- three rounds agent-closed with every finding applied.

## Lessons Learned
See Key Learnings.
