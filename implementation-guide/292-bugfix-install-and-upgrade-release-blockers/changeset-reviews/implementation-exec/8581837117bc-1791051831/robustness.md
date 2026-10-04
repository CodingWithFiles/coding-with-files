<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 292
     Review anchor: 8581837117bc38c8972e0d7862e7e8f3d301ca48   Run key: 8581837117bc-1791051831
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Robustness review: Task 292, implementation-exec changeset

**What I checked.** I read the changeset at `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-292/security-review-changeset-implementation-exec.out`, then each path it touches in context:
- `.cwf/scripts/cwf-manage`: `cmd_update`, `cmd_fix_security`, `apply_exact_perms_or_die`, `run_apply_artefacts`
- `scripts/install.bash`: `check_prerequisites`, `create_cwf_symlinks`, `install_read_tree`, `post_install`
- `.cwf/scripts/command-helpers/cwf-apply-artefacts`: `apply_embedded_block`, `_split_block`, `_wrap_legacy_block`
- `CWF::Common::capture_git`, `CWF::ArtefactHelpers::atomic_write_text`, `CWF::WorkflowFiles::template_version`
- the copier refusal and the `context-manager.d/version` head

**What holds up:**
- **Writability check, Perl and bash versions.** Both use access(2): Perl via `use filetest 'access'`, bash via its own `-w`. So a read-only mount is caught. Symlink is checked first, then kind, then writable. An absent target is judged by its nearest existing ancestor, and that walk ends at the root (`.` in settings-merge, the absolute git root in cwf-manage). The `_` stat cache is never reused after an access-based test. The bash loop has already confirmed cwd is the git root, so its relative paths are sound.
- **`cmd_update`.** The new refusal comes after the lock and before `$update_in_progress = 1`. The `exit 1` releases the lock, and nothing has changed by then. The `git add -f` uses `capture_git`, whose decoded status reports a crashed child as -2, not 0. The failure branch clears the flag on purpose, so the message names the one step left.
- **Settings-merge.** `atomic_write_text` already unlinks its temp file when the rename fails, and the new refusal stops that path from being reached in the sandbox.
- **`apply_embedded_block`.** The marker-count check refuses before `_split_block` can pick an arbitrary span. An unverified source with no sha still goes to the prompt (abort when there is no TTY).
- **Copier.** It handles a non-object section, a JSON null, a non-scalar value and the legacy snake_case key. All exit 2 before anything is created.
- **`context-manager version`.** A missing pool template exits 1 and names the path; it is never silently defaulted. I found no remaining consumer of `cig_software_version` or `validate-migration.sh`.

**Findings**

1. **The fix-security failure message is wrong on a reinstall.** In `scripts/install.bash` `post_install` (changeset lines ~1727–1737), a failed `cwf-manage fix-security` removes the `cwf-*` skill, rule and agent links, then says "nothing was registered". That is true on a fresh install. On a `CWF_FORCE=1` reinstall, the earlier install's `.claude/settings.json` hook registrations and armed agent-scope are still in place. Those hooks run scripts under `.cwf/scripts/`, which is now the tree that just failed its own manifest, while the links that made the install usable are gone. The message misstates the state the user has to recover from. Fix: either word it to cover "earlier hook registrations remain and point into this tree", or make the claim depend on there having been no previous install. On the `cmd_update` path this is less of a problem, because the partial-state banner that follows is accurate.

2. **The marker-shape refusal fires after laydown on the update path.** The new check in `apply_embedded_block` (changeset lines ~704–715) returns `EXIT_ABORT`. On `cwf-manage update` it runs inside `run_apply_artefacts`, which is after `install.bash` has already replaced the tree. So a lone, repeated or reversed CwF marker in the user's `CLAUDE.md` now turns into a half-done update: new tree on disk, `.cwf/version` not rewritten, partial-state banner. The `.claude/` refusal in the same diff was placed so that nothing changes before it fires; this one was not. The count also ignores code fences, so a `CLAUDE.md` that merely quotes the marker text in a fenced block is refused. Refusing is the right call. The cheap improvement is to run the same count in `cmd_update`'s checks before the laydown starts, so this case also leaves the tree untouched.

**Advisory only (not findings)**
- **Copier.** It refuses spellings that mean the same as the default, such as `implementation-guide/` or `./implementation-guide`, where before they were silently accepted. The message gives the remedy, so this fails safe; normalising those spellings would be more forgiving.
- **First upgrade from an older cwf-manage.** If the installed cwf-manage predates this task, the new `install.bash` refusal fires after the old cwf-manage has set its in-progress flag. The user sees "Nothing was changed." followed by the old partial-state banner telling them to do a fresh install. This diff cannot fix that, because the old code is what runs. It could be noted in INSTALL.md's update section.

```cwf-review
state: findings
summary: on a forced reinstall the failed integrity check removes CwF's skill links but leaves earlier hooks pointing into the tree that failed its manifest, while its message says nothing was registered; a malformed CLAUDE.md marker is refused only after an update has replaced the tree, leaving it half-applied
```