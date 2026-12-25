<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 343
     Window start: c41dc7605dfaa77475a61f5c1941e321624143d2   Run key: c41dc7605dfa-1798215753
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; `local` in the `$git` closure and at the top of `changed_paths`, and a test runs the migration from another repository whose status map differs (Correct)

I checked the plan as it stands now against these sources:
- the alignment set, the requirements and the design
- the migration script
- `CWF::Common`, `CWF::IO`, `CWF::TaskState` and `CWF::WorkflowFiles`
- `docs/conventions/perl.md`

I read the code and did not run the migration or its tests. I made one probe with git, in a scratch repository that I have since removed. The two supplied plan-source history files were not read; I read the current script and the relevant part of `perl.md` instead. The design's other claims about git are taken as stated.

**Alignment set:** 18 entries, 0 dropped, 1 defect (a truncated `applies-when` on `central-template-pool`). The plan touches no template, so the defect does not affect the result.

**Previous round:** my one finding (the new exit passes the `eval` in `stopped_elsewhere`) is settled. Step 3 now accepts the exit and says what the comment must say, and Step 5 lists that sub.

**What aligns:**
- `pinned_git`, `status_records`, `paths_differing_from_head`, `write_bytes` and `tree_line` are reused, not copied.
- Clearing `@GIT_LOCATION_VARS` with `delete local` is the idiom of `head_commit`.
- The exception to the `--ignore-submodules=none` rule is written into `docs/conventions/perl.md`.
- The sums are refreshed in the same commit, as `.cwf/docs/conventions/hash-updates.md` asks.

## Findings

1. **Setting the four variables for the whole process changes which project's config the shared helpers read**
   - Where: Step 2 ("Set the four variables in `%ENV` once"), the "After" code, and D1's Environment paragraph in the design. The last round's fix brought this in; the earlier `in_own_git` wrapper did not have it.
   - What is wrong: git calls inside shared helpers now see the variables too, not only the migration's own calls.
     - `plan_task` calls `status_is_valid` and `status_percent`. Both read the status map through `load_config`, which finds `cwf-project.json` with `CWF::Common::find_git_root`. That sub asks git from the current directory, and its cache key includes these variables, so an earlier answer is not reused.
     - Today it finds the main work tree of the repository the operator runs from. My probe set `GIT_DIR` to a private directory and `GIT_WORK_TREE` to the target, from inside another repository. The common directory was then the private one, which does not end in `/.git`, so `find_git_root` falls back to `--show-toplevel`, and that gave the target.
     - With `--base-dir` naming another repository, the target's `status-values` would then decide whether a reviewed phase counts as started, which decides whether the "reviewed phase not finished" item is raised. In a linked worktree, the worktree's config would replace the main tree's, against the rule in `find_git_root`'s comment.
     - If the private directory were named `.git`, the root would be the temporary directory instead.
     - No program starts, so FR1 holds. But the plan does not mention the change, and D1 says that the helpers keep their own settings.
   - What to do: limit the variables to the calls that need them. Put `local @ENV{ keys %own } = values %own;` in the `$git` closure and at the top of `changed_paths`, which covers its two direct helper calls. That is two lines and needs no wrapper. `owner_confirms` can then call `pinned_git($top, ...)` with nothing to clear. If the process-wide setting is kept, state in D1 that the status map comes from the target, and add a test with `--base-dir` naming a repository whose `status-values` differ from those of the repository it is run from.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: Setting git's location variables for the whole process also redirects the shared helper that finds the project config, so the status map would come from the target repository instead of the one the operator runs from; limiting the variables to the migration's own git calls avoids this.
```