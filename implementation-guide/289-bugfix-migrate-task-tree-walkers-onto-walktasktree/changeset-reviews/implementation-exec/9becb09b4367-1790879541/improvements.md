<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 289
     Review anchor: 9becb09b43674d56f55aa42e723e07d158e657e7   Run key: 9becb09b4367-1790879541
     Over cap: yes
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

I reviewed chunk a (the TaskPath walker core, its direct consumers, the hooks, the githook part and the docs) against the existing helpers in `.cwf/lib/CWF/` and the scripts.

Overall the chunk reuses more than it adds. It replaces SubtaskGate's private `_clamp_status` with `TaskLayout::clamp_status_value`. It makes the private `_diag_path` public as `diag_path`, and that drifted private copy no longer exists anywhere in `.cwf/`. It cuts the hand-written resolution code in `find_children`, `find_siblings`, `find_descendants`, `enumerate_tasks`, `resolve_any` and `task_type_of` down to one record builder (`_task_record`) and one walk (`_task_walk`). And it moves the number rule onto one regex, `$TASK_NUM_RE`. `reroot` has no existing equivalent: `CWF::Common::path_contained` answers a yes/no question, not a re-rooted path. The trap line repeated in each hook is a design-level choice, enforced by a required-presence rule, so I have not flagged it.

Findings (advisory, R3):

1. **PhaseSetHistory re-implements a helper this same changeset adds.** In `/home/matt/repo/coding-with-files/.cwf/lib/CWF/PhaseSetHistory.pm:540`, the new `violations` branch computes `clamp_task_path($r->{dir}) // '(unprintable task path)'` by hand. `CWF::TaskLayout::report_label` (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskLayout.pm:131`) is the new helper for exactly that label, and `Validate::Workflow` and `Validate::Consistency` already use it. Calling `report_label($r->{dir})` would also bring in the task-number suffix, which keeps two hidden unreadable-subtree violations apart. As written they would print identically. The comment on `report_label` ("both task-tree validators") also needs updating, since PhaseSetHistory is a third.

2. **Every unreadable-directory error check now needs two lines, in a fixed order.** The pair `rethrow_if_broken($err); die $err unless index($err, $UNREADABLE_PREFIX) >= 0;` now appears at about 13 sites:
   - In this chunk: `TaskPath.pm` lines 406–407 (`_descend`), 473–474 (`delete_blockers`), 680–681 (`resolve_num`) and 721–722 (`_task_record`).
   - Elsewhere: `Backlog.pm:862`, `Validate/Workflow.pm:138`, `Validate/Consistency.pm:102`, `TaskContextInference.pm:525`, `cwf-checkpoint-commit:305`, `record-phase-sets:80`, and `StatusAggregator/Core.pm:179`.

   The order matters: the `resolve_num` comment notes that a broken-tree banner can contain the prefix. So each site must get both lines right on its own. One TaskPath helper beside `rethrow_if_broken` could do both: pass a broken tree on, return true for the unreadable prefix, and re-die anything else. That states the order once. The inconsistency it would prevent is already present: the second eval in `delete_blockers` (`TaskPath.pm:487`) has only the bare `die unless index` line. That is safe today only because `_list_dir` never runs the tree check.

3. **`delete_blockers` reads each directory more than once** (minor). After `walk_task_tree($dir, …)` has read the start level, it calls `read_task_level($dir)` again just to get that level's links. It then re-lists every level through `_list_dir(..., dotfiles => 1)` to find dot entries. If `walk_task_tree` handed back the start level's links, or `read_task_level` could optionally keep dot-named entries, the extra start read and the extra listing per level would go. This is a cost, not a correctness problem, so it is the lowest priority of the three.

```cwf-review
state: findings
summary: a new PhaseSetHistory violation label hand-copies the report_label helper this changeset adds; the two-line broken-tree rethrow plus unreadable-prefix check is repeated at about 13 sites where one helper would fix its order; delete re-reads each directory
```