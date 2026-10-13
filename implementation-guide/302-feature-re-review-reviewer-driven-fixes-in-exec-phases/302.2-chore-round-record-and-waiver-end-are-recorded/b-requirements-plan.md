# Round record and waiver end are recorded - Requirements
**Task**: 302.2 (chore)

## Task Reference
- **Tracker ID**: internal-302.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.2-round-record-and-waiver-end-are-recorded
- **Template Version**: 2.1

## Goal
**Skipped** — this subtask has no requirements of its own. Per the parent `d-` § Subtasks, it
owns parent `b-` **FR6, FR7, FR7a** (`../b-requirements-plan.md` § Functional Requirements,
"Starting where review stopped": only a terminal round or a waiver moves the start; the
disposition's kind is recorded; only the owner waives) and the parent `b-` NFRs that apply to
them; parent `c-` D-B, D-D and the producer side of D-I give its design. `R1`–`R4` below still
bind.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
None of its own — parent `b-` FR6, FR7, FR7a (see Goal).

## Status
**Status**: Skipped
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Skipped; requirements are the parent's FR6, FR7, FR7a.

## Lessons Learned
*To be captured during implementation*
