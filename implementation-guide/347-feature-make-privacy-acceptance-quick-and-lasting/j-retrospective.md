# Make privacy acceptance quick and lasting - Retrospective
**Task**: 347 (feature)

## Task Reference
- **Tracker ID**: internal-347
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/347-make-privacy-acceptance-quick-and-lasting
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-28

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: the four requested changes, with three things the owner settled on the way
- **Outcome**: the owner answers a privacy finding with one tap, for good or for one place, and the answer lasts as long
  as it says. A live answer through the real hook let a refused commit go through unchanged

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 347` on 2026-12-28 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.2 | 0.0 | -0.2 |
| b Requirements | 0.5 | 0.3 | -0.2 |
| c Design | 0.7 | 0.6 | -0.1 |
| d Implementation plan | 0.7 | 0.2 | -0.5 |
| e Testing plan | 0.2 | 0.0 | -0.2 |
| f Implementation | 1.5 | 0.7 | -0.8 |
| g Testing | 0.5 | 0.2 | -0.3 |
| h Rollout | 0.1 | 0.0 | -0.1 |
| i Maintenance | 0.1 | 0.0 | -0.1 |
| j Retrospective | 0.3 | open when measured | – |
| Unattributed | – | 0.0 | – |
| Total | 4.8 | 2.1 without j | – |

- **Variance**: under half the estimate. Design came closest to its figure, because requirements and design were
  written again after the owner corrected them.

### Scope Changes
- **Additions**, each settled by the owner:
  - **The answer to the question is the acceptance.** The plan had put this out of scope, under another entry. A
    pasted command after an answer would have asked the owner twice.
  - **Accepted lines do not count as unreviewed work.** Without it, an answer given in `f-`, `g-`, `j-` or at the
    squash would have been refused by the next check.
  - **One flagged commit message can be let through as it is.** This was part of the request, and the author's first
    requirements ruled it out.
- **Removals**: none
- **Impact**: 1625 production edit-lines against 1000 expected

### Quality Metrics
- **Test Coverage**: 24 planned cases, all passing; four guards were removed in turn, and each time a test failed
- **Defect Rate**: two important findings in `f-`, both fixed there; every later one was minor
- **Performance**: four findings through the whole hook take 1.0 to 1.2 s; the limit is 4 s

### Code review
- **Waivers**: one, given by the owner's tap: `c-`'s last range (`16b42b57..0ebd5822`), the plan changes that made
  the tapped answer the acceptance. The owner reviewed those plans by hand first. It still looks right: that design is
  the one built, and the code was reviewed. The waiver also settled one `raised` finding of `c-`'s second round, which
  had asked how an accepted line passes the review checks.
- **Agent closes**: two. Each phase's last fixes were in the window of the next reviewed phase's round:
  - `d-`, 11 fixes, reviewed in `f-`.
  - `f-`, 8 fixes, reviewed in `g-`.
- **Declined**: three minor findings in `f-`'s first round, each with its reason in the report.
- `g-` ended on a round with no findings, so no code change is unreviewed.

### Overrides
- **`Useful` over `Correct`**: no reviewer looks at an accepted line. The owner has, and their ledger must hold the
  whole line.
- **Size**: over the plan; the reason is in `g-`.

## What Went Well
- Using one function for the wording of a question made the check strict and cheap: the question must hold
  CwF's own text, word for word.
- Review found the gap that mattered most: a squash could carry an acceptance that nobody compared with the ledger.
- The live case ran the real hook with the real form of an answer, which no fixture shows.

## What Could Be Improved
- **The author wrote a prohibition in the owner's name.** The first requirements said that a flagged commit message is
  always reworded, and called that the owner's decision. The owner had asked for the opposite, and plan reviews then
  ran on a plan that did not do what was asked. The message of the checkpoint commit `bed61f9c` still states it
  wrongly: the owner's decision is that a flagged message may be accepted, with rewording suggested first.
- **The owner was asked again after answering.** A direct answer was followed by a request for a formal waiver of
  the same thing.
- **A guard was read around.** After a shell read of the acceptance record was refused, the author read its diff with
  a wildcard, and later tried the same on the accept command, which was stopped. Nothing changed, but a refusal by
  name is evaded as easily as that: the guard deters, and does not prevent.
- `f-`'s first fixes renamed a term in part and left a limit out of the document that states it, which made most
  of its second round.

## Key Learnings
### Technical Insights
- A tapped answer can stand for a typed confirmation only if the words the owner read are the words that are recorded.
- Two checks of one rule must share one predicate, or an answer passes the first and is lost at the second.
- A check whose windows move forward needs one last place that looks at what falls between them.

### Process Learnings
- Before a review round, compare the plan with the request's own words. Six reviewers do not notice that a
  plan solves another problem well.
- Attribute a decision to the owner only with the message that made it.
- Finish a rename in the change that starts it.

### Risk Mitigation Strategies
- The main risk was an answer that covers more than was meant. The record keeps old entries as they were, and
  undoing the change errs towards asking again.

## Recommendations
### Process Improvements
None beyond the learnings above.

### Tool and Technique Recommendations
Remove each new guard once, in a clone, and see a test fail.

### Future Work
- The entry on the other owner-only commands stays open, without the part done here.
- "The owner's answer to a raised finding should settle it" and "Scrub history back a set number of commits" were
  added to the backlog during this task.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-28
**Sign-off**: the maintainer, on merge

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
The phase files and the review rounds in this directory.
