<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 289.2
     Plan revision: 3df530945a040f4e464c9dafa5f36d0a487bedcc   Run key: 3df530945a04-1790806413
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 enumerate_tasks_ex: applied — dropped for the parent D7 callback.
- 2 resolve_num bypasses the builder: applied — resolve_num returns _task_record after its walk; find_descendants added to the builder's users.
- 3 duplicate containment check: applied — Call 1 replaces Check 3; check_realpath_contained runs once, inside _verify_target.

---

I checked the 289.2 design plan against the alignment set, the parent's c- D3 to D7 and d- 289.2 bullets, and the current `TaskPath.pm`, `delete`, `TaskLayout.pm` and `t/phase-set-consumers.t`. The predecessor report's marker names misalignment. Both of its findings were applied: local FR numbering is decoupled from the parent's, and `diag_path` is now named and made public.

**Aligned**
- `BrokenTree` follows the `TaskState::Refusal` model.
- `tree:broken` fits `PlanningGuard`'s `class:detail` tokens.
- The trap reuses the `$UNREADABLE_PREFIX` rethrow discipline.
- The `delete_blockers` test seam uses the existing `PERL5OPT -M` shim idiom, confirmed at `t/phase-set-consumers.t:22-28,76`.
- These all exist as the plan claims: `clamp_status_value` (`TaskLayout.pm:116`), `check_realpath_contained` (`delete:124`) and `die_partial` (`delete:57`).
- `rethrow_if_broken` has six or more call sites, so it passes the Rule of Three.

**Findings**

1. **S8 adds a second API for something parent D7 already decided (Parallel implementation, `dead-code-audit.md`).**
   - **What is wrong:** D7 gives `enumerate_tasks` an optional `on_unreadable => CODE`. S8 adds a new export, `enumerate_tasks_ex`, that returns `(\@tasks, \@skipped)`. S8's prose says only `_ex` returns the skipped list, but the plan's Interface block gives `_ex` the `on_unreadable` option as well. The result is two channels for the same fact, plus an extra export whose only caller is `resolve_any`.
   - It also contradicts the plan's own claim that it changes no parent decision: D7's interface is `enumerate_tasks($base?, on_unreadable => CODE?)` (parent c- line 364).
   - **What to do:** drop `enumerate_tasks_ex`. Have `resolve_any` call `enumerate_tasks($base_dir, on_unreadable => sub { $skipped = 1 })`. This matches `walk_task_tree`'s callback convention, and `PhaseSetHistory` already consumes it.

2. **S9's record builder leaves `resolve_num` with its own copy of the same record.**
   - **What is wrong:** `_task_record($full)` "gives today's `resolve_num` shape" and is used by `find_children`, `find_siblings` and the enumeration. But `resolve_num` still builds that same hash inline (`TaskPath.pm:397-418`). S9 changes only its regex, to use `parse_dirname`. That leaves two builders for one shape, which is the drift class the builder exists to prevent.
   - S9 also leaves out `find_descendants`, which parent D7 and d- (line 80) route through the builder.
   - **What to do:** have `resolve_num` return `_task_record($current_dir)` after its walk. Add `find_descendants` to S9's list of builder users, or say why it is excluded.

3. **Minor: S6 duplicates `delete`'s Check 3 without saying which copy goes.**
   - **What is wrong:** `_verify_target` call 1 runs `check_realpath_contained`. Check 3 (`delete:134-137`) already runs it before step A, so after S6 the same check runs twice on the same path before any change is made.
   - **What to do:** say whether Check 3 is deleted in favour of call 1, or kept, and why. S6 already does this for Check 5.

**Degradation**
- The alignment set shows `defects: 1`: the `central-template-pool` applies-when is truncated. It does not bear on this plan, which touches no templates or phase sets.
- Only 2 of the 5 cited source histories were supplied. I did not read them, because none of the findings depends on history.

```cwf-review
state: findings
summary: adds a new enumerate_tasks_ex export duplicating the parent-decided optional on_unreadable callback, and a shared task-record builder that resolve_num still bypasses with its own inline copy of the same hash
```