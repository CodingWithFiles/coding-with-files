<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: security   Phase: implementation-exec   Task: 322
     Window start: 96873a9b41d5a8b3bcd183379968e495d3d2a933   Run key: 96873a9b41d5-1796901710
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- security-1: applied — important; `unlink_guarded` now returns a message for a symlink it leaves in place, so "not removed" never reads as removed; the oversize refusal warns on it as on any failed removal; tested.

## Security review: implementation-exec changeset (Task 322, pass 2 in progress)

I read the changeset in full: the window from 96873a9b to the worktree, 71 files, with the review run directories excluded as builtin-review. No prior-round report was supplied for this lens.

**(a) Bash injection.** No new spawn anywhere. `alignment-resolve` keeps `capture_git` in list form, and the block-only test now runs before it. No backticks, no `qx` and no `system` strings appear in `security-review-changeset`, `cwf-checkpoint-commit`, `cwf-history-scrub`, `CWF::Privacy` or `CWF::TaskState`. Clean.

**(b) Git and user output handling.**
- `changeset_is_block_only` accepts exactly one well-formed set-aside frame. The path count must match the header, and a stray line, a second frame or an unclosed frame fails it. Getting that check wrong would only show more conventions, which is the safe direction.
- Every set-aside path has already passed `$SAFE_RULE` and is scrubbed again on output.
- `private_findings` now refuses a file it cannot read, where it used to count it as clean. It reads through `read_bytes` without following symlinks, so a symlinked report also refuses. This closes the implementation-plan finding about unreadable reports counting as clean.
- In `closure_refusal_explain`, the `$key` that goes into the printed `--question --round=$key` command comes from `phase_round_records`, which filters names by `RUN_KEY_RE` (TaskState.pm:1725). That command only puts the question to the owner; it is not the owner route.

**(c) Prompt injection.** The set-aside frame sits after the block terminator. Every block reader stops at the terminator, and `git apply` ignores text before the first `diff --git`. The paths come only from files whose mode and object id match the upstream release, and they are limited to a closed character set. That carries no more risk than path names in the diff itself.

**(d) Environment variables.** No new env-driven paths.

**Protections for the run records (`migrated`, `discarded`, `blank`).** Before this change the review exclusion hid these records entirely and nothing stopped a write to them. Now:
- the narrower built-in exclusion puts them in the changeset, and the repo's own declared `plan-reviews/**` rule, which would have hidden them again, is removed;
- Edit and Write are denied, scoped to the review layout;
- a TrustFiles Bash rule refuses any command that names one of these paths.

The Bash rule can be bypassed by not writing the path out in full (`./`, a glob, a `cd`, a variable). security-review.md states this as surfaced, not prevented, so I am not raising it. The `--probe` exclusion of these records also matches what was already there, since the old rule excluded them from the probe as well. So this is not a regression. One residual remains, stated here for the record: a record written after the last round of the last reviewed phase is not shown to any reviewer. The doc's sentence "reaches the next round's reviewers" holds only when a next round exists.

The stale `rest-*` denies left in `.claude/settings.json` only restrict more, so they are harmless.

**Docs written before the code.** checkpoint-commit.md and the glossary describe two things not yet in the worktree: a `record-deleted` integrity refusal, and a latest-round waiver that covers earlier rounds with no record. I grepped for `record-deleted` and "covered by the owner's waiver" under `.cwf/lib` and `.cwf/scripts` and found neither. The phase file says these docs were written ahead of Steps 2.3–2.6, and its status is In Progress. At present every round with no record still refuses closure, so the gap fails closed. The next round should confirm that the waiver-cover code arrives together with the `record-deleted` check these hashed docs already promise. Not a finding for this round.

**(e) Pattern risks.** One finding, below.

## Findings

1. **`unlink_guarded` is now public but reports success for a symlink it leaves in place**
   `.cwf/lib/CWF/ArtefactHelpers.pm`: the sub is renamed from `_unlink_guarded`, added to `@EXPORT_OK`, and imported by `security-review-changeset` for `refuse_oversize_block`. Its first check is `return undef if -l $path;`. That is the success value, but the symlink is not removed. The comment above the sub says a failed sweep means "the caller must not proceed as though it had", and `refuse_oversize_block`'s comment says "The phase's previous .out is removed". A symlinked `.out` is in fact left behind, and no warning is printed.

   This is safe here because `refuse_oversize_block` always ends in `exit 1`, the skills record that as `error` and launch no reviewers, and the scratch directory is private to the owner. Audit future uses where a caller relies on "undef means the path is gone", for example before writing to or handing over that path. Now that the function is exported, that reliance is easy to slip into.

   Fix: return a message (or a distinct value) for the symlink case, so "not removed" cannot read as "removed". At minimum, state the symlink behaviour in the sub's contract comment, and correct the `refuse_oversize_block` comment.

   Grade: Correct, important

```cwf-review
state: findings
findings: 1
security: 1
summary: the newly public guarded-unlink helper reports success for a symlink it leaves in place, so a caller relying on the path being gone is misled; harmless in the oversize refusal because that path always exits 1
```