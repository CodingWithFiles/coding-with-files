# Exec phases refuse closure over unreviewed fixes - Implementation Execution
**Task**: 302.4 (chore)

## Task Reference
- **Tracker ID**: internal-302.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.4-exec-phases-refuse-closure-over-unreviewed-fixes
- **Template Version**: 2.2
- **Review Anchor**: 5b02acd8bc966bb27a541e3043c296457327fa8c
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
Steps 1–7 of `d-`, then Step 8's live exit. All changes are uncommitted until this phase's
checkpoint; the review window covers the whole phase either way.

## Step Results

### Step 1: `capture_cmd`, the lifted `stage`, mask strictness
- **Actual**:
  - `CWF::Common::capture_cmd` is `capture_git`'s core with the program named;
    `capture_git` wraps it. It execs in indirect-object form, so a one-element list never
    reaches a shell. `unset` removes extra names on top of the unconditional git scrub.
  - `stage` / `stage_refusal` lifted into `CWF::ArtefactHelpers`, using `stderr => 'merge'`
    and `--literal-pathspecs`; the temp file and STDERR dup are gone.
    `review-report-preserve` lost its copies (−150 lines).
  - Strict forms: `masked_free_text_ok` (≤500 octets, no fence, no `<!--`) and
    `masked_report_ok` in `CWF::Common`. `_the_reader_line` takes a code ref as its strict
    test. `**Status**:` is masked only when `status_is_valid`.
- **Tests**: `t/common.t` (`capture_cmd`), `t/artefacthelpers.t` (lock retry, literal
  pathspec, ignored path), `t/task-state.t` TC-L2.

### Step 2: resolutions record and owner-record grammar
- **Actual**:
  - `compose_resolutions` / `resolutions_read` / `finding_key`, beside the round record.
  - The owner record: `code_review_disposition_set(kind => waived|re-review, round,
    round_digest)`, written by `_owner_round_set`; `## Plan Review — Owner Choice (…)` in
    `d-`.
  - `_disposition_locate` returns the heading family.
  - `_plan_review_spans` skips the owner-choice heading, so it is never a plan block.
  - Decision 4: a superseded waiver keeps `from <rev> end <tree>` or
    `round <key> digest-of-round <12hex>`.
  - A verified Re-review no longer bars `ROUND_COMPLETE`.
- **Tests**: `t/task-state.t` TC-L6, TC-22 and TC-24 updated.

### Step 3: `latest_end` gate mark, shared builder, probe
- **Actual**:
  - `latest_end(accept => 'gate')` walks earlier letters under `mark` for the current
    letter's mark only.
  - `resolve_anchor_end($accept, …)` is the one builder for step 0 and the probe. In gate
    mode, a round the wf file does not name as latest is declined.
  - `waiver_records` reads a round waiver's ends from its round record via
    `round_waiver_record`, plus superseded waivers.
  - The owed set adds `resolutions` when it exists. Kept reports are compared with
    `CWF::ReportPreserve::report_matches_staged`.
  - `--probe`:
    - anchors at the gate's tip, so excluded paths reset to the tip's own versions;
    - builds E in its own private index;
    - writes no `.out`, marker or ref.
  - `probe_measure` counts:
    - the worktree side: E against the tip;
    - the index side: the live index ≠ `HEAD` and ≠ tip;
    - the wf file masked, and `BACKLOG.md` as parsed trees less flagged new entries.
- **Tests**:
  - `t/latest-end.t` TC-3.3 revised.
  - `t/report-preserve.t`.
  - `t/security-review-changeset.t`: probe sides, FR4, filled Author Response, BACKLOG,
    the two TC-L3 chains, and the `g-` stop.

### Step 4: gate clauses
- **Actual**:
  - `closure_refusal` gains D-E (`_post_round_refusal`, `_probe_post_round`), D-I
    (`_plan_round_refusal`) and D-J (`finding_resolution_refusal`), in that order, for any
    round that launched something.
  - Six new classes with explain bodies.
  - `_backlog_uids` reads `BACKLOG.md` from the wf file's own working tree.
