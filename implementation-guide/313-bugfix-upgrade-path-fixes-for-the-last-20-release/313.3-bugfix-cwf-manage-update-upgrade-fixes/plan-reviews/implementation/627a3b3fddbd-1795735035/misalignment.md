<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 313.3
     Window start: 627a3b3fddbdd82e1e04903a629a1037618551d8   Run key: 627a3b3fddbd-1795735035
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — as improvements-2 (Correct)
- misalignment-2: applied — as improvements-1 (Simple)
- misalignment-3: applied — print_remaining_steps runs the validator through _run_validator and prints step 7 on unmigrated_count() > 0, a failed run, !pool_read() or undetected_format_tasks() (Correct)

Misalignment review of `/home/matt/repo/coding-with-files/implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/d-implementation-plan.md` (implementation, first round).

**What I checked**
- **Alignment set:** it has one defect. The `applies-when` of `central-template-pool` is truncated, and that entry does not apply here. These entries do apply: `hash-updates.md`, `perl.md`, `git-path-output.md`, `shell-hygiene.md`, `tmp-paths.md` and `standing-requirements.md`. Finding 1 is a breach of `hash-updates.md`.
- **Prior phase (c-, misalignment):** the marker names this lens. Its one finding was to write the list with `CWF::IO::write_bytes` at mode 0600. It has been applied in both c- D4.4 and d- Primary Changes.
- **c-'s final edits in the changeset:** these are D3b, the optional `--list-kept`, the HEAD-sourced `ls-tree` save and `--literal-pathspecs`. They fit the existing code, except for Finding 2.
- **No prior round** for this file. The changeset holds only the c- and d- plan files, so there is no code to apply the changeset rubric to.
- **Code checked at HEAD:** these existing pieces match how the plan uses them:
  - `validate_install_manifest_sha`'s content argument (`cwf-manage:389`)
  - `head_blob`, `dirty_records` and `resuming_update`
  - `CWF::Upstream::source_pairs` and `source_of`
  - `CWF::IO::write_bytes`
  - `CWF::Validate::Workflow::unmigrated_count`
  - the hook's `PLUGINS`, `layer_paths` and `plugin_dir`
  - the cited test files.

  `CWF::DirWalk` is not needed, as c- argued.

## Findings

1. **The plan records a mode of 0400 for the new library module, but library entries carry no `permissions` key.**
   - **What is wrong:** Supporting Changes says "recorded modes per the neighbours (library 0400, helper 0500)". `hash-updates.md` says lib `.pm` modules carry no `permissions` key and are left out of the check. The neighbouring entries confirm this: `CWF::DirWalk` and `CWF::Upstream` record only `path` and `sha256`. The helper's 0500 does match `cwf-apply-artefacts`.
   - **Fix:** register `CWF/KeptPaths.pm` with path and sha256 only, and record 0500 for `cwf-laydown-prepare` alone.

   Grade: Correct, minor

2. **The release-kept-path check is planned twice: once in `cwf-manage` (D3b) and once in `cwf-laydown-prepare` (D4.1). `CWF::KeptPaths` has no function either copy could share.**
   - **What is wrong:** both places do the same thing. They map each kept destination path back to a release source path through `source_of`, `lstat` each leading component in the clone, and refuse on a hit. The module's planned API (`runtime_matchers`, `layer_paths`, `present`, `is_runtime`) does not include this. `present($root, $m)` works on destination paths and does no source mapping, so each caller would write its own version. That is the "parallel implementation" heuristic, applied to a security gate: two copies that can drift apart, while the drift tests cover only the plugin list and the manifest.
   - **Fix:** add one function to `CWF::KeptPaths`, for example `release_hits($clone_dir, $matchers)`, which returns the source paths that hit. Call it from both D3b and D4.1, and unit-test it once in `t/kept-paths.t`.
   - **What it costs:** nothing, beyond one more exported name.

   Grade: Simple, important

3. **`print_remaining_steps` plans its own call to `CWF::Validate::Workflow::validate` with a separate "or dies" branch. `cwf-manage` already wraps that validator, and the module has a completeness signal the plan ignores.**
   - **What is wrong:**
     - `cmd_validate` already runs this validator through `_run_validator` (`cwf-manage:826`). That wrapper requires the module only from a fixed list of names, traps errors, and calls `CWF::TaskPath::rethrow_if_broken`, so a broken tree is reported as a broken tree rather than read as "validator died".
     - The module's comments (Task 307) say `unmigrated_count()` is 0 both when there is nothing to migrate and when nothing was looked at. `pool_read()` and `undetected_format_tasks()` are what tell those two cases apart.
     - As planned, step 7 would be silently left out whenever the pool version could not be read.
   - **Fix:** run the validator through `_run_validator`, or the same `eval` + `rethrow_if_broken` pattern. Print step 7 when `unmigrated_count() > 0`, when the validator fails, or when `!pool_read()` / `undetected_format_tasks()` is non-empty.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: the release kept-path check is planned twice (cwf-manage and the laydown helper) with no shared KeptPaths function; the new library is given a recorded mode although lib modules carry none; the remaining-steps migrate line bypasses the existing trapped validator wrapper and its pool-read completeness signal
```