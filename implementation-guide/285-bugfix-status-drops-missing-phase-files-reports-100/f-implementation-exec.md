# status drops missing phase files, reports 100% - Implementation Execution
**Task**: 285 (bugfix)

## Task Reference
- **Tracker ID**: internal-285
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/285-status-drops-missing-phase-files-reports-100
- **Template Version**: 2.2
- **Review Anchor**: d792e34adf31a0fb1a9412dc1f6e09a068036409
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute `d-implementation-plan.md` Steps 1–12 against `e-testing-plan.md`.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: Baseline
- **Actual**: the first `prove -r t/` ran concurrently with the Step 3 edits, so
  its result is not a baseline and is discarded. Instead, the baseline evidence
  is the red-first run (Step 2) and a before/after census, both taken with the
  source changes stashed (`git stash push -- .cwf/lib .cwf/scripts/command-helpers
  .cwf/scripts/cwf-manage .cwf/templates/pool/a-task-plan.md.template`) and
  restored. Census before: 289 task directories (`census-all-before.txt`).
- **Deviation**: no clean baseline pass count was recorded. The final suite is
  134 files, 2773 tests, all passing.

### Step 2: Red tests first
- **Actual**: the new cases were written with the source already changed, then
  run against baseline source via the stash. Red on baseline:
  - TC-1 (`state_done` 100, expected 25). The file then died on the recorded
    half (no `phase_set_record_set` on baseline), so TC-2/3/8/10/11/14/20/22 in
    `t/task-state.t` did not run there; TC-2's and TC-10's red is shown through
    `t/status-missing-phase.t` below.
  - TC-4, TC-5a, TC-6, TC-10 (score 25 and the warning), TC-13, TC-15 in
    `t/status-missing-phase.t` (5 of 7 subtests); TC-5b and the NFR5 case passed
    — guards.
  - TC-9 / TC-11 / TC-11b / TC-22 via `t/subtask-gate.t` (3 subtests failing).
  - TC-19 onwards in `t/tasklayout.t`: `recorded_phase_set` absent (died).
- **Deviation**: order (tests after code, then run against stashed baseline);
  the red evidence is equivalent. Output: scratch `task-285/redfirst.txt`.

### Step 3: `CWF::WorkflowFiles`
- **Actual**: `task_reference_locate` moved verbatim from TaskState (private
  name deleted; five call sites repointed; `t/fence-converged-sites.t` and a
  comment in `t/fence-convergence.t` follow). `$TEMPLATE_VERSION_RE`,
  `$PHASE_SET_KEY_RE`, `$PHASE_SET_LOOSE_RE` added; `recorded_phase_set` on
  `read_regular(max => 1 MiB)`, states recorded / absent / no-section /
  malformed, never throws. `.cwf/docs/reference/cwf-markdown-reader.md`'s
  convergence table row names the locator's new home.

### Step 4 + Step 8: `CWF::TaskLayout`, and the too-new guard
- **Actual**: `resolve` picks the carrier by `lstat`, prefers a well-formed
  record (`_record_well_formed`, shared with `record_candidate`), carps once per
  directory on a malformed one (task number only); fallback discriminator
  `-f f- || -f a-task-plan.md`; Task-260 carve-out for unrecorded v2.1
  bugfix/chore/hotfix. `record_candidate` as c- D7, never throws. Header
  comments updated. `security-review-changeset::later_or_current_wf_files` now
  draws from `phase_names_union()`.
- **Test changes, each a changed premise, not a number edited to go green**:
  - `t/tasklayout.t` "next_phase … chore": the fixture now holds `b-` — without
    it the unrecorded chore falls under the carve-out and has no `b-` at all.
  - `t/security-review-changeset.t` TC-223-5: its "no phase letter" premise was
    "a directory without `f-` reads v2.0"; FR7 makes `a-task-plan.md` keep it
    v2.1. The case now uses `--wf-step=design-plan` on its chore fixture (no
    `c-` phase), which is the condition it pins.

### Step 5: `CWF::SubtaskGate`
- **Actual**: `%skip` and both guards deleted; POD rewritten (terminality
  note and "The legacy-directory carve-out"). TC-26, TC-27, TC-27b pass
  unmodified.

