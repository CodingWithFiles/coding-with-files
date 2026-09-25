<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 283.1
     Review anchor: 8bf1fc2396152226c3010d8641da6ba1e5021c9c   Run key: 8bf1fc239615-1790330478
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 other worktrees lose the moved hooks: applied — the install warns while `.githooks/` is untracked (other worktrees and clones run none of it), and INSTALL.md "Commit `.githooks/`" says so. TC-I18.
- 2 unreadable template `.d` prunes installed parts: applied — it dies into `$EXIT_PATH`; TC-I17 asserts the installed part is kept.
- 3 unreadable hook dies past exit codes: applied — `apply_hooks_dispatch` wraps its phases in `eval` and returns `$EXIT_PATH`; a non-file `50-repo-default` is a skip.
- 4 `validate` skips an unreadable `.d`: applied — an `(unreadable)` violation. TC-V10.
- 5 stub fails cryptically without the dispatcher: applied — `[ -x "$d" ] ||` names the hook and what is missing, and points at INSTALL.md; exit 1. TC-S2.
- 6 removal leaves `cwf.previousHooksPath`: applied — step 4 unsets it.
- Question — hooks with no `#!`: measured, git 2.43 runs them with `/bin/sh`. The dispatcher now does the same on ENOEXEC. TC-D11.

## Robustness review: Task 283.1 changeset (implementation-exec)

**What I checked.** I read all of the production diff: `CWF::GitHooks`, `cwf-git-hook-dispatch`, the stub, the `hooks-dispatch` strategy in `cwf-apply-artefacts`, and the `Security.pm` allowlist, `verified_paths` and `_githooks_violations` changes. I also read the three test files and the INSTALL.md section. I checked the helpers the diff relies on: `compute_file_sha256` returns `''` on failure, `read_file_raw` dies, `atomic_write_text` writes `:raw`, and `capture_git`'s `@GIT_ENV_SCRUB` matches the strategy's env-override regex. I also read the design's clone and worktree section and the requirements' stated limits.

**Handled well.**
- **Install ordering:** every check runs before any write, and each skip leaves things unchanged with exit 0.
- **Guarded removal:** originals are removed only after a re-read confirms the path, and a tracked original is kept.
- **Re-runs:** writes are atomic and compared first, so a re-run converges. `cwf.previousHooksPath` is written only once.
- **Dispatcher failure paths:**
  - `SIGPIPE` is ignored only around the write to each part, so an early-exiting part is not a failure (D4).
  - A forked child that fails exits through `POSIX::_exit`.
  - Every part runs, and each failure is named.
  - A manifest that cannot be read or parsed refuses CwF parts only, not the project's own.
  - A CwF part is verified just before it runs (D8).

**Findings**

1. **Other worktrees silently lose the project's hooks at install** (`_hooks_configure` / `_hooks_remove`; INSTALL.md "Fresh clones" bullet, changeset lines 1021–1023).
   - `core.hooksPath=.githooks` goes into the common config, but a relative `.githooks` resolves per worktree, and nothing is staged or committed.
   - So after an install, every other linked worktree runs no hooks, while the original in the shared `.git/hooks` has been deleted.
   - TC-I16's linked-worktree case produces exactly this for the main worktree, but only asserts that the install succeeded.
   - The moved `50-repo-default` came from private, untracked `.git/hooks`, so committing `.githooks/` may be something the user does not want. Until they do, the hook is unreachable elsewhere.
   - The requirements state a related limit (commits that predate the install run no hooks), so this is partly a known boundary. The gap is that nothing tells the user:
     - INSTALL.md covers only fresh clones;
     - the install logs no warning when `.githooks/` is untracked or other worktrees exist.
   - Suggested fix: add a warning (e.g. when `git worktree list` shows more than one worktree, or `.githooks/` is untracked) and a line in INSTALL.md.

2. **A read failure on a source template `.d` becomes a destructive prune** (`_hooks_templates`, the `opendir my $pd, "$dir/$d" or next` line).
   - An unreadable template `.d` is treated as having no parts, and it is not covered by the hash gate.
   - `_hooks_write` then marks that hook's installed `1N-cwf-*` parts as retired and unlinks them, logging "removed retired CwF part".
   - Refusing the step (as the hash gate does) would fail safe instead.

3. **An uncaught die bypasses the typed exit codes** (`_hooks_collect`, `my $content = read_file_raw($path);`).
   - A hook can pass `-f && -x` yet be unreadable, e.g. mode `0111` or owned by another user. Then `read_file_raw` dies outside any `eval`.
   - `main` does not wrap strategies, so the helper exits 255 instead of `$EXIT_PATH` or a skip.
   - The existing strategies wrap their writes for exactly this reason (see the comment at `cwf-apply-artefacts` ~line 510).
   - `read_file_raw($rd)` on the existing `50-repo-default` is also unguarded. If that path is a directory, the result is an uninitialised-value warning rather than a clear skip.

4. **`validate` reports clean when it cannot read a `.d`** (`_githooks_violations`, `opendir my $pd, $path or next;`).
   - An unreadable `.githooks/<hook>.d` skips every CwF part in it without a violation.
   - An unreadable `.githooks/` does produce a violation, so the handling is inconsistent, and a check that could not run reads as clean.
   - Suggested fix: emit the same `(unreadable)` violation.

5. **The stub fails cryptically when the dispatcher is missing** (`hook-stub`, `exec .cwf/scripts/command-helpers/cwf-git-hook-dispatch …`).
   - `.githooks/` is untracked after an install. On any checkout whose `.cwf/` lacks the dispatcher (older CwF, pre-283.1 checkpoint branches), the stub stays.
   - `exec` then fails with a shell "not found" and exit 127, so `pre-commit` blocks every commit with no CwF-specific message.
   - Blocking may be the right choice; the error text is the fragile part.
   - Suggested fix: a `[ -x … ] ||` guard in the stub that prints what is missing (and how to restore the previous path), then exits non-zero.

6. **The removal steps leave `cwf.previousHooksPath` set** (INSTALL.md "Removing it", lines 1024–1028).
   - After a manual removal, a reinstall does not record the user's new path, because the key is "already set".
   - A second removal then restores the stale first value.
   - Suggested fix: add `git config --unset cwf.previousHooksPath` as a final step.

**Not verified (a question, not a finding).** The dispatcher runs parts with `exec { $path }`, so a moved hook with no shebang fails with ENOEXEC and reports "exit 127". I have not checked whether git itself falls back to `/bin/sh` for such hooks. If it does, a hook that worked before the move would fail after it. It is worth checking before g-testing-exec.

```cwf-review
state: findings
summary: install silently disables the project's moved hooks in every other worktree (shared hooksPath, per-worktree untracked .githooks, shared original deleted); a template-dir read error prunes installed CwF parts; unreadable hook dies past exit codes; validate skips unreadable .d as clean
```