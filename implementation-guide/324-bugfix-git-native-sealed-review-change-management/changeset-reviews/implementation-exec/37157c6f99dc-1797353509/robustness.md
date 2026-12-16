<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 324
     Window start: 37157c6f99dce13cda638e2331175cfeefe66162   Run key: 37157c6f99dc-1797353509
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; untracked paths are reported apart, with --add or remove/ignore, and no waiver (Useful)
- robustness-2: applied — minor; the untracked listing keeps XDG_CONFIG_HOME, so global excludes are read (Correct)
- robustness-3: applied — minor; as best-practice-3 (Correct)
- robustness-4: applied — minor; the discard failure names the manual finish (Useful)
- robustness-5: applied — minor; the retrospective doc no longer claims a waiver clears flags: absent (Correct)
- robustness-6: applied — minor; as best-practice-1 (Simple)
- robustness-7: applied — minor; the producer wraps changed_since and exits 1 on failure (Correct)
## Robustness review: Task 324 implementation-exec, fix round (37157c6f..78514198)

I read the whole changeset. The production edits are in `CWF::Seal`, `TaskState`, `Privacy`, `Common`, `cwf-seal`, `cwf-set-status`, `cwf-review-round-discard`, `checkpoints-branch-manager`, `review-report-preserve`, `security-review-changeset` and `control`. I checked them against the live files: `Seal.pm` (whole), `TaskState` `_round_count`, `_at_limit` and `phase_review_audit`, `Privacy::discard_plan` and `discard_apply`, `WorkflowFiles::round_table`, `Common::context_records_of`, `ArtefactHelpers::stage`, and the producer's seal block (ll. 493–515).

All eight findings from the previous robustness round are addressed:
- **1:** closure and `control` now check `$seal->{phase} eq $letter`.
- **2:** `task_context` refuses v2.1 and names the migration.
- **3:** untracked work under review refuses.
- **4:** declined by the owner.
- **5:** `_round_count` stops only at a passing waiver, at the signing level in force.
- **6:** a re-run returns the landed seal.
- **7:** the waiver now shows git's error output.
- **8:** `rev-parse --verify -q` now tells an absent path (exit 1) from a git failure, and a failure refuses.

Also sound:
- the squash gate now uses `eval {…; 1} or`, which is the right shape;
- `context_records_of('end')` returns a cause whenever it returns no record;
- the `-l`/`-f _`/`-s _` checks read one lstat.

The new problems are where the fixes meet their recovery paths.

## Findings

1. **The untracked-work refusal prints routes that cannot clear it**
The diff's `Seal::changed_since` (ll. 2315–2316) adds untracked paths to the same list as modified tracked paths. Closure then prints one route for both kinds: "commit it (cwf-seal work) … or the owner runs: waive" (Seal.pm ll. 297–299). The producer prints "commit it with cwf-seal work" (l. 507). For an untracked path, neither route works:
- `cwf-seal work` without `--add` runs `git add -u` and prints "nothing to commit", so the producer refuses again. That is a loop.
- A waiver moves the tip to HEAD, but the untracked file still differs from it, so closure refuses again. The owner has spent a permanent waiver seal for nothing.

