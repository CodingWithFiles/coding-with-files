<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 292
     Review anchor: 8581837117bc38c8972e0d7862e7e8f3d301ca48   Run key: 8581837117bc-1791044920
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

The changeset mostly reuses what already exists. I have four advisory findings: one real `R3` simplification in the template-copier, two smaller cuts, and test helpers that duplicate `CWFTest::Fixtures`.

**Already reused, no finding:**
- **Install clamp:** `install.bash` calls the existing `cwf-manage fix-security` rather than adding a new permission clamp.
- **Template version:** `context-manager version` reads the pool template with the existing `CWF::WorkflowFiles::template_version`, not the reader that defaults to `1.0`.
- **Staging `.cwf/version`:** `cwf-manage update` stages it through `CWF::Common::capture_git`; no hand-rolled `system()` remains.
- **Base-path vetting:** the copier calls `base_path_checked` instead of copying its allowlist.
- **Dead script:** `validate-migration.sh` is deleted outright rather than repaired.
- **Twin writability checks:** nothing in `.cwf/lib` already checks writability under `.claude/` (I searched for `-w`, `filetest` and the symlink refusals). The bash copy in `install.bash` is needed because a fresh install runs before `.cwf/lib` exists.
- **`read_settings` kind checks** in `cwf-claude-settings-merge`: the new preflight overlaps them, but they are still the only guard under `--dry-run`, so they are not dead.

**Findings:**

1. **template-copier refusal block (`template-copier-v2.1`, `construct_destination`), `R3`.** It has six refusal branches plus a `base_path_checked` call whose only purpose is to echo a value that has already been vetted. Every outcome is the same refusal: anything other than absent, `''` or `implementation-guide`, under either spelling, is refused.
   - One loop over the two key spellings would do. For each: the container must be a hash, and the value must be a non-ref equal to `''` or `implementation-guide`, or refuse naming the key.
   - Dropping the echo also removes the `use CWF::Versioning qw(base_path_checked)` import and the whole `CWF::Versioning.pm` comment hunk. It also stops the two-line output (the `warn` from `base_path_checked` followed by the refusal) that the `../x` and `.claude/x` tests have to match.
   - The cost is that the message no longer repeats a value the user wrote themselves. That is an owner call.

2. **`apply_embedded_block` (`cwf-apply-artefacts`) looks up the installed entry twice.** It calls `find_entry($manifests->{installed}, $id)` in the new marker-less branch (line 733) and again a few lines later (line 755). One lookup above the new branch, reused by both, does the job.

3. **New tests re-implement `t/lib/CWFTest/Fixtures.pm` helpers.**
   - `t/template-copier-base-path.t` already imports `CWFTest::Fixtures`, but hand-rolls `slurp`/`spew` (same as Fixtures `read_file`/`write_file`). Its `copier` sub is a fork/exec with captured streams, which `run_cmd({cwd => $repo}, …)` already provides.
   - `t/context-manager-version.t` hand-rolls `write_file` and a shell-quoted `qx` `run`; Fixtures `write_file` and `run_cmd` (no shell) cover both. Its `$copy` `cp -rp` of `.cwf/` overlaps `install_cwf`.
   - `reseal` in `t/install-bash-reinstall.t` pulls in `Digest::SHA` where `CWF::ArtefactHelpers::compute_file_sha256` already exists.
   - Together this is roughly 40 lines that could be removed.

4. **Nit: `use filetest 'access'` appears twice in `claude_targets_unwritable` (`ArtefactHelpers.pm`).** The pragma is lexically scoped, so one line at the top of the sub covers both `-w` tests.

```cwf-review
state: findings
summary: mostly reuses existing code (fix-security, template_version, capture_git, base_path_checked); the copier's six-branch base-path refusal collapses to one loop over both key spellings, one installed-manifest lookup is done twice, and new tests re-implement the shared test fixtures' file and command helpers
```