<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 292
     Review anchor: 8581837117bc38c8972e0d7862e7e8f3d301ca48   Run key: 8581837117bc-1791044920
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Misalignment review: Task 292, implementation-exec

**Degradation:** the set header shows `defects: 1`. The `central-template-pool` applies-when is truncated (`applies-when-truncated`). I read the full condition from `.cwf/docs/abstractions/central-template-pool.md:5`. It covers editing templates, changing which files a task type receives, and acting on a phase set. This change does none of these: `context-manager version` reads one field from a pool template. So the condition is not met. `dropped: 0`. `filtered: wf-phase` withholds an entry on purpose and is not a fault.

### Checked, no finding
- **`.cwf/docs/conventions/hash-updates.md`:** every hashed file that changed has a refreshed sha in the same change, ten in all. The deleted `validate-migration.sh` also lost its entry. `scripts/install.bash` and the `t/` files are not recorded, so they need no refresh.
- **`docs/conventions/perl.md`:** the new `cmd_update` staging uses `CWF::Common::capture_git` with `chdir` rather than `system()`, which settles the earlier plan finding. `use filetest 'access'` is core, and `File::Basename` was already imported in `ArtefactHelpers.pm`.
- **Reuse:**
  - `post_install` reuses `cwf-manage fix-security` instead of a second clamp.
  - The copier vets values through `CWF::Versioning::base_path_checked`. Its own pre-checks are needed because that function stays silent on a non-object parent or a non-string value, by its documented contract.
  - `context-manager version` reads the pool with `template_version`, not `get_template_version`, so the silent default to 1.0 is avoided.
  - The bash twin of `claude_targets_unwritable` is labelled a twin in both places. It is justified because `install.bash` runs before `.cwf/lib` exists.
- **`docs/conventions/design-alignment.md`:** removing `validate-migration.sh` left no live references; only CHANGELOG history mentions it. `cig_software_version` has no consumers.
- **`docs/conventions/cross-doc-references.md`:** the new `INSTALL.md` reference uses the preferred markdown-link form, and its anchor `#limitations-read-before-relying-on-this` matches the heading at `sandboxing.md:48`. The rewritten `:79-81` citation in `cwf-markdown-reader.md` matches the edited file.
- **Conventions checked and not met by this change:**
  - `.cwf/docs/conventions/tmp-paths.md`: the tests use `tempdir(CLEANUP => 1)` fixtures like the rest of the suite. These are not per-task scratch paths.
  - `docs/conventions/git-path-output.md`: test `git status --porcelain -- .cwf/version` compares one literal path and does not parse a path list.
  - `.cwf/docs/abstractions/decimal-hierarchical-numbering.md`: numbering is unchanged, and the subtask case has a test.

### Findings (advisory)

1. **`t/template-copier-base-path.t` re-implements helpers from `CWFTest::Fixtures`, a module it already imports.**
   - `slurp` and `spew` duplicate `read_file` and `write_file`.
   - `$LIVE` duplicates `repo_root()`.
   - `copier` hand-rolls fork, exec and capture, which `run_cmd({ cwd => $repo }, ...)` already does.
   - The sibling test `t/template-copier-stack.t:15-36` uses exactly `write_file`, `read_file` and `run_cmd` for the same copier.
   - The hand-rolled runner returns `$? >> 8`, which is 0 for a child killed by a signal. `run_cmd` returns -1 in that case. So a crashed copier would pass the `is($rc, 0)` checks in the success cases, and only the follow-up `resolve_any` check would catch it.
   - The reason `run_cmd` decodes the status rather than shifting it is stated in `docs/conventions/perl.md` (Capturing git). The same applies here.
   - R2/R3: use the shared helpers.

2. **`t/context-manager-version.t` re-implements `run_cmd`, `write_file` and `repo_root` too, and runs through a shell.**
   - `run` builds a `qx{}` command string by wrapping each argument in single quotes without escaping them, and also uses `$? >> 8`.
   - `CWFTest::Fixtures::run_cmd` runs with no shell. 33 test files use it.
   - The file does not add `use lib "$FindBin::Bin/lib"`, so it cannot reach the fixtures as written.
   - `perl.md`'s rule against interpolating shell captures is scoped to git commands under `.cwf/`. So this is a reuse finding, not a convention breach, but the reasons behind that rule apply.

3. **`cwf-claude-settings-merge` now checks the same conditions twice, with two different messages.**
   - The new preflight refuses a symlinked `.claude`, a symlinked `settings.json` and a non-regular `settings.json`. `read_settings` (`cwf-claude-settings-merge:293-314`) already refused all three in its own wording.
   - Outside `--dry-run` the preflight always fires first. The `read_settings` refusals are now reached only under `--dry-run`.
   - TC-U5b and TC-U5c were changed to expect the preflight's message, so no test now exercises the `read_settings` refusals.
   - Either add a short comment at `read_settings` saying it is the `--dry-run` path, or keep one `--dry-run` symlink test.

```cwf-review
state: findings
summary: two new test files re-implement the shared test helpers (no-shell run_cmd, write_file, repo_root) and hand-roll a status shift that reads a crashed child as success; settings-merge now refuses symlinks twice in two vocabularies
```