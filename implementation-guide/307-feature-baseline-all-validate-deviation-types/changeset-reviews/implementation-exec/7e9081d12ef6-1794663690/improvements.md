<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 307
     Window start: 7e9081d12ef6b50fc6cca0f1f95374b5af9e1f61   Run key: 7e9081d12ef6-1794663690
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — one `my @entries` list, stored at the start and to restore.

## Improvements review: implementation-exec, Task 307 (round 3)

I checked the round-2 fix delta against the previous round's improvements report and the code it touches: `CWF::Common`, `CWF::Versioning`, `CWF::Validate::Config`, `CWF::Validate::SectionRefs`, `CWF::PhaseBaseline`, the `_validate_tree` traps in `cwf-manage`, and `t/phase-baseline.t`.

All three round-2 improvements findings are applied:
- `sources()` no longer takes `git_root`, and neither its comment nor its callers mention it.
- `rethrow_if_broken` lives only inside `$pb_stderr`. The three trap sites call through it, and the only other rethrow in `cwf-manage` (line 1158) is outside the baseline traps.
- `$APPROVALS_FILE` is now `my`.

`config_rel()` has a distinct name and states how it differs from `CWF::Versioning::config_path` (absolute, and needs a git root). That is reasonable, since `PhaseBaseline` has no root to pass.

The new `_escape` in `SectionRefs.pm` is not a duplicate. The repo already has lexical normalisers: `CWF::PlanningGuard` around line 195 and `cwf-check-tree-symlinks` line 64. But PlanningGuard silently drops a `..` at the root, and neither checks a symlink at each component. Those two things are exactly what `_escape` exists to report. It reuses `_link_contained`, which reuses `CWF::Common::path_contained`. The leaf `-l` check in `_resolve` (line 311) now partly overlaps `_escape`. It still covers the physical `..` reading, though, and it is existing code, so I am not raising it.

One small cut remains, in the new test code.

## Findings

1. **`t/phase-baseline.t` repeats the subtest's five-entry store literal word for word just to restore it (R2, R3).** The new approval-entry assertions (lines 292–299) overwrite the store. Lines 300–305 then rebuild it with a copy of the five-entry literal from lines 274–278. Put the entries in one `my @entries` at the top of the subtest and call `store($repo, @entries)` both times. Or move the two approval assertions into their own subtest built on `world()`, so nothing needs restoring. Either way, one copy disappears and the two cannot drift apart.

```cwf-review
state: findings
findings: 1
summary: round-2 cleanups are all in; one small cut left: a phase-baseline test re-types its five-entry store literal to restore it after the new approval assertions, where one shared list or a separate subtest would do
```