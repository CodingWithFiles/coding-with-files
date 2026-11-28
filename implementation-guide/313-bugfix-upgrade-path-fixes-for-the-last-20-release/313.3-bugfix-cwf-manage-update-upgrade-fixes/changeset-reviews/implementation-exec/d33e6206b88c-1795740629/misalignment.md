<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 313.3
     Window start: d33e6206b88c3a6ccd8776899bb6c3a52669acf2   Run key: d33e6206b88c-1795740629
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — as security-1 (Correct)

## Misalignment review: Task 313.3, implementation-exec changeset (round 3)

**Degradation.** The alignment set's header shows `defects: 1`: the `applies-when` for `.cwf/docs/abstractions/central-template-pool.md` is cut short. The part that survives covers templates, task-type file sets and phase sets, and this changeset touches none of them. `dropped: 0`.

**Prior round.** The previous report is for this lens. Both of its findings are resolved:
- **Eval-error fallback.** The new `eval_error()` in `.cwf/scripts/cwf-manage` (line 218) uses the project's `$@ || 'unknown error'` form, the same as the 12 other sites in `.cwf/`. Success is still keyed on `eval { …; 1 }`. All three call sites now share the helper, so the missing chomp is also gone.
- **Lib-dir test.** `t/cwf-manage-update-steps.t` now plants a non-CWF decoy module in `"$FindBin::Bin/../lib"`, which is exactly the string the filter at cwf-manage line 1063 removes, because `$lib` is computed at call time from the localised `$FindBin::Bin`. If the filter is removed, `require CWFDecoyLate` succeeds and `ok(!$main::DECOY_RAN)` fails. The test reuses the existing `CWFTest::Fixtures::write_file` and `File::Temp::tempdir`.

**What I checked, entry by entry**
- **`docs/conventions/perl.md`.** No new shell spawns and no non-core modules. The `follow => 1` manifest read has an exemption in `.cwf/lib/CWF/Validate/PerlConventions.pm`. The exemption is now pinned to the literal manifest path, the same way as its sibling `compute_install_manifest_sha` entry, so the two entries match.
- **`.cwf/docs/conventions/hash-updates.md`.** All three hashed files edited in this window have refreshed sha256 entries: `CWF::Validate::PerlConventions`, `cwf-laydown-prepare` and `cwf-manage`. No modes changed.
- **Reuse:**
  - The exit-5 branch now calls the existing `dirty_records` in list context.
  - The exit-5 branch's failure wording matches the neighbouring `"install.bash laydown failed (exit $code)"` branch.
  - The removal-line allow-list now relies on `CWF::KeptPaths::safe_component` alone.
  - The revised comment at cwf-manage line 81 is accurate: `runtime_matchers` always appends `lock_matchers()` (`.cwf/lib/CWF/KeptPaths.pm` line 77).
  - No existing shared helper does the job of `eval_error`. `CWF::Common::format_error` does something different.
- **`docs/conventions/git-path-output.md`.** No new path-emitting git calls.
- **`docs/conventions/design-alignment.md`.** Nothing renamed, added or removed.
- **Not applicable:** session-hygiene, shell-hygiene, tmp-paths, worktree-process, subagent-tool-selection, cross-doc-references, commit-messages.

Nit, not counted: in `cmd_update` (cwf-manage lines 744–748) the manifest path is now written twice, once as `$path` and once inline in `read_bytes`. `$path` now only feeds the error message at line 757. This follows from the tighter lint exemption, which is the right trade.

## Findings

1. **The `display()` fix for on-disk path bytes covers one of four same-class sites in `cwf-laydown-prepare`.**
   - Line 67 now passes `$rel` through `display()`.
   - In the same `clear_dir`, line 60 (`"cannot inspect $rel: $!"`) and line 71 (`"cannot remove $rel: $!"`) still interpolate the same readdir-derived `$rel` raw.
   - In `make_dirs`, line 107 (`"cannot inspect $src_dir/$n: $!"`) does the same with names read from the release clone.
   - The rest of the helper already routes untrusted names through `display` (lines 35, 37, 124).
   - The result is that a single function prints the same variable sanitised on one branch and raw on the next.
   - Fix: wrap lines 60, 71 and 107 in `display()`, as line 67 is. Lines 81 and 84 (`$dest`) and 91–96 (`$path`) take caller-supplied names and could follow for consistency.

   Grade: Correct, important

```cwf-review
state: findings
findings: 1
security: 1
summary: the laydown helper now sanitises an on-disk name in one removal error but still prints the same readdir-derived names raw in three sibling error messages, one of them carrying names from the release clone
```