- **Tests**:
  - `t/closure-gate.t`: TC-L5 with a stub probe, D-I, D-J, TC-4.15.
  - `t/closure-gate.t`: both entry points against the real probe (exit 4, then closes after
    a fix round).
  - `t/checkpoint-commit-staging.t` fixtures now record a real round.

### Step 5: owner routes and the judgement helper
- **Actual**:
  - `cwf-record-code-review-disposition --round=<key>` with `--waive` or the new
    `--re-review`. The key must be the latest round; a waiver needs a verifying record and
    binds its digest.
  - New `cwf-record-finding-resolution` (0500, registered, seeded). A `raised` line is
    sticky, and a non-verifying record is never rewritten.
- **Tests**:
  - `t/cwf-record-code-review-disposition.t` TC-4.21.
  - `t/cwf-record-finding-resolution.t` (new).
  - `t/cwf-claude-settings-merge.t` TC-4.24.

### Step 6: third-round stop and `control`
- **Actual**:
  - `third_round_refusal`. `plan-mechanical-check` (implementation) and the producer
    (`testing-exec`, not `--probe`) exit 3 or 4 before any write.
  - `control` calls `finding_resolution_refusal` directly and routes through
    `owner_question`, a pure function, so its table is testable.
- **Tests**:
  - `t/plan-mechanical-check.t` TC-4.20.
  - `t/workflow-manager-control.t`: the exhaustive table (24 combinations), plus rows from
    real records.

### Step 7: skills and docs
- **Actual**:
  - `cwf-implementation-exec`, `cwf-testing-exec` (Step 8c: flags, then `control`) and
    `cwf-implementation-plan` (Step 8a).
  - `plan-review.md`: step 0a exits 3/4; superseded blocks dropped.
  - `security-review.md`: the post-round gate and strict forms, refusal costs, owner-record
    binding.
  - `checkpoint-commit.md` § "Content after the round…".
  - Parent `c-` D-E and D-J carry the owner-approved amendment notes, added in exec at the
    owner's choice.
- **Hashes**: every hash-recorded file refreshed in this phase; `cwf-manage validate` OK.

### Step 8: live exit
Recorded below the review sections, after the first round, as the post-round edit the gate
is expected to refuse.

- Round 1 (`5b02acd8bc96-1791734335`) recorded; the probe then answered
  `post-round files 0 worktree 0 index 0`, so recording the round is not a change.