### Step 6: `CWF::TaskState`
- **Actual**: `phase_set_record_set` (exported, validates the joined value
  against `$PHASE_SET_KEY_RE`); `_get_all_statuses` returns `zeroes`
  (missing + unparsed; 0 on the early returns); `state_done` appends the zeros
  after FR2's rows. `t/subtask-gate.t`: TC-11 100 → 25 (the defect), TC-11b
  rewritten (v2.1, 25, names `f-`), TC-10 comment corrected.
- **Also changed** (not named in d-): `t/taskcontextinference.t` TC-9's "done"
  task held only a Finished `f-`, which read 100 only because of this defect;
  it now holds every feature phase Finished.

### Step 7: `status-aggregator-v2.1`
- **Actual**: `list_v21` walks the resolved set with `missing` reasons;
  `get_workflow_status` gives missing entries the constant, unread;
  `calculate_progress($dir, $num)` collects zeroed names in its existing loop and
  prints the D6 warning once per task; JSON gains `missing`, text prints
  `(0%, <reason>)`.

### Step 9: Creation
- **Actual**: `compute_variables` takes the template list; `phaseSet` from
  `wf_file`s; pool template carries `- **Phase Set**: {{phaseSet}}`. TC-25a/b in
  `t/template-copier-symlink-refusal.t` (plan 76 → 88).

### Step 10: Validate's FR15 line
- **Actual**: `_collect_off_set($task_path, $task_dir, $ig_dir)` counts
  `record_candidate` candidates before its early return; `unrecorded_count()`;
  `cwf-manage` prints the owner's line through `log_msg`. `t/validate-workflow.t`
  (count cases), `t/cwf-manage-section-refs-guard.t` TC-30b (verbatim line).
- **Deviation**: TC-30b asserts the exit status and the OK verdict are the same
  with and without the line, rather than asserting `validate: OK` outright —
  the minimal fixture legitimately fails other validators.

### Step 10b: Docs, hashes, validation
- **Actual**: glossary (`phase set`, `layout`, `off-set` updated; new
  `recorded phase set`, `missing phase`; index), `central-template-pool.md`
  (default vs record, why the record is not a second encoding, refusal leak
  closed for recorded tasks), `design-alignment.md` Migration row.
