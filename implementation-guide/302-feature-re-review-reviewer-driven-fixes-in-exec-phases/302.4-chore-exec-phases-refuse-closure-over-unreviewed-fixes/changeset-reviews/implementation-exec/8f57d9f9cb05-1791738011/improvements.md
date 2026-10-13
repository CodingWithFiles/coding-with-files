<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 302.4
     Review anchor: 8f57d9f9cb05176f0eb69ad1b0597ce16f881eae   Run key: 8f57d9f9cb05-1791738011
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — the POD refers to @GIT_LOCATION_VARS.
- improvements-2: applied — the stub checks all six.

**What I checked.** I read the changeset and searched for other places that name git's location variables: `CWF::Common` (`@GIT_ENV_SCRUB`, `pinned_git`, `capture_git`), `task-workflow.d/delete`, the POD in `TaskState.pm`, and the git helpers in the test files (`git_in`/`git_out` across `t/`).

**Conclusion.** The diff consolidates code rather than adding to it, and it addresses last round's improvements finding in full:
- It merges two hard-coded variable lists into one `@GIT_LOCATION_VARS`, shared by `_probe_post_round` and `known_to_git`.
- It replaces two `ls-files` calls with one listing.
- It folds the separate task-directory `.git` check into the loop that walks down to the record.
- It drops the extra `File::Basename` import from the test.

`@GIT_LOCATION_VARS` is right to stay private to `TaskState.pm`:
- `CWF::Common`'s scrub list deliberately leaves the location variables alone (Common.pm:308-310).
- `task-workflow.d/delete:49` uses its own subset for a different purpose: it refuses to run when they are set, rather than removing them.

So there is no third user, and sharing the list would not pay. The test's `$git` closure is a single-use wrapper around `capture_git`; promoting it beside `git_in` would not save anything.

**Findings**

1. **The POD still lists only the old three variables** (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm:2454`). The POD for the closure flow (around lines 2452-2456) still says the probe runs "with `GIT_DIR`, `GIT_INDEX_FILE` and `GIT_WORK_TREE` removed". This diff made it six. The commented list beside `@GIT_LOCATION_VARS` (lines 2585-2595) is now the one authoritative copy, so the POD is an out-of-date copy of it. Fix: refer to the list instead of naming its members, e.g. "with the git location variables (`@GIT_LOCATION_VARS`) removed". That is a one-line change and stops the next addition drifting again (R2).

2. **Advisory: the test stub checks a third, older copy** (`/home/matt/repo/coding-with-files/t/closure-gate.t:1261`). The stub probe's `need_unset` check still tests only `GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE`. The new round-5 test (line 1460) goes through `finding_resolution_refusal` → `known_to_git`, not the probe. So nothing tests that the probe now also removes `GIT_COMMON_DIR` and the object-directory variables. Extending the stub's `qw(...)` to the six names is a one-line fix. This is test coverage rather than duplicated code, and the robustness lens may own it.

```cwf-review
state: findings
summary: the change consolidates well (one shared git-variable list, one ls-files listing, the directory check folded into the loop), but the closure POD still names only three of the six cleared variables and the test stub's probe checks the same old three
```