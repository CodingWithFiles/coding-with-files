<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 295
     Review anchor: 4c83e1d40ba646379e92c86913d6bd1c9225c886   Run key: 4c83e1d40ba6-1791132565
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Improvements review: Task 295 implementation-exec changeset, round 2

**What I checked.** I read the full changeset, the round-1 improvements report and the implementation-plan improvements report, so I don't repeat findings already taken or declined. I compared the diff with the existing code it touches:
- in `cwf-manage`: `_manifest_records`, `_read_hashes_data`, `_error_line`, and the existing eval/`rethrow_if_broken` sites;
- in `CWF::Validate::Security`: `verified_paths`;
- in `CWF::TaskPath`: `enumerate_tasks`, `_base`, `resolve_task_root`, `find_base_dir`, `resolve_any` and `trap_unreadable`;
- other uses of `--git-path` in `.cwf/`;
- the test helpers in `t/cwf-manage-section-refs-guard.t`, `t/cwf-manage-phase-set-history.t` and `CWFTest::Fixtures`.

**What reuses existing code well.** Round 1's findings 1–3 are applied:
- the copier has one `refuse_create` and one `task_root`;
- `refuse_identifier_collision` takes the dirname from `settle_destination`;
- TC-3 and TC-4 now carry the byte-identical-index checks, and the stale wording is gone.

Beyond that:
- The private-index change removes the END block, the signal handlers and the PID guard without adding any new machinery.
- The `rev-parse --path-format=absolute --git-path` call follows `CWF/GitHooks.pm:273`.
- The collision walk is built on `enumerate_tasks`, `trap_unreadable` and `diag_path`.
- `_run_validator` reuses `_error_line` and `rethrow_if_broken`.

I did not raise again the items the owner declined: table-driven validator calls, `git_check` → `run_quiet`, and a shared copier fixture. The new test-local helpers (`stub_reader`, the `T295::Empty` overload package) each exist twice now, which is below the Rule of Three.

**Findings (advisory):**

1. **The new manifest-lookup containment in `cwf-manage` can never report anything (R3).** This is the eval around `_manifest_records` (cwf-manage:895-901), plus `$lookup_error` passed as a new `_validate_tree` parameter (:913, :940) and the third "checker skipped" wording (:1086).
   - `_manifest_records` cannot die on its own: `_read_hashes_data` returns errors instead of dying (its decode is inside an eval), and `verified_paths` (Security.pm:350) accepts any structure.
   - The only way it can die is its `require CWF::Validate::Security` re-attempting a module that failed to compile.
   - In that case `$validator_ok{Security}` is already 0, and the `$why` chain checks `!$validator_ok{Security}` before `defined $lookup_error`. So the lookup-error wording never prints, and a broken tree cannot come from reading the manifest.
   - The gate already has the guard it needs. Replace the lines with `my $reader_recorded = $validator_ok{Security} && _manifest_records($git_root, $reader);`. That removes about 8 lines, one parameter and one wording branch, and the gate's behaviour does not change.
   - Trade-off: the eval would protect against a future `_manifest_records` that can die. Today that is the same exposure as any other line of `cwf-manage`.

2. **`return unless -e $base;` in `refuse_identifier_collision` (template-copier-v2.1) repeats what `enumerate_tasks` already does, and handles one case less strictly (R3, R1).**
   - `enumerate_tasks` → `_base` → `resolve_task_root` (TaskPath.pm:164-173) already returns an empty list when the root is absent. It returns empty only on ENOENT, and raises Unreadable on any other `lstat` failure, which the existing `trap_unreadable` path turns into a refusal.
   - `-e` is also false on EACCES. In that case it would skip the check silently instead of refusing.
   - Fix: drop the line and let `enumerate_tasks` decide. The first-task case still returns an empty list.
   - Note: EACCES would need an unsearchable directory above `implementation-guide`, which is unlikely, so the main gain is removing a redundant line.

```cwf-review
state: findings
summary: cwf-manage's new eval around the reader's hash-manifest lookup, its error variable and its "lookup failed" wording can never fire, because the only possible die is a Security module load failure that the validator-ok gate already reports; the copier's -e early return repeats enumerate_tasks' own absent-root handling and skips the check silently on EACCES
```