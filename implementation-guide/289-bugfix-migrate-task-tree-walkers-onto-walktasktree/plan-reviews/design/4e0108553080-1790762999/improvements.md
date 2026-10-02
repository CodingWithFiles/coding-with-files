<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: design   Task: 289
     Plan revision: 4e0108553080a5c064c2b7596f121a3b07cf0a54   Run key: 4e0108553080-1790762999
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 opendir allowlist wrong channel: applied — D11 is call-shaped on `list_task_dirs(`/`list_md_files(`/`read_task_level(` outside `TaskPath.pm`; residuals stated.
- 2 walk_root duplicates find_base_dir: applied — `find_base_dir` resolves the root itself; no new function (D4).
- 3 delete Workflow's top-level loop: applied — D9, depth 1 from the same walk.

**Inputs.** I read the plan file, `a-task-plan.md` and `b-requirements-plan.md` in full. I also read the prior requirements-phase improvements report in full; its marker names the improvements lens. All four of its findings were applied in `b-` (v2.0 kept by owner decision, NFR4/NFR5 cut down, no numeric timing gate, the process bullet moved to Constraints), and none carries over into this design. This is the first round on this file, so there was no prior round and no change record. I did not read the two source-history artefacts (`design.md`, `decimal-hierarchical-numbering.md`) because none of my findings depends on their history. The six refused citations (#2–#5, #7, #8) did not block anything: I read the code I needed directly (`TaskPath.pm`, `Validate/Workflow.pm`, `Validate/PerlConventions.pm`, the aggregators, `Consistency.pm`).

**Overall.** The design reuses the Task 288 walker and does not add a new mechanism. D9 deletes code rather than adding a shared builder. D3 makes the existing `_read_level` public instead of writing a second classifier. D1, D5–D7 and D10 look about as small as their requirements allow. I have two findings with named alternatives, and a smaller third.

1. **D11: an `opendir` allowlist guards the wrong channel and needs about 21 entries (R3, R1).**
   - **Where:** D11, and the `PerlConventions` part of 289.3.
   - **What I found:** `opendir` appears in 22 files under `.cwf/`. Most have nothing to do with the task tree: `Validate/Agents.pm`, `Validate/Hooks.pm`, `SecurityReview.pm`, `GitHooks.pm`, `ActiveHours.pm`, `ArtefactHelpers.pm`, `DirWalk.pm`, `Validate/Templates.pm`, and others. Each would need an allowlist entry with a reason. That list is long, sits away from the code it describes, and costs every future unrelated `opendir` user a source edit.
   - **Why it misses:** the hand-rolled recursive walkers this task retires do not recurse through `opendir`. They recurse by calling `list_task_dirs`:
     - `status-aggregator-v2.1:380/450` and `-v2.0:237/292` (`build_tree`);
     - `Consistency.pm:95` (`_collect_nodes`).

     A copy of either pattern would pass D11 untouched.
   - **Alternative:** make the new `@SOURCE_RULES` row call-shaped on `list_task_dirs(` outside `TaskPath.pm`, with an allowlist of the one-level callers D6 already names: `SubtaskGate.pm` and `task-workflow.d/delete`. I confirmed that today the only callers outside `TaskPath.pm` are Consistency and the two aggregators, all of which are being migrated. That makes about 3 entries instead of about 21. The row would sit alongside Row 6 (`glob_enumeration`), which already steers authors to `list_task_dirs` and `walk_task_tree`.
   - **Trade-off:** a fresh recursion written directly on `opendir` would not be caught. D11 has the same hole in practice, though: any of its ~21 allowlisted files could grow a recursive walker unnoticed. If the owner wants `opendir` covered as well, limit it to files that also call `find_base_dir` or name `implementation-guide`, not every file.

2. **D4: `walk_root()` adds a second root function when `find_base_dir` could resolve the link itself (R3, R1).**
   - **Where:** D4, the Data Flow section, and the Interface Design section.
   - **What I found:**
     - `find_base_dir` (`TaskPath.pm:38-57`) already returns `abs_path` on its fallback path (`:53`). Only its git-root branch (`:48`) returns an unresolved path.
     - `--show-toplevel` (`Common.pm:99`) already gives the real path of the checkout. So the only case where `walk_root()` differs from `find_base_dir()` is a symlinked `implementation-guide/`, which is exactly the case D4 targets.
   - **Why it matters:** with two functions, identity (`resolve_num`, which defaults to `find_base_dir`) and containment (`enumerate_tasks` walking from `walk_root()`) build `full_path` strings under two different roots when the root is a symlink. `resolve_any` mixes both: it calls `enumerate_tasks` at `:576` and then `resolve_num` at `:617`. That is the D1 "two answers to one question" problem again, this time at the root. It also leaves `enumerate_tasks($base?)` unclear about which root wins when a base is passed in.
   - **Alternative:** resolve the link once, in `find_base_dir`'s git-root branch: `abs_path` plus the existing-target `stat` check that `Workflow.pm:126-131` already does. Then `Workflow` calls `find_base_dir` (or a shared `_resolved_ig($git_root)`), and `walk_root` is never added.
   - **Trade-off:** users with a symlinked root would see printed paths under the link target instead of the link. That is a display change for them only. A healthy tree is byte-identical, so FR9 holds. In return there is one root, one path space and one fewer public function.

3. **Minor, for 289.3's own design: `Validate::Workflow`'s top-level `opendir` loop can be deleted rather than kept as a "deliberate one-level lister".**
   - **Where:** the D2 exception list and the D11 allowlist.
   - **What I found:** `Workflow.pm:92-110` hand-lists depth 1, including a symlink-following `-d`/`-f`. It then calls `_walk_subtasks` (`:118-154`), which walks the whole tree with the same `/^\d/` selector and skips depth 1 at `:148`.
   - **Alternative:** handle depth-1 nodes from that same walk, together with `_collect_off_set` and `%SCAN` bookkeeping for those nodes. That closes the symlink gap `b-` assigns to 289.3 without a separate lister, and removes one grammar exception and one allowlist entry.
   - **Trade-off:** the unreadable-root and `%SCAN{listed}` handling has to move into the walk's error branch. That is small, but 289.3 should confirm the `validate --verbose` output stays byte-identical (AC10).

Everything else I weighed (the optional `on_unreadable` in D7, the `next_task_num` divergence in D5, re-sorting in the aggregators in D8, and `delete` combining `read_task_level` with the walk in D6) is already the smaller option, given NFR3's rule that all recursion goes through `walk_task_tree`.

```cwf-review
state: findings
summary: the proposed opendir allowlist would need about 21 unrelated files yet misses the list_task_dirs recursion the migrated walkers actually use (guard list_task_dirs callers instead), and a new walk_root duplicates find_base_dir, splitting task paths across two roots under a symlinked tree
```