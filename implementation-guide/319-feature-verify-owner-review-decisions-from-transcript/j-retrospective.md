# Verify owner review decisions from transcript - Retrospective
**Task**: 319 (feature)

## Task Reference
- **Tracker ID**: internal-319
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/319-verify-owner-review-decisions-from-transcript
- **Template Version**: 2.2
- **Retrospective Date**: YYYY-MM-DD
- **Review Anchor**: b88af24f71e0579c8fc19814fdee07b1ec31a274

## Executive Summary
- **Duration**: 2.5 active hours against 10 estimated (see Time and Effort)
- **Scope**: as requested: the owner's tapped answer is verified from the session
  transcript; free text does not count; the owner route stays as the override. Added in
  review: window binding, adjacency, the decode cap and an XS decoder.
- **Outcome**: delivered and used live: the owner's Re-review of f- round 3 was recorded
  through `--dialog` with its `path dialog` line, with no paste.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 319` on 2026-12-09 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.5 | 0.0 | -0.5 |
| b Requirements | 1 | 0.6 | -0.4 |
| c Design | 1.5 | 0.3 | -1.2 |
| d Implementation plan | 1 | 0.2 | -0.8 |
| e Testing plan | 0.5 | 0.0 | -0.5 |
| f Implementation | 3 | 1.0 | -2.0 |
| g Testing | 1.5 | 0.2 | -1.3 |
| h Rollout | 0.25 | 0.1 | -0.15 |
| i Maintenance | 0.25 | 0.0 | -0.25 |
| j Retrospective | 0.5 | 0.0 | -0.5 |
| Unattributed | – | 0.0 | – |
| Total | 10 | 2.5 | -7.5 |

- **Variance**: active hours count the owner's attended time, not the agent's
  wall-clock; most of f- and g- ran as background review rounds and suite runs. The
  estimate was in effort terms and over by about 4x on that measure. Size ran the
  other way: 1321 production edit-lines against 700 planned, from four f- review rounds.

### Scope Changes
- **Additions**:
  - Window questions name start, end and size, and the waiver seals the end shown (f- security review).
  - `--dialog` must be the next call after the answer (`not-adjacent`, exit 6, which also prints the owner route).
  - The recorder's file, round and artefact checks run before the question.
  - A 1000-record decode cap and an optional XS decoder (g-, AC10; the XS decoder at the owner's request).
- **Removals**: none. The `--task-num`/`--phase` derivation proposed by the retired backlog
  entry was never in scope.
- **Impact**: about twice the planned size; every addition closes a gap a reviewer
  demonstrated.

### Quality Metrics
- **Test Coverage**: every refusal kind has its own test except `not-owned` (needs a
  second uid). Suite 193 files, 4158 tests, green.
- **Defect Rate**: two defects found in g- and fixed there: the 28.75 s worst case, and
  a test file missing `tap_utf8`. None post-release.
- **Performance**: AC10 worst case 0.03 s on 107 MB (target under 3 s).

### Overrides
- f- round 3 at the round limit: the owner chose Re-review (dialog, recorded); round 4 clean.
- f- round 2: the owner named the forgeable scratch artefact an accepted residual and
  judged the old fixture ids generic (privacy-1 declined).
- b-, c-, d-: agent-closed at the round limit (see Code review below).
- Backlog entry "One-click owner consent for review dispositions" retired at the owner's decision.

### Code review that did not happen
- **b- AGENT-CLOSED** (round 30ef539c138e-1796732522): 5 fixed unreviewed, security
  findings improvements-1, misalignment-1. c- reviewed the requirements it consumed;
  b- also carries an owner RE-REVIEW at round 784319216bdb-1796725736.
- **c- AGENT-CLOSED** (round 13e49fd7592a-1796737432): 6 fixed unreviewed, including
  security-1 and security-2. d- and the f- changeset reviews covered the design as built.
- **d- AGENT-CLOSED** (round dae879cfd6b6-1796738157): 1 fixed unreviewed; f- reviewed the code.
- No WAIVED, DEFERRED or HALTED windows; f- and g- reviewed every changeset.

## What Went Well
- The feature dogfooded itself: the f- round-limit choice was put and recorded with it.
- Each f- review round shrank (18, 13, 6, 0 findings), and round 3 removed code.
- Measuring the worst case in g- found a 30 s path no unit test exercised.

## What Could Be Improved
- c- bound the window question only to its start; the gap reached f- before anyone saw it.
- Round 2's compare-and-refuse was replaced in round 3 by reusing the first read: the
  simpler fix was available one round earlier.
- A new test file passed its convention check in f- and failed it in g-, because the
  check lists tracked files only.

## Key Learnings
### Technical Insights
- The transcript is enough to prove the owner chose: an exact question, its latest
  answer on the active chain, and nothing between the answer and the verifier's call.
- Pure-Perl JSON is about 0.5 ms per 2 KB record; bound the decoded set, then speed it up.

### Process Learnings
- At the review limit the owner can now answer with one tap; the round-3 Re-review took
  seconds where the owner route took a paste.
- Active hours under-read agent-heavy phases; compare size against plan as well.

### Risk Mitigation Strategies
- Fail closed on every field the undocumented transcript format provides, and keep the
  owner route for when it changes.

## Recommendations
### Process Improvements
- A design that asks the owner about a value should bind every figure in that value.
- In a fix round, prefer reusing an already-checked value over a second check.

### Tool and Technique Recommendations
- Run `prove --timer` occasionally: one file holds the parallel suite for ~70 s.

### Future Work
- "Split the slowest test files so the parallel suite stops waiting on one" (backlog, added in g-).
- A `not-owned` test needs a second uid fixture; left untested.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-09
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Links to planning documents and artefacts
- Links to implementation PRs and commits
- Links to test results and quality reports
- Links to deployment and monitoring dashboards
