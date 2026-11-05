# Shared review rounds for every reviewed phase - Implementation Execution
**Task**: 302.6 (feature)

## Task Reference
- **Tracker ID**: internal-302.6
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: feature/302.6-shared-review-rounds-for-every-reviewed-phase
- **Template Version**: 2.2
- **Review Anchor**: 0adb0447b47fba8ca47fec9c79e861ea2efd2250
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [ ] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [ ] Verify all prerequisites met
- [ ] Execute implementation steps sequentially
- [ ] Update "Step Results" for each step
- [ ] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–12 of `d-implementation-plan.md`. Review is split into two rounds to stay under the
2000-line cap: round 1 covers Steps 1–8; round 2, credited from round 1's end, covers
Steps 9–12 and round 1's fixes.

## Step Results

### Step 1: Format version (D9)
- **Actual**: `CWF::WorkflowFiles` gained `layout_version_of`, `templates_dir` (the one
  locator, moved from `WorkflowFiles::V21`) and `pool_version` (dies naming the template).
  `detect_format` was changed in place: phase files only; positive file-name evidence (every
  v2.1-only or v2.0-only name, or `plan.md`), otherwise `format-version-unknown`; typed
  `CWF::TaskPath::FormatVersion` refusals with `is_format_version_refusal`; the mismatch
  warning is now a refusal. `_task_record` records `format_error`. `VersionRouter`,
  `_record_well_formed`, `context-manager version`/`hierarchy` updated. Sweep over this repo:
  291 tasks read 2.1, 27 read 2.0, none refused.
- **Deviations**: positive evidence is every v2.1/v2.0-only name rather than `e-`/`f-` alone,
  so a 2.1-headed task without `e-`/`f-` files is not a mismatch (a plan test case). `pool_version`
  uses `die`, not `croak`: `croak` appends a location even after a newline.