- Pre-refresh verification (scratch `hash-refresh.pl`): 12 recorded paths —
  the nine code paths, `glossary.md`, `central-template-pool.md`, and
  `cwf-markdown-reader.md` (not in d-'s list; its table row changed). For each,
  `git log <hash-set-commit>..HEAD -- <path>` was empty: no unreviewed drift.
  All 12 refreshed; the migration added at `0500`.
- A stash round-trip left `security-review-changeset` at 0700; clamped with
  `cwf-manage fix-security`. `cwf-manage validate`: OK.

### Step 11: The migration
- **Actual**: `.cwf/scripts/migrations/record-phase-sets` as d- Step 11; write
  and read-back inside `CWF::DirWalk::in_dir`. `t/record-phase-sets.t` TC-29a–k.
- **Owner decision, folded in**: `--include` also takes a task directory name,
  matched exactly, because this tree has three task-1 directories and a number
  selects all of them (TC-29k).
- **Not automated**: TC-24b (an unknown step name gives no guard list) — the
  helper rejects unknown `--wf-step` values before this sub is reached, so the
  branch is defensive and covered by reading only.

### Step 12: This repository's first run
- Report-only: 289 candidates — 285 explained (141 lacking only Task 260's
  `b-`), **4 unexplained**: the v2.0 tasks `1-bugfix-cig-command-permissions`,
  `1-chore-documentation-updates-project-status`,
  `1-feature-cig-commands-implementation`, `2-feature-script-based-command-helpers`
  (each lacks v2.0 phases such as `h-retrospective.md`). No skip, no malformed.
- Cross-check (scratch `crosscheck.pl`): 161 baselined tasks, 160 agree; the
  one disagreement is Task 260 (`b-` on disk, not in its baseline templates).
  128 tasks carry no baseline.
- Stopped for the owner, per plan. **Owner decision**: record the four as they
  are. Run: `--write --include=1,2` → 289 written; second `--write` writes
  nothing (289 recorded).
- The diff is exactly 289 inserted `- **Phase Set**:` lines in plan files.
  `cwf-manage validate` prints no FR15 line.
- Census after vs before (TC-16): identical — no task's score changed. Before
  the write, with the change in place, only the four early tasks differed
  (100 → 25), which the owner's decision resolves.

### Review findings: dispositions (fixed after the round, before this checkpoint)
The fixes below postdate the reviewed changeset. g-'s changeset review, which
starts at this checkpoint's anchor, covers them.
- **Robustness 1: fixed.** The migration's "explained" rule was by name
  (`lacks` = only `b-`), so a v2.1 feature or discovery task that lost `b-` was
  auto-recorded and its gap stopped blocking. `record_candidate` now returns
  `explained`, which is true only when nothing the task lacks is in its resolved
  set, i.e. only `resolve`'s carve-out removed it. TC-29l covers this.
- **Robustness 3: fixed.** Every `in_dir` failure had been reported as a symlink
  skip. Now only the walk's "is a symlink" and "replaced while entered"
  refusals skip; any other refusal, or a cwd-restore failure, stops the run.
  The plan file's regular-file check is repeated inside the walk.
- **Robustness 4: fixed.** An `--include` id that selects no unexplained
  candidate is now reported by count on stderr (TC-29l).
- **Robustness nit: fixed.** `parse_dirname` is now called in list context for
  `--include`.
- **Best-practice 1: fixed.** `phase_set_record_set` checks each name with
  `\A[a-j]-[a-z-]+\.md\z` before joining, so a leading newline can no longer pass
  through the key regex's `,\s*`. A task-state.t case covers it.
- **Best-practice 2: fixed.** The TC-22 fixture's `print` and `close` are now
  checked.
- **Improvements 1–2, misalignment 1–3: fixed.** `_type_set` holds the one
  version-to-backend choice, and `plan_file_of` holds the carrier order,
  derived from `%CARRIER_VERSION` and shared by `resolve`, `record_candidate`
  and the migration. `later_or_current_wf_files` uses `phase_letter_of`. The
  rank-sort (improvements 5) is replaced by a filter over the resolved order.
- **Robustness 2: accepted as designed (c- D-C).** Validate keeps counting
  unexplained candidates after a plain `--write`. The comments that claimed
  "one run clears the line" are corrected. The line's wording is the owner's
  and was left unchanged.
- **Robustness 5: assessed, no change.** Recency excludes a task only when
  `state_done` is 100. In this repository every task is now recorded, and the
  census is identical to baseline. Elsewhere it holds until the user resolves
  their unexplained candidates, which is D-C's stated cost.
- **Not taken (advisory):**
  - Improvements 3: validate reads each plan file twice (once in `resolve`, once
    in `record_candidate`). This is a performance cost, not a correctness one,
    and carrying the record on the layout would add a key to `resolve`'s result,
    which c- D2 chose not to.
  - Improvements 4 / misalignment 4: the reader's second fence pass. This is
    minor.
  - Improvements 6 / misalignment 5: the fixture's own Template Version pattern
    and TC-24a's hand-inserted line. They are test-only nits.
  - Robustness advisory: intersecting a stale record rather than discarding it.
    That contradicts c- D-D, the owner's decision.

## Review: implementation-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/changeset-reviews/implementation-exec/d792e34adf31-1790425498/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/changeset-reviews/implementation-exec/d792e34adf31-1790425498/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/changeset-reviews/implementation-exec/d792e34adf31-1790425498/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/changeset-reviews/implementation-exec/d792e34adf31-1790425498/misalignment.md`

## Blockers Encountered
- The four unexplained candidates (Step 12) — resolved by owner decision.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed (deviations above)
- [x] No planned work deferred without user approval
- [ ] If work deferred: Follow-up task created and linked — n/a

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–12 done, with the review fixes applied; suite green (134 files, 2775
tests); validate OK; 289 tasks recorded; census unchanged.

## Lessons Learned
Post-review fixes committed in the same checkpoint sit outside every later changeset review. See j-retrospective.md.
