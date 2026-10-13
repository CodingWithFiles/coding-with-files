<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 302.4
     Review anchor: bc39e2f1ebdd6643e1baaba8edd48f4991438192   Run key: bc39e2f1ebdd-1791736669
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — the message is asserted; the git-failure path has its own test.
- robustness-2: applied — commit.gpgsign=false.

I found nothing fragile in the production code. The one real gap is in a test: the new test for the HEAD branch can't tell the path it was written for from a git failure.

**What I checked**
- **`known_to_git`** (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm:2810-2829`) fails closed on every error path:
  - A path that escapes the task directory dies.
  - A `.git` in the task directory or any directory below it on the way to the record dies, whether it is a directory, file or symlink, because `lstat` catches all three.
  - A failed `ls-files` dies.
  - `ls-tree HEAD` exiting 0 is the answer.
  - When `ls-tree` fails, only `rev-parse` exit 1 (no commit yet) counts as "never committed". Anything else, including fork failure (-1), dies.
  - A path component that is a symlink makes git error out, which also dies.
  - `pinned_git` chdirs to the task directory, and `ls-tree` and `ls-files` read pathspecs relative to the current directory, so the relative path resolves correctly.
- **`finding_resolution_refusal`**: the die reaches `closure_refusal` as the `unreadable` route (the test at `t/closure-gate.t:1446` shows this). That is fail-closed.
- **`cwf-record-finding-resolution:124-131`**: the three outcomes are now told apart — git can't say (refused, with the cause), in git (refused), and not in git (continues). `known_to_git` only returns 1 or 0, so an undef can only mean it died.
- **`resolutions_read` guard (`TaskState.pm:1366-1367`)**: same behaviour as before. `_check_named_args` makes `family` and `letter` defined, and `round_family($letter) eq $family` implies `round_phase` is defined.
- **`resolutions_run_rel`**: nothing outside `TaskState.pm` imports it any more.
- **Finding label regex `[1-9][0-9]*`**: closes the `security-01` duplicate, and there is a test for it.
- **"No commit yet" branch**: covered without a dedicated test. `rounded_wf` runs `git init` with no commit, so the route-`flag` check at `t/closure-gate.t:1395` goes through `ls-tree` failing and `rev-parse` returning 1.

**Findings**

1. **The HEAD-branch test passes for the wrong reason as well as the right one** (`t/closure-gate.t:1429-1430`). It only checks that the call dies, with no `like($@, …)`, unlike the staged case at 1420. The catch-all `die "cannot ask git about $rel\n"` at `TaskState.pm:2828` satisfies it just as well. So if `ls-tree` started erroring (a cwd or pathspec regression), HEAD would no longer answer and the test would stay green. Fix: add `like($@, qr/deleted after it was staged/)`.

   The other branch the round-3 robustness finding named is also still untested: a repository with commits where git fails, which should end in that same catch-all die at 2828. So that finding is only partly closed.

2. **Minor: the new test commit can kill the whole test file.** The commit at `t/closure-gate.t:1425` passes `user.email` and `user.name` but doesn't turn off `commit.gpgsign`. The fixture at line 1144 does. If the host has gpgsign enabled globally, the commit fails and `or die 'git commit'` aborts the file instead of failing one assertion. Fix: add `-c commit.gpgsign=false`.

Not a robustness issue, just a stale comment: `cwf-record-finding-resolution:117-118` still says "a git that cannot answer is treated as known". It is now refused with its own message and cause.

```cwf-review
state: findings
summary: the new test for a committed-then-removed resolutions record only checks that the call dies, so a git failure passes it as well as the real detection; the git-failure path itself is still untested
```