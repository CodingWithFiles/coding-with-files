<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 292
     Review anchor: 8581837117bc38c8972e0d7862e7e8f3d301ca48   Run key: 8581837117bc-1791044920
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Robustness review: Task 292 implementation-exec changeset

**What I checked.** I read all of the production code in the diff and checked it against the surrounding code. Files: `CWF::ArtefactHelpers` predicate and message, the `install.bash` bash twin and `post_install`, `cwf-manage cmd_update`, `cwf-claude-settings-merge`, `cwf-apply-artefacts apply_embedded_block`, `template-copier-v2.1 construct_destination` and `context-manager.d/version`. The tests and docs I only skimmed.

**What holds up:**
- **Preflight timing.** All three writers refuse before any side effect:
  - `cmd_update` refuses before `$update_in_progress=1`, and its lock is released when the process exits.
  - settings-merge refuses before it reads anything, and `--dry-run` stays usable.
  - `install.bash` refuses after the git-root and existing-install checks.
- **Lexical scope of `use filetest 'access'`.** It is correct in both places it is used.
- **Perl and bash twins agree** on edge cases: dangling symlink, a file sitting where an ancestor directory should be, and a fresh repo with no `.claude`.
- **`context-manager version` has no silent default.** It calls `template_version`, not `get_template_version`, and exits 1 if the pool template can't be read. `FindBin` resolves correctly because the dispatcher `exec`s the subcommand.
- **The no-block CLAUDE.md insert** only happens when the source sha was verified at `:695-701`. Dry-run is respected, and `_write_container` adds the missing newline separator.
- **`fix-security` runs before the version write and is fatal.** Every manifest path is under `.cwf/`, so a missing-file "unfixable" result can't abort a normal install.
- **The copier refuses before any directory is created**, and it never echoes a value the allowlist hasn't passed.

**Findings**

1. **One remedy for several causes, and for some it fails again on re-run.** Locations: `ArtefactHelpers.pm` `claude_targets_message` (changeset ~L115-125) and the bash twin's message in `install.bash` `check_prerequisites` (~L1435-1441).
   - The predicate refuses for four reasons: `is a symlink`, `is not a regular file`, `is not a directory`, and `not writable`.
   - Every reason gets the same header ("read-only to this process … sandbox") and the same remedy: "Re-run this same command from your own terminal, outside Claude Code."
   - For the symlink and kind reasons, and for a `0400` `settings.json` outside the sandbox, that re-run hits the identical refusal and the user is given no way forward.
   - Some of this is a behaviour change. A symlinked `.claude`, `.claude/skills`, `.claude/rules` or `.claude/agents` used to install or update by writing through the link. Now it is refused, and the message points at the wrong fix.
   - A `0400` `settings.json` in a writable `.claude/` used to succeed via rename; the new file-level `-w` check now refuses it. That check is needed to detect the bind mount, so the stricter check is acceptable. The remedy is not.
   - Suggested fix: give each reason its own remedy, or add a line such as "if you are already outside Claude Code, fix the listed path (restore write permission, or replace the symlink/non-file)".

2. **A failure to stage the version file sends the user to a full reinstall.** Locations: `cwf-manage cmd_update`, the `git add -f -- .cwf/version` call (~L600-606), and the same call in `install.bash post_install` (~L1477-1479).
   - In `cmd_update` the failure goes through `die_msg` while `$update_in_progress` is 1. That prints the "partial state … consider a fresh install" banner.
   - But at that point the laydown, artefacts, settings merge, permission clamp and version write have all succeeded. Only `git add -f .cwf/version` is left to do.
   - The likely cause is temporary: another git process holding `index.lock`. A one-line manual `git add` would fix it, but the user is sent to `CWF_FORCE=1` reinstall instead.
   - The `install.bash` message ("failed to stage .cwf/version") gives no recovery step at all.
   - Suggested fix: name the exact command to run, and in `cmd_update` either clear `$update_in_progress` before this step or warn rather than die.

**Advisory (not findings)**
- The new marker-shape abort in `apply_embedded_block` (~L707-715) fires inside `run_apply_artefacts`, which runs after the `install.bash` laydown. The user therefore gets the partial-state banner for a condition that could have been checked before laydown. The existing prompt-`abort` path already has the same shape, so this is a chance to make the update more robust, not a new class of problem.
- Updating from an older `cwf-manage` (no preflight) to the new `install.bash`: the target's preflight says "Nothing was changed", and the old `cwf-manage` then prints its "partial state" banner. This is a one-off, transitional contradiction.
- The copier refuses `"directory-structure": null` as "must be an object" (~L361-364), while `base_path_checked` treats a non-object as silent. This is a minor inconsistency and fails safe.

```cwf-review
state: findings
summary: the .claude/ refusal tells the user to re-run outside Claude Code even when the cause is a symlink, wrong file kind or file mode, so the re-run fails the same way; a failed git add of .cwf/version after an otherwise complete update shows the partial-state, reinstall banner
```