<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 289.3
     Review anchor: aa61051226d7c16ac1df1c17463b5312488f6268   Run key: aa61051226d7-1790843311
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 mk_task repeats create_task_chain: rejected — mk_task writes v2.0 names, a Template Version header and pinned mtimes. Adding those as options changes the signature of a fixture builder many tests share, which widens this task. The shared builder's per-type list (get_workflow_files) is what mk_task calls, so the roster cannot drift.
- 2 TC-15b skips on the uid: applied — permissions_enforced.

Misalignment review: Task 289.3, implementation-exec.

**Degradation.** The alignment set reports `defects: 1`: the `applies-when` for `.cwf/docs/abstractions/central-template-pool.md` is truncated. I judged that entry on the part that survives. The diff lists phase files with lstat but does not change templates, which files a task type receives, or how a phase set is computed. I treated the entry as not met, but its truncated tail is unchecked. `dropped: 0`.

**Entries whose condition the change meets:**

- `.cwf/docs/conventions/hash-updates.md`: followed. TaskPath.pm, WorkflowFiles.pm and both aggregators are refreshed in `script-hashes.json` in the same change. The recorded permissions (0500 and 0700) are unchanged.
- `docs/conventions/perl.md`: followed. Both new modules declare `use utf8;` and use core modules only. The scripts keep the `#!/usr/bin/env perl` shebang and `use utf8;`.
- `.cwf/docs/abstractions/decimal-hierarchical-numbering.md`: followed. Scope is selected by the number prefix (`$task_num.`), and the display level comes from the exported `get_depth`. The local `natural_cmp` copies are gone in favour of `version_compare`, and the per-level re-sort is now one walk through `enumerate_tasks` plus a flat sort. TaskPath.pm sorts the same way at lines 804, 1274 and 1300. This resolves the misalignment findings raised at the requirements and design reviews.
- `docs/conventions/design-alignment.md`: followed. The removed `build_tree` and `natural_cmp` survive only in CHANGELOG.md and BACKLOG.md, which are exempt. The new export `skipped_subtree_text` is the single source for the wording, and `_warn_skipped` now uses it.

**Reuse checks, no divergence found:**

- **Error handling.** The eval with `rethrow_if_broken`, the `$CWF::TaskPath::UNREADABLE_PREFIX` test and `$PART_UNREADABLE` match the existing callers: Validate/Workflow.pm:144, Validate/Consistency.pm:122, cwf-manage:716 and task-workflow.d/delete:98.
- **Output clamps.** `clamp_name`, `clamp_task_path` and `clamp_status_value`, with the `(withheld)` and `(unprintable task path)` markers, are the same idiom as in cwf-manage, PhaseSetHistory.pm, SubtaskGate.pm and Validate/Workflow.pm.
- **lstat listing.** `WorkflowFiles::list` checks lstat then `-f _`, matching the "PRESENCE IS lstat, NEVER -f" rule at TaskLayout.pm:436–482.
- **Exit code 3.** Defining `EX_UNREADABLE` locally matches record-phase-sets:44. There is no shared exit-code module, and the scripts' code tables differ (code 2 means something different in each), so a shared constant would be wrong.
- **Test shim.** `CWFTestShim::HideDuringWalk` follows the 289.2 pattern (INIT-block wrapper loaded through PERL5OPT) from `t/lib/CWFTestShim/DeleteSwap.pm`.

**Findings (advisory):**

1. **A second task-tree fixture builder.** `mk_task` in `/home/matt/repo/coding-with-files/t/lib/CWFTest/StatusTree.pm` repeats the core of `create_task_chain` in `/home/matt/repo/coding-with-files/t/lib/CWFTest/Fixtures.pm` (lines 292–309): the same element regex, the same "bad element" die, and the same per-type file list taken from `get_workflow_files`. What it adds is v2.0 naming, a Template Version header and pinned mtimes. Those could be options on `create_task_chain`, rather than a second builder whose output can drift from the shared one. Per Fixtures.pm's own header (lines 218–222), a mirrored second copy is exactly what that module removed. The plan-phase misalignment review also asked for the shared `CWFTest::Fixtures` to be used.
2. **Two skip checks for permission tests in one change.** The new `t/taskpath.t` TC-15b skips on `$> == 0`, copying its neighbour TC-15 at line 851. `t/status-aggregator-walker.t` in the same change, and taskpath.t's later subtests (lines 1006 and 1255), use `CWFTest::Fixtures::permissions_enforced`. That function also covers filesystems that do not enforce permission bits, which `$> == 0` misses. Minor.

Neither finding touches production code. The production changes match the project's conventions and reuse its abstractions.

```cwf-review
state: findings
summary: status-view production code reuses the walker, version_compare, get_depth, clamps and the unreadable-error idiom as conventions require; the test-side mk_task duplicates the shared create_task_chain fixture builder instead of extending it, and one new test skips on root uid where its siblings use permissions_enforced
```