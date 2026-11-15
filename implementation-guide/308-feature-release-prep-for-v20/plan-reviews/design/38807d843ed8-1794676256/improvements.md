<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 308
     Window start: 38807d843ed80f9e29860fca26554f3d96a5a195   Run key: 38807d843ed8-1794676256
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — unsupported_layout honours the existing $TRAP_BROKEN_TREE; no new variable, no hook edits, no lint extension.
- improvements-2: applied — trap_unsupported_layout dropped; sweeps test {format}; the parent lookup no longer raises (find_* don't).

**Prior context.** I read all of `a-task-plan.md` and `b-requirements-plan.md`. I also read all of the previous-phase improvements report (`plan-reviews/requirements/3e5e05a814db-1794674888/improvements.md`) and the previous round on this file (`plan-reviews/design/c4a031dcdca7-1794675883/improvements.md`). The marker in both names the improvements lens.

Both of last round's findings are applied in the current file:
- `CWF::VersionRouter` and `t/versionrouter.t` are on the removal list, and the dispatchers exec `-v2.1` directly.
- `get_workflow_files` and `%KEEPS_ROUNDS{'2.0'}` are now under **Kept**, with reasons.

The changeset contains only `c-design-plan.md`, so there were no other paths to check against FR4(a–e). I did not read the four plan-source histories. Instead I checked the plan's new claims against the code at HEAD: `TaskPath.pm` (lines 462–518, 1116–1202), `Validate/PerlConventions.pm` (lines 567–572), `cwf-manage` (lines 874–890), and a `git grep` of the files that set `$TRAP_BROKEN_TREE`. None of the 21 paths that were not supplied was needed.

D2, D3, D6 and the removal list are already minimal. The new choke-point refusal in D4 is the right shape: it replaces about 18 opt-in call sites with one. The two findings below are about the trap machinery that D4 adds around it.

## Findings

1. **Honour the existing `$TRAP_BROKEN_TREE` instead of adding a second trap line to every hook (R3)**
   - **Where:** D4, the trap bullets and the Trade-offs line; D5, the hook tier's first bullet; Component Overview, the `PerlConventions` entry; Constraints, "every hook (second trap line)"; Interface Design, `$TRAP_UNSUPPORTED_LAYOUT`.
   - **What's wrong:** 13 hooks under `.cwf/scripts/hooks/` plus the `post-checkout` githook set `$TRAP_BROKEN_TREE`. `PerlConventions` enforces this as one fixed line, and its stated purpose is that "a hook keeps its own exit code … whatever it happens to reach today". That is exactly D4's reason for the new variable. As designed, the plan edits and re-hashes about 14 hook files, extends the lint rule and its test, and adds a variable. D5 also says the other trap-setting hooks resolve no task, so for them the second line guards nothing today.
   - **What to do:** have `unsupported_layout` die with the object when `$TRAP_BROKEN_TREE` is set, and exit 66 otherwise. Drop `$TRAP_UNSUPPORTED_LAYOUT`, the second hook line and the lint extension. FR3's exclusion still holds, because broken-tree code tests by class (`is_broken_tree`), not by trap.
   - **Trade-off:** the variable's name then covers two refusals, which costs some R2. A comment at the declaration and the glossary entry pay that back. A future caller that needs to trap one refusal but not the other can add the second variable at that point. No caller in the design needs it today:
     - `cwf-manage validate` (line 880) sets the trap, but it is a sweep, and D4 says tree walks do not raise.
     - The hooks want both refusals trapped.

2. **The sweep-tier trap and `trap_unsupported_layout()` are not needed (R3)**
   - **Where:** D4, "`trap_unsupported_layout(sub { … })` for sweeps" and "Sweeps must trap it per task"; D5, sweep tier, first bullet; Interface Design.
   - **What's wrong:** D4 also says the tree walks the sweeps use do not raise. So a sweep never sees the object. It reads `{format} eq '2.0'` from the record, which is what D5's `Validate::Workflow` bullet already describes. The only remaining trapped caller is `context-inheritance-v2.1`'s parent lookup. Also, the module has no `trap_*` wrapper for its other refusal: callers write `local $CWF::TaskPath::TRAP_BROKEN_TREE = 1; eval {…}` (`cwf-manage`, line 880).
   - **What to do:**
     - Delete the sweep-tier trap bullet and the "Sweeps must trap it" trade-off.
     - Have each sweep test `{format}`.
     - Drop `trap_unsupported_layout` and use the existing `local` + `eval` idiom in the parent lookup.
   - **Trade-off:** none found. One function and one double-guarded path go away, and nothing is left uncovered.

```cwf-review
state: findings
findings: 2
summary: the v2.0 refusal adds a second trap variable to every hook and a sweep-trap wrapper, but the existing broken-tree trap already marks every hook and the sweeps never reach the raising path, so both can go
```