# cwf-manage update upgrade fixes - Implementation Execution
**Task**: 313.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.3-cwf-manage-update-upgrade-fixes
- **Template Version**: 2.2
- **Review Anchor**: 30563b1a3668cfcbaae28b519c583df731117046
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–5 of d-, in order; results below.

## Step Results

### Step 1: Setup
- **Planned**: read the fixture builders and confirm the `CWF::IO`/`CWF::Upstream` APIs.
- **Actual**: done. The four installer/update tests each copy the working `.cwf/` into
  their fixture release, so that release carried this repo's own runtime files.
- **Deviations**: none.

### Step 2: Core implementation
- **Planned**: `CWF::KeptPaths`, `cwf-laydown-prepare`, `install.bash`, `cwf-manage`.
- **Actual**:
  - `.cwf/lib/CWF/KeptPaths.pm` (new): `runtime_matchers`, `lock_matchers`,
    `layer_paths`, `present` (path → `{type, leaf}`), `is_runtime`, `release_hits`,
    `safe_component`. The manifest is decoded through `CWF::IO::decode_text`, as the
    Perl I/O rule requires.
  - `.cwf/scripts/command-helpers/cwf-laydown-prepare` (new): release check (exit 5),
    clear, 0700 directories, optional `--list-kept` via `write_bytes` 0600, body in
    `eval { $rc = run(); 1 } or do { … exit 1 }`.
  - `scripts/install.bash`: `laydown_prepare` (exit 5 with its own advice);
    `install_read_tree` saves kept index entries from `HEAD` (else the index) under
    `--literal-pathspecs`, `checkout-index` under `( umask 0277 … )`, restores with
    `update-index --index-info`, which dies on failure; `install_copy` runs the helper
    and `( umask 0277; cp -R "$src/." "$dest/" )`; the forced `rm -rf` and the
    `chmod u+rx` raise are gone.
  - `.cwf/scripts/cwf-manage`: `dirty_records($git_root, $matchers)` (D2, the
    `:(exclude)` gone, pathspec from `installed_dirs()`); `parse_matchers`;
    `marker_text`/`parse_marker` (D7); `resuming_update` returns
    `(1, $matchers, $record)` from `HEAD`'s manifest (D2a); `kept_present`,
    `restore_lines`/`restore_block` (D5); `created_kept_lines` (D3);
    `refuse_kept_release` (D3b and exit 5, both wordings); `cmd_update` reads the
    manifest bytes once, runs `release_hits` right after the clone's checkout and before
    its dry-run, takes the before set, preloads `CWF::Validate::Workflow` under `eval`,
    writes marker v2; `$refuse_tampered` prints one line per command;
    `print_remaining_steps` (D6) with the `@INC` hook and the broken-tree trap.
- **Deviations**:
  - `print_remaining_steps` shows no step 7 when there is no `implementation-guide/`:
    the validator then returns before reading the pool, so `!pool_read()` would show
    step 7 on every repo without tasks.
  - Step 6's line begins "Check the install:", so its name matches `INSTALL.md`'s.
  - `$refuse_tampered` prints its lines and exits 1 itself, rather than through
    `die_msg`, so each command stands on its own line (NFR2).
  - `t/lib/CWFTest/Fixtures.pm` gains `strip_runtime_files`, called by the five
    fixture builders that copy the working `.cwf/` and run `install.bash`
    (`install-bash-read-tree`, `install-bash-reinstall`, `cwf-manage-update-end-to-end`,
    `cwf-manage-update-migrate`, `version-records-commit-sha`): the new release check
    (correctly) refused those fixtures, which carried this repo's runtime files.

### Step 3: Testing
- **Planned**: the e- cases; `prove -rQ t/` green.
- **Actual**: new `t/kept-paths.t`, `t/cwf-laydown-prepare.t`,
  `t/cwf-manage-update-steps.t`; additions to `t/cwf-manage-check-clean-tree.t` (AC1),
  `t/install-bash-read-tree.t` (AC2, AC3, AC6 by both methods; stop-and-resume;
  failing `update-index`), `t/cwf-manage-update-end-to-end.t` (TC-3 both wordings with
  a dry-run sentinel, TC-4/TC-7 end to end, TC-5); `t/upstream-pins.t` rewritten for
  the new pathspec. Full suite: see Actual Results.
