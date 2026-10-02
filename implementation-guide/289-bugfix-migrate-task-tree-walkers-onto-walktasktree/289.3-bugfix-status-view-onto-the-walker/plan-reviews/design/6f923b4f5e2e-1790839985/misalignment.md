<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 289.3
     Plan revision: 6f923b4f5e2e3f262d494fa19dc9ea7618632061   Run key: 6f923b4f5e2e-1790839985
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 display depth as a new segment count where get_depth exists: applied — S2 uses get_depth($num) minus the scope top's depth (the resolved record's depth, or 1).

Misalignment review of the 289.3 c-design-plan.md (design)

**What I checked**
- **Prior lens report:** the marker names misalignment, plan type requirements. Both of its findings were applied in this design.
  - S1 now reuses `_task_walk` and `version_compare` and deletes both `natural_cmp`s.
  - S3 takes its wording from `_warn_skipped` and does not use validate's "NOT validated" text.
- **Symbols the plan names:** I confirmed each one exists and behaves as described:
  - In `.cwf/lib/CWF/TaskPath.pm`: `_task_walk`/`_version_preorder` (L780-797), the node shape of `walk_task_tree` (L302-308, which includes `num`, `files` and `links`), `_warn_skipped` (L766), `$UNREADABLE_PREFIX`, `rethrow_if_broken` and `diag_path`. `version_compare` (L1594) does the same comparison as `natural_cmp` in `status-aggregator-v2.1:297` and `-v2.0:184`.
  - The `clamp_*` functions in `TaskLayout.pm`.
  - The `(unprintable task path)` marker, used in `PhaseSetHistory.pm`, `cwf-manage` and `Validate/Workflow.pm`.
  - `EX_UNREADABLE => 3` in `record-phase-sets:44`.
  - The `-f` checks in `WorkflowFiles::list` (L569/572).
- **Alignment set:** I checked the entries whose applies-when is met here: `hash-updates.md` (the Constraints section names all four hashed files), `docs/conventions/perl.md`, `decimal-hierarchical-numbering.md` and the glossary. None is violated. The set reports `defects: 1`: the applies-when of `central-template-pool` was truncated. It does not apply, because this design touches no templates or phase sets.
- **dead-code-audit:** the design deletes `build_tree` and both `natural_cmp`s, rather than leaving them orphaned once the walker replaces them.
- **Plan source history:** I read the `design.md` record whole and the head of the `t/taskpath.t` record. Neither bears on this lens. I did not read the 47 KB `workflow-steps.md` record, because nothing in this lens depends on it.

**Findings**

1. **S2 adds its own "segment count" for display depth, where `get_depth` already exists.**
   - Where: S2, "Display depth"; Data Flow step 3.
   - What is wrong: `CWF::TaskPath::get_depth($num)` (`TaskPath.pm:1071`, exported) already gives a task's nesting level. The resolved record already carries `depth`, and today's aggregator uses it (`status-aggregator-v2.1:481`).
   - What to do: define display depth as `get_depth($node->{num})` minus the scope top's depth (`$result->{depth}` with a task-id, 1 without one). Name `get_depth` in S2, and do not count `rel` segments as a second definition of the same quantity. This is minor (R3).

Everything else is aligned:
- S1 makes the existing walk public and does not add a new one.
- S3 puts the sentence in one place (`skipped_subtree_text`) and reuses the exit-3 code and the clamp marker.
- S4 reuses `rethrow_if_broken` and the exit 1 that the absent-root case already uses.
- S5 reuses the existing clamps.
- S6 follows the lstat classification that `walk_task_tree`, `list_md_files` and v2.1's `TaskLayout::compare` already use.

```cwf-review
state: findings
summary: status display depth is specified as a new path-segment count although TaskPath's exported get_depth and the resolved record's depth already supply it; otherwise reuse of the walk, wording, clamps and exit codes is aligned
```