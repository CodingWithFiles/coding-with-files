<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 295
     Plan revision: f6a3724b0862fea32437ed3a8f7be3b3d1615e42   Run key: f6a3724b0862-1791128334
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 reuse `_git_add_with_lock_retry` policy: rejected — moot; the retry was removed by the temp-index design (FR1).
- 2 name `parse_branch`, not glob `branch_exists`: rejected — moot; the branch-collision check was dropped.
- 3 cite `git-path-output.md` for index paths: rejected — moot; no index paths are listed any more.

Misalignment review of `/home/matt/repo/coding-with-files/implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/b-requirements-plan.md` (requirements).

The prior-lens input was marked "absent" and came with no path, so no predecessor state was used. The alignment set reports `defects: 1`: the `central-template-pool` `applies-when` was truncated. That entry does not apply to this plan, so the review is not affected.

Alignment entries checked where their condition applies:
- `standing-requirements.md`: the block is present. `plan-mechanical-check` compares it word for word.
- `hash-updates.md`: cited in Constraints.
- `decimal-hierarchical-numbering.md`: FR7 is consistent with "the number is the position".
- `perl.md` and `git-path-output.md`: these apply in later phases, see finding 3.

I checked the references the plan relies on:
- The contained shape at `cwf-manage:905-930` is the `internal-error` violation, as the plan says.
- `diag_path` exists.
- `/cwf-delete-task` refuses any task that is not the most recent (check 4) and any already-merged task (check 8). `--force` overrides only the unmerged-work check. So the "Freed numbers" resolution holds.

Findings:

1. **FR1 leaves the retry policy to be invented, but the project already has one (NFR3, Open-Decision "Retry policy").** `.cwf/scripts/command-helpers/review-report-preserve:440-510` (`_git_add_with_lock_retry`) already handles `index.lock` contention with a stated policy. It allows one retry after a one-second pause, and only when stderr shows lock contention, read in a locale-safe way. Its comment explains why it does not use a loop with backoff. FR1's "values settled in design" and NFR3's reuse list both leave this out, so design could end up with a second, different policy.
   - **Fix:** add this helper to NFR3's reuse list. State in FR1 that the contention test and retry bound follow it, or that design must say why they differ.
   - **Design should also decide:** this would be the second copy. The decision is whether to move it into a shared `CWF::` module or keep a deliberate duplicate.

2. **NFR3 says "the existing branch query" without naming it.** The candidates in `CWF::TaskPath` are `format_branch`, `parse_branch` (1162), `branch_exists` (1321) and `resolve_branch` (645). The comment at `TaskPath.pm:1346` warns that `branch_exists` passes its argument to `git branch --list`, which reads it as a glob. FR9 needs to list local branches and parse them with `parse_branch` (compare task-num and slug), not run a per-name `branch_exists` check.
   - **Fix:** name `parse_branch` (and `format_branch` as the branch-name producer) as the reuse target, so design does not pick the glob-matching check.

3. **Minor:** FR2, FR3 and NFR2 name paths taken from the index, so `git-path-output.md` (`-z`, split on NUL) applies to how they are obtained. Citing it next to `diag_path` in NFR2 would make it binding now rather than leaving it to design.

Otherwise the plan reuses what exists: the `internal-error` violation shape, `CWF::TaskPath` enumeration and identifier parsing, and `diag_path`. No requirement duplicates existing functionality.

```cwf-review
state: findings
summary: lock-contention retry policy already exists in review-report-preserve (_git_add_with_lock_retry) but FR1 defers inventing one; NFR3's unnamed "existing branch query" risks reusing the glob-matching branch_exists instead of parse_branch
```