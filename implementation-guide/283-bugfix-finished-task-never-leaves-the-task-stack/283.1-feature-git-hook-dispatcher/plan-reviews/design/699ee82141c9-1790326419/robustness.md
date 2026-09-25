<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 283.1
     Plan revision: 699ee82141c90e9e88a7ad76f22b99296e5bff0d   Run key: 699ee82141c9-1790326419
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 stub upgrade disables hooks: applied — stub carries a marker; a marked, differing stub is rewritten; no run-time stub check any more.
- 2 retired CwF parts never pruned: applied — phase 4 removes `1[0-9]-cwf-*` parts with no template.
- 3 worktree-scope hooksPath defeats phase 5: applied — effective value re-read; phase 6 only if it resolves to `.githooks`.
- 4 tracked originals removed: applied — kept and reported.
- 5 non-hooks and disabled hooks moved: applied — only allowlisted, executable hooks collected; the rest left and reported.
- 6 `$0`-dependent hooks: applied — warned at move, stated limit in E6.
- 7 nonexistent / relative hooksPath: applied — relative resolved against toplevel; nonexistent has nothing to move.
- 8 failure disposition: applied — `$EXIT_PATH`, re-run converges.
- 9 terminal stdin hangs: applied — `-t STDIN` is empty input.

**Robustness review of the 283.1 design plan (git hook dispatcher)**

Predecessor: the requirements-round robustness report's marker names this lens. All seven of its findings were applied in `b-requirements-plan.md`, and E2–E4 carry them into the design. None is raised again here.

**What I checked**
- The plan against FR1–FR3, NFR4 and NFR5.
- `verified_paths` (`Security.pm:205`) and its truthiness caller (`cwf-manage:844`). Returning a sha256 there is safe: an entry with no digest is already dropped, so an unreadable file's `''` from `compute_file_sha256` cannot match anything.
- `atomic_write_text` (`ArtefactHelpers.pm:146`).
- The typed-exit handling of `cwf-apply-artefacts` (`:487`, `:913-935`).
- git 2.43 behaviour, in a scratch repo:
  - `rev-parse --git-path hooks` honours `core.hooksPath`. It returns a relative value as written, and a path that does not exist unchanged.
  - A `--worktree`-scope `core.hooksPath` overrides a local `.githooks` write.

The dispatcher's fail-closed paths (E2/E3) are sound, and so is the plan-then-act ordering (E4). The findings are about the upgrade path and the edges of the install.

**Findings**

1. **A CwF upgrade that changes the stub disables every hook.** (E3 stub verification, E4 phase 3 "`.githooks/<hook>` exists and differs from the stub")
   - When `hook-stub` changes in a later CwF version, the existing copy differs from the new template. The install then treats it as foreign and skips the hooks step.
   - The dispatcher then checks the old copy against the new recorded hash. The check fails, so every hook exits 2.
   - Nothing tells an earlier CwF stub apart from a project's own file, and the manual repair (delete the copy and re-run) is not documented.
   - Fix: make an earlier CwF stub recognisable, either by a fixed marker line or by keeping a list of retired stub hashes, and have phase 4 rewrite it. Add an upgrade acceptance case.

2. **A CwF part that is retired or renamed is refused on every event, for good.** (E3 "a source with no entry", E4 phase 4)
   - The install writes CwF's current parts but never removes a `1[0-9]-cwf-*` part that no longer has a template.
   - That stale part fails verification, so the hook exits 1 on every event from then on.
   - Fix: in phase 4, remove (and log) any `1[0-9]-cwf-*` part in `.githooks/` whose template no longer exists.

3. **A `core.hooksPath` set at worktree scope defeats phase 5, and phase 6 then deletes the hooks that are still in effect.** (E4 phases 5–6, NFR5)
   - When `extensions.worktreeConfig` is on, a `--worktree` value overrides the local write (confirmed in the scratch repo above). `core.hooksPath` stays pointed at the old directory.
   - Phase 6 then removes the originals from that same directory, so the project's hooks are lost.
   - `GIT_CONFIG_*` and `-c` overrides fall into the same class.
   - Fix: after phase 5, re-read the effective value. Run phase 6 only if it now resolves to `.githooks`; otherwise warn and leave the originals in place. Add a test.

4. **Removing a tracked, in-repo hooks directory breaks other clones.** (E4 phase 6)
   - When the old path is a committed directory (for example `hooks/`), phase 6's deletions reach other clones through a commit.
   - Those clones still have the old `core.hooksPath`, so their hooks stop without any message. This is NFR5 again, across clones.
   - Fix: do not delete originals that are tracked. Report them for the user to remove, or at least warn about this case specifically.

5. **The collect step moves files that are not hooks, and turns on hooks that were disabled.** (E4 phase 3 "every entry … not ending `.sample`"; phase 4 sets `50-repo-default` to `0700`)
   - A non-executable file in the hooks directory is a hook git currently ignores. Moving it with mode `0700` makes it run.
   - A name that is not a hook (`README`, `pre-commit.bak`) gets a stub and a `.d` directory that git never calls. Its original is still removed.
   - Fix: collect only names on E2's allowlist that are executable. Leave anything else where it is and report it.

6. **A moved hook that depends on `$0` breaks.** (E4 phase 4, FR2 "still runs exactly once")
   - One script linked under several hook names that dispatches on `basename "$0"` now sees `50-repo-default`.
   - A hook that finds its helpers with `dirname "$0"` looks in `.githooks/<hook>.d/` and does not find them.
   - Neither case is detected or stated as a limit.
   - Fix: at minimum, state this as a limit in E6. Better, warn during the move when the hook's content mentions `$0`.

7. **Some hooks-path values are unspecified.** (E4 phase 1)
   - `Cwd::realpath` returns undef for a `core.hooksPath` that does not exist, and git itself accepts such a value. The plan does not say what the refuse and inside checks then do.
   - A relative value must be resolved against the toplevel, not the helper's cwd.
   - Fix: state both rules. For example, a hooks directory that does not exist has nothing to move.

8. **A failed write or config command has no stated disposition.** (E4 phases 4–6)
   - Skips are "exit status unaffected", but the plan does not say which typed exit code an I/O failure in phases 4–6 returns.
   - It also does not say whether such a failure aborts `cwf-manage update`. The existing strategies wrap every write in `eval` and return `$EXIT_PATH` (`cwf-apply-artefacts:487`).
   - Fix: name the code, and confirm that a re-run after a partial phase 4 converges. Per-file atomic writes suggest it does, so say so.

9. **Minor: a stdin that is a terminal hangs the dispatcher.** (E2 Execution, "standard input is read once … before any part runs")
   - Run by hand from a shell, the dispatcher blocks waiting for input.
   - Fix: treat an interactive stdin (`-t STDIN`) as empty input.

```cwf-review
state: findings
summary: a CwF upgrade that changes the shared hook stub gets it treated as foreign so every hook is refused; retired CwF parts are never pruned and fail every event; a worktree-scope hooksPath defeats the local config write and the install then deletes the still-active hooks; non-executable or non-hook files get moved and enabled; moved hooks that rely on $0 break silently
```