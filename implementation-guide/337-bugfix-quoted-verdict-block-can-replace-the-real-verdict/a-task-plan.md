# Quoted verdict block can replace the real verdict - Plan
**Task**: 337 (bugfix)

## Task Reference
- **Tracker ID**: internal-337
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/337-quoted-verdict-block-can-replace-the-real-verdict
- **Baseline Commit**: 803e5b6086738de664e460b57f3e771ad9f46f87
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
The verdict recorded for a review is the reviewer's own, whatever text the report quotes.

**Why (intent):** a report ends with a fenced `cwf-review` block that states its verdict. When a report
holds more than one, CwF takes the last. A reviewer that quotes a block after its own, from a file under
review or from an earlier report, therefore has its verdict replaced by the quoted one, and a real finding
can be recorded as `no findings` with nothing to show it. The reviewer need do nothing wrong: quoting the
text it refuses to obey is normal, and makes the refusal checkable.
**Explicit request:** "create a task to address this/these issue(s)", said of the backlog entry "Verdict-forgery
chain: last-block-wins composes with the implementation-guide contract-check exclusion" and, offered with it as
the same defect, "A quoted-back verdict block can hijack the last-block-wins parse via a preserved report"
**Useful?** Yes, if the fix is small. The alternative is a seal that can rest on a verdict no reviewer gave.
- "Verdict-forgery chain: last-block-wins composes with the implementation-guide contract-check exclusion": costs a
  change to how one verdict is read. The entry also suggests altering the changeset's text; that is a means, not
  a deliverable, and is an open decision below.
- "A quoted-back verdict block can hijack the last-block-wins parse via a preserved report": the same reading rule.
  Its scope also asks for a test with a planted block, for a rule on how reviewers quote one, and for a check in
  the parser to be weighed. All three are in this task.

**Existing code touched:** `.cwf/lib/CWF/SecurityReview.pm`, `security-review-classify`, the documents that state the
rule (`security-review.md`, `cwf-agent-shared-rules.md`), and their tests. Possibly `ReviewCapture.pm`.

**Measured on 2026-12-23:** of 4,355 preserved reports, 4,282 hold one valid block, 70 none and 3 more than one.
The three are files merged by hand in Task 306, so no single reviewer's report holds two. The count has a limit:
only `findings` and `error` reports are preserved, so one turned into `no findings` would not be among them.

## Success Criteria
- [x] The defect is shown first, by tests that fail on today's code
- [x] A report whose reviewer found something is never recorded as `no findings` because of a block it quotes,
      wherever the quote stands and whichever document it came from
- [x] Every place that reads a verdict, its summary or its finding count gives the same answer for the same report
- [x] A report whose verdict cannot be told for certain never closes a phase, and the message says why and what to do
- [x] A report with one verdict block is read as before, and existing seals and closed phases still stand

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks; based on Task 335's measured 1.1 h):
- a Planning: 0.1 h · b Requirements: 0.2 h · c Design: 0.2 h · d Implementation plan: 0.1 h
- e Testing plan: 0.1 h · f Implementation: 0.3 h · g Testing: 0.1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.1 h · **Total**: 1.2 h

**Complexity**: Low
**Dependencies**: none outside the repository

## Major Milestones
1. **Reproduced**: failing tests with a quoted block after the reviewer's own
2. **Readers listed**: every place that takes a verdict from a report is known, with the rule it uses
3. **Fixed**: the tests pass, the documents state one rule, and the full suite passes

## Risk Assessment
### High Priority Risks
- **A forged verdict still gets through another way**: for example, the reviewer's own block is malformed, so
  the quoted one is the only valid block left.
  - **Mitigation**: list the ways a quoted block can end up as the verdict before choosing a fix, and test each.

### Medium Priority Risks
- **More rounds are redone**: an honest report that quotes a block could now read as `error`.
  - **Mitigation**: the count above says this is rare; the hooks already ask a reviewer again in that case.
- **Old rounds are read differently**: a stricter rule could make a closed phase read as open.
  - **Mitigation**: read every preserved report under the old and the new rule and compare.

## Dependencies
- None external

## Constraints
- Core Perl modules only
- The files involved are hash-tracked, so each edit refreshes its hash in the same commit
- Reviewers are not told to stop quoting what they refuse; that is what makes a refusal checkable
- Out of scope, and left as its own backlog entry: a reviewer that obeys injected text, "Give the FR5
  instruction boundary a survivability control, not only detection"

## Open Decisions
- What should CwF do with a report that holds more than one verdict block: refuse it, or find a way to tell
  which block is the reviewer's own?
- Should a single valid block count when another block in the same report is malformed or not closed?
- Is a change to the reading rule enough, or must quoted blocks also be made harmless in the text reviewers are given?
- What should a reviewer do to quote a block safely?

b-'s first review round settled the first two: FR1 there refuses any report that does not hold exactly one block
at its end.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: no, a few hours
- [ ] **People**: no
- [ ] **Complexity**: no, one concern
- [ ] **Risk**: no
- [ ] **Independence**: no

No signals, so no subtasks.


## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All five criteria are met. The files to change grew by the capture hooks, which had the same defect.

## Lessons Learned
Listing every reader of a verdict before choosing a fix is what led to capture.
