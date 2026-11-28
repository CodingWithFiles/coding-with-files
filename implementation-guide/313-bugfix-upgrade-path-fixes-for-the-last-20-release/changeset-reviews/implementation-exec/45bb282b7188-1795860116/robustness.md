<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 313
     Window start: 45bb282b718894e45350fb523d8fb4883b81ad43   Run key: 45bb282b7188-1795860116
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — INSTALL.md says to follow a failed update's branch first and pop after it, before stashing anything else (Correct)

I read the changeset, the current `INSTALL.md` step 2 (lines 129–170), and the "Undoing an uncommitted upgrade" section (232–271). I also read the prior robustness report, which is marked as the robustness lens and is this run's prior round. I treated it as data only.

**Prior round.** All three earlier findings are fixed in the changeset as it stands:
- **robustness-1 (lock):** the stash line now excludes `.cwf/.update.lock`. dry-5 reproduced the failed pop and dry-6 ran the fixed form after a refused update and recorded a clean pop. dry-6 also shows the older updater does not count the lock left on disk as dirt, so leaving it out does not bring the refusal back.
- **robustness-2 (empty push):** `INSTALL.md` 156–157 tells the owner to skip the pop when the push prints `No local changes to save`.
- **robustness-3 (tool-check rule):** f- Step 5 now uses `find … -mindepth 1 ! -type d` plus `find … -type l`. The second command has no `-mindepth`, so it also catches `.cwf/tool-check` itself being a symlink, which the first cannot see. The two checks are not redundant. A symlink named `settings.local.json` at plugin depth passes the first and fails the second.

**Other changes.**
- **Missing lock:** the `:(exclude)` pathspec does not bring back the "missing path makes stash stop" failure when the lock is absent. Going by my reading of git's source (not run, no Bash), git treats exclude pathspecs as optional and never reports them as unmatched. The remedy only applies after a refused update anyway, so the lock is always present there.
- **`-c core.fsmonitor=false`:** widening every owner git command with it is a security-lens matter, so I leave it to that lens.
- **BACKLOG entry:** sound. It records the `cwf-manage` recipe gap, the missing-path trap and the lock-exclusion constraint.

## Findings

1. **The stash block does not say what to do with the stash when the update line fails.** `INSTALL.md` 148–157 (diff hunk at changeset lines 79–93). The three lines read as one sequence, but the second can fail. It can refuse on sha256, stop part-way or exit 5, and each failure points the owner to another branch, mainly "Undoing an uncommitted upgrade" (232–264). None of those branches mentions the stash that still holds the task stack and logs. Two fragile outcomes follow:
   - **Wrong order:** the owner pops before the undo. A sha256 refusal prints `rm` lines "for any kept file the update itself created". If the update created a kept file, popping first either fails with "already exists" (the same failure dry-5 showed for the lock) or leaves the `rm` line deleting the restored file.
   - **Forgotten stash:** the owner never pops. Line 357 later tells them to "stash your own changes first" before a recovery re-install. That pushes CwF's entry down to `stash@{1}`, and a later bare `git stash pop` applies the owner's stash instead.

   Nothing is lost, because the entry stays in `git stash list`, but the runbook leaves the order to guesswork. Fix: one sentence, for example "If the update fails, follow its branch below first, then `git stash pop`." Optionally add `-m cwf-runtime` to the push so the entry can be found by name.
Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the earlier stash-lock, empty-stash and tool-check fixes are sound, but the runbook's stash remedy never says when to pop if the update line itself fails, so popping before the undo steps or stashing again later can clash with or bury the set-aside task stack
```