A stray file is the common case (another task's file, as in the changed TC-L5 squash test, or an IDE file). For a stray file the real route is to delete it or ignore it, and neither message says so. Fix: report untracked paths separately. Give them the `--add=<path>` route, or "remove or ignore it", and never offer the waiver.
Grade: Useful, minor

2. **Unsetting XDG_CONFIG_HOME also drops the user's global excludes file**
`@UNSET` (diff l. 2201) now applies to every `_git` call, including the new `ls-files --others --exclude-standard`. Suppose a user sets XDG_CONFIG_HOME to a non-default location. Their `$XDG_CONFIG_HOME/git/ignore`, or a `core.excludesFile` set in their XDG global config, is then never read. Files they ignore only there (`.idea/…`, `*.swp`) count as untracked work, and both closure and the producer refuse. Combined with finding 1, the printed route invites committing them.

Keeping XDG_CONFIG_HOME unset buys no integrity here: the agent can hide untracked files through `.git/info/exclude` anyway. Fix: keep the unset for `level` and `verify` only, not for the untracked listing.
Grade: Correct, minor

3. **The seal commit's index.lock retry is racy and does nothing in a linked worktree**
`seal_review` (diff ll. 2366–2373) retries only if `"$root/.git/index.lock"` exists after the commit has already failed. Two problems:
- In a linked worktree `.git` is a file, so the test is always false and the retry never runs. Worktrees are the house process.
- In the main checkout, a background git usually releases the lock before the check runs, so the loop stops without retrying.

`ArtefactHelpers::stage` already handles this correctly by matching git's lock message on stderr. Fix: do the same here, or find the lock path with `git rev-parse --git-path index.lock`.
Grade: Correct, minor

4. **The round discard can no longer finish what it started, but still says "run this again to finish it"**
The diff removed `resume`/`gone` from `discard_plan` and `discard_apply` (ll. 2085, 2122–2161), and `cwf-review-round-discard` (l. 2596) still prints that advice. Two failure points break it:
- If `git add -A` fails after the directory is removed, a re-run refuses with "there is no round <key>", because `lstat` returns ENOENT.
- If the unlink loop fails part way, a re-run can refuse with "no private text … it is kept".

The comment "Each step is safe to repeat" is no longer true end to end. Fix: the failure message should name the manual finish (`git add -A -- <phase dir>`), or `discard_plan` should accept an absent directory and finish staging.
Grade: Useful, minor

5. **The status walk prints `flags: absent` for a round that has been waived**
`phase_review_audit` (diff ll. 2452–2454) no longer consults any waiver: `$owner` is always undef, and `_flags_owed_round` lost its owner parameter. So a round with findings that is followed by a waiver seal still has `flags_owed` set. But `retrospective-extras.md`, as changed in this diff (l. 1231), says `flags: absent` is printed only on a round with "no waiver after it". The retrospective therefore reports waived rounds as missing their resolution records. Fix: have the audit look for a waiver seal after the round, or remove that clause from the doc. The POD for `phase_review_audit` (`$owner`, "binding owner record") is also stale.
Grade: Correct, minor

6. **The unreachable refresh code has lost its only guard against rewriting a sealed round**
`--refresh` now exits at `review-report-preserve` l. 150, so nothing calls `refresh_main`, `refresh`, `refresh_run` or `refresh_block` (~240 lines), and the `--refresh adds:` causes in the POD describe nothing. The diff deleted the `shared_rounds` refusal inside `refresh_run` (ll. 2719–2721). If the flag is ever wired back, it would silently rewrite a sealed v2.2 round file. Fix: remove the subroutines and the POD causes; this may already be planned under slice D.

Removing them loses nothing, since there is no live caller.
Grade: Simple, minor

7. **A git failure in the producer's uncommitted check exits with an arbitrary code that can mean "over the cap"**
The producer calls `CWF::Seal::changed_since` at l. 505 outside an `eval`. This diff adds a third git call (`ls-files`) to it, so there is one more way for it to die. Perl's `die` exits with `$!` if it is set, which is often 2 (ENOENT). The exec skill reads exit 2 as over the cap, and 5 or 6 as privacy outcomes. A git error could therefore send the owner to a waiver route. Fix: wrap the call as l. 500 wraps `tip()`: on failure, warn and `exit 1`.
Grade: Correct, minor

```cwf-review
state: findings
findings: 7
summary: untracked work refuses with routes that cannot clear it, so the agent loops on cwf-seal work and the owner can spend a useless waiver; dropping XDG_CONFIG_HOME misreads globally ignored files as work; the seal-commit retry never fires in a worktree; the discard's "run again" cannot finish
```