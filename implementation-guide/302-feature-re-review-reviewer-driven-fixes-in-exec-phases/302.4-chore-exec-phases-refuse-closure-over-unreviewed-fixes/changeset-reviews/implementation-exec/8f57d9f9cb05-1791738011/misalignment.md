<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 302.4
     Review anchor: 8f57d9f9cb05176f0eb69ad1b0597ce16f881eae   Run key: 8f57d9f9cb05-1791738011
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — the POD refers to @GIT_LOCATION_VARS.

I found one problem: the round-5 change left a doc comment in `TaskState.pm` that now contradicts the code. Everything else in the diff follows project conventions and reuses existing helpers.

**What I checked against the alignment set**
- The set is known to be incomplete: `defects: 1` (the `central-template-pool` entry's applies-when is truncated). That entry doesn't apply here, because the diff changes no template and nothing to do with a task's phase set. Four entries were filtered out by Applies-to and none were dropped.
- `.cwf/docs/conventions/hash-updates.md` applies, because `TaskState.pm` is a hash-recorded file. Its `script-hashes.json` entry is updated in the same diff and the file mode is unchanged. No problem.
- `docs/conventions/perl.md` applies. The test's new `$git` closure uses `CWF::Common::capture_git` with list arguments instead of the backtick it replaces. `File::Basename` was dropped because it had no other use. The module code only uses core Perl. No problem.
- `docs/conventions/git-path-output.md` applies. The merged `ls-files -z` listing is split on NUL. `rev-parse --git-path` returns a single path, not a list of paths. No problem.
- I checked the shell-hygiene, tmp-paths, worktree, session-hygiene, subagent-tool-selection, standing-requirements, design-alignment and cross-doc-references entries. None of their conditions is met by this diff. In particular, `/nonexistent-cwf` is an environment value in a test, not a scratch path that gets written. The commit-messages entry has no commit to check.

**Reuse**
- `@GIT_LOCATION_VARS` does not duplicate `@GIT_ENV_SCRUB` in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Common.pm`. That list covers injection vectors and deliberately leaves out the location variables (Common.pm lines 303–328), so a separate list is the right shape. It is passed through the existing `unset =>` option of `capture_cmd` and through `delete local`, the same idiom the code already used.
- `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/task-workflow.d/delete:49` has its own `GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR` list. It serves a different purpose: it detects these variables in order to refuse, rather than removing them. With only two lists the duplication doesn't justify a shared one, so this is not a finding.
- The test's `$git` closure returns git's output. The existing `git_in` helper (t/closure-gate.t:1128) returns only an exit status, so the closure doesn't reinvent it.

**Finding**
1. The POD in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm` at lines 2452–2455 ("One spawn") still says the probe runs "with `GIT_DIR`, `GIT_INDEX_FILE` and `GIT_WORK_TREE` removed". The probe call in this diff now removes all six variables in `@GIT_LOCATION_VARS`. Those include `GIT_COMMON_DIR`, which was the point of the round-5 fix. The module's documented contract and its code now disagree. The comment above `known_to_git` was worded generically ("the inherited git location variables removed") and is still accurate. The POD sentence should say the same, or refer to `@GIT_LOCATION_VARS`.

```cwf-review
state: findings
summary: the module POD still says the post-round probe removes only GIT_DIR, GIT_INDEX_FILE and GIT_WORK_TREE, but it now removes six location variables including GIT_COMMON_DIR; otherwise conventions and reuse are followed
```