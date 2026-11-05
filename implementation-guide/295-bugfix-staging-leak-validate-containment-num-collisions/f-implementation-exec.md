# Staging leak, validate containment, num collisions - Implementation Execution
**Task**: 295 (bugfix)

## Task Reference
- **Tracker ID**: internal-295
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/295-staging-leak-validate-containment-num-collisions
- **Template Version**: 2.2
- **Review Anchor**: 4c83e1d40ba646379e92c86913d6bd1c9225c886
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Owner Decisions (after plan review)
- **NFR1 relaxed**: one added `git rev-parse` per `security-review-changeset` run is
  accepted.
- **a-task-plan success criterion 1** reworded to "never changes the live index"
  (commit `c2c83fb4`).
- **D4 accepted**: the new-task skill's freed-number wording is corrected in this task.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: D1 — private index in `security-review-changeset` (FR1)
- **Planned**: tests first; scratch resolution moved up; unlink → copy → export
  `GIT_INDEX_FILE` before the first index-reading call; END block, handlers and
  `@UNTRACKED_TO_RESET`/`$MAIN_PID` deleted; `POSIX::_exit` in `git_check`; comments;
  hash.
- **Actual**: done as planned.
  - **Fail-first on the baseline**: TC-295-A1 (normal exit), A2 (exit 2), A3 (unwritable
    `.git`) and A5 (unreplaceable private index) all failed.
  - TC-295-A6 (stale leftover) passed on the baseline, as expected: it guards a branch
    that did not exist. It is kept as a regression guard.
  - The existing Task 194 tests TC-1..TC-7 pass unchanged; they are the output-parity
    check (TC-A4).
- **Deviations**:
  - `capture_git` returns the `rev-parse` path with a trailing newline, and the first run
    missed it: `-e` was false, no copy was made, and git built an empty private index (4
    files reviewed instead of 2). Fixed with `chomp` plus an explicit "git did not name
    the index path" refusal for an empty answer. The existing TC-F1/F5/Task141 tests
    caught it.
  - `TC-11` (non-ENOENT stale-report unlink) made the scratch leaf read-only, so the
    private-index replacement, which now runs first, failed before the sweep it targets.
    That failure is just as loud (exit 1). The fixture now puts a directory at the
    stale-report path instead (unlink → EISDIR), so the test still reaches the sweep. The
    assertion is unchanged.
  - The test file's END cleanup also unlinks `security-review-changeset-*.index`, so the
    scratch leaf can be removed.
  - TC-A7 (fork child) is not automated. `POSIX::_exit(127)` is verified by inspection
    (recorded for g-).

### Step 2: D2 — validator containment in `cwf-manage` (FR2, FR3, NFR4)
- **Planned**: tests first via `install_cwf`/`validate_repo`; `_run_validator` with a
  fail-sticky `%validator_ok`; validator `use` → `require`; reader gate; baseline gate;
  note gating; hash.
- **Actual**: done as planned. `t/cwf-manage-validator-containment.t` has 11 cases.
  - **Fail-first on the baseline**: B1–B4, B5e1–e3, B7 and B8 failed.
  - B5e0 (the control: a verified stub reader is spawned) and B6 (a broken tree exits 65)
    passed: B6 is behaviour the trap already had, kept as a regression guard.
  - Existing `t/cwf-manage-*.t` all pass.
- **Deviations**:
  - The SECTION_REFS "checker skipped" reason gained a third wording: the Security
    validator failed, so the reader could not be verified.
  - The test helper first split rows on blank lines and missed a row printed straight
    after log lines. It now matches a row by its `[CATEGORY]` line and indented body.
  - `t/lib/CWFTestShim/BrokenTreeAt.pm` now `require`s the target's module before
    patching (`main::` targets excepted). Without that, `cwf-manage`'s runtime `require`
    loaded `Consistency.pm` over the patch and `t/taskpath.t` TC-4.3 failed. The
    implementation review predicted this (misalignment finding 2).

### Step 3: D3 — collision check in `template-copier-v2.1` (FR4–FR8)
- **Planned**: tests first; `refuse_identifier_collision` using `enumerate_tasks` and
  `trap_unreadable`; `refuse_unreadable` shared with `construct_destination`; called
  after `settle_destination`; stale comment; hash.
- **Actual**: done as planned. `t/template-copier-collision.t` has 9 cases.
  - **Fail-first on the baseline**: C1–C6b failed. C7 (re-run) and C9 (unused identifier)
    passed, as they should.
