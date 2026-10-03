<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 291
     Plan revision: 55c3c80ffe6204082b9485080d2a3b591066e171   Run key: 55c3c80ffe62-1790980924
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 D7 vs FR9: applied as a recorded refinement. A separate row is smaller than widening row 8.
- 2 reuse _hook_code + @SCAN_ROOTS: applied (D5).
- 3 $REV_RE: applied (D5).
- 4 field reader; root lookup: applied, the reader for the sign-off. Show-toplevel is kept deliberately (the file's own worktree is measured) and is stated in D6.
- 5 cwf- prefix: applied. The helper is cwf-net-sloc.
- 6 exclude asymmetry: surfaced to the owner as OD3′, recommended drop.
- 7 stop threshold: applied. b-NFR3 governs and the steps are reordered.

I reviewed the implementation plan for task 291 against the alignment set and the dead-code plan-time heuristics. I checked its claims against the current code in `CWF::TaskPath`, `CWF::Common`, `CWF::TaskState`, `CWF::TaskStack`, `CWF::Validate::PerlConventions` and `task-workflow.d/delete`.

The alignment set reports one defect: the `applies-when` for central-template-pool is truncated. That entry does not apply to this plan. The source-history artefacts were not needed, because I read the cited sources directly. None of the 10 paths left out by the cap was one my assessment depended on.

Parts that line up with existing code:
- D1 matches the current `_list_dir`/`read_task_level` structure. With `delete_blockers` gone, `_list_dir`'s only caller is indeed `read_task_level`.
- D2's porcelain `-z` parse with `GIT_OPTIONAL_LOCKS` follows the existing pattern in `CWF::TaskStack::_warn_dirty`.
- `diag_path` and `die_partial` are reused.
- Not reusing `WarningBaseline` is justified in the plan.

Findings:

1. **D7 contradicts FR9.** FR9 says PerlConventions row 8 (`task_tree_listing`) "is extended rather than duplicated". D7 adds a separate row, `task_tree_second_listing`, and leaves row 8 unchanged. Either extend row 8 (for example, a second pattern scoped to `.cwf/lib/CWF/TaskPath.pm`), or record this as an explicit refinement of b-FR9, the way D3 and D5 record theirs. (`docs/conventions/perl.md`; `.cwf/lib/CWF/Validate/PerlConventions.pm`, line 351.)

2. **D5 does not say what `sloc` counts.** The plan writes "Σ sloc(…)" but never says which lines count or which files are production code. `ls-tree -r` and `ls-files --others` as written cover the whole repository, including `t/`, `docs/` and task files. PerlConventions already has both parts:
   - `_strip_pod_and_comments` for removing POD and comments (D7 relies on it already);
   - `@SCAN_ROOTS` for production paths.
   State that `net_sloc` uses both, i.e. it counts non-blank lines left after stripping, in files under `@SCAN_ROOTS`. Otherwise FR10's "production SLOC" gets defined twice.

3. **D5's SHA check duplicates existing code.** The plan's `\A[0-9a-f]{40}\z` is already exported from `CWF::Common` as `$REV_RE` (Common.pm, line 759). `baseline_get` also already refuses anything that is not 40 hex characters, and the CLI gets its SHA from there. Use `$REV_RE` rather than a third copy of the pattern.

4. **D6 parses the sign-off with a new regex and finds the root differently from the rest of `TaskState`.**
   - **Sign-off:** "one regex" skips the module's own field readers. `baseline_get` and `anchor_get` both go through `task_reference_locate` and `find_field_line_lines` (TaskState.pm, lines 717–731), which handle the cut-short Task Reference case. Read the sign-off line the same way.
   - **Root:** the root comes from `capture_git … rev-parse --show-toplevel`. Elsewhere `TaskState` uses `CWF::Common::find_git_root` (line 2506). If the file-relative, worktree-local root is intentional, say so in D6. Otherwise reuse `find_git_root`.

5. **The new helper's name breaks the naming rule.** `docs/conventions/design-alignment.md` §2 requires a `cwf-` prefix on every CwF-owned helper script, so `net-sloc` should be `cwf-net-sloc`. Several existing helpers (`alignment-resolve`, `plan-round-resolve`, `review-report-preserve`) also lack the prefix. The plan should say which precedent it follows rather than inherit the gap silently. The plan also does not mention the convention's checklist for adding a named artefact.

6. **The `exclude` option has no user and only half works.** `read_task_level` now drops `$DEFAULT_EXCLUDE` names itself. So passing a non-default `exclude` to `walk_task_tree` can never let a dot-named directory back in: it can only narrow further, never widen. Together with OD3's "no current caller", that is a setting nobody reads and one that would not behave as named if someone did (dead-code heuristic "config knob with no operator"). The owner named it, so I am not proposing to remove it. Surface the asymmetry to the owner, or apply the default in only one layer.

7. **The NFR3 stop rule differs from the requirement.** b-requirements says the plan targets −40 or lower and stops to ask the owner "if implementation's running net goes above −40". The plan stops instead when the running net exceeds the expected column by more than 10. Its expected running net stays above −40 until step 3, so under the requirement as written, step 1 (+25) already triggers a stop. Either restate the threshold as a requirement change for the owner to approve, or reorder the steps so the deletions in step 3 come first.

```cwf-review
state: findings
summary: adds a second lint row where requirements say extend the existing row; the SLOC count defines its own comment stripping, file scope and SHA regex instead of reusing PerlConventions and Common; the sign-off line is parsed with a new regex instead of TaskState's field readers; the new helper lacks the cwf- prefix; the exclude option cannot re-admit dot directories; the stop threshold differs from the stated -40 rule
```