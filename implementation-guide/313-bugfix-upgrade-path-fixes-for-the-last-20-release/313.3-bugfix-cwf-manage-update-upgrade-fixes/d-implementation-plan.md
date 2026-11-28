# cwf-manage update upgrade fixes - Implementation Plan
**Task**: 313.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.3-cwf-manage-update-upgrade-fixes
- **Template Version**: 2.2
- **Review Anchor**: b51d91b373fb9b9dd62b0705b3714d62e24eaf60
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement cwf-manage update upgrade fixes following the approved design and requirements.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends Simple and Efficient (a new module and helper, a longer
  `cmd_update`) to buy Correct (kept files survive, a release cannot plant one unnoticed,
  owner-only laydown) and Useful (no hand-committed ignore line, the steps left
  printed).
- **Expected size**: 600 production edit-lines (module ≈170, helper ≈120, `cwf-manage`
  ≈210, `install.bash` ≈50, `INSTALL.md` ≈50); tests counted separately.
- **Existing code (from a-)**: see c-.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/KeptPaths.pm` (new) — c- D1: `runtime_matchers($text)`,
  `layer_paths()`, `present($root, $m)`, `is_runtime($path, $m)`, and
  `release_hits($clone_dir, $m, @pairs)`: the one implementation of the FR3 release
  check (kept destination paths mapped back to source paths through the pairs, each
  leading component `lstat`ed in the clone), returning the hits. The plugin-directory
  constant (`bash`, `agent-scope`); destinations from `CWF::Upstream::source_pairs`.
- `.cwf/scripts/command-helpers/cwf-laydown-prepare` (new) — c- D4: release check
  through `release_hits` with its own `<src>:<dest>` arguments (exit 5), clear, 0700
  directories, optional `--list-kept` via `CWF::IO::write_bytes` 0600,
  `eval { ...; 1 } or` exit 1.
- `.cwf/scripts/cwf-manage` —
  - `dirty_records($git_root, $matchers)`: the D2 filter; the `:(exclude)` goes.
  - `resuming_update`: parses `HEAD`'s manifest once the marker's `HEAD` matches;
    fails closed without one; returns the matchers and the decoded record (D2a, D7).
  - `cmd_update`: ordinary-update matchers from the installed manifest bytes, passed
    through `validate_install_manifest_sha`'s content argument (D2a). The trusted
    release check (D3b) calls `release_hits($clone_dir, …, CWF::Upstream::source_pairs)`
    right after the clone's checkout and **before** the clone's
    `cwf-apply-artefacts --dry-run`, so a refused release runs no code. Its refusal
    has the two wordings the dry-run failure already has: on an ordinary update,
    nothing changed and the marker is removed; on a resume, the stopped update is
    still on disk, the marker stays and the D5 restore is printed. Then the before
    set (D3); marker v2 (D7); exit 5 mapping (D4.1); `print_remaining_steps` (D6) on
    success and on the staging-failure exit.
  - Before the installer runs, `cmd_update` preloads the running version's
    validator with `eval { require CWF::Validate::Workflow; 1 }`, keeping the Task 295
    rule that a validator that will not compile costs only its own check: on failure
    the update carries on and `print_remaining_steps` shows step 7 as "not looked
    at". The preload alone does not keep laid-down code out: modules in the tree
    `require` others on first call (`CWF::Validate::Templates`, `CWF::DirWalk`, …),
    which would resolve to the new release. So `print_remaining_steps` also runs the
    validator under a localised `@INC` whose first entry is a hook that dies for any
    `CWF/` path for which `exists $INC{...}` is false (a failed compile leaves the key
    present but undef, and Perl then refuses the re-`require` itself). A load the
    preload missed fails the run, and step 7 is printed (c- D2a). The header comment
    says why.
  - `$refuse_tampered`: removal lines for created kept paths, the restore from a new
    `restore_lines($matchers)`, the FR8 lines; one line per printed command.
  - `print_remaining_steps($git_root)`: D6 text. Runs the already-loaded validator
    through `_run_validator` under the `@INC` hook above and
    `local $CWF::TaskPath::TRAP_BROKEN_TREE = 1`, so a broken task tree dies into the
    trap (caught with `is_broken_tree`) instead of `exit 65` after a completed update.
    A failed run is read from `$validator_ok{Workflow}`, not the rows returned. Step 7
    is printed when `unmigrated_count() > 0`, when the run fails, when `!pool_read()`,
    or when `undetected_format_tasks()` is non-empty: "not looked at" errs towards
    showing it. A broken tree adds one line naming `cwf-manage validate`. Nothing here
    changes the update's exit status.
- `scripts/install.bash` — `install_read_tree` and `install_copy` per c- D4; exit 5
  with its own advice; errexit-safe capture of the helper's status; the stale clear
  comment rewritten.

### Supporting Changes
- `INSTALL.md` — FR9: step 2's dirty-tree line; step 3 names the remaining-steps
  output; § "Undoing an uncommitted upgrade" gets the four D5 lines (the runtime
  exclusions added to `clean` and `status`); § "Method 1" and § "Method 2" say the
  manual laydown runs under the process umask with `fix-security` as the clamp.
- `.cwf/security/script-hashes.json` — register `CWF/KeptPaths.pm` and
  `cwf-laydown-prepare`; refresh `cwf-manage`. The library entry carries `path` and
  `sha256` only, as every `CWF::*` library entry does (`hash-updates.md`); the helper
  records 0500, as `cwf-apply-artefacts` does.
- `t/kept-paths.t` (new): matcher validation, one-component `*`, leading-component
  `lstat`, `release_hits`, drift against the hook's `PLUGINS`/`plugin_dir` and the
  manifest.
- `t/cwf-laydown-prepare.t` (new): release refused (exit 5, tree unchanged); clear
  spares kept files; 0700 directories; an empty kept list; a `.cwf` symlink as a
  leading component; a component named `*`; a false-valued exception exits 1.
- `t/install-bash-read-tree.t` (additions): tracked kept file stays tracked and
  unchanged; stop after the clear, then resume, and the tracked kept file is still
  tracked; a failing `update-index` makes the laydown die; modes before the repair
  pass (D4).
- `t/cwf-manage-check-clean-tree.t`, `t/cwf-manage-update-end-to-end.t` (additions):
  the e- cases for D2, D3, D3b (including its resume wording and that the clone's
  dry-run never runs on a refusal), D5, D6 and D7. D6 also: after a laydown,
  `print_remaining_steps` adds no `CWF/` entry to `%INC`, and a lazy load it would
  have made fails and shows step 7; a broken task tree on the success path and on
  the staging-failure path prints the steps and keeps the update's exit status; a
  preload that fails to compile still lets the update finish, with step 7 printed.

## Implementation Steps
### Step 1: Setup
- [ ] Read `t/cwf-manage-update-end-to-end.t` and `t/install-bash-read-tree.t` fixture
  builders; reuse them for the new cases rather than a new fixture.
- [ ] Confirm `CWF::IO::read_bytes`/`write_bytes`/`display` signatures and
  `CWF::Upstream::source_pairs`/`source_of`.

### Step 2: Core Implementation
- [ ] `CWF::KeptPaths` with its unit test first (`t/kept-paths.t`): component
  validation, one-component `*`, leading-component `lstat`, drift against the hook's
  `PLUGINS`/`plugin_dir` and the manifest's `gitignore-entries`.
- [ ] `cwf-laydown-prepare` with `t/cwf-laydown-prepare.t`.
- [ ] `install.bash`: the two methods, exit 5.
- [ ] `cwf-manage`: D2/D2a, D3/D3b, D7, `$refuse_tampered`, exit 5, D6.
- [ ] Error handling: every new failure path names its remedy in one line; none
  prints a `\` continuation.

### Step 3: Testing
- [ ] The e- cases, each red before its code where it can be.
- [ ] `prove -rQ t/` green.

### Step 4: Documentation
- [ ] `INSTALL.md` per FR9; the drift tests compare its restore lines and step names
  with the code's.
- [ ] Module and helper headers say why (kept set, trust boundary D3a), not what.

### Step 5: Validation
- [ ] Hashes registered and refreshed in the same commit; `cwf-manage validate` OK.
- [ ] The f- review rounds.

## Code Changes
### Before
```perl
my ($output, $code, $detail) = CWF::Common::capture_git({ chdir => $git_root },
     'status', '--porcelain', '-z', '--untracked-files=all',
     '--', '.cwf', '.cwf-skills', '.cwf-rules', '.cwf-agents',
     ":(exclude)$UPDATE_LOCK_REL");
