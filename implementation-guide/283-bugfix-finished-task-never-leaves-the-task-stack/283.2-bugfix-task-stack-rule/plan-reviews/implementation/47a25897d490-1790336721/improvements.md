<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 283.2
     Plan revision: 47a25897d490c2ff8a24a6234c8e52f45f496cd3   Run key: 47a25897d490-1790336721
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- New ls-files call and second warning: applied — `_hooks_tracked` on the new `50-repo-default`; the existing per-move warning gains the "not committed" clause.
- Second dry-run guard: applied — the "would rename" report and suppression move into `_hooks_remove` for both modes; `t/cwf-apply-artefacts-hooks.t` must pass unchanged as the proof.
- Harness note: the injection detector fired on this report in the parent's channel (pattern `settings-json`, on the passage naming `.claude/settings.json`). The bytes here are the pre-neutralisation form.

**Improvements review: 283.2 d-implementation-plan.md (implementation), round 2**

**What I read**
- The prior plan files: 283.2's `a-task-plan.md`, `b-requirements-plan.md` and `c-design-plan.md`, all in full. I opened none of 283's parent files, and no finding below needs them.
- The prior-round improvements report, whole. Its marker names the improvements lens, plan type implementation.
- The design-phase improvements report, whole. Its marker names the improvements lens, plan type design.
- The worktree change record, whole.
- The committed change record, in part: only its header and the start of its diff. It is a single commit that creates the file, so the worktree diff holds this round's changes.
- No source-history artefacts. I read the current code directly: `cwf-apply-artefacts` lines 925–1324, the `CWF::GitHooks` symbols, the subs in the `task-stack` helper, and the `cwf-new-task` skill. None of the 39 paths that were not supplied was needed.

**Last round's findings, checked against the current file.** Both have been applied.
- `_within` is now moved and exported as `within`, and `_hooks_tracked` imports it (lines 57–58 and 104).
- Step 1 now records only the inference output and cites the existing snapshot (lines 108–110).

The design-round findings also carry through: `hook_blocked` is the single stat-only test, and `unknown` is split into `git` and `unlistable` (lines 50–58, 135–145).

**What is new this round:** D18 (re-install mode) and the `stranded` verdict. I checked both against the code. Step 4a reuses the existing collect, write and remove phases, as D18 intends. The new test files have no existing equivalents: there are no `t/taskstack*`, GitHooks-state or delete-stack tests today. `t/template-copier-stack.t` follows the existing `template-copier-*` pattern of sibling test files.

**Finding 1: the new per-hook "not committed" warning is new code and a second warning, when an existing function and an existing warning already cover it.**
- **Where:** § Files to Modify, the `cwf-apply-artefacts` bullet: "a per-hook 'not committed' warning from `git ls-files`" (lines 60–61). Step 4a's last test case.
- **What is wrong:**
  - `_hooks_tracked($p, $path)` (`cwf-apply-artefacts:1168–1174`) already runs `git ls-files` on one path, after the containment check. The destination `.githooks/<hook>.d/50-repo-default` sits inside the work-tree root, so it passes that check unchanged.
  - `_hooks_remove` already prints one warning per moved hook (1307–1310: "…came from your private hooks directory; review it before committing it").
  - As written, the plan leaves the implementer to add a third `ls-files` call site and a second warning line for every moved hook.
- **Do instead:**
  - Name `_hooks_tracked` on the destination path as the check.
  - When it returns 0, add the clause "other worktrees and clones will not run it until it is committed" to the existing per-move warning.
  - Do the same for a new stub, if D18's "(and a new stub)" is kept.
- **Trade-off:** the existing warning line becomes conditional. In return there is no new git call site, and the user gets one message per hook, not two (`R3`, `R2`).

**Finding 2: a second dry-run guard for renames, where the existing one could be moved.**
- **Where:** § Files to Modify: "with its own dry-run guard in the removal phase" (line 60). Step 4a, the `--dry-run` case.
- **What is wrong:**
  - Today the only "would rename" report is in `_hooks_configure`'s dry branch (1258–1263). That branch also sets `done`, so `_hooks_remove` never runs under `--dry-run`.
  - Adding a guard to `_hooks_remove` for re-install mode leaves two places that report and suppress the same rename, one per mode. That is the drift D18 cites as its reason for one refusal function.
- **Do instead:**
  - Move the "would rename" report and the rename suppression into `_hooks_remove`, for both modes.
  - `_hooks_configure`'s dry branch then only reports "would set core.hooksPath" and does not set `done`.
  - `_hooks_remove`'s whole-directory "not committed" warning (1316–1324) needs the same dry-run check.
- **Trade-off:**
  - This touches a first-install path that the plan says stays unchanged.
  - `t/cwf-apply-artefacts-hooks.t` should still pass, because the printed text is the same. But the guarantee then comes from the tests passing, not from the code being untouched.
  - If the author would rather keep the first-install code byte-identical, the second guard is defensible. The plan should then say so, and say why.

Otherwise the plan is lean for this lens:
- It cites 283's steps rather than restating them.
- It writes `.claude/settings.json` through the existing merge.
- It reuses the existing move pipeline, `dir_entries` and `atomic_write_text`.
- It names the helper subs it removes.

```cwf-review
state: findings
summary: the install's new per-hook "not committed" warning adds a third git ls-files call and a second warning per moved hook, when the existing tracked-path helper and per-move warning already cover it; the re-install dry-run adds a second rename guard instead of moving the existing one into the removal phase
```