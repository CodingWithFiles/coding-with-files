# Stop review-block writes double-encoding wf files - Plan
**Task**: 303.1.1 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.1-stop-review-block-writes-double-encoding-wf-files
- **Baseline Commit**: 5e51bacf84df39e261832d14962e8b0370fb81a4
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Stop review-block writes double-encoding wf files.

**Why (intent):** every v2.2 review round rewrites its phase file through
`CWF::TaskState::review_block_set`, which reads bytes and encodes them again, so every
non-ASCII character in the file becomes mojibake. Until it stops, each round in 303 and
303.1 needs a scratch repair. 303.1's d- (owner decision, round 2) carves the defect out
of the wider I/O work so the corruption stops first.
**Explicit request:** "create the 303.1.1 task"; the scope is 303.1 d- Step 1: "303.1.1 is
the reported defect only".

## Success Criteria
- [ ] A v2.2 review round over a phase file holding `—`, `–` and `§` leaves the file's
      existing bytes unchanged, and a reviewer summary holding `—` is transcribed as its
      UTF-8 bytes (303.1 AC1)
- [ ] A reviewer report that is not valid UTF-8, or whose summary holds a format control
      such as U+202E, gets no `Summary:` line while its block entry is still written
- [ ] No phase file in 303, 303.1 or 303.1.1 holds a double-encoded `—`, `–` or `§`, and
      sealed records and digests still verify (303.1 AC9, AC8)
- [ ] `prove -rQ t/` and `cwf-manage validate` pass

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.25 h · b Requirements: 0.25 h · c Design: n/a · d Implementation plan: 0.25 h
- e Testing plan: 0.25 h · f Implementation: 1 h · g Testing: 0.25 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.25 h · **Total**: 2.5 h
**Complexity**: Low
**Dependencies**: 303.1's c- (D5, A9) and d- Step 1, both settled

## Major Milestones
1. **Fix**: review-block writes and summary transcription keep UTF-8, with tests
2. **Repair**: the affected phase files in 303, 303.1 and 303.1.1 are clean
3. **Scratch repair retired**: later rounds need no manual repair

## Risk Assessment
### High Priority Risks
- **Repair touches sealed or digest-bound bytes**: a digest would no longer verify.
  - **Mitigation**: the repair changes only double-encoded lines; `validate` runs after
    it; if bound bytes would change, the owner re-answers through the existing route. A
    digest is never recomputed.

### Medium Priority Risks
- **This subtask's own a–e rounds run on the unfixed code**: its phase files get the same
  corruption.
  - **Mitigation**: the scratch repair runs after each round until the fix lands, and
    milestone 2 covers this subtask's files.
- **CR/CRLF normalisation by the strict reader** changes a file that had CR line ends.
  - **Mitigation**: accepted as for that reader's other callers (303.1 d-).

## Dependencies
- 303.1 d- Step 1 and the site inventory row for `review-report-preserve:396`

## Constraints
- Core Perl only; hashes refreshed in the commit that changes a recorded file.
- No `CWF::IO` here: that is 303.1.2.

## Open Decisions
None open — the mechanism is settled in 303.1 c- (A9, D5) and d- Step 1, including the
`\p{Cf}` summary refusal added at d- round 4.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one write path and its repair
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

No signals; no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All three milestones met: the fix with tests; 303's trees needed no repair; the scratch repair is retired. 1.4 active hours against 2.5 estimated.

## Lessons Learned
See j-retrospective.md.
