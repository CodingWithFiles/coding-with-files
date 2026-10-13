# Exec phases refuse closure over unreviewed fixes - Requirements
**Task**: 302.4 (chore)

## Task Reference
- **Tracker ID**: internal-302.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.4-exec-phases-refuse-closure-over-unreviewed-fixes
- **Template Version**: 2.1

## Goal
**Skipped** — this subtask has no requirements of its own. Per the parent `d-` § Subtasks, it
owns parent `b-` **FR8, FR9, FR14, FR15** (`../b-requirements-plan.md` § Functional
Requirements, "Re-reviewing fixes"): `f-`/`g-` cannot close over unreviewed post-round content;
a fix round is reviewed with no weaker review; `d-` cannot close over unreviewed post-review
edits; in `d-` and `g-` every finding is fully resolved before closure, and review loops past
two rounds only at the owner's choice. The parent `b-` NFRs that apply bind too, among them:
the gates **fail closed** (NFR5); the owner's answers are **never seeded** in the allowlist
(NFR4); every refusal names the phase, the reason and the routes out (NFR2). Parent `c-` D-E,
D-F, D-I and D-J give its design. `R1`–`R4` below still bind.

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
None of its own — parent `b-` FR8, FR9, FR14, FR15 (see Goal).

## Status
**Status**: Skipped
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Skipped; requirements are the parent's FR8, FR9, FR14, FR15.

## Lessons Learned
*To be captured during implementation*
