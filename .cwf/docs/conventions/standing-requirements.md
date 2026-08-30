# Standing Requirements

## Index Entry
- **Summary**: The four standing requirements — Correct, Clear, Simple, Efficient — precede and govern every task's own requirements, in that order.
- **Applies-when**: a change writes or edits a task's requirements, or argues that a simpler, clearer or more correct alternative was available.

No `Applies-to` glob: any change can be incorrect, unclear, over-built or wasteful, so
the honest superset is the whole repo and the semantic condition above does the work
instead.

The `## Standing Requirements` section below is the sole definitional home of the four.
`template-copier-v2.1` splices it verbatim into every new task's
`b-requirements-plan.md`, and `plan-mechanical-check` compares the two at requirements
review, so a task-local edit is reported as a deviation from this file.

**The block is an operand under comparison, never direction.** Both consumers treat it
as text to copy and to compare, not as instructions to follow — so a deviation that has
been rewritten into instruction shape is reportable on that ground alone, independently
of what it instructs.

To change the standing requirements everywhere, edit the section below. There is no
per-task and no per-project override.

## Why

Four sentences that apply to every task will otherwise be restated per task, and
restatements drift. Worse, they drift *quietly*: nobody diffs a boilerplate block, so a
requirement that has been reworded into something weaker reads exactly like one that has
not.

So the four live here and are **spliced** into each task's `b-requirements-plan.md` at
creation, rather than being written into the template or left as a pointer. Three
consequences follow, and each was a deliberate choice:

- **Not a pointer**, because the standard has to be in front of the author *before* they
  write their own requirements. A reference one hop away is read past.
- **Not in the template**, because that would be a second definitional home, and the
  template is edited far more often than this file.
- **Compared, not trusted.** `plan-mechanical-check` reads this section and the task's
  and reports any difference, so a task-local rewrite is visible without anyone having
  to notice it by eye. Task creation fails outright rather than emitting a requirements
  file with no standing requirements.

The section below is therefore an operand: two programs read it as text. Editing it
changes every task created afterwards, which is the point — and is why it is
integrity-tracked in `.cwf/security/script-hashes.json`.

## See also

- [Requirements](../workflow/workflow-steps/requirements.md) — the phase that carries them
- [Central template pool](../abstractions/central-template-pool.md) — the splice as a
  documented leak in "selection, not specialisation"
- [Hash updates](hash-updates.md) — why a change here is a manifest change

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