- **Deviations** (not covered as e- named them):
  - TC-4's "stopped part-way, then the resumed run refuses" variant has no end-to-end
    case; the record it relies on is covered by the D7 round-trip and the
    `created_kept_lines` unit cases.
  - TC-8's "a false-valued exception exits 1" is covered by the idiom plus a
    true-valued failure (an unsafe pair); no false-valued die is injected.
  - TC-7 runs the printed lines without a shell, as the suite's no-shell rule requires
    (it has no exemption set): `CWFTest::Fixtures::run_printed_line` splits words,
    honours `'…'` and the one `| xargs -0` pipe, and dies on any other shell syntax,
    so a printed line needing more fails its test.
  - TC-6 checks modes after the full install, skipping `.cwf/version` (written after
    the laydown under the process umask), rather than stopping before the repair
    passes; that file's 0644 under umask 022 also shows the umask did not leak.

### Step 4: Documentation
- **Actual**: `INSTALL.md`: step 2 states the runtime-file exemption, the kept files
  and the printed steps, and adds the exit-5 case; the sha256 case says the refusal
  prints the lines; § "Undoing an uncommitted upgrade" carries the four rendered lines
  and explains the `-e` exclusions and the `rm` lines; Methods 1 and 2 state the
  process-umask laydown. Drift tests compare the restore block and the step names.

### Step 5: Validation
- **Actual**: `script-hashes.json`: `CWF::KeptPaths` (path, sha256), `cwf-laydown-prepare`
  (0500), `cwf-manage` refreshed after its last edit; HEAD's `cwf-manage` matched its
  recorded hash before this task. `cwf-manage validate` OK.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `eff2b8a41de1-1795781243`

### Security Review

**State**: no findings

Summary: the laydown helper now escapes every error message once in its top-level handler, covering the release-supplied and on-disk names left raw last round; the cwf-manage manifest and resume-marker errors escape their details, and the recorded hashes and modes match the files

### Best-Practice Review

**State**: findings

Summary: both earlier gaps are closed, but the new exit-5 test passes even if the re-run advice is dropped again, the laydown helper's terminal-escape fix has no test, and four per-die escapes remain beside a new comment saying messages are escaped only once

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/changeset-reviews/implementation-exec/eff2b8a41de1-1795781243/best-practice.md`

### Improvements Review

**State**: findings

Summary: the earlier duplicated manifest path is fixed; the laydown helper still escapes three error messages itself although its top-level handler now escapes every one, and the kept-paths listing error a few lines above the newly converted one still prints the raw eval error instead of the shared eval_error helper

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/changeset-reviews/implementation-exec/eff2b8a41de1-1795781243/improvements.md`

### Robustness Review

**State**: findings

Summary: both earlier gaps are closed and the exit-5 test now separates a changed tree from a refusal; the kept-file listing and version-file write still print a raw eval error, and two marker messages a raw path, beside the site sanitised this round

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/changeset-reviews/implementation-exec/eff2b8a41de1-1795781243/robustness.md`

### Misalignment Review

**State**: findings

Summary: the laydown helper now sanitises every error message once in its top-level handler, but three die sites still sanitise their own names first, against the new comment, and one of them garbles the non-ASCII system error text it is joined to

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/changeset-reviews/implementation-exec/eff2b8a41de1-1795781243/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
`prove -rQ t/`: Files=183, Tests=3826, Result: PASS. `cwf-manage validate`: OK.

## Lessons Learned
Fix a finding's class at its choke point, not the instance named: the extra rounds came from sibling instances.

## Review: Owner Choice (Waived)

**State**: waived

owner: round 4 fixes are small follow-ons (escaping tidy-up, two test assertions); g- security and best-practice reviewers see them

```text
round eff2b8a41de1-1795781243 digest-of-round 8d49fc00830d
superseded re-review
digest 4b31c9876cde
```
