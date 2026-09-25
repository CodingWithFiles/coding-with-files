# git hook dispatcher - Implementation Plan
**Task**: 283.1 (feature)

## Task Reference
- **Tracker ID**: internal-283.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: feature/283.1-git-hook-dispatcher
- **Template Version**: 2.1
- **Review Anchor**: da1c99e1f2478986631e284d97f9f8c4702115ad
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement git hook dispatcher following the approved design and requirements.

This plan replaces the parent's Step 2
(`implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/d-implementation-plan.md`)
for this subtask. It follows this subtask's `c-design-plan.md`: E1–E6, as amended by
A1–A4, wherever the two differ. Test cases live only in `e-testing-plan.md`; each
step below cites them by TC id.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

- **Tests first.** Each step's tests are written first and shown failing before its
  code (b AC1).
- **Temp repos.** They come from `t/lib/CWFTest/Fixtures.pm` (`create_git_repo`),
  never a hand-rolled `git init`.
- **Git isolation, in every test that runs git.** Each such test uses `local %ENV` to
  set `HOME` and `XDG_CONFIG_HOME` to its temp directory, sets
  `GIT_CONFIG_NOSYSTEM=1`, and deletes every `GIT_CONFIG_*` variable. A global-scope
  case writes only `$HOME/.gitconfig` inside that temp directory. `HOME` is used
  rather than `GIT_CONFIG_GLOBAL` because `capture_git` scrubs `GIT_CONFIG_GLOBAL`
  (c A3). No test reads or writes the developer's real git config, or this
  repository's.

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/cwf-git-hook-dispatch`: new, `0500` (E2, E3, A1).
- `.cwf/templates/install/githooks/hook-stub`: new, `0400` (E1).
- `.cwf/lib/CWF/Validate/Security.pm`:
  - `verified_paths` returns path → sha256 (E3);
  - the `.githooks/` dest exception requires `id` = `git-hooks` together with
    `kind` = `hooks-dispatch` (A4);
  - the `.githooks/` copy check inside `validate` (E3, A2).
- `.cwf/scripts/command-helpers/cwf-apply-artefacts`:
  - the `.githooks/` dest exception, granted by the entry's `@INVENTORY` strategy
    (A4), in the path check at `:250-270`;
  - an `@INVENTORY` row: `git-hooks` → `hooks-dispatch`;
  - a `%STRATEGY` entry: `apply_hooks_dispatch` (E4, A1, A3).
- `.cwf/install-manifest.json`: a `git-hooks` entry,
  `{id, kind: hooks-dispatch, source: .cwf/templates/install/githooks/, dest: .githooks/}`.

### Supporting Changes
- `.cwf/security/script-hashes.json`:
  - new entries for the dispatcher (`0500`) and `hook-stub` (`0400`);
  - refreshed hashes for `cwf-apply-artefacts`, `install-manifest.json` and
    `Security.pm`, per `.cwf/docs/conventions/hash-updates.md`, restoring recorded
    permissions after each edit.
- `INSTALL.md`: a git-hooks section (E6).
- `.claude/skills/cwf-init/SKILL.md`: a pointer from step 6b. The file is not
  hash-recorded.
- `docs/conventions/design-alignment.md` §1: a `.githooks/` row and an
  install-template row.
- Tests:
  - `t/cwf-git-hook-dispatch.t` (new);
  - `t/cwf-apply-artefacts-hooks.t` (new). It is separate from
    `t/cwf-apply-artefacts.t` because every case needs a real git repo, where that
    file's `build_installed` makes a plain tempdir. It takes nothing from that file
    beyond the idea of a small `run_helper`;
  - additions to `t/validate-security.t`.

## Implementation Steps
### Step 1: Setup
- [ ] Confirm the `pre-commit` framework's generated-hook marker line from upstream
      (`pre_commit/resources/hook-tmpl`), fetched read-only, and record the exact
      string in f-implementation-exec.md. **If the fetch is refused or fails, stop
      and ask the owner.** Do not guess the marker, and do not ship without it.

### Step 2: `verified_paths` and the allowlists (TC-V1–TC-V3)
- [ ] In `verified_paths`, change the value `1` to `$entry->{sha256}`.
- [ ] Add the A4 exception to both mirrors, each with a comment naming the other.

### Step 3: Dispatcher (TC-D1–TC-D10)
- [ ] The test runs a copy of the dispatcher in a temp repo, at
      `.cwf/scripts/command-helpers/`. Beside it go a copy of this repo's `.cwf/lib`
      and a fixture `.cwf/security/script-hashes.json`, so `FindBin` and
      `use lib "$FindBin::Bin/../../lib"` both resolve inside the fixture.
- [ ] Implement `cwf-git-hook-dispatch`:
  - `use utf8`, strict and warnings.
  - The `FindBin` root.
  - A fixed hook list: githooks(5), minus `proc-receive`, `fsmonitor-watchman` and
    A1's push-time hooks.
  - `opendir`, then the name filter, then a bytewise sort.
  - `lstat` for regular files; `-x`.
  - Stdin slurped `:raw` unless `-t STDIN`.
  - Per-part verification immediately before each `fork`. It decodes
    `script-hashes.json` once, looks up with
    `CWF::Validate::Security::verified_paths`, and hashes with
    `CWF::ArtefactHelpers::compute_file_sha256`.
  - `pipe`, `fork`, `exec`; `local $SIG{PIPE}='IGNORE'`; `POSIX::_exit(127)` after a
    failed `exec`.
  - The `waitpid` status is collected, and a summary line printed per failure.
  - There is no test seam: the `-t STDIN` guard is checked by hand at testing-exec
    (TC-D10).
- [ ] Register the dispatcher in `script-hashes.json` (`0500`).

### Step 4: Stub (TC-S1)
- [ ] Write `hook-stub`: `#!/bin/sh`, `# cwf-git-hook-stub`, then
      `exec .cwf/scripts/command-helpers/cwf-git-hook-dispatch "${0##*/}" "$@"`.
