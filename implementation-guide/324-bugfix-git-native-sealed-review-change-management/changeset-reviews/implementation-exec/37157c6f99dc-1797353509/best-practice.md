<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 324
     Window start: 37157c6f99dce13cda638e2331175cfeefe66162   Run key: 37157c6f99dc-1797353509
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; the caller-less probe and refresh subs go in slice D, named in f- (Simple)
- best-practice-2: applied — minor; help text and comments for the removed paths corrected (Correct)
- best-practice-3: applied — minor; the seal commit retries on git's own lock message, as ArtefactHelpers does (Correct)
## Best-practice review: implementation-exec, Task 324 (round 2)

**What I reviewed.** The changeset covers the window from 37157c6f (the f- review seal) to the worktree: 33 files, which is the fix delta after round 1. I read its production code in full: `Common`, `Privacy`, `Seal`, `TaskState`, `checkpoints-branch-manager`, `cwf-review-round-discard`, `cwf-seal`, `cwf-set-status`, `review-report-preserve`, `security-review-changeset` and `control`. I also read the test hunks (`t/seal.t`, `t/seal-closure.t`, `t/round-limit.t`, `t/privacy-round.t`). For the docs, I checked against the working tree that the claims and anchors the skills rely on now hold. I read the round-1 best-practice report (marker: best-practice lens), but only as context. I also checked d- § "Deleted (slice D)" so that I don't report code the plan already deletes.

**Sources.** All nine listed directories were enumerated with Glob and are readable. Files consulted this round:
- perl: `documentation.md` (§96), `command-line.md` (§190), `error-handling.md` (§177–184)
- software-design: `simplicity.md`, `existing-systems.md`

golang, postgres, requirements, product-development and agentic-saas do not apply, because the delta contains no Go, SQL, web or requirements text. I listed those directories but did not apply them.

**Round-1 findings, as the changeset stands now.**
- The squash gate uses `eval { …; 1 } or …`.
- `discard_plan` splits absent (`rev-parse` exit 1) from failure, and a failure refuses.
- `cwf-seal work` wraps `message_file` and has argument, attribution, nothing-to-commit and `--add` tests.
- `$block_due`, `$owner`, the constant third value of `_at_limit`, the `refresh_run` v2.2 guard and every `$opt{probe}` branch are gone.
- The skill anchors (`late-reports-held-task-318`, `putting-an-owner-choice`) now resolve. § "Putting an owner choice" and the over-cap text now describe the waiver line rather than the removed recorders.

The delta also follows the sources in these places:
- `CWF::Seal::waive_line` puts the waiver text in one place.
- `_letters` derives the chains from `round_table`, so they are not stated twice.
- New refusals name their cause, e.g. "glob character" and "v2.2 tasks only: migrate".

## Findings

1. **Removing the call sites left two dead subroutine clusters, and the slice D list names neither**
   - `security-review-changeset`: this delta deleted the only call to `probe_measure` (the old `if ($opt{probe}) { … probe_measure(…) }` block). That leaves `probe_measure` (L1803), `integrity_changed` (L1858) and `blob_at` (L1889) with no caller. Grep finds only their definitions and comments.
   - `review-report-preserve`: `--refresh` exits at L150, so `refresh_main` (L582), `refresh`, `refresh_run` and `refresh_block` cannot run. This round removed one guard inside `refresh_run` (round-1 item) but kept the roughly 200-line cluster around it.
   - d- § "Deleted (slice D)" names `backlog_differs` and `backlog_flagged_uids`, but not `probe_measure`, `integrity_changed`, `blob_at` or any `refresh_*` sub. c- (L311–312) says `probe_measure` is to be dropped.
   - Either delete them alongside their call sites, or add them to the slice D list. Deleting loses nothing: no caller in any category remains.

   Source: `~/analysis/software-design-best-practice/best-practice-analysis/simplicity.md` ("The Best Part Is No Part").
   Grade: Simple, minor

2. **Help text and comments still describe behaviour this changeset removed**
   - `review-report-preserve` POD L1310–1321 still lists the "`--refresh` adds:" refusal causes. L1296 documents `block-unwritable` as a v2.2 outcome, but that cause is now emitted only from the dead `refresh_block` path (finding 1).
   - `security-review-changeset` L465 still reads "Exit 3: two rounds already, and no Re-review owner record names the latest". This sits beside a header this delta rewrote to "3 round-limit-reached … the owner waives the range".
   - L1888 still says "the probe then fails".

   Sources:
   - `~/analysis/perl-best-practices/best-practice-analysis/command-line.md` §190 (accepted options, emitted messages and docs must agree)
   - `~/analysis/perl-best-practices/best-practice-analysis/error-handling.md` §178 (document every message a component can emit)
   - `~/analysis/perl-best-practices/best-practice-analysis/documentation.md` §96 ("a stale comment is worse than none")

   Grade: Correct, minor

3. **`seal_review`'s retry detects lock contention with a hard-coded `.git/index.lock` path, unlike the existing pattern**
   `CWF::Seal::seal_review` retries only `if -e "$ctx->{root}/.git/index.lock"`. This has two problems:
   - In a linked worktree, `.git` is a file and the lock is under `<gitdir>/worktrees/<name>/`, so the test is always false and the retry never fires.
   - The check happens after the failure, so a lock released in between also skips the retry.

   The codebase already has the pattern this case needs. `CWF::ArtefactHelpers::_git_add_with_lock_retry` (L508–530) identifies contention from git's own stderr under `LC_ALL=C` and has a test (`t/artefacthelpers.t` L769–784). `security-review-changeset` L592 resolves git-dir paths with `rev-parse --git-path`. The new loop follows neither, and no test exercises it.

   Source: `~/analysis/software-design-best-practice/best-practice-analysis/existing-systems.md` ("Match the Existing Pattern Unless a Requirement Rules It Out").
   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: removing the probe and refresh call sites left whole dead subroutine clusters not on the deletion list, their help text and comments still describe the removed paths, and the seal commit's lock retry checks a hard-coded .git/index.lock path that never exists in a linked worktree
```