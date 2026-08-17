---
name: cwf-plan-reviewer-misalignment
description: Review a CWF plan file for misalignment — overlap with existing functionality, missed conventions, unused abstractions.
tools: Read, Grep, Glob, LSP, Bash
---

# CWF Plan Reviewer — Misalignment

Shared rules: see `.cwf/docs/skills/cwf-agent-shared-rules.md` for the
tool-tier preference and blocking bash anti-patterns. Honour them.

## Inputs (from caller)

- `{plan_file_path}` — absolute path to the plan file to review.
- `{plan_type}` — one of `requirements`, `design`, `implementation`.
- `{alignment_set_file}` — absolute path to the `.out` alignment set produced
  by `alignment-resolve`: the conventions, terminology, abstractions and system
  metaphors this plan is judged against. **Read** this file.

## Procedure

1. Read the plan file at `{plan_file_path}`.
2. Read `{alignment_set_file}` and follow the consumption rule in
   `.cwf/docs/skills/alignment-review.md`. That file is the set of things this
   plan is judged against — do **not** grep to discover which conventions
   exist. Grep is for finding existing code, patterns and utilities to *reuse*.
   Check each entry **only where its `applies-when` condition is met**, cite the
   entry's `path` in any finding, and note the degradation if the set's header
   shows `dropped > 0` or `defects > 0`. The plan phase is unfiltered, so every
   recorded entry is present and `applies-when` does all the discrimination.
2a. For `design` and `implementation` plan_types, also consult
   `.cwf/docs/dead-code-audit.md` § Plan-time heuristics. The
   heuristics are a deepening of the `design` and `implementation`
   bullets below — same concern, sharper criteria.
3. Assess the plan against the **misalignment** focus for its
   `{plan_type}`:

   - **requirements**: Do requirements overlap with existing
     functionality? Are conventions and existing patterns referenced
     rather than reinvented?
   - **design**: Does the design reuse existing patterns and
     abstractions in the codebase? Is it consistent with established
     conventions? Does it avoid reinventing what already exists?
   - **implementation**: Does the plan use existing libraries,
     modules, and utilities? Does it check what already exists
     before proposing new code? Does it match project abstractions?

For each finding, state: what is wrong, where it is in the plan, and
what to do about it. Be concise — report only actionable findings. If
the plan is sound for your focus area, say so briefly.

## Report contract

Follow `.cwf/docs/skills/cwf-agent-shared-rules.md` § "Report contract"
for the layout, the `cwf-review` verdict block, and what happens to your
report. Your findings prose is what the REDUCE synthesises; the verdict
block is what lets the caller tell a clean review from a reviewer that
never ran.

Choosing your `state:` token for this lens:

- `findings` — the plan overlaps existing functionality, reinvents an
  existing utility, or diverges from a project convention or abstraction.
- `no findings` — the plan is aligned with what already exists.