### Step 2: Phase table and round limit (D1, D6)
- **Actual**: `%ROUND_LETTER` holds every plan phase; `round_family`/`round_letter` take the
  path and a private `%KEEPS_ROUNDS` table, throwing the typed refusal. Added `keeps_rounds`
  (explicit-version form), `step_round` (a step's family, phase and letter) and
  `resolves_findings` (the one D-J letter rule: v2.1 `d`/`g`, v2.2 every round-keeping
  letter), used by the producer, `control`, `cwf-record-finding-resolution` and closure.
  `round_limit`, `max_review_rounds_invalid` (shared with `Validate::Config`),
  `third_round_refusal` choosing limit and class by version, the two new refusal classes and
  their explanations. Every gate and writer refuses a version it cannot read with its class.
  New `t/round-limit.t`; `t/v22-rounds.t` started.
- **Deviations**: (1) **`format-version-mixed` is narrowed to phase files with differing
  headers**; a header-less phase file takes the version the others state. Removing a header
  from some files cannot change what a task reads as, and removing all is `validate`'s
  `format-version-changed`, so no security is lost; the strict rule would have rewritten
  nearly every test fixture (a-task-plan.md with a header, the rest without). (2)
  `compose_round` takes an explicit `version` (default 2.1); `review-report-preserve` reads the
  version once, after its wf-file checks, and passes it on.

### Step 3: Block format and mask (D3, D3a)
- **Actual**: one version-selected block locator (`## Plan Review` at 2.1, `## Review:` at
  2.2) used by `plan_review_header_get`, `_collect_review_states` (shape `block`, corroborated
  by the exec rule), `round_record_of_wf` and the mask; the v2.2 mask hides the strict
  `**Next Action**:` form only. Owner records in v2.2 use `## Review: Owner Choice (…)` for
  every letter; a heading of the wrong version's family reads unverified.
- **Deviations**: `_judge_round` reads a file with no phase evidence at all (outside any task)
  as 2.1, as before; mixed and mismatched tasks still throw, and closure refuses first.

### Step 4: Previous round (D4)
- **Actual**: `previous_round` (none / migrated / unusable with a decline reason / round);
  `classify_report` and `unknown_predecessor` moved to `CWF::ReportPreserve` with named
  arguments and v2.2 wording `<state>: <why>`; `plan-round-resolve`'s v2.1 output unchanged.

### Step 5: Producer and the v2.2 round record (D2, D3, D4)
- **Actual**: the producer owns every round's boundary in v2.2 (marker by the round's family
  and phase); step-0 credit and records by family (`window_family`); `previous_round` read
  once, declining credit when unusable and printing one `prior_round_lens_review[<lens>]` line
  per lens. `review-report-preserve` records `start`/`end` for v2.2 plan rounds, labels
  `Window start`, and writes the D3a `## Review:` block into the wf file
  (`review_block_set`, summaries from the verdict block's `summary:` line).
- **Deviations**: the marker is still written before the artefact, as today; every read-only
  check runs before it.

### Step 6: Plan-only inputs (D2, D4)
- **Actual**: v2.2 `plan-mechanical-check` runs the scan only; v2.2 `plan-round-resolve` gives
  the previous phase's report per lens (through `previous_round`) and the cited files' history,
  no em dash.

### Step 7: Closure, helpers, control (D5, D7, D8)
- **Actual**: one v2.2 closure path (probe, then D-J, `round-not-terminal` for every letter);
  the probe takes `<type>-plan` steps. Tests per family and for all five phases' `control`.
  FR7 replay: closure and `round_record_of_wf` over 302.2–302.5 give output identical to
  HEAD's code.

### Step 8: Subtask version and validate (D9)
- **Actual**: `template-copier-v2.1` refuses a subtask whose parent is not at the pool's
  version (`parent-version-not-current`). `PhaseSetHistory`: `format-version-changed` (created
  at 2.1/2.2, header now absent, lower or different, except 2.1→2.2 with the tree's
  migration record) and migrated/blank provenance, both from the one replay. Unmigrated-tree
  count in `Validate::Workflow`, logged by `cwf-manage` only when the pool is newer. Clean
  over this repo.
- **Deviations**: "the migration commit" is the commit that adds the tree's migration
  record **and** moves its headers 2.1→2.2 (tightened in round 1, sec2).

### Round 1 dispositions (`0adb0447b47f-1791898885`, Steps 1–8)
- **Applied**: one verdict walk for `classify_text`/`verdict_summary` (sec1, rob1, imp1,
  mis2); `shared_rounds`/`records_windows` predicates (rob2, imp3); `preserved_run_dir`
  refuses on version after containment, before any create (rob3); `_version_check` git
  failure is `git-failed` (rob4); provenance rule above (sec2); `round_limit` refuses an
  unparseable first config (sec3); `trap_format_version` (imp2); `previous_round_disposition`
  shared (imp4, mis3); `_round_step_of`, `%lens_of`, `one_line` (imp5–7, mis4–6, bp4);
  `detect_format` evidence from `version_vocabulary` (mis1, imp10); `report_label`,
  `$format_version` reuse (imp8, mis7); evals rethrow unrecognised errors (bp1);
  `migrated_run_keys` (bp2, sec4).
- **Declined (advisory, cost over value)**: bp3 (named args everywhere), bp5 (nit), imp9
  (fold `_version_check`), imp11/mis8 (test helpers).
- **sec5** (v2.2 plan skills run the producer before reviewers): Step 10's skill text.

### Round 2 dispositions (`62f839a9c704-1791903008`, Steps 9–12 and round-1 fixes)
- **Applied, migration**: no local tables or readers: `keeps_rounds('2.2', …)`,
  `letter_family`, `preserved_rel`, `status_of_lines` (section-aware; an unrecognised status
  on a reviewed phase is an item), `template_version_of_lines`, `format_of_phase_files`
  (detect_format's rule, pulled out), `ArtefactHelpers::one_line` (imp1–5, mis1–3, mis6,
  bp3, rob1); new files 0600 (sec3, mis5); `State: writing` + HEAD written first, the
  closure gate run on a tree identical to HEAD, only such a recorded run resumed over its own
  bytes, `written` last (sec2, rob2, rob3); planning failures and bad UTF-8 are items (rob5,
  rob6); a tree with an unreadable part is not migrated (rob7).
- **Applied, validate**: a migrated/blank record changed after its add commit, committed or
  not, is `modified-after-migration`; one no commit holds is `not-committed`; the migration
  commit is the **first** commit giving the plan file a 2.2 header, from 2.1 or none (sec1,
  rob4); git failures are `git-failed`.
- **Applied, library**: `trap_format_version` returns `($class, $detail)` in list context,
  `$@` copied at every site (imp6, mis6, bp1); public `round_phase_letter`, `round_step_of`,
  `letter_family`, `review_states_of_lines` replace cross-module private calls (mis4, bp2);
  `round_limit`'s dead check dropped, its key names the file, one `_parse_config_file`
  (imp7, mis6, rob8); `previous_round_disposition` checks its keys and keeps "recorded this
  lens skipped" (imp8, rob8, bp4); `_layout_names` does not cache an empty set (rob9);
  layout slips (imp9, mis8, bp5); INSTALL.md wording (bp6); versioning-standard table and
  new cross-doc references as links (mis7).
- **Declined**: imp10 (shared test-fixture helpers, as round 1); mis7's agent-definition
  `§` citations, which feed `cwf-markdown-reader section` (the convention's section-citation
  case) and match the citations beside them.

### Round 3 dispositions (`3bd9c4b1174a-1791904397`, round-2 fixes)
- **Applied**: a stopped `--write` is undone, never continued: its own output goes back to
  HEAD's bytes and the tree is migrated afresh, closure gate included, so a forged
  `State: writing` skips nothing (sec2, rob3a); a run stopped at another commit is refused
  with "restore, do not commit" (rob3b); validate reports a staged-but-uncommitted record
  `not-committed`, a committed type change, and a git failure unconditionally (sec1, rob1,
  rob4); the first raise to 2.2 is decided by the header reader over the commits that
  change a Template Version line, not a literal search (sec, rob2, imp5, mis3); the round
  limit's unparseable-config error names its file in its own field, one wording for both
  readers (mis1, bp1); `round_phase_letter` at its three in-module sites (imp1);
  `check_named_args` public, used by both ReportPreserve functions (imp2); one record-path
  pattern (imp3); `status_records` for both status reads (imp4, mis4); `error_line` for
  `$@` rows (mis5); `map +{…}` (bp2); `rev-parse` exit checked, EXIT STATUS updated (bp3);
  the shipped versioning-standard names CwF's INSTALL.md rather than linking a file
  install does not copy (mis2).

### Round 4 dispositions (`fe683118b153-1791905381`, round-3 fixes)
- **Applied**: the first raise is read by the header reader over every commit that keeps
  the plan file, and a blob that cannot be read is `git-failed` (a commit that deletes the
  file is told apart by `ls-tree`) (sec1, rob4, bp2); the status reads pass
  `--no-replace-objects` (mis1; grafts and shallow change only parents, and the grafts
  setting makes git print a hint the parser refuses); an unparseable status record is
  `git-failed`, an ignored record file is `not-committed` (sec2, rob2, rob3, mis2, bp1);
  `roll_back` checks each path's bytes itself, against HEAD's and every stage the run wrote,
  with `if`/`else` and a checked match (sec3, bp4); "stopped at another commit" names the
  record to remove (rob1); the round-limit refusal's detail is `round_limit`'s own answer,
  one wording, POD updated (imp1); `template_version_of_text` for blobs (imp2);
  `round_phase_letter` in `step_round` (imp3, mis3); `@CARP_NOT` so ReportPreserve misuse
  names its caller, comments updated (bp3); `changed_paths` layout (bp5); tests for the
  foreign-edit refusal and the heading-only raise, test names updated (bp6).
- **Not tested**: `_provenance_check`'s git-failure return (bp6), which needs a failing git
  under the fixture; it is one line.

### Round 5 dispositions (`52ea2435e957-1791906232`, round-4 fixes)
- **Applied**: a record hidden from `git status` by skip-worktree or assume-unchanged is
  `index-flagged` in validate, and such a file in a tree refuses the migration's `--write`
  (`CWF::Common::index_flagged_paths`) (sec1); validate's git failure is its own violation
  naming no record, with what git said (rob1); one record-shape parser,
  `CWF::Common::status_record_fields`, beside `status_record_class` (imp3, mis1, bp1);
  the module header names the two working-tree reads (mis2); the round-limit key is echoed
  through `printable` (sec2); `changed_paths` checks every write path of a stopped run,
  ignored ones included, before `roll_back` touches any (imp1, rob advisory); the
  `header_of` alias is gone (mis3); POD re-wrapped (bp3); tests for an ignored record and
  for skip-worktree in both places (bp2).
- **Declined**: imp2, `--diff-filter=d` on the first-raise log: measured, it returns no
  commits for a path-limited log here, so the `ls-tree` probe stays (it runs only when a
  read fails).
- **Not tested**: a merged git warning and an unreadable blob (bp2), which need a failing
  git under the fixture.

### Round 6 dispositions (`7c35afe3908d-1791906946`, round-5 fixes)
- **Applied**: the index-flag listing is replaced by a byte comparison,
  `CWF::Common::paths_differing_from_head` (`hash-object --no-filters` against HEAD's
  blobs, as `staged_as_on_disk` does): validate checks every committed record and the
  migration every tracked file in the tree, so an index flag, `core.checkStat`,
  `core.trustctime` or an fsmonitor hides no edit, and a flag on an unchanged file (a
  sparse checkout's) blocks nothing (sec1, mis1, rob1); the step name is escaped where the
  invalid-limit message composes it (sec2); `git_failed` for the log failure (imp1);
  `changed_paths`' comment names what it returns (imp3, bp2); POD wrap (bp1, imp4); tests
  for both flags, same-size edits and an unchanged flagged file (bp3, rob1).
- **Declined**: imp2, `checkpoints-branch-manager`'s inline record parse, outside this
  diff: it hands the whole record to `status_record_class`, which already refuses a
  malformed one.

### Round 7 dispositions (`3a33f9131654-1791909217`, round-6 fixes; security and misalignment clean)
- **Applied**: the migration compares bytes only for the files it and its closure gate
  read (phase files, everything under a review directory), so a committed symlink,
  submodule or filtered file elsewhere cannot refuse a clean tree (rob1);
  `paths_differing_from_head` takes one `lstat` per path, refuses an unparseable `ls-tree`
  record, and runs in batches of 200 paths (bp1, bp2, rob2); the sparse-checkout wording is
  dropped (rob3); a test for a committed link.
- **Declined**: imp1, one hash-and-compare shared with `staged_as_on_disk`: the two compare
  against different baselines (HEAD, the index) and that one lives in a script; two
  consumers.

### Round 8 dispositions (`748f231c37a9-1791909881`, round-7 fixes; security and misalignment clean)
- **Applied**: a file the byte check flags but `git status` shows unchanged is listed with
  why (an index flag, or a checkout conversion: eol, a clean filter) and where to look,
  since neither a commit nor a restore clears it (rob1); the review families come from
  `@CWF::Common::REVIEW_FAMILIES` (imp1); the batch size is a named 256, with the ARG_MAX
  reason `argv_batches` records (imp2, bp2); the flag and the link cases are separate
  assertions (bp3).
- **Declined**: moving `argv_batches` out of its script (imp2), which would touch a third
  hashed file for one constant; a named `qr//` for the phase-file pattern (bp1), whose
  other copies are private to their modules; the further tests bp3 lists (inside-set
  symlink, more than 256 paths, submodule, filtered file), each refused or batched by code
  already tested through its caller.

### Round 9 dispositions (`e575cd6babeb-1791910493`, round-8 fixes; security and misalignment clean)
- **Applied**: a staged rename's source counts as shown by the status, and the
  "git status shows it unchanged" note is given only for a regular file, so neither gets
  a false cause (rob1); the note is a named string (bp2); the batch constant and its reason
  sit above the sub's comment, and the batch is 200, within macOS's 1 MiB ARG_MAX (bp1, rob
  advisory); a test for a staged rename.
- **Declined**: imp1 again (one home for the batch size): moving `argv_batches` touches a
  third hashed file for one constant; the two sizes now differ for a stated reason.

### Step 9: Migration (FR11, D10–D12)
- **Actual**: `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` (0500, hashed): report mode
  writes only the migration record; `--write` re-seals verifying records (both digests
  listed), converts blocks and owner records, writes `migrated`/`blank` records and the
  headers, in stepped, resumable order; judgement items block every write; symlinks and
  dirty trees refused; `--exclude`. Converters live in `TaskState`. `t/migrate-v21-to-v22.t`.
- **Deviations**: a header-less phase file is a judgement item resolved only by a reason;
  "already v2.2" is decided from the top-level header **or** the disk headers; the closure
  pre-check runs only on files still at their HEAD bytes (a resumed run's written files are
  past it).

### Step 10: Skills, agents, docs (D7, FR8)
- **Actual**: requirements-plan and design-plan gain Step 8a; implementation-exec gains v2.2
  notes and Step 8c; testing-exec gains v2.2 notes. Five plan reviewers take
  `{changeset_file}`, five exec reviewers `{prior_round_lens_review}`, both as untrusted data.
  plan-review.md (v2.2 subsection; §0e marked v2.1), security-review.md,
  best-practice-review.md, versioning-standard.md, glossary, INSTALL.md § Format v2.2.

### Step 11: Pool to v2.2 (D9, D13)
- **Actual**: pool headers 2.2; `validate` reports 275 unmigrated trees (not a violation).
  The D13 notice fires once per process on stderr; tests that asserted empty stderr strip
  exactly that one line, and their stdout literals are unchanged. The capture hook goes
  through `preserved_run_dir`, which now reads the round table directly so the hook stays
  silent. Template-copier tests create chains at the pool version
  (`$CWFTest::Fixtures::CHAIN_VERSION`); a new top-level task and its subtask are v2.2.
- **Deviations**: the producer's run marker stays where v2.1 writes it (after `write-tree`,
  before the `.out`), not "opened last".

### Step 12: Validation
- **Actual**: `prove -rQ t/` passes; `cwf-manage validate` clean. AC1: `t/v22-rounds.t`,
  `t/round-limit.t`, `t/task-state.t`; AC2: the v2.1 suites unchanged plus the FR7 replay;
  AC3: `t/taskpath.t`, `t/template-copier-collision.t`, `t/phase-set-history.t`,
  `t/migrate-v21-to-v22.t`, the D13 notice assertions; AC3's dry run (TC-12) is `g-`'s.
- **Deviation (Step 2)**: `format-version-mixed` means phase files with *differing* headers;
  a header-less file takes the version the others state (removing all headers is
  `validate`'s `format-version-changed`).

## Blockers Encountered

None.


## Review: implementation-exec

Run key: `ce45e8a33d64-1791911054`

### Security Review

**State**: no findings

no findings: the dirty-tree check stays fail-closed with rename and copy sources; git calls stay list-form; recorded hashes match

### Best-Practice Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/changeset-reviews/implementation-exec/ce45e8a33d64-1791911054/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/changeset-reviews/implementation-exec/ce45e8a33d64-1791911054/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/changeset-reviews/implementation-exec/ce45e8a33d64-1791911054/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/changeset-reviews/implementation-exec/ce45e8a33d64-1791911054/misalignment.md`

## Deferral Check
Before marking status=Finished, verify:
- [ ] All steps from d-implementation-plan.md executed
- [ ] All success criteria from a-task-plan.md met
- [ ] All requirements from b-requirements-plan.md addressed (if applicable)
- [ ] All design guidance in c-design-plan.md followed (if applicable)
- [ ] No planned work deferred without user approval
- [ ] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Ten review rounds; dispositions above, round 10's declines in the checkpoint commit.

## Lessons Learned
With no round limit (a v2.1 task), rounds 5–10 hardened past the design and fixed earlier fixes; stop and ask the owner past four.
