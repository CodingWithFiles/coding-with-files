<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 302.4
     Review anchor: 901349c85aa13313f1f80a468548f81a97fd00b6   Run key: 901349c85aa1-1791737354
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — GIT_COMMON_DIR and the object-directory variables are removed, in both places.
- robustness-2: applied — the object path comes from git rev-parse --git-path; the untracked case restores the index.

**Robustness review: `implementation-exec`, Task 302.4 round 5**

**What I checked.** I read the full `known_to_git` function in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm` (lines 2797–2839) and its two callers: `finding_resolution_refusal` (line 2758) and `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/cwf-record-finding-resolution` (lines 119–131). I also read `pinned_git` in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Common.pm`, the TC-L5 subtest in `/home/matt/repo/coding-with-files/t/closure-gate.t`, and how the codebase treats git location variables elsewhere.

**What holds up:**
- Every new path fails closed. A `.git` in the task directory, git failing on the task-wide `ls-files`, and a found repository that tracks nothing under the task directory all die with a cause.
- Both callers turn that death into a refusal that names the cause. The gate's caller passes it to `owner_question` as `$dj_error`.
- The owner keeps a way out. A waived round returns at line 2741, before `known_to_git` runs, so an unusual layout cannot lock closure for good.
- The new check costs at most one extra git process, and only when the record is absent and findings exist (the `!$res &&` short-circuit).
- The `croak` for a caller fault is caught by the helper's `eval` and reported as "cannot tell…", so it is not lost.
- The committed-then-removed test now asserts its reason, so a git failure can no longer pass it.
- The `$_ ne '.'` filter correctly handles a record sitting directly in the task directory.

**Findings:**

1. **Only three location variables are cleared; `GIT_COMMON_DIR` is missed, and that miss fails open.** Diff, TaskState.pm hunk: `delete local @ENV{qw(GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE)};`
   - The new comment says "the inherited git location variables removed". But `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/task-workflow.d/delete` line 49 treats `GIT_COMMON_DIR` as one of the variables that redirect git, and refuses when it is set.
   - My understanding of git's rules: `HEAD` and the index are per-worktree, while refs and objects come from the common dir. If so, an inherited `GIT_COMMON_DIR` would still pass the new tracks-the-task check, because it reads the index. The `ls-tree HEAD` and `rev-parse --verify HEAD` calls would then read branch refs from another repository. If that branch is missing there, `rev-parse` exits 1, the code treats `HEAD` as unborn, and `return 0` answers "never written". That is the permissive answer, so a deleted `raised` record would pass as never written.
   - I could not run this. The conclusion rests on git's environment-variable rules, not on a test.
   - `GIT_OBJECT_DIRECTORY` sits in the same class.
   - It only bites when the variable is inherited, so it is narrow. But it is the one path in this diff where bad input meets the permissive branch rather than a refusal.
   - Fix: add the missing variables to the list, or refuse when they are set, as `delete` does. Line 2671 has the same three-variable list and would need the same change.

2. **Test fixture fragility (advisory).** `t/closure-gate.t`, diff lines 287–301:
   - The born-`HEAD` test hard-codes `"$dir/../.git/objects/…"`, which assumes the commit is stored as a loose object. It also computes the repo root inline although `$root = dirname($dir)` is computed four lines later for the same purpose.
   - It runs `git rev-parse HEAD` in backticks without checking the exit status.
   - It fails loudly rather than passing falsely: `rename … or die`. So this is fragile, not wrong.
   - The untracked-repository step removes the whole task from the index and does not restore it. Later assertions in the subtest therefore run against an unrepresentative fixture. That is harmless today only because a record is written immediately after, which skips `known_to_git`. Restoring the index, or moving that case last, would remove the trap for later edits.

```cwf-review
state: findings
summary: the deleted-record git check clears GIT_DIR, GIT_WORK_TREE and GIT_INDEX_FILE but not GIT_COMMON_DIR, so an inherited value can make HEAD look unborn and a deleted raised flag read as never written; the new born-HEAD test assumes a loose object path
```