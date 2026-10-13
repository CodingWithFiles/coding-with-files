# Review coverage audit, terms and sweep - Requirements
**Task**: 302.5 (chore)

## Task Reference
- **Tracker ID**: internal-302.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.5-review-coverage-audit-terms-and-sweep
- **Template Version**: 2.1

## Goal
**Skipped** — this subtask has no requirements of its own. Per the parent `d-` § Subtasks, it
owns parent `b-` **FR11–FR13** (`../b-requirements-plan.md` § Functional Requirements, "Audit
and housekeeping") and FR1's post-retrospective sweep: per phase, the status walk and the
retrospective report show coverage by kind (reviewed, waived) and count unverifiable records in
a named bucket with their reason; the glossary describes what is built in the present tense and
**must not claim the `manual` kind or the attestation route as built**; the three subsumed
backlog entries retire under 302 or are kept with what remains stated; keepalive refs are
removed **after the retrospective report, not before and not on a timer**, and swept content is
reported as swept, not as an error. The parent `b-` NFRs that apply bind too, among them: every
unusable record **fails wide** and is named (NFR5); keepalive refs live under `refs/cwf/` only
and their names are built only from the validated task number, passed to git in list form
(NFR4); under a non-prompting permission mode, the audit is the control over owner routes
(NFR4). Parent `c-` D-H gives its design. `R1`–`R4` below still bind.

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
None of its own — parent `b-` FR11, FR12, FR13 and FR1's sweep (see Goal).

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Skipped; requirements are the parent's FR11–FR13 and FR1's sweep.

## Lessons Learned
Skipping held: the parent's FR11–FR15 were enough to plan against.