- [ ] Register it (`0400`).

### Step 5: `validate` check of the `.githooks/` copies (TC-V4–TC-V9)
- [ ] Implement inside `validate`, per A2:
  - reuse `Security.pm`'s own `_sha256`, the decoded manifest `validate` already
    holds, and `verified_paths` for the expected hashes; no second manifest parse;
  - `lstat` each entry;
  - read `core.hooksPath` through `CWF::Common::capture_git`;
  - report through `_violation`.

### Step 6: Install strategy (TC-I1–TC-I16)
- [ ] Implement `apply_hooks_dispatch` as a plan-then-act routine, with one sub per
      E4 phase (`_hooks_resolve`, `_hooks_collect`, `_hooks_write`,
      `_hooks_configure`, `_hooks_remove`):
  - `_hooks_resolve` applies A3's environment check first.
  - Every write goes through `CWF::ArtefactHelpers::atomic_write_text` with an
    explicit mode: `0500` for stubs and parts, `0700` for `50-repo-default`.
    Directories are created `0700` first.
  - Source templates are gated on their recorded hashes: `verified_paths` plus
    `compute_file_sha256`.
  - Every git call uses `capture_git`.
  - Logging uses `log_info` and `log_warn`. Every name from a directory listing,
    and every link target, is passed through the same `s/[\x00-\x1f\x7f]/?/g`
    substitution as `cwf-apply-artefacts:145` (and `CWF::TaskPath::_diag_path`).
- [ ] Add the manifest entry and the `@INVENTORY` row.
- [ ] Refresh the hashes.

### Step 7: Documentation
- [ ] Write the `INSTALL.md` git-hooks section, covering E6's list, A1's push-time
      limit and A3's environment skip.
- [ ] Add the `cwf-init` step 6b pointer.
- [ ] Add the `design-alignment.md` §1 rows.

### Step 8: Validation
- [ ] `prove -r t/`: no new failures. The known `t/backlog-roundtrip-live.t` failure
      is pre-existing.
- [ ] `.cwf/scripts/cwf-manage validate`: OK. Fix permission drift on sight. Surface
      a sha256 violation; never smooth it.
- [ ] The self-hosting one-off (E5) belongs to g-testing-exec, not here.

## Code Changes
### Before
```perl
# Security.pm, verified_paths
            $paths{ $entry->{path} } = 1;
```

### After
```perl
            $paths{ $entry->{path} } = $entry->{sha256};
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Plan Review — implementation

Plan revision reviewed: `b2e5b7b98b338b4b1b628e9fddb913cc5563489a`
Run key: `b2e5b7b98b33-1790326832`

### Improvements Review

**State**: findings

Summary: hash-refresh step names a skill file that has no hash entry; terminal-stdin test offers a pty option core Perl lacks and otherwise adds a test seam to the dispatcher for a non-required behaviour; full test-case lists duplicated in the implementation plan will drift from the testing plan

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.1-feature-git-hook-dispatcher/plan-reviews/implementation/b2e5b7b98b33-1790326832/improvements.md`

### Misalignment Review

**State**: findings

Summary: .githooks dest exception keyed on manifest kind, which nothing reads while @INVENTORY id picks the writer, so another strategy could write hooks; plan also leaves unnamed the design's reuse points (verified_paths, compute_file_sha256, atomic_write_text) and names an uncallable control-byte strip

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.1-feature-git-hook-dispatcher/plan-reviews/implementation/b2e5b7b98b33-1790326832/misalignment.md`

### Robustness Review

**State**: findings

Summary: moving an existing push-time hook (pre-receive, post-receive, update) under a relative .githooks path silently disables it, as measured; validate flags a project's own hooks in .githooks as sha256 violations; capture_git's env scrub hides the -c and GIT_CONFIG overrides the post-config re-read is meant to catch; tests leak the developer's global git config

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.1-feature-git-hook-dispatcher/plan-reviews/implementation/b2e5b7b98b33-1790326832/robustness.md`

### Security Review

**State**: findings

Summary: tests setting global git config would rewrite the developer's real ~/.gitconfig (no GIT_CONFIG_GLOBAL isolation in the fixture); validate's .githooks check skips symlinked hook entries that git still runs; the stdin tty test seam must not be an env var or argv; stub/part 0500 modes are untested

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.1-feature-git-hook-dispatcher/plan-reviews/implementation/b2e5b7b98b33-1790326832/security.md`

### Best-Practice Review

**State**: no findings

Summary: implementation plan follows the versioned .githooks/core.hooksPath single-dispatcher pattern, leaves hook-manager-owned projects in place with a documented direct call, writes tests first with negative cases, and passes stdin through raw with explicit exit-status handling

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Executed in f- (`aec2042f`). The deviations and the two review rounds are recorded
there.

## Lessons Learned
See `j-retrospective.md`.