- This paragraph is the post-round edit. Closure was then attempted:
  `cwf-set-status … Finished` exited **4** with `post-round-change` ("1 file(s): 1 in the
  working tree, 0 staged"), naming the fix round and the owner's waiver as the routes.
- **Round-1 fixes** (each answered in its report's `# Author Response`):
  - a `resolutions` record deleted from disk after staging no longer reads as "no flags":
    it is owed while in the index, and D-J and the helper refuse it;
  - `--finding` is a `<lens>-<n>` label the helper enforces, so reviewer text never reaches
    a command line;
  - the following duplicates now have one owner each:
    - `round_family` (5 copies);
    - `one_line` (the sanitiser);
    - `CWF::Backlog::valid_uids` and `TaskState::backlog_uids` (one root rule);
    - `$AUTHOR_STUB`;
  - the helper writes through `CWF::DirWalk::in_dir`;
  - named captures; `--help`; type checks on `capture_cmd`'s `env`/`unset`;
  - the unreadable-record refusal has a neutral lead;
  - the docs say "at least one flag per lens", and that the block is filled before anything
    re-stages a report;
  - `plan-review.md`'s Author Response names the three flags.
- **Declined, with reasons in the reports:**
  - the refusal routes stay in the skills, as the plan requires;
  - glossary terms are 302.5's;
  - the latest-round lookup has two callers only;
  - the owner-record eval cannot fail (`disposition-unverified` refuses first);
  - the lock-retry timing has a 0.6s margin.
- Filling the round-1 Author Responses left that round usable. The probe then counted 36
  post-round files, the fixes, and the fix round (round 2) reviews them.
- **Round 2** (`2fb42ad12280-1791735345`): step 0 credited round 1's end, so the window was
  the fixes alone (1007 lines against round 1's 4798). All five lenses found smaller items.
  - **Applied:**
    - `known_to_git` tests an unborn `HEAD` explicitly, dies on any other git failure, and
      uses literal pathspecs;
    - `--finding` must carry `--lens`'s own prefix;
    - `resolutions_run_rel` is the one statement of the record's location;
    - the unreachable label normalisation is gone;
    - the `BACKLOG.md` parse cause is kept;
    - two expressions are made plainer;
    - `plan-review.md` keeps `applied | declined` for every phase and scopes the flag
      vocabulary to `d-`/`g-`.
  - **Declined and documented (security-1):** a `resolutions` record removed from disk *and*
    index before any commit still reads as never written. Committing it outside the
    checkpoint is not a route this task takes, so the limit is stated beside the
    owner-record residual in `security-review.md`. This is detection, not prevention.
  - Round 3 reviews these fixes.
- **Round 3** (`ab3370f89311-1791736069`, 412 lines): all five lenses found small items, and
  every one was applied:
  - `known_to_git` asks from the task directory through `pinned_git`, in
    `CWF::CommittedStore`'s order, and refuses a `.git` planted anywhere from the task
    directory down to the record;
  - tests cover the `HEAD` branch and the nested repository;
  - the helper keeps that check's cause;
  - finding numbers have one spelling (`[1-9][0-9]*`);
  - the guard in `resolutions_read` is plain;
  - `resolutions_run_rel` is no longer exported.
- Round 4 reviews these fixes.
- **Round 4** (`bc39e2f1ebdd-1791736669`, 256 lines): improvements found nothing. The other
  four found:
  - test assertions that were too weak (applied: the HEAD-branch test checks its reason;
    new tests for git failing on a born `HEAD` and for an untracked repository);
  - a `croak` for a caller fault, and `pinned_git`'s contract, now widened to any work-tree
    directory (applied);
  - **security-1: partly applied, the rest documented.** A `.git` planted above the task
    directory can answer for the real repository:
    - the comment claiming the probe would catch it was false, and is corrected;
    - the repository git finds must now track the task's files, and the git location
      variables are cleared;
    - a planted repository populated to match can still answer. Any discovery can be
      forged by an agent that can write the tree, so this is stated beside the
      owner-record residual in `security-review.md` as detection, not prevention.
- Round 5 reviews these fixes.
- **Round 5** (`901349c85aa1-1791737354`, 287 lines, 48 production): misalignment found
  nothing. Security and robustness both found that `GIT_COMMON_DIR` was not cleared: git
  honours it under discovery, so an inherited value could point the `HEAD` read at forged
  refs and fail open.
  - **Applied:**
    - one `@GIT_LOCATION_VARS` list (the six location variables, each documented), removed
      for the probe and for `known_to_git`, with a test;
    - distinct die messages, and a test asserting the `HEAD` one;
    - one `ls-files` listing answers both questions;
    - list-form git in the test, and the task re-tracked after the untracked-repository
      case. Round 6 found that this re-tracking was not a true restore; it now is.
- Round 6 reviews these fixes.
- **Round 6** (`8f57d9f9cb05-1791738011`, 217 lines, 40 production): security found
  nothing; it checked against git's own list of repository-local variables. The other
  four found documentation, style and test items, and all were applied:
  - the POD refers to `@GIT_LOCATION_VARS` rather than naming three of the variables;
  - the probe comment is back on `$PROBE_HELPER`;
  - `List::Util::any`, and a block loop;
  - tests for the redirecting variables, and a stub probe that checks all six (round 7
    corrected both, below);
  - the fixture's index is copied aside and put back.
- Round 7 reviews these fixes.
- **Round 7** (`abed57feabb8-1791738594`, 214 lines, 19 production): security and
  misalignment found nothing. The other three found test-only items, all applied:
  - `@GIT_LOCATION_VARS` is `our`, so the stub probe and the test read the one list, and
    the probe test sets all six (it had left out `GIT_INDEX_FILE`);
  - the alternates variable is dropped from the "HEAD still answers" loop, because git
    ignores a missing alternate directory, so that case could not fail (round 8 corrected
    the claim that the stub probe covered it).
- Round 8 reviews these fixes.
- **Round 8** (`46ff61d4cf97-1791739077`, 153 lines, 5 production): best-practice,
  improvements and misalignment found nothing. Security and robustness both found that
  reading the list from the module made the tests check it against itself, and that the
  stub probe does not exercise `known_to_git`'s removal. Applied:
  - one assertion pins the six names;
  - the born-`HEAD` case moves the commit object into an alternate store named by
    `GIT_ALTERNATE_OBJECT_DIRECTORIES`, so the check's removal of that variable is shown.
- Round 9 reviews these fixes.


## Review: implementation-exec

Run key: `5db82387a8c7-1791739207`

### Security Review

**State**: no findings

Summary: test-only change; it pins the six cleared git location variables by name and proves the deleted-record check removes an inherited alternate-objects variable, using a real alternate store in a throwaway repo, with all environment changes scoped by local

### Best-Practice Review

**State**: no findings

Summary: the new test assertions make the git-variable scrub tests able to fail, localise the environment change to a block, and use already-imported core modules; the restoring move dies without a reason message, a cosmetic gap carried over from the old line

### Improvements Review

**State**: no findings

Summary: the round-9 test changes reuse the file's existing tempdir, make_path and File::Copy imports and the computed object path; the one hand-written copy of the six git variable names is a deliberate test that fails if the module's list changes, not a duplicate that can go stale

### Robustness Review

**State**: no findings

Summary: the test now fixes the six git-variable names so a shrunken list fails it, and puts the commit in a real alternate object store so the deleted-record check's removal of that variable is actually tested; the object is moved back on every path that does not die loudly

### Misalignment Review

**State**: no findings

Summary: the test fix reuses the file's existing File::Copy, make_path, tempdir and git helpers and reads the module's one variable list; the round record keeps the earlier rounds' format; one alignment entry's condition was cut short but this change does not touch templates or phase sets

## Deviations
- **D-E with no recorded round.** D-E adds nothing when the phase has no run directory and
  its file names no run key; with a key but no directory it refuses. This mirrors D-I and
  FR14, and keeps every pre-302.2 phase and fixture closing. Deleting a phase's whole review
  tree is a tracked deletion, visible in the checkpoint diff.
- **`finding-unresolved` route `unreadable`.** A present but non-verifying `resolutions`
  record reaches closure as `finding-unresolved` with `route => 'unreadable'` and its cause,
  rather than as a seventh class. `control` reports it as `ask-user`.
- **`owner_question`** is in `CWF::TaskState`, not in `control`, so that the exhaustive table
  can test it.
- **More git variables cleared than planned.** `d-` has the probe unset three variables
  (`GIT_DIR`, `GIT_INDEX_FILE`, `GIT_WORK_TREE`), and only the probe. Review found that
  `GIT_COMMON_DIR` and the object-directory variables redirect git too, and that the
  deleted-record check needs the same isolation. One list, `@GIT_LOCATION_VARS` (six
  variables), is now removed for both.
- **Integration fixtures.** A kept report must now carry its preserved header, so the
  producer and staging fixtures write real headers and real round records.

## Blockers Encountered
None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed (Step 8's `g-` half is in `g-`)
- [x] All success criteria from a-task-plan.md met (live exit pending below)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–7 implemented; `prove -rQ t/` green; `cwf-manage validate` OK.

## Lessons Learned
In a fix round, cite the round's findings and change nothing else, so the narrowed window stays small.
