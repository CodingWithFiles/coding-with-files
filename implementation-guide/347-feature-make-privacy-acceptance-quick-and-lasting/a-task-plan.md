# Make privacy acceptance quick and lasting - Plan
**Task**: 347 (feature)

## Task Reference
- **Tracker ID**: internal-347
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/347-make-privacy-acceptance-quick-and-lasting
- **Baseline Commit**: 173eda916e88ea9e012c0b3765ca3cb0d6b5dcfe
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Make privacy acceptance quick and lasting

**Why (intent):** The owner answers each ambiguous privacy finding by hand, and pays for it more than once. In Task 321, four example paths cost three terminal runs and eight typed confirmations. An answer meant for every path does not last either: `cwf-privacy-accept` treats the glob `*` as every path, but the scanner matches it against top-level files only, so the same finding comes back. Privacy reports have their own gap: the reviewer may not quote private text, but in Task 346 it described the private fact instead, and the committed report carried it to `main`.
**Explicit request:**
- "Make "everywhere" mean every path in both the accept command and the scanner."
- "Accept several findings with one confirmation, with each one listed first."
- "Make the prompt separate "always fine" from "just this once"."
- "Have privacy reviewers describe private text instead of quoting it."

**Useful?** Yes: without it the owner goes on typing one confirmation per finding, and repeats answers already given.
- "Make "everywhere" mean every path in both the accept command and the scanner.": without it, an answer given for everywhere is silently ignored below the top level.
- "Accept several findings with one confirmation, with each one listed first.": without it, a round citing four example paths needs four confirmations.
- "Make the prompt separate "always fine" from "just this once".": without it, the narrow form gets chosen by default, and the finding returns with the next round's directory.
- "Have privacy reviewers describe private text instead of quoting it.": the reviewers are already told this. The remaining gap is a description that restates the fact, so the item is met only when a report does neither. The alternative is a history rewrite each time, as in Task 346.

**Existing code touched:** `cwf-privacy-accept`, `cwf-privgrep` (glob matching), `CWF::Privacy` (the privacy step's ask lines and recorded acceptances), the two privacy reviewer agents, the docs and skills that relay the ask, and their tests.

## Success Criteria
- [x] A finding the owner accepts for every path is not raised again, at any directory depth
- [x] The owner can answer all the findings of one privacy stop with one confirmation, having seen each finding, where it applies and why
- [x] For each finding, the owner is shown both choices, "always fine" and "just this once", and what each covers, before answering
- [x] A privacy report lets the owner find and judge the text, but neither quotes it nor restates the private fact
- [x] No acceptance the owner did not confirm takes effect, and existing recorded acceptances do not widen without the owner's answer

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.2 h · b Requirements: 0.5 h · c Design: 0.7 h · d Implementation plan: 0.7 h
- e Testing plan: 0.2 h · f Implementation: 1.5 h · g Testing: 0.5 h · h Rollout: 0.1 h
- i Maintenance: 0.1 h · j Retrospective: 0.3 h · **Total**: 4.8 h
**Complexity**: Medium
**Dependencies**: None outside the repository

## Major Milestones
1. **One meaning of "everywhere"**: the accept command and the scanner agree
2. **One confirmation per stop**: several findings are listed, then answered together, with both choices offered
3. **Reports that do not leak**: the reviewers' rule covers restating as well as quoting

## Risk Assessment
### High Priority Risks
- **An acceptance covers more than the owner meant**: a wide or grouped answer could hide a real leak
  - **Mitigation**: list every finding with its scope before the confirmation; keep the refusal to accept terms and locations; never widen a recorded acceptance silently

### Medium Priority Risks
- **A report too vague to judge**: the owner cannot tell what the reviewer found
  - **Mitigation**: the report still gives the file, the place and the kind of knowledge, so the owner reads the text itself in the file
- **Sibling installs hold `*` acceptances already**: changing how they are read changes what they accept
  - **Mitigation**: settle in design what happens to them, and test it

## Dependencies
- None external

## Constraints
- Acceptance stays the owner's act, confirmed by the owner
- A term or a private location still cannot be accepted
- Core Perl modules only
- Out of scope, with their own backlog entries: a shared project key for acceptances, and running the accept command from a tapped answer

## Open Decisions
- Which side changes so that the two agree on "every path": the accept command, the scanner, or one shared rule?
- What happens to a `*` acceptance that is already recorded?
- How does the owner pass several findings, and their scopes and reasons, to one confirmation?
- What does "just this once" cover: the file, the review round, or the commit?
- Which choice, if either, is suggested for a finding in a preserved report, whose directory is new each round?
- Should reviewers use one fixed placeholder for made-up paths, so that these findings do not arise?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: two, how the owner answers and what a report says
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [x] **Independence**: Can parts be worked on separately? Yes: the reviewers' rule stands alone, but it is a small text change

One signal: no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All five success criteria are met. The tapped answer, out of scope above, was brought in by the owner.

## Lessons Learned
Compare the plan with the words of the request before anything is built on it.
