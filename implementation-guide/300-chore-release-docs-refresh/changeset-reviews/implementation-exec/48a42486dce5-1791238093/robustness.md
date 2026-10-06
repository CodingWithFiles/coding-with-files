<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 300
     Review anchor: 48a42486dce5bb94baa461017ee5bf1d290acafa   Run key: 48a42486dce5-1791238093
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Robustness review: Task 300 implementation-exec changeset

Most of this changeset is prose, with few code paths, so I focused on the parts where a failure has consequences.

**Clean:**
- **Anchor rename.** `#canonical-step-sets` became `#default-phase-sets`. Every shipped link and the rubric test (`t/task-type-inference-rubric.t`) were updated, and outside `implementation-guide/` no stale anchor is left.
- **Hash refresh.** `.cwf/install-manifest.json` and `script-hashes.json` were refreshed for the edited rules file, glossary and abstraction doc. f- records the files back at 0400 and validate passing.
- **Cross-references in the re-added BACKLOG entries.** "Extend backlog-manager modify to amend entry bodies…", "Artefact dest allowlist is a prefix match…" and "Remove the v2.0 workflow-file format…" all exist.
- **Factual claims checked against code:**
  - COMMANDS.md: `check-merges`, `validate --verbose`, `approve-phase-set` and `update-phase-baseline` are all dispatched in `cwf-manage:1758-1762`.
  - CWF-PROJECT-SPEC.md: `main_branch` is refused when not a string (`Versioning.pm:87`), and `trunk` is reported as obsolete (`Validate/Config.pm:32,123`).
  - The README skip table matches the rubric.
  - `task-workflow.d/{create,delete,next-num}` and `workflow-manager.d/{control,gate,status}` match what is on disk.
  - `wf-phase.md` exists.

The fragile paths are all in the new manual-install text in INSTALL.md. `scripts/install.bash:231-235,293-298` is the reference: it runs the symlink guard through `|| die`, before any removal or laydown, and only over roots it has confirmed exist.

### Findings

1. **The symlink guard does not actually stop anything** (diff: INSTALL.md Method 1 at lines 179-180 and Method 2 at lines 243-247).
   - "stop if this fails" is only a comment. In a pasted block the next commands still run.
   - In Method 1, `git fetch` / `read-tree` / `checkout-index` then run anyway, and `checkout-index` writes the escaping symlink into the user's working tree. In Method 2, `cp -r` copies it as-is.
   - The previous round's Robustness 1 fixed the same problem for the commit (`fix-security && git commit`). The guard was added afterwards (Security 2) without that chaining.
   - Fix: chain the guard into what follows (e.g. a `set -e` subshell, or `&&`) so a failure stops the block, as `install.bash` does.

2. **Method 2 Update deletes the old install before checking the new source** (diff: INSTALL.md line 280, "Run Remove, then Install").
   - Remove runs `rm -rf .cwf .cwf-skills .cwf-rules .cwf-agents` first. If the new source then fails the symlink guard or `fix-security`, the user has no working install and no rollback.
   - `install.bash:293` says outright that the guard runs "BEFORE any destructive removal".
   - Fix: run the guard on the new source first, then Remove, then the rest of Install.

3. **The guard passes when a root is missing** (diff: INSTALL.md Method 2 lines 245-247; helper `cwf-check-tree-symlinks:109`).
   - The helper skips any root that does not exist (`next unless -d $src  # caller filters`). `install.bash` filters roots before calling it; the manual commands do not.
   - So a mistyped root such as `.claude/agent` is skipped silently and the guard still exits 0, with nothing to show that tree was never checked.
   - Lower severity than 1 and 2. Fix options: say the guard ignores missing roots, or have the doc check each root exists before calling it.

4. **The recovery advice after a failed `fix-security` is incomplete for Method 1** (diff: INSTALL.md lines 210-213).
   - It says to remove the `cwf-*` links, but not to unstage the laid-down trees (`git rm -r --cached <prefix>`) or delete them from the working tree.
   - The untrusted trees are left staged. A retry then fails, because `read-tree` refuses to overlay an existing prefix (the block's own comment at line 188 says so).

5. **A broken anchor was added in this changeset** (diff: `f-implementation-exec.md:261`). The disposition links `task-type-inference.md#canonical-step-sets`, the anchor this same changeset renames, so the link is dead. Low severity because it is in task history, but it is the only stale reference left.

### Not a finding (advisory, could be made more robust)

The spec now states plainly that `cwf-manage validate` does not check `versioning.main_branch`, so a non-string value passes validate and only fails at runtime. That gap already existed and is now documented correctly; adding a validate check would move the failure earlier.

```cwf-review
state: findings
summary: manual INSTALL steps fail open - the symlink guard is not chained so a failure does not stop the block, Method 2 Update deletes the old install before checking the new source, a missing root passes silently, and recovery after a failed fix-security leaves untrusted trees staged
```