```
```bash
git rm -r --cached --quiet --ignore-unmatch -- "$dest" >/dev/null \
    && rm -rf -- "$dest" || die "failed to clear prefix $dest before laydown"
```

### After
```perl
# porcelain -z as before, without the exclude; then drop each untracked record
# that is_runtime() and lstat() says is a regular file.
```
```bash
# cwf-laydown-prepare clears (sparing kept files) and makes directories 0700;
# git rm --cached stays; checkout-index runs in ( umask 0277; ... ).
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Review: implementation

Run key: `19ead4c1113a-1795735437`

### Improvements Review

**State**: no findings

Summary: the new guard that stops the remaining-steps check loading newly laid-down library code, and the broken-task-tree trap, reuse existing validator and trap code; working out the migration step before the laydown would miss the new template version, so nothing smaller exists

### Misalignment Review

**State**: findings

Summary: the new pre-laydown preload of the workflow validator is an unguarded require, so a validator that fails to compile aborts the whole update instead of only showing the remaining-steps check as not looked at; wrap it in eval

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/plan-reviews/implementation/19ead4c1113a-1795735437/misalignment.md`

### Robustness Review

**State**: no findings

Summary: both earlier robustness gaps are closed: library loads after the laydown now fail the remaining-steps check, which shows the migrate step, and a broken task tree there is trapped without changing the update's exit status; failure is read from the validator-ok flag

### Security Review

**State**: no findings

Summary: the remaining-steps validator now runs behind an @INC hook that refuses any library module not loaded before the laydown, with a test, so no laid-down release code runs in the trusted update process; earlier security findings stay applied

### Best-Practice Review

**State**: no findings

Summary: the round-3 additions follow the Perl sources: the broken-tree flag is localised and set in one statement, the module-load guard is undone after the validator run, a refused load counts as a failed run, and the false-exception catch idiom is still in place

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Steps followed; three test shapes changed, recorded in f-.

## Lessons Learned
Plan a revert-and-run check for each regression test.
