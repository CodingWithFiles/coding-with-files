<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 289
     Plan revision: 75c186a579a5c8f1f2d51e00d8b96979a5d0a814   Run key: 75c186a579a5-1790778360
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 ambiguity branch: applied — kept, shared-slug test.
- 2 trap list wrong; inference eval swallows the object: applied — every hook traps; catch-all evals on trapped paths rethrow BrokenTree (TaskContextInference named); per-hook test.
- 3 step-E exit 65: applied — trapped, `die_partial`.
- 4 root recognition undefined: applied — by basename alone; `undef`/`''` normalised in `check_task_level`; non-default base test.
- 5 fallback branch: applied — same resolver.

I reviewed the design plan at `/home/matt/repo/coding-with-files/implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/c-design-plan.md` for robustness and found five problems. The first could make a slug lookup pick the wrong task, and `delete` looks tasks up that way.

**What I read.** The marker on each earlier report names robustness. Last round's seven findings are handled in this revision. The dangling root, the supplied base and the unreadable ENOENT return are all in D4 and D5. D6 now does the pre-cleanup check, uses `die_partial`, handles a vanished target and states the residual window. D10 states the single reporter. D12 records the residuals. The by-number filter is no longer needed, because the new rule that a tree whose numbers and positions disagree is broken (FR3) rules out those trees. From the requirements round, the hooks carve-out and the `_verify_target` test hook for swapping the target are both in. I checked the code in `TaskPath.pm`, `task-workflow.d/delete`, `TaskContextInference.pm`, `ReportPreserve.pm`, `TaskStack.pm`, and every hook under `.cwf/scripts/hooks/` plus the post-checkout part. I did not read the two source-history files I was given, and none of these findings needed them or the three that were refused.

1. **D7 deletes `resolve_any`'s ambiguity branch as "unreachable", but it is still reached (wrong-task risk).** The branch fires whenever an identifier matches more than one directory, not only when two directories share a number. A slug matches several tasks in this repository today: `178-discovery-…` and `179-feature-integrate-claude-code-sandboxing-into-cwf`, and `189-chore-…` and `232-chore-sync-docs-and-readme-with-current-cwf-state`. Without the branch, a slug lookup either picks one of them arbitrarily or reports "no match". `delete` resolves through `resolve_arg` → `resolve_any`, so an arbitrary pick could delete the wrong task.
   - **Fix:** keep the branch. Delete only the duplicate-number wording in its comment (`TaskPath.pm:579-581`). Add a test that a shared slug still returns "ambiguous".

2. **D3's list of hooks that trap is wrong, and the write guard's fixed reason can never be produced.**
   - `userpromptsubmit-context-inject` uses only `CWF::Common`, and `stop-stale-status-detector` only calls `status_get`. Neither reaches a walk.
   - Three places that do reach one are not listed:
     - Both changeset-review-capture hooks reach it through `ReportPreserve.pm:115` (`resolve_num`). Their stated posture is fail-open with exit 0, so today an untrapped broken tree would make them exit 65.
     - The post-checkout part reaches it through `TaskStack` → `resolve_any`. Exit 65 skips its eval and its own failure message.
   - The write guard does trap, but `TaskContextInference.pm:46` wraps everything in a catch-all eval and turns any exception into `confidence => 'error'`. The `BrokenTree` object never reaches the guard, so it denies with the ordinary error token, not `broken-task-tree`. It still fails closed, but the reason the requirement asks for is lost.
   - **Fix:** build the trapping set from what each hook actually reaches. Require every catch-all eval on a trapped path to rethrow `isa CWF::TaskPath::BrokenTree`, naming `TaskContextInference`'s eval. Add a test for each hook.

3. **At step E, a broken tree in `delete` skips `die_partial`.** `_verify_target` runs a walk, and by default `broken_tree` calls `exit 65` from inside it. The branches have already been deleted by then (steps C and D). The user gets exit 65 and the banner, but not `die_partial`'s exit 2 and "rerun to complete cleanup". That contradicts D6 step 2's "a failure here goes through `die_partial`". More generally, D3's "no caller can carry on" also means no caller can report a half-finished side effect.
   - **Fix:** trap at step E and send a `BrokenTree` to `die_partial`. State in D3 that a command which changes anything must finish all its walks before its first side effect, or trap every walk after it.

4. **The design does not say how the check decides a directory is the task root (D2/D4).** `list_task_dirs` takes its parent number from the directory's basename, "or `''` for the task root". It never says how the root is recognised. Comparing against `find_base_dir()` would break two kinds of caller:
   - callers that pass another base, such as `ReportPreserve`'s `"$root/<directory-structure.base-path>"`;
   - test fixtures that use temporary directories.

   Separately, `get_parent` returns `undef` for a top-level number, not `''` (`TaskPath.pm:806`).
   - **Fix:** decide by the basename alone:
     - not task-shaped: treat it as the root, with parent `''`;
     - task-shaped but failing the strict name rule: a breach;
     - passing the strict rule: use its number as the parent.

     Normalise `undef` and `''` in one place, and test a non-default base-path.

5. **D5 fixes only the git-root branch of `find_base_dir`.** The fallback that tries relative paths still uses `-d` (`TaskPath.pm:52-53`). A dangling or unreadable relative root therefore still looks like "not a CwF repo".
   - **Fix:** send the fallback through the same private resolver.

```cwf-review
state: findings
summary: design deletes resolve_any's ambiguity branch as unreachable, but shared slugs (178/179, 189/232) still hit it, so a slug lookup, including delete's, could pick the wrong task; the list of trapping hooks is wrong and inference's catch-all eval swallows the broken-tree object; delete's final re-check exits 65 and skips its partial-cleanup path; how the check recognises the task root is undefined
```