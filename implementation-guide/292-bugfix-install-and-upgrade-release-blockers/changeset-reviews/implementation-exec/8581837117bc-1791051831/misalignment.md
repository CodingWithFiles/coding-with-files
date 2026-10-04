<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 292
     Review anchor: 8581837117bc38c8972e0d7862e7e8f3d301ca48   Run key: 8581837117bc-1791051831
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

The changeset fits the project's conventions and abstractions. Two small reuse slips remain, both in test code.

**Alignment set is incomplete.** The set reports `defects: 1`: `central-template-pool` has a truncated `applies-when`. I checked that entry anyway, because the change reads a pool template. A clean result on the other entries is limited by this.

**Entries checked and met:**
- **`.cwf/docs/conventions/hash-updates.md`:** every edited hashed file has its sha refreshed. That covers the markdown-reader reference, `sandboxing.md`, `ArtefactHelpers.pm`, `Versioning.pm`, `context-manager.d/version`, `cwf-apply-artefacts`, `cwf-claude-settings-merge`, `cwf-manage`, `migrate-v1-to-v2.sh` and `template-copier-v2.1`. The deleted `validate-migration.sh` has its manifest entry removed. No recorded permissions changed.
- **`docs/conventions/perl.md`:** the new Perl sticks to core modules (`use filetest` is a core pragma; `File::Basename` was already imported). `cmd_update` stages the version file with `CWF::Common::capture_git` and a `chdir`, not a backtick or `system()`. The two new test files declare `use utf8`.
- **`docs/conventions/design-alignment.md`** (removing a helper): the only remaining mentions of `validate-migration.sh` are in `CHANGELOG.md`, which is exempt history. `migrate-v1-to-v2.sh` was reworded, and the `cwf-markdown-reader.md` row's line citation `:79-81` matches the script.
- **`docs/conventions/cross-doc-references.md`:** the new `INSTALL.md` reference uses the preferred markdown-link form. Its anchor `#limitations-read-before-relying-on-this` matches the heading in `sandboxing.md`.
- **`.cwf/docs/abstractions/central-template-pool.md`:** `context-manager version` now takes the current version from the pool template via `CWF::WorkflowFiles::template_version`. It fails with exit 1 if that can't be read, rather than defaulting silently. This fits "one pool, one source of truth" and settles the earlier design-plan finding about the silently-defaulting reader.
- **Reuse elsewhere:** the bash and Perl `.claude` checks are a deliberate twin pair. The installer runs before CwF's Perl is laid down, and a test checks the two give the same message on every branch. The copier now refuses a non-default `base-path` without its own validator, and the `Versioning.pm` comment says so. `read_settings` still has its own symlink checks, but that is now the stated guard for `--dry-run` and is tested. Error text follows the existing `[CWF] ERROR: …` / `exit 2` style in the copier.

**Not applicable:** session-hygiene, worktree-process, decimal numbering, structural-map inheritance, task-nesting and commit-messages; nothing in the change meets their conditions. git-path-output doesn't apply because `git add -f -- .cwf/version` names a single path rather than reading a list of paths. Tests use `File::Temp`, as other tests do, so tmp-paths raises nothing.

**Findings (advisory):**
1. `t/template-copier-base-path.t`, `make_repo`, copies `.cwf/` itself with `system('cp', '-a', …)` plus `chmod -R u+w`. `CWFTest::Fixtures::install_cwf` (`t/lib/CWFTest/Fixtures.pm:480`) already does this copy and also provisions manifest paths. The sibling new test `t/context-manager-version.t` uses `install_cwf`, and Pass 2 item 6 says both files were moved onto the shared fixtures. This one wasn't for its tree copy.
2. `t/install-bash-read-tree.t`, the bash-versus-Perl twin subtest, creates directories with `system('mkdir', '-p', …)` and `die` on failure. The core `File::Path::make_path` does this without starting a process, and the other test files in this change use it. Trivial.

```cwf-review
state: findings
summary: production code reuses existing helpers and follows conventions; one new test copies the .cwf tree by hand instead of using the shared install_cwf fixture, and another shells out to mkdir where make_path would do
```