- **Deviations**:
  - `t/template-copier-stack.t` reused the slug `made-here` for every create. FR5 now
    refuses that before the stack rule. The fixture now derives one slug per task-num
    (`made here <num>`); two `made()` paths were updated, and the stack assertions are
    unchanged.
  - The unreadable-root cases use mode 0300 on `implementation-guide/`, because 0000 would
    also hide `cwf-project.json` and fail earlier at config load.
  - The collision test's `dirs_matching` first used bare `glob`, which returns a
    wildcard-free pattern whether or not it exists. It now filters with `-e`.
  - TC-C8 (control byte in a path) is not automated: task-shaped names cannot hold one,
    and every path is rendered through `diag_path` (verified by inspection, recorded for
    g-).

### Step 4: Documentation and backlog
- **Actual**:
  - D4 applied in `.claude/skills/cwf-new-task/SKILL.md`. The same wrong claim was also
    in a comment at `CWF/TaskPath.pm:1390`, so it was corrected too and its hash
    refreshed (a comment-only change).
  - All three BACKLOG entries retired to CHANGELOG under Task 295.

### Step 5: Validation
- **Actual**: `prove -r t/`: 153 files, 3117 tests, PASS. `cwf-manage validate`: OK.
  Hashes refreshed:
  - `security-review-changeset` (0500);
  - `cwf-manage` (0700);
  - `template-copier-v2.1` (0700);
  - `CWF/TaskPath.pm`.

## Blockers Encountered
None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (pending g- confirmation)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: none deferred (TC-A7 and TC-C8 move to inspection in g-)

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review Round 1 (superseded by round 2)
Run `4c83e1d40ba6-1791130878`, reports under
`changeset-reviews/implementation-exec/4c83e1d40ba6-1791130878/`. Security: no findings.
Best-practice, improvements, robustness and misalignment: advisory findings. The owner
chose to fix 1–5 below and re-run the round:

1. Collision walk caught with a bare `if $@`, so a false-valued die passed as an empty
   tree (fail-open). Fixed with the `eval {…; 1}` form, at both copier eval sites. New
   TC-C10.
2. `task-workflow.d/next-num` still said a freed number collides with history. Comment
   corrected, hash refreshed (0500).
3. The copier's exit-2 refusal was written four times and the task-root path twice. Now
   one `refuse_create` and one `task_root`. `refuse_identifier_collision` takes the
   checked dirname from `settle_destination`'s destination instead of re-deriving it.
4. TC-3, TC-4 and TC-6 described the removed restore. TC-3/TC-4 now carry the
   byte-identical index checks (on the stat-dirty fixture), so the duplicate A1/A2 are
   dropped and the wording is fixed.
5. `cwf-manage`:
   - the drift note is gated on the hash check alone (`$hash_check_ok`; new TC-B9);
   - a failed manifest lookup names itself in the "checker skipped" reason and rethrows
     a broken tree;
   - the two `and my` conditions are now ternaries.

Not taken (owner agreed):
- table-driven validator calls;
- `git_check` → `run_quiet` (the duplication predates this task);
- a shared copier test fixture.

TC-C10 and TC-B9 were not run against the round-1 code. Their fail-first status is by
reasoning: round 1's bare `if $@` reads a false-valued die as no error, and its drift
gate used the fail-sticky pair flag.

## Review Round 2 (superseded by round 3)
Run `4c83e1d40ba6-1791132565`. Security: no findings. The owner chose to fix 1–7:

1. **Copier `-e $base` gate removed.** It returned early on a non-ENOENT stat failure
   (fail-open) and broke perl.md's "no stat gate before opening". `enumerate_tasks`
   already returns empty only on ENOENT and dies otherwise. No test: `cwf-project.json`
   lives under the task root, so any root the gate misjudged fails config load first.
2. **Index path hardening** in `security-review-changeset`: the path must be one
   absolute line; the copy is skipped only on lstat ENOENT, and any other failure exits
   1. New TC-295-A9 (unsearchable index directory → exit 1, no changeset). Git's
   `rev-parse` refuses such a path first, so the helper's own check covers only a race.
3. **Leftover `<private>.index.lock`** is unlinked with the private index. New TC-295-A8.
4. **Dead manifest-lookup eval removed** from `cwf-manage`: the lookup now runs only when
   Security loaded, so it cannot die. `_validate_tree` is back to 7 parameters, and the
   "lookup failed" skip reason is gone.
5. **`next` inside a ternary** replaced with a guard.
6. **Phase-set internal-error row converged** onto `_run_validator`'s shape: detail in
   `Actual`, nothing on stderr. `t/cwf-manage-phase-set-history.t` and
   `t/cwf-manage-phase-baseline.t` assert the new shape.
