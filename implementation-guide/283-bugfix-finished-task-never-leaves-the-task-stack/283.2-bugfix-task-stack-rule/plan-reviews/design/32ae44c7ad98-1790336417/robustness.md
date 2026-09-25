<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 283.2
     Plan revision: 32ae44c7ad9839740de8ff139b1452f6ab08183d   Run key: 32ae44c7ad98-1790336417
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- `--dry-run` renames in re-install mode: applied — its own guard in the removal phase; test added in the plan.
- Non-regular files counted as stranded: applied — `-f && -x`; the dangling-link check is first-install only.
- Stub clash stops the step: applied — a per-hook reason in re-install mode.
- `unknown` undifferentiated: applied — causes `git` and `unlistable`, each with its install behaviour stated.
- Worktrees silently lose a moved hook: applied — per-hook "not committed" warning via `git ls-files` in re-install mode.

Robustness review of the 283.2 design plan (`c-design-plan.md`, round 2).

**What I checked.** The prior-round input's marker names robustness. All five of its findings are recorded as applied, and the current file bears that out: D17 now takes the root from `rev-parse --show-toplevel` in the payload's `cwd`, with no fallback. D16 now has `cause` and an explicit check order. D15 now makes the part a no-op when `CWF_STACK_OP` is set, before it loads anything, and has the creation skills judge success by the branch name. The stated limit now covers the commits between 283.1 and 283.2. I have not raised any of these again.

This round mostly adds `stranded`, `stranded_hooks` and D18 (FR12). I checked D18 against `cwf-apply-artefacts`: `_hooks_resolve` at 981–1046, `_hooks_collect` at 1078–1154, `_hooks_configure` at 1254–1285 and `_hooks_remove` at 1287–1327. I also checked it against `CWF::GitHooks::hook_kind`, against FR11, FR12 and NFR3 in the requirements, and against D8 in the parent design (rebase is already covered there).

**Findings**

1. **In the already-`.githooks` mode, `--dry-run` would rename the user's hooks.** Today the only dry-run guard for moves is in `_hooks_configure`, at 1258–1263. That guard logs "would rename" and sets `done`. But `_hooks_configure` returns at line 1256 whenever `already` is true, which is before it reaches that guard. `_hooks_remove` has no dry-run check, so in re-install mode it would run the `rename` to `.cwf-moved` for real. D18 says `--dry-run` "changes nothing". The integration point it lists ("the already-`.githooks` return before the removal phase") is exactly where this breaks, and the plan does not say so. Fix: in D18, state that re-install mode needs its own dry-run path, either a guard in `_hooks_remove` or the dry-run branch moved above the `already` return. Add a test that runs `--dry-run` with a stranded hook and asserts `.git/hooks` is unchanged.

2. **`stranded_hooks` accepts things that are not regular files, so one of them can fail the whole step.** It counts any name `hook_kind` knows that passes `-x` after `stat`. A directory passes `-x`. A FIFO or other special file can too. Today's code requires `-f $path && -x _` (line 1108), and its comment at 1116 warns that reading a FIFO blocks. D18's `_hooks_move_refusal` checks only links for "not a regular file". So a plain directory or FIFO named `pre-commit` in `.git/hooks` would:
   - get FR11's stranded message at every session start, although git never runs it;
   - pass the refusal and reach `read_file_raw`. A directory there dies, and `apply_hooks_dispatch`'s eval turns that into `EXIT_PATH`, failing the whole hooks step and blocking CwF part updates, which is what FR12's "per hook, not per step" forbids. A FIFO would hang the install.

   Fix: define a stranded hook as a regular file (following a link) that is executable, which matches 283.1's test. With that rule a dangling link is also never a candidate in re-install mode, so D18 should say that the dangling-link check applies to first install only.

3. **A hook that clashes with an existing `.githooks/<hook>` still stops the whole step.** A moved hook is added to `%stub` (line 1138). If `.githooks/<hook>` already exists and is not CwF's stub (for example, a project hook committed straight into `.githooks`), `_hooks_collect` calls `_hooks_skip` for the whole step (1141–1147). That is the per-step blocking FR12 forbids once the path is `.githooks`. D18's list of refusal reasons leaves this check out. Fix: in re-install mode, make "the stub slot is taken by a file that is not CwF's stub" a per-hook reason in `_hooks_move_refusal`. The hook gets a warning and is left where it is, and the rest of the step runs. Add an FR12 acceptance case for it.

4. **The install cannot tell a directory it could not list from a git read it could not make.** D16 step 3 maps a failed listing of `<common>/hooks` to `unknown`, the same state as a failed git read. D16 also says the install's preparation step now reads `hooks_state`, and today a failed read there skips the whole step (1014–1022). D18 wants an unlistable `<common>/hooks` to be only a warning, with the step going on. With one undifferentiated `unknown`, the install has to either skip the whole step (breaking FR12 and blocking part updates) or carry on past a real git read failure. Fix: give `unknown` a cause, such as `read_failed` versus `list_failed`, or have `hooks_state` return `on` with `stranded => undef` for a failed listing. Then state which one the install acts on and which one FR11 keeps silent for.

5. **In a linked worktree, a re-install move leaves the other worktrees silently without the hook.** `<common>/hooks` is shared by every worktree, but `.githooks/` is read per work tree (see the comment at 1312–1315). A re-install in worktree A writes `A/.githooks/<hook>.d/50-repo-default`, uncommitted, and renames the shared original to `.cwf-moved`. From then on, the main checkout and every other worktree run the hook nowhere. FR11 there sees nothing stranded, so it stays silent. The existing "`.githooks/` is not committed" warning (1318–1324) fires only when the whole directory is untracked. In re-install mode `.githooks/` is already tracked, so the warning never fires. This breaks FR12's "no project hook silently left unrun" in this project's normal worktree workflow. Fix: in re-install mode, check whether each moved hook's new files (the `50-repo-default`, and the stub when it is new) are tracked. When they are not, warn per hook that other worktrees and clones do not run it until it is committed. Add a linked-worktree case to FR12's acceptance tests.

Everything else in the plan is sound for this lens:
- D15's failure paths, including the `$FindBin::Bin/../../.cwf/lib` resolution;
- D16's check order, with the override tested before `managed`;
- D17 failing open and staying silent;
- a failed rename after a successful write, which is idempotent on the next run.

```cwf-review
state: findings
summary: re-running the install on a clone already using .githooks would rename hooks under --dry-run and can still fail the whole hooks step (non-regular files counted as stranded, a clash with an existing .githooks stub, an unlistable hooks directory reported as the same unknown state as a failed git read), and moving a shared .git/hooks hook in one worktree leaves every other worktree silently running none of it
```