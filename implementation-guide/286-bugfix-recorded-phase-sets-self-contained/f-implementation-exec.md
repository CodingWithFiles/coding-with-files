# Recorded phase sets self-contained - Implementation Execution
**Task**: 286 (bugfix)

## Task Reference
- **Tracker ID**: internal-286
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/286-recorded-phase-sets-self-contained
- **Template Version**: 2.2
- **Review Anchor**: dc36c2e7994295f611aa9de88fa683871324e355
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met (P1 decided; P2/P3 are the owner's)
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: Baseline
- `prove -r t/`: 134 files, 2775 tests, PASS.
- Status aggregator, whole tree, 5 runs: 1.651 / 1.528 / 1.526 / 1.517 / 1.530 s.
  Threshold = 1.651 × 1.2 = **1.98 s**.
- Census vs Task 285's `census-all-after.txt`: two lines differ, both workflow
  progress, not code: Task 285 now scores 100 (it finished), and Task 286 exists
  (25). **Deviation**: the plan said stop on any difference; I judged these two
  explained and re-baselined on `census-baseline.txt` (scratch) instead. Flagged
  for review.

### Step 2: The vocabulary (D1, D1a)
- `CWF::WorkflowFiles::pool_linked_names_from_dir` (the core) and
  `V21::pool_linked_names` (the wrapper). It uses `classify_entry` plus an
  existence test, and gives `determined => 0` for zero links or a
  `classify_entry` die.
- `CWF::TaskLayout::_version_vocabulary` / exported `version_vocabulary`.
  `_record_well_formed` ranks by the vocabulary and checks "supported" with
  `supported_types()`.
- `CWF::Validate::Templates::_cross_type_letters`: the cross-type `phase-letter`
  check, read through the vocabulary's own reader.
- Tests: TC-4 (`t/workflowfiles-v21.t`); TC-20b's off-set case is now an
  admission, plus TC-3, TC-5 and TC-6 (`t/tasklayout.t`); TC-7
  (`t/validate-templates.t`).
- **Deviation (code order)**: I wrote the code before its tests in this step,
  not tests first. Every test was then run against it.
- **Deviation (d- § Code Changes)**: d-'s snippet kept
  `_type_set(...)->{determined}` as the supported test. I followed c- D1 instead,
  which replaces it with `supported_types()`. The snippet predates round 3, and
  D1 is explicit that the rule must never read a type's current set.

### Step 2a: The recorded type header (D1, D1b)
- `$TASK_HEADER_RE` / `$TASK_HEADER_LOOSE_RE`. `recorded_phase_set` computes
  `type_state`, `type` and `type_num` in the same read, before the section's
  early returns.
- `CWF::TaskLayout::_recorded_type` is the one header decision, shared by
  `resolve` and `record_candidate`: a string `eq` on the number, and the type
  must be supported.
  - A usable recorded type wins over the caller's type.
  - An unusable header sets aside only itself.
- `record_candidate` adds `type_state`, independent of `state`, and uses the
  layout's type.
- `CWF::TaskState::task_type_header_set` inserts the header after the first H1,
  with the blank-line rule, all or nothing.
- `record-phase-sets`:
  - a separate header pass through a parameterised
    `_write($item, $do_write, $read_back_ok)`;
  - the header read-back goes straight to `recorded_phase_set`, because `'.'`
    has no directory number;
  - it reports `type-header-malformed` and never writes such a doc.
- `CWF::Validate::Workflow`: the one unrecorded count becomes `candidate ||
  type_state absent`. A new `malformed_type_headers()` counter gets its own
  validate line.
- Tests: TC-H1 (`t/workflowfiles.t`), TC-H2/H3/H4/H8 (`t/tasklayout.t`),
  TC-H5/H6 (`t/record-phase-sets.t`), TC-H4/H7 (`t/validate-workflow.t`).
- Green gate: the 8 named files plus the Step 2 files, 170 tests, PASS.
- **Deviations**:
  - **No carp for an unusable header.** `resolve` does not warn when it sets a
    header aside. On an unreadable plan file the header carp duplicated the
    malformed-record carp, and validate reports unusable headers anyway (d-
    refinement).
  - **An unusable header falls back to the caller's type, then the directory's.**
    This is "as today" (c- D1). d-'s refinement says "the directory's". Every
    caller that passes a type got it from the directory name, so the two agree
    in practice.
  - **`type_state` is undefined on every skip**, not only before the read. This
    came from a red TC-29d: a `no-task-reference` doc was getting a header, and
    skips are never written.
  - **`no-title` is a per-task report in the migration, not a run-stopping write
    failure.** Otherwise a title-less doc would block every re-run.
  - **Existing fixtures now write the header.** `t/validate-workflow.t`,
    `t/record-phase-sets.t` and `t/cwf-manage-section-refs-guard.t` had
    header-less fixtures whose Task-285 cases would otherwise count as
    unrecorded.

### Step 3: Status stays git-free (D2)
- `t/phase-set-status-no-git.t`, TC-9–TC-11:
  - an argv-logging pass-through `git` shim;
  - the in-process log is empty;
  - the aggregator subprocess runs no `ls-tree` and no `log -M`;
  - `%INC` has no `CWF/PhaseSetHistory.pm`;
  - a non-vacuity check that the shim logs an `ls-tree`.

### Step 4: History replay and classification (D3–D5)
- `.cwf/lib/CWF/PhaseSetHistory.pm`:
  - `_git` adds `--no-replace-objects --literal-pathspecs`, runs from the git
    root, and discards stderr;
  - `_probe_repo` covers `git-unavailable`, `not-a-work-tree`, `no-commits`,
    and `shallow` by three probes;
  - `_replay` is one `log`, with `%x01%H %P` headers carrying the first parent.
    It checks the parse invariant, buffers per commit, applies D, then carrying
    R, then A, and keys `%gone` by number, keeping the earliest origin;
  - `_classify_task` checks the type first (D3c), then `carrier-changed`, then
    `root-commit`, `no-templates` and `version-mismatch`, then the set
    comparison;
  - `_historical_type` (D3a) and `_historical_set` (D4, memoised, with the
    file-order rename);
  - `violations`.
- Against this repository, it matches the prototype exactly: 284 agrees; Task 260
  differs (widened, `b-requirements-plan.md`); and 1, 1, 1, 2, 3 are
  `no-templates`. It takes 2.7 s.
- Tests: `t/phase-set-history.t`, TC-12–TC-19a.
  - **Mutation checks**:
    - dropping `--no-replace-objects` turns TC-18's replace case red;
    - applying adds before deletes turns 3 subtests red (the heavy-edit move, the
      carrier rename, and both same-commit sorts-first cases).
- **Deviations**:
  - **`_approve_phase_set` cases live in the e2e file.** TC-27 is in
    `t/cwf-manage-phase-set-history.t`, which loads `cwf-manage` in-process.
    Keeping them out of `t/phase-set-history.t` avoids sub-name clashes in
    `main`.
  - **Approvals match the task-path exactly.** An entry's task is matched
    against the enumerated task-paths directly, not through `resolve_any`. This
    is stricter: nothing in the store is parsed, and only a real task-path ever
    matches.
  - **The file-order rename map is keyed without `.md`.** TemplateRefs otherwise
    reports the two historical names, which no version map carries, as orphaned
    references.
  - **The `tree-unreadable` violation's `actual` field names its token.** Its
    `file` is `implementation-guide/`.

### Step 5: Approvals (D6)
- `load_approvals` reads the store from `HEAD` only:
  - `ls-tree` must show mode 100644 and a blob;
  - it reads the content with `cat-file`;
  - `_parse_approvals` enforces a strict shape, failing closed on unknown keys,
    bad names or a duplicate task;
  - the working copy is compared through `read_regular`.
- `_apply_approvals` gives the stale reasons.
- `write_approval` writes the working tree with `atomic_write_json` and `mode =>
  'preserve'`.
- Tests: TC-20–TC-26 in `t/phase-set-history.t`. TC-27 is in the e2e file.

### Step 6: `cwf-manage validate` (D7)
- `--verbose` parsing. An unknown argument goes through `die_msg` and exits 1.
- One guarded `eval`, placed before `@all_violations`:
  - it `require`s the module, then runs `check`, `violations` and
    `_phase_set_lines`;
  - any die becomes one internal-error violation, with the detail on stderr.
- The reported lines print after the Task-285 lines.
- Tests: `t/cwf-manage-phase-set-history.t`, TC-28–TC-32. The fixture baseline
  exits 0.
- **Deviation**: my first draft changed the Task-285 unrecorded line's wording.
  `t/cwf-manage-section-refs-guard.t` pins it as the owner's line, verbatim, so
  I restored it. The count still covers a missing header (c- D1: one line).

### Step 7: `approve-phase-set`
- The dispatch, the help text, `cmd_approve_phase_set` (a usage error exits 2;
  the inline `-t STDIN && -t STDOUT` guard), and `_approve_phase_set($git_root,
  $task_path, $out_fh)`.
- TC-33: with stdin from `/dev/null` it exits 1, prints the terminal message and
  writes nothing (fixture only).

### Step 8: Docs, comments, hashes
- Glossary:
  - `layout` and `recorded phase set` rewritten (two parts, the two methods);
  - new `version vocabulary`, `reference commit`, `historical set` and
    `phase-set approval`, with index lines.
- `central-template-pool.md`: the removed-phase leak is closed, and it names the
  history check and the header backfill.
- Caller comments: `phase_entry_name` and `classify_entry`.
- `t/artefacthelpers.t`'s `'preserve'` call-site pin goes from 5 to 6, naming
  `CWF/PhaseSetHistory.pm`: the pin exists so that a new site is a deliberate
  red-then-green.
- Pre-refresh verification: `git log 683b9660..HEAD` over every refreshed path
  is empty, so nothing else has changed them since the last manifest commit.
- The manifest:
  - `CWF::PhaseSetHistory` added (no `permissions`, as the lib convention has);
  - 10 entries refreshed from `sha256sum`.
- `cwf-manage validate`: OK.

### Step 9: This repository
- Report-only: 46 missing, 0 malformed, all types supported.
- `--write`: 46 headers written. The `git diff --numstat` shows 46 files
  (`a-plan.md` / `a-task-plan.md` only), each `1 0`: every doc already had a
  blank line after its title. A re-run lists nothing missing.
- `validate`: OK, and the one line
  `5 task(s) cannot be checked against history (no-templates): 1, 1, 1, 2, 3`.
- `validate --verbose` adds two lines:
  - Task 260 widened (`b-requirements-plan.md`);
  - `phase-set history: 284 agrees, 0 approved, 1 differs, 5 unverifiable, 0
    failed`.
- Timing:
  - `validate` 5.49 s, `--verbose` 5.41 s;
  - the history check alone is 2.7 s (target ≤ 5 s added: met).
- **STOP (P2), open**: the Task 260 approval is the owner's:
  `.cwf/scripts/cwf-manage approve-phase-set 260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient`
  in their own terminal, then commit
  `implementation-guide/phase-set-approvals.json`. No agent writes that file.

### Step 10: Regression and census
- Census after the backfill is byte-identical to the Step 1 re-baseline (FR11).
- Status aggregator, 5 runs: 1.777 / 1.775 / 1.764 / 1.786 / 1.855 s. The slowest
  is under the 1.98 s threshold.
- `prove -r t/`: the first run had 2 red tests (the `'preserve'` pin, and the
  FR15 verbatim line), both fixed above. The re-run passed: 137 files, 2817 tests.

### Changeset-review fixes (run `dc36c2e79942-1790440244`)
All five lenses reported `findings`. Each was advisory apart from security's.
Applied:
- **Security 1 (grafts and shallow variable)**:
  - `_git` passes `GIT_GRAFT_FILE=/dev/null` and deletes `GIT_SHALLOW_FILE`;
  - the `info/grafts` probe is dropped, because a grafts file is now
    neutralised rather than acting as an off-switch;
  - TC-18 adds cases for a grafts file on disk, `GIT_GRAFT_FILE` and
    `GIT_SHALLOW_FILE`. A mutation check (removing both) turns 4 assertions red.
- **Security 2, best-practice 3 and robustness 5 (no-title matched on text)**:
  `task_type_header_set` throws a `CWF::TaskState::Refusal` of kind `no-title`,
  and the migration checks the kind.
- **The supported-type check, written out five times** (improvements 1,
  best-practice 1, misalignment 1): one exported
  `CWF::WorkflowFiles::is_supported_type`, a hash lookup. The two private
  `_supported` subs and the three inline copies are gone.
- **Improvements 3, misalignment 4**: the unused `File::Basename` import is
  dropped.
- **Improvements 4**: `version_vocabulary` is one sub, with no private twin.
- **Improvements 5, best-practice 2, misalignment 5**: a single `_error_line`
  helper in `cwf-manage` for its three sites. The module's `_first_line` stays,
  because the `cwf-manage` trap also covers the module failing to load.
- **Improvements 6**: the single-use `_headings_before_level2` is inlined.
- **Best-practice 4**: `/a` added to the replay header, R-status and ls-tree
  regexes.
- **Robustness 1 (no-type could not be repaired)**: an exported
  `PhaseSetHistory::approvable` accepts `differs` and `no-type`. It is shared by
  `_apply_approvals` and `approve-phase-set`, so the fix text now names a route
  that works. A new TC-20 case shows the violation clearing once approved.
- **Robustness 2 (coexisting same-number tasks deleted together)**: `%gone` now
  holds a list per number. `_take_gone` prefers the same directory name, then
  the same type, then the earliest. A new TC-13 case covers it.
- **Robustness 3 (partial clone)**: a `partial-clone` repo-wide token,
  reported, not a violation. It is probed through `extensions.partialclone` and
  `remote.*.promisor`, and a new TC-17 case covers it. This adds a token to c-
  D5 in the reported class.
- **Robustness 4 (unreadable plan file reported as a bad header)**: a new
  `type_state => unreadable`, not counted as a malformed header. TC-H1 and
  `t/validate-workflow.t` are updated.
- **Misalignment 2**: `central-template-pool.md` § "Where it leaks" now names
  the two new readers and how they differ, and § "Where it is realised" lists
  `version_vocabulary`.
- **Misalignment 6**: the glossary reference is in link form.
- **Misalignment 3**: `provision_manifest_paths` moves into
  `CWFTest::Fixtures`, and both fixture tests use it.

Not applied:
- **Clamp at `TaskStack.pm:614`** (improvements 2): out of scope by d-'s
  refinement, and its `split` differs from the new one's.
- **Moving the shallow probe to `CWF::Common`** (misalignment 7): two copies,
  and they now differ on purpose (no grafts probe here).
- **Named arguments for the two six-argument private helpers**
  (best-practice 5): both are private, and every argument is required.
- **Security residual, for the owner**: a hand-made `.git/shallow` in a full
  clone still switches the check to reported-only. b- FR8 makes a shallow clone
  reported-only, so whether an unexpected marker should be a violation is the
  owner's call.

After the fixes:
- 11 manifest entries refreshed;
- `record-phase-sets` was left at 0700 by my edit and clamped back to 0500 with
  `fix-security` (fix on sight);
- `validate`: OK, with this repository's history output unchanged (284 / 1 / 5);
- `prove -r t/`: 137 files, 2821 tests, PASS.

## Blockers Encountered
None blocking. The Task 260 approval (Step 9) is an owner action by design (P2).

## Deferral Check
- [x] All steps from d-implementation-plan.md executed, except the owner-only
      Step 9 approval
- [x] All success criteria from a-task-plan.md met, except the post-approval
      "0 differs", which waits on the owner
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed (deviations above)
- [x] No planned work deferred without user approval
- [x] D-G's install-time half: out of scope by c- § D-G, flagged at handover

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/changeset-reviews/implementation-exec/dc36c2e79942-1790440244/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/changeset-reviews/implementation-exec/dc36c2e79942-1790440244/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/changeset-reviews/implementation-exec/dc36c2e79942-1790440244/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/changeset-reviews/implementation-exec/dc36c2e79942-1790440244/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/changeset-reviews/implementation-exec/dc36c2e79942-1790440244/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- Both methods are shipped:
  - the cheap one (the recorded type header plus a self-contained phase-set
    rule, with no git on the status path);
  - the exhaustive one (`CWF::PhaseSetHistory` in `cwf-manage validate`).
- The 46 legacy plan docs got their type headers by code.
- On this repository: no violations; Task 260 is the only `differs` (widened,
  `--verbose`); 5 are `unverifiable` (`no-templates`); 2.7 s added.
- The census is unchanged, and the status aggregator is within its threshold.
- `prove -r t/`: 2821 tests, PASS.
- Open, for the owner: the Task 260 approval (P2, done in d0ff5e27), and the D-G
  deny rules (P3).

## Lessons Learned
- The exec reviewers found real defects (grafts, same-number deletes, `no-type`
  unrepairable); all were fixed before the checkpoint.
- Owner wording (the FR15 line) is kept verbatim; I paraphrased it once and
  had to revert.