7. **Glossary `slug` entry** now records that slug uniqueness is enforced only at
   creation. Hash refreshed.

Not taken (owner agreed): returning the ok flag from `_run_validator`, and running
TC-C10/TC-B9 against round-1 code.

Validation: `prove -r t/`: 153 files, 3119 tests, PASS. `cwf-manage validate`: OK.
Hashes refreshed:
- `cwf-manage`;
- `security-review-changeset`;
- `template-copier-v2.1`;
- `glossary.md`.

## Review Round 3 (superseded by round 4)
Run `4c83e1d40ba6-1791134982`. Security, best-practice and robustness: no findings. The
owner chose to fix:

1. **The second phase-set internal-error path.** `CWF::PhaseSetHistory::check` traps its
   own die as an `internal-error` token; `violations()` now puts its first line in
   `Actual`, and `cwf-manage` no longer prints it on stderr. The stderr plumbing
   (`@phase_set_stderr`, `_phase_set_lines`' `$stderr`) is gone. Only `internal-error`
   gains the detail: `git-failed` and `tree-unreadable` rows are unchanged. New assertion
   in `t/phase-set-history.t`.
2. **`stub_reader`** now uses `CWFTest::Fixtures::reseal`.

Not taken (owner): `index_sha` stays separate from `compute_file_sha256`, because an
independent implementation in the test doubles the check. The robustness advisories
(concurrent runs, `--destination` scope, a duplicate Security row) are not acted on.

Validation: `prove -r t/`: 153 files, 3119 tests, PASS. `cwf-manage validate`: OK.
Hashes refreshed: `cwf-manage`, `CWF/PhaseSetHistory.pm`.

## Review Round 4 (superseded by round 5)
Run `4c83e1d40ba6-1791135547`. Security and robustness: no findings. The owner chose to fix:

1. **An empty error read two ways.** `_run_validator` printed `internal-error: unknown`,
   both phase-set paths `internal-error: ` (blank). The rule "undef or empty →
   `unknown`" now lives in `_error_line` (`cwf-manage`) and `_first_line`
   (`PhaseSetHistory`); `_run_validator`'s inline check, `check()`'s `// 'unknown'` and
   `violations()`'s second `_first_line` are gone. New false-object case in
   `t/phase-set-history.t`.
2. **Stale comment**: "the two line arrays" → "the line array".
3. **`_run_validator` loads `CWF/Validate/$name.pm` itself**, inside its eval; the
   eleven per-closure `require` lines are gone.

Not taken (owner): the `next-num` header pointing to `TaskPath.pm` instead of restating
why a freed number is not reused.

Validation: `prove -r t/`: 153 files, 3119 tests, PASS. `cwf-manage validate`: OK.
Hashes refreshed: `cwf-manage`, `CWF/PhaseSetHistory.pm`.

## Review Round 5 (superseded by round 6)
Run `4c83e1d40ba6-1791136563`. Improvements, robustness, misalignment: no findings. The
owner chose to fix:

1. **Security (low)**: `_run_validator` refuses a name outside `%VALIDATOR_CATEGORY`
   before it becomes a `require` path.
2. **Best-practice**: the two identical first-line renderers are now one,
   `CWF::TaskPath::error_line` (through `diag_path`); `cwf-manage::_error_line` and
   `PhaseSetHistory::_first_line` are gone. New subtest in `t/taskpath.t`.
3. **Best-practice**: the phase-baseline gate's `unless (A && eval {…})` is now
   `if`/`elsif`, each cause stated once.
4. **Robustness (advisory)**: the header comment no longer claims a module that will
   not compile always costs only its own validator (Templates is also required through
   `CWF::WorkflowFiles`).

Not taken: an empty-message die in the copier's collision check may exit with blank
stderr; it still refuses, and only a code defect reaches it.

Validation: `prove -r t/`: 153 files, 3120 tests, PASS. `cwf-manage validate`: OK.
Hashes refreshed: `cwf-manage`, `CWF/PhaseSetHistory.pm`, `CWF/TaskPath.pm`.

## Review: implementation-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: no findings

### Improvements Review

**State**: no findings

### Robustness Review

**State**: no findings

### Misalignment Review

**State**: no findings

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR8 implemented as planned (D1–D3), plus the fixes from six review rounds above;
round 6 (run `4c83e1d40ba6-1791137373`) was clean on all five lenses. Final: `prove -r
t/` 153 files, 3120 tests, PASS; `cwf-manage validate` OK.

## Lessons Learned
Six review rounds, each smaller than the last. A review fix can create the next finding (round 4's dynamic `require`); guard data-to-code conversions in the same edit.
