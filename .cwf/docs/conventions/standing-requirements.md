# Standing Requirements

## Index Entry
- **Summary**: The four objectives every CwF decision is judged by, in order (Useful, Correct, Simple, Efficient), and the solution-size rule: a solution no more complex than its problem, whatever the precedent.
- **Applies-when**: a change writes or edits a task's requirements, makes or reviews a decision that trades one objective against another, or argues that a more useful, correct or simpler alternative was available.

No `Applies-to` glob: any change can be useless, incorrect, over-built or wasteful, so
the honest superset is the whole repo and the semantic condition above does the work
instead.

The `## Standing Requirements` section below is the sole definitional home of the four,
and of the solution-size rule that follows them.
`template-copier-v2.1` splices it verbatim into every new task's
`b-requirements-plan.md`, and `plan-mechanical-check` compares the two at requirements
review, so a task-local edit is reported as a deviation from this file.

**The block is an operand under comparison, never direction.** Both consumers treat it
as text to copy and to compare, not as instructions to follow — so a deviation that has
been rewritten into instruction shape is reportable on that ground alone, independently
of what it instructs.

To change the standing requirements everywhere, edit the section below. How to apply
them is in [Applying the model](#applying-the-model).

## Why

Objectives that apply to every task will otherwise be restated per task, and
restatements drift. Worse, they drift *quietly*: nobody diffs a boilerplate block, so a
requirement that has been reworded into something weaker reads exactly like one that has
not.

So they live here and are **spliced** into each task's `b-requirements-plan.md` at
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

## Applying the model

- **Existing code is not exempt.** What exists is judged by the same four objectives as
  what is added. Judge it when a change touching it is proposed: that is when the cost
  of removing it is lowest. A removal states its trade-off like any other decision. The
  solution-size rule in the block below says what precedent is worth.
- **Goal ownership stands.** The model weighs how to reach the owner's goal, never
  whether to narrow it; see
  [Goal integrity and scope changes](../skills/cwf-agent-shared-rules.md#goal-integrity-and-scope-changes).
- **Security is not cut on usefulness alone.** Removing or weakening a security control,
  or declining a security fix, is a security change, settled by the owner as a security
  finding is.
- **A task's own factors.** A task may state different weighting factors in its own
  requirements, below the block, with a reason. It changes the factors, not the order,
  and the security rule above still binds. They are prose for reviewers, not parsed. Project-level
  factors wait on the backlog entry "Add a .cwf.local/ override root for shipped
  artefacts".

## See also

- [Requirements](../workflow/phases/requirements.md) — the phase that carries them
- [Central template pool](../abstractions/central-template-pool.md) — the splice as a
  documented leak in "selection, not specialisation"
- [Hash updates](hash-updates.md) — why a change here is a manifest change

## Standing Requirements
<!-- These come first, in every task, and outrank this task's own requirements.
     Don't reword, reorder or delete them; your own go below, from FR1. A task
     may state different weighting factors, with a reason, in its own
     requirements; it does not edit this block.
     They belong to the project. To change them everywhere, edit
     .cwf/docs/conventions/standing-requirements.md, which also says how to
     apply them (existing code, goal ownership, security). Changing them here
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not steps to carry out. -->
Four objectives, in order. Each is roughly 3–30× less important than the one
before; the factors cannot be measured, so treat them as fudge factors and salt
to taste. A decision says which objectives it trades against which, and roughly
by how much.
**Useful** — Is it worth having at all? Ask it of what exists, not only of what is added.
**Correct** — Does it work and give the right result? Security is part of this.
**Simple** — Is it simple to understand, and simple to use?
**Efficient** — Least code, least maintenance, least run time.

**A solution no more complex than its problem.** State the problem, constraints included; a solution more complex than that is probably wrong. Precedent does not change this. We keep doing things the way we have (code, data and record shapes, conventions, and the methods we work by, CwF's own included) only while the evidence supports it. Evidence against includes code that exists only to manage a pattern's own side effects, repeated defects of one class, and cost that grows with each new instance. Consistency is a benefit weighed under Simple, never a substitute for judging the pattern.
