<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 288
     Plan revision: 79620408045379b30d7e56c155666a06502317df   Run key: 796204080453-1790518865
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- perl.md and the TaskPath/Workflow comments go stale: applied. The Constraints list each one (perl.md:56-67, TaskPath.pm:101-102/136/139-142, Workflow.pm:5-6/53-55) for update.
- Node key `path` versus `full_path`: applied. The node is `{ full_path, rel, num, files }`.
- `select` receives fewer arguments than `_list_dir`'s callback: applied. It is now `select->($name, $full)`.

**Misalignment review: Task 288 design plan (shared-walker revision)**

The predecessor report's marker names the misalignment lens (requirements plan, round 2). Both of its findings were applied and hold in this design. D5 labels with `clamp_task_path` and falls back to a fixed placeholder, and D2 names `rel` as the task-path when the start is the task root. I did not raise either again. The plan also contains an earlier design-round misalignment report (`plan-reviews/design/a24b99600469-1790517248/misalignment.md`), and I read that too. Its three findings targeted a private walker that this revision has replaced. The two that still apply have been carried forward: D1 cites perl.md, and D5 matches Consistency's fix sentence and explains why its fallback differs.

The alignment set has 0 dropped and 1 defect. The defect is the truncated `applies-when` for `central-template-pool`, which is not engaged by this change. The entries that apply are `docs/conventions/perl.md`, `.cwf/docs/conventions/hash-updates.md`, `decimal-hierarchical-numbering.md` and the glossary. I also applied the dead-code plan-time heuristics. None of them fires: the new export has an in-task caller (Workflow), and the parallel-walker question is resolved explicitly as an owner decision with a BACKLOG follow-up.

The derived citation set did not include the modules the design changes or depends on (`.cwf/lib/CWF/TaskPath.pm`, `.cwf/lib/CWF/Validate/Workflow.pm`, `.cwf/lib/CWF/Validate/Consistency.pm`, `docs/conventions/perl.md`). I read them at HEAD, and no finding depends on their history.

Reuse is sound. The design builds on `_list_dir`, `$UNREADABLE_PREFIX`, `parse_dirname`, `clamp_task_path`, `_is_workflow_file`, `_check_file` and `_violation`. It also reuses Consistency's `**Readable**` violation, its trap-and-rethrow rule, Workflow's `(unprintable task directory)` placeholder, and the `mode_guard`/`permissions_enforced` fixtures (`t/lib/CWFTest/Fixtures.pm:170,191`).

Findings:

1. **Adding the walker makes the convention and several comments that describe enumeration wrong, and the design plans no edit to them.** D1 says "`perl.md` § Directory enumeration still holds". Its rule does still hold, but its text will no longer be accurate:
   - `docs/conventions/perl.md:56-67` says the task-tree enumerators "are" `list_task_dirs` and `list_md_files`. It names `CWF::Validate::Workflow`'s `/^\d/` walker as a site that "should stay hand-rolled". After this change Workflow's subtask walk goes through a third, shared enumerator.
   - `.cwf/lib/CWF/TaskPath.pm:101-102` says "These two functions are the module's only enumerators".
   - `TaskPath.pm:139-142` calls `_list_dir` "the shared body of both enumerators".
   - `TaskPath.pm:136` says the prefix is "Exported for the two callers outside this module". There are already three: Consistency, PhaseSetHistory and cwf-manage. Workflow would be a fourth.
   - `.cwf/lib/CWF/Validate/Workflow.pm:53-55` justifies the top-level-only unrecorded count with "this pass walks top-level directories". That will read as false once `validate()` recurses.

   The Constraints section updates only `Workflow.pm:5-6`. **Fix:** add these to the Constraints. perl.md should name `walk_task_tree` as the enumerator for "which directories below here", and say that Workflow's `/^\d/` rule is now supplied as its `select` rather than kept as a hand-rolled walk.

2. **The walker's node uses a key this module already names differently.** D2 defines each node as `{ path, rel, num, files }`. Every task hashref `CWF::TaskPath` returns uses `full_path` for the same thing: `resolve_num`'s documented return at `TaskPath.pm:243`, `enumerate_tasks` at `:407`, and through `resolve` the results of `find_children` and `find_descendants`. Those are the follow-up's migration targets. A `path` key means each migration must translate the key or carry two names for one field. **Fix:** name the key `full_path`.

3. **Nit: `select` is called with fewer arguments than `_list_dir`'s callback.** The walker is "built on `_list_dir`", which calls its selector as `$select->($entry, "$dir/$entry")` (`TaskPath.pm:145-146,166`). D2 specifies `select->($name)`. Passing both arguments would keep the two callback contracts the same and cost the callers nothing.

Everything else fits the codebase. The Constraints follow `hash-updates.md` for the two hash-tracked modules. The Technology Stack is core-only, per perl.md. The tests sit beside the existing `list_task_dirs` tests in `t/taskpath.t` and in `t/validate-workflow.t`. The `cwf-manage:655` comment does stay true, because Workflow traps its own walker errors.

```cwf-review
state: findings
summary: shared walker reuses existing primitives well, but the plan leaves perl.md's enumeration rule and TaskPath/Workflow comments naming only two enumerators and a top-level-only Workflow pass stale, and names the node key 'path' where every TaskPath hashref uses 'full_path'
```