<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 313.3
     Window start: 0a6cbd3bd6a1887e38c2d0509fb340fef9e1ca3b   Run key: 0a6cbd3bd6a1-1795739626
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — eval_error() uses the project's `$@ || 'unknown error'` form, success still keyed on eval { ...; 1 } (Simple)
- misalignment-2: applied — as security-1 (Correct)

## Misalignment review: Task 313.3, implementation-exec changeset (round 2)

**Degradation.** The alignment set's header shows `defects: 1`: the `applies-when` for `.cwf/docs/abstractions/central-template-pool.md` is truncated. The visible part covers templates, task-type file sets and phase sets, and this changeset touches none of them. `dropped: 0`.

**Prior round.** The previous report is for this lens (misalignment). Its one finding is resolved:
- `cmd_update` now reads the manifest with `read_bytes($path, follow => 1)`, and that call has a matching exemption in `.cwf/lib/CWF/Validate/PerlConventions.pm`.
- `validate_install_manifest_sha` now takes bytes only, and the dead disk branch is gone.
- `compute_install_manifest_sha` is left with one caller, the writer.

**What I checked, entry by entry**
- `docs/conventions/perl.md`:
  - `cwf-laydown-prepare` reads `remove_tree`'s error in File::Path's documented `{file => msg}` shape and passes the name through `display`.
  - No new shell spawns or non-core modules.
  - The `follow => 1` read has its exemption entry.
- `.cwf/docs/conventions/hash-updates.md`: every hashed file this changeset edits has its sha256 refreshed: `CWF::KeptPaths`, `CWF::Upstream`, `CWF::Validate::PerlConventions`, `cwf-laydown-prepare` and `cwf-manage`. No modes changed.
- Reuse:
  - `CWF::Upstream::dests()` now holds the four directories once. `installed_dirs` (cwf-manage) and `_dests` (KeptPaths) are gone, and nothing else in `.cwf/`, `scripts/` or `t/` still maps `source_pairs` by hand, apart from the drift test.
  - `CWF::KeptPaths::update_lock()` is now the only place that defines `.cwf/.update.lock`.
  - The removal-line allow-list reuses `KeptPaths::safe_component`.
  - The exit-5 path reuses `dirty_records`, and the resume fallback reuses `lock_matchers`.
- `docs/conventions/git-path-output.md`: no new path-emitting git calls in production code.
- `docs/conventions/design-alignment.md`: nothing renamed or added.
- Not applicable: session-hygiene, shell-hygiene, tmp-paths, worktree-process, subagent-tool-selection, cross-doc-references, commit-messages.

Nit, not counted: removing `installed_dirs` left two blank lines in a row in `.cwf/scripts/cwf-manage` (lines 215–216).

## Findings

1. **The new eval-error fallback is written differently from the project's idiom, in three places.**
   - `.cwf/scripts/cwf-manage` lines 222, 369 and 779 use `length($@ // '') ? $@ : 'unknown error'`.
   - The other 12 sites in `.cwf/` use `$@ || 'unknown error'`: `CWF::ArtefactHelpers`, `CWF::ReportPreserve`, `cwf-checkpoint-commit`, `cwf-set-status`, `cwf-record-reviewers` and others.
   - The two forms differ only when `$@` is exactly `"0"`. `die` never produces that for a string, because it appends " at … line N." or keeps the `\n`.
   - The real fix from the earlier best-practice finding, keying success on `eval { …; 1 }`, is correct and should stay.
   - Fix: keep `eval { …; 1 }` and use `$@ || 'unknown error'` for the message.

   Grade: Simple, minor

2. **The new test for "a non-CWF module loaded late does not come from .cwf/lib" cannot fail.** This is at the edge of this lens; I raise it because the test is the only evidence offered for the `@INC` lib-dir drop.
   - `t/cwf-manage-update-steps.t` loads cwf-manage with `do()`, so `$FindBin::Bin` is the test's `t/`.
   - So cwf-manage's `$lib` is `t/../lib`. It does not match the test's own `.cwf/lib` `@INC` entry, which is built with `File::Spec->catdir` from `t/`.
   - Also, `Text::Abbrev` is a core module that `.cwf/lib` does not contain. The assertion therefore passes whether or not the `grep { ref $_ || $_ ne $lib } @INC` filter exists.
   - In production the filter does work: `$lib` is the same string `use lib` adds.
   - Fix: make the test plant a non-CWF module in the directory the filter actually removes. Then the assertion fails if the filter is removed.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: three new eval-error fallbacks use a length test where the codebase's twelve other sites use the plain or-default idiom, for no behavioural gain; and the test for keeping late-loaded modules out of the release's lib dir passes even without the guard
```