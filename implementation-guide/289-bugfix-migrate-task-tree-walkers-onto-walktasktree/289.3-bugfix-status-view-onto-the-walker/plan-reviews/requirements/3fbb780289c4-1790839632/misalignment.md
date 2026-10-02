<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 289.3
     Plan revision: 3fbb780289c4c8da13f9e162897376b67dffa1d1   Run key: 3fbb780289c4-1790839632
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 third copy of the comparator and walk/re-sort loop: applied — NFR3 forbids a third copy and leaves the choice (reuse version_compare/_task_walk, or keep natural_cmp per D8) to c-, stated there.
- 2 validate's wording says "NOT validated": applied — NFR2 now points at the enumeration wording, with the exact symbol to be named in design.

Misalignment review: 289.3 b-requirements-plan.md

What I checked:
- The Standing Requirements block matches `.cwf/docs/conventions/standing-requirements.md` word for word.
- Every primitive the plan names exists and is reused, not reinvented:
  - `walk_task_tree` and `diag_path` in `.cwf/lib/CWF/TaskPath.pm`.
  - `clamp_name`, `clamp_task_path` and `clamp_status_value` in `.cwf/lib/CWF/TaskLayout.pm`.
  - `CWF::WorkflowFiles::list`.
- The FRs restate the parent's FRs for this subtask's sites and add no new mechanism.

Inputs:
- The previous-phase lens review was declared absent and no path was given, so I had no predecessor to check against.
- `plan_source_history[#1]` was refused for its path shape. Nothing in this lens depended on it.
- Alignment set: `defects: 1` (the `central-template-pool` applies-when was truncated). That entry does not apply here, because the task touches no templates or phase sets.

Findings:

1. **The plan keeps a third copy of the walk, group and re-sort logic, and of the comparator.** Location: "Inherited from the parent", Design bullet ("re-sorts siblings with its own `natural_cmp`").
   - `natural_cmp` in `status-aggregator-v2.0:184` and `status-aggregator-v2.1:297` does the same comparison as `CWF::TaskPath::version_compare` (`TaskPath.pm:1594`), which is exported and which v2.1 already imports from.
   - `TaskPath.pm:780-797` (`_task_walk` / `_version_preorder`) already does exactly what D8 asks for: call `walk_task_tree` with a `parse_dirname` selector, group nodes by parent `rel`, re-sort each level with `version_compare`, and emit depth-first.
   - With NFR3 as written, a third and fourth copy of that loop would land in the two aggregators.
   - What to do: the parent's D8 is binding, so do not overturn it here. Raise it as an owner/design decision for c-: either sort with the exported `version_compare` and delete both `natural_cmp`s, or expose a node-returning form of `_task_walk` that the aggregators call. The aggregators need each node's `files` and `links`, and `_task_walk` today returns only paths.
   - Either option keeps FR5's byte-identical order, because the comparison is the same. This is R3 (Simple) and the owner's "reuse over duplication" priority.

2. **NFR2 points at wording that does not fit a status view.** Location: NFR2.
   - `validate`'s unreadable-directory message (`.cwf/lib/CWF/Validate/Workflow.pm:162`) reads "Cannot read task directory X — its subtree was NOT validated", which is specific to validate.
   - Status is not validating anything, so reusing that sentence as-is would mislead.
   - The closer existing wording is the enumeration one: `TaskPath::_warn_skipped` (`TaskPath.pm:768`), "skipping X and its subtasks — it could not be read", or the `$PART_UNREADABLE` constant.
   - What to do: make NFR2 name the exact existing string to reuse (by symbol), not "the wording `validate` already uses". That keeps "no new phrasing" testable.

Everything else lines up with the alignment set:
- The clamp and diagnostic reuse (FR4, Constraints).
- The hash-refresh constraint (`hash-updates.md`).
- Core Perl and `use utf8;` (`docs/conventions/perl.md`).
- Scratch probe paths under `<scratch>/task-289.3/` (`tmp-paths.md`).

```cwf-review
state: findings
summary: status view would keep its own copies of the natural-order comparator and walk/re-sort loop that TaskPath already provides (version_compare, _task_walk); the reused unreadable wording comes from validate and says "NOT validated"
```