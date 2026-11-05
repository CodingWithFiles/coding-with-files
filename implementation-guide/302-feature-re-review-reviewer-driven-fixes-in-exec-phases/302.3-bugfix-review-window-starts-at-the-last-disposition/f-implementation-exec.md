# Review window starts at the last disposition - Implementation Execution
**Task**: 302.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-302.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: bugfix/302.3-review-window-starts-at-the-last-disposition
- **Template Version**: 2.2
- **Review Anchor**: 6d6820e507e79b9cd04b38bf6b86c557cd28a240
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

Steps 1–7 done in three commits; Step 8 (the live exit) belongs to `g-` and the retrospective.

| Commit | Steps |
|---|---|
| `7b030fb3` | 1 — `latest_end`, `@DECLINE_REASONS`, `decline_reason_of` |
| `618ca1ac` | 2–4 — producer step 0 and `# credited`; D1 messages; D2 waiver reason |
| `1cb4dd13` | 5–7 — `status_records`, the pre-squash guard, `review_runs_unaccounted`, docs and skill links |
| `3e6bea49`, `f58db4ca`, `c540e46c`, `90fb7f11` | fix rounds after review rounds 1–4 |
| (the checkpoint) | the round-5 follow-up: owed set as the exception |

Each commit: `prove -rQ t/` green (3,296+ tests), `cwf-manage validate` OK, hashes refreshed
in the same commit.

## Step Results

### Step 1: `latest_end` and the decline set
- **Actual**: `latest_end(\@records, phase =>, accept =>, ladder =>)` in `CWF::TaskState`,
  pure. `t/latest-end.t`: TC-3.2–3.8, TC-3.11 (a tied record proves a later letter's fields
  are never read). The decline set adds `no-terminal-round` (parent `c-` Terminology) and
  `reports-uncorroborated` (parent D-B) to 276's tokens.
- **Deviations**:
  - **Candidates are every preserved round of a phase, not one record per wf file.** A
    phase's second round starts at its first round's end, so the tamper check ("the start is
    the mark") can only be evaluated with the earlier rounds in hand; with the wf-named round
    alone every post-302.3 multi-round phase would decline `start-not-the-mark`. The walk still
    stops at the latest letter with a candidate, and declined records are simply not candidates
    (they cannot make a narrower tip, because a tip must chain back to a mark).
  - **The mark is the previous letter's tip or that letter's steps 1–3 start.** Accepting the
    wider ladder start is safe (never narrower than the mark) and is what lets `g-` chain from
    `f-`'s tip while `f-`'s own first round started from its ladder.
  - `task =>` dropped from the signature: records are already bound to the task by their digest
    and path.

### Step 2: Producer step 0
- **Actual**: `resolve_anchor_mark` runs after steps 1–3, gathers each phase's rounds
  (`phase_round_records`) and waiver (`code_review_disposition_get`), declines a wf-named round
  whose file disagrees (`round_record_of_wf`) or whose `findings`/`error` reports are not
  tracked, probes each end, and hands the result to `latest_end`. Credit ⇒ start = tip tree,
  `# anchor <tip12> step 0 credited`. Decline ⇒ reason first in `# anchor`. `# credited` on every
  run. Pinned first: `cat-file -e` exits 1 absent, 128 error (TC-L1).
- Tests (`t/security-review-changeset.t`): TC-3.1/3.10, TC-3.4 (waiver tip, `waived`), TC-3.6,
  TC-3.9, TC-3.12, TC-L1 probes (`tree-absent`, `end-not-a-tree`, `start-not-the-mark`), D-B
  `reports-uncorroborated`, and the untracked-file-unchanged-since-E1 check (0 production lines).
- **Deviations**: an earlier phase's ladder uses step 3 only when this run itself reached step
  3 (otherwise that phase has no ladder mark: wider). `withheld` is now reported for step 0 too.

### Step 3: Disposition message (D1)
- **Actual**: `successor_anchored`, the `cut` refusal and `EX_NON_NARROWING` deleted; one
  sentence per route on stdout, exit 0. POD retires exit 4. `security-review.md` gotcha 1
  rewritten. TC-L2 covers every route before and after a checkpoint, the no-jargon check, the
  no-echo check and a refused write.

### Step 4: Waiver reason (D2)
- **Actual**: `context_records_of` reads `credited` as a record without a window prefix (one
  read, duplicate check kept; an unparsable `# credited` line is `malformed`, never
  `no-record`). `--waive` copies `reason <token>`; refuses absent, duplicate, unknown or
  malformed records with the regenerate advice. The waiver grammar takes `reason <token>`,
  validated against `@DECLINE_REASONS` by writer and reader. TC-L3 complete, `--halt` and
  `--defer` unaffected.
- **Deviations**: the read-back key is `end_reason`, not `reason`: that hash's POD promises no
  free-text reason is ever returned, and a second meaning for the key would blur it.

### Step 5: Task-record completeness (D3)
- **Actual**: `CWF::Common::status_records` (stderr merged, `--literal-pathspecs` fixed,
  rename pairs kept) and `status_record_class` (the `lstat` seam). `delete` calls it with its
  own context; its tests green and unedited. `checkpoints-branch-manager` `create`/`verify`
  refuse with exit 1 and "commit it or remove it". `t/checkpoints-branch-manager.t`: every
  TC-L5 row.
- **Deviations**:
  - The symlink check walks each component of the task path below the worktree top with
    `-l`, instead of `delete`'s two-`abs_path` comparison. It answers the same question and works
    from a linked worktree, where the task directory sits under a different root than
    `resolve_num`'s.
  - A symlinked task directory and a task number with no directory are refused one guard
    earlier, by the task-tree resolver and the subtask gate. Nothing is created either way; the
    tests assert the refusal, not whose message it is.

### Step 6: Review-run accounting (D4)
- **Actual**: `_review_run_names` split out of `phase_round_records` (takes the
  `preserved_rel` path; its tests green). `review_runs_unaccounted` + `t/review-runs-unaccounted.t`:
  every TC-L6 case. Reported from `create`/`verify` through `printable`, exit unchanged.
- **Deviations**: `skip` means the phase file names no run key at all; a file that names
  some key compares epochs against every key it names, on disk or not.

### Step 7: Docs and skills
- **Actual**: `session-hygiene.md` § "Claims about disk or git come from a command run that
  turn" (advisory); links from the three SKILL.md files; `retrospective-extras.md` § 10.1;
  `security-review.md` step 0 ladder caveat, `credited` record and legend.

## Round 1 findings and the fix round

Round `6d6820e507e7-1791721479`: all five lenses `findings`.
- **Applied**:
  - security 1: step 0 credits a round only when its `round` file **and every launched
    lens's report** are tracked (was: `findings`/`error` reports only). An untracked all-clean
    round file is forgeable through the unkeyed digest. Doc says so; tests for both shapes.
  - security 2: `status_record_class` matches the exact porcelain shape (`!!`/`??` plus one
    path, no newline), so a warning merged into a record is refused, not taken as ignored.
  - robustness 1 + improvements 2: the credit's files/lines come from `count_production_lines`
    (now `(lines, files)`, `soft => 1`); a failed measurement declines `probe-failed` instead of
    printing `0 files 0 lines`.
  - robustness 2: a declined step 0 keeps step 1's `recorded-field` after the reason; doc
    example updated; test added.
  - robustness 3 + misalignment 2 + improvements 1: one reader, `CWF::TaskState::wf_run_key`,
    for `round_record_of_wf`, `_wf_named_keys` and the producer (raw octets throughout); an
    unreadable key line declines the phase `record-unreadable`.
  - misalignment 1: the producer takes its phases from `CWF::TaskLayout::phases_before`.
  - misalignment 3 + improvements 7 + best-practice 3: `preserved_rel` with no `phase` gives the
    family directory; the dummy-phase strip is gone.
  - improvements 3: the baseline anchor is read once per run.
  - improvements 5 + best-practice 5: `is_decline_reason` is the one membership test.
  - improvements 6 + best-practice 1: dead test term removed.
  - best-practice 2: the vacuous `latest_end` assertion replaced by a producer test (a waiver
    carrying `reason` still credits its end).
  - best-practice 4: `List::Util` `first`/`any`/`none`/`max`, one lookup of the tip.
- **Not applied**:
  - robustness 4 (the waiver sentence promises more than step 0 guarantees): `c-` D1 chose
    "can" for exactly that reason; the sentence does not claim the next review will start there.
  - improvements 4 (a third copy of the repo-relative task path): two copies, below the Rule of
    Three, as the reviewer says.

### Round 2

Round `5da1e2618f5b-1791722329`, the first narrowed by step 0 itself: `# credited 5da1e2618f5b
reviewed from task 302.3 phase f 22 files 1870 lines`, 645 lines reviewed instead of 2,479. All
five lenses `findings`, all on the fix round's own code.
- **Applied**:
  - security 1: credit also requires each owed path to be unchanged since staging (`ls-files
    -m`); doc and comment say "in the index" and that staging is a bar, not an authentication.
  - security 2 + robustness 1 + best-practice 1 + improvements 2: `round_records` reads the key
    once; a key line that is unreadable, duplicated or holds no run key declines the phase
    `record-unreadable`. Tests for both.
  - improvements 1: `resolve_anchor_from_baseline` is memoised per run, so all three callers
    share one read (and one warning).
  - improvements 3 + misalignment 1: the disposition writer and reader use `is_decline_reason`.
  - misalignment 2: two stale comments corrected.
  - best-practice 2: `preserved_rel`'s no-phase branch is a plain block.
  - security 3: `count_production_lines` assigns `capture_git`'s scalar before building the pair.
- **Not applied**: robustness 3 (a layout the current file is not in declines as
  `record-absent`): it is the wide direction, and the closed set has no layout token; adding one
  is a parent `c-` change.

### Round 3

Round `d26910bbf438-1791722960`, narrowed from round 2's end (334 lines). All five `findings`.
- **Applied**:
  - security 1 + robustness 1 (a regression from round 2's fix): for the run the phase file
    names, a verified agreement assigned `undef` over the round's own "not staged" decline, so
    a named, unstaged round was credited. The agreement now only adds a decline (`//=`). The
    tests had missed it because no fixture's phase file named its round. Both cases added.
  - security 2: "unchanged since staging" now hashes the bytes on disk (`hash-object
    --no-filters`) and compares them with the staged blob (`ls-files -s`). `ls-files -m` used
    git's stat cache, which `assume-unchanged`, `skip-worktree` and `core.trustctime` can mute.
  - misalignment 1 + improvements 1 + robustness 2: `round_record_of_wf` returns the key it
    judged as a third value, so `round_records` reads the file once and takes the unreadable
    reasons through `decline_reason_of`. The "read once" claim from round 2 was wrong until now.
  - best-practice 1: tests for a duplicated key line and a symlinked phase file.
  - best-practice 2 + 3, improvements 2: `scalar capture_git`; the baseline memo stores the
    scalar; comment fixed.
- **Not applied**: security 3 is a pattern note (a pathspec built without `literal`); no such
  use exists.

### Round 4

Round `aae19273b4d1-1791723543` (306 lines). Security `no findings`; the other four
`findings`, all advisory.
- **Found while recording it**: `review-report-preserve` never keeps a `no findings` report,
  so round 1's rule ("every launched lens's report must be staged") refused every all-clean
  round, which is the commonest terminal round. The tests missed it because the fixture wrote a
  report for every lens. Now owed: the `round` file plus each `findings`/`error` report; the
  fixture mirrors preserve.
- **Applied**:
  - best-practice 1 + robustness 1: `round_record_of_wf` binds `_round_agrees`' two values
    before adding the key, so a short return can never shift the key into the record slot.
  - robustness 2: tests for an edit hidden by `assume-unchanged`, a `findings` report edited
    after staging, and a staged `findings` round that credits.
  - improvements 1 + misalignment 1: `wf_run_key` is private (`_wf_run_key`); outside callers
    take the key from `round_record_of_wf`.
  - improvements 2: no copy of the lines in `_round_agrees`.
  - misalignment 3: `capture_git_soft`'s comment names its step-0 use.
- **Not applied**:
  - misalignment 2 (hash the octets `read_regular` returned, not a second open): the security
    lens judged the read-then-hash gap harmless under the stated model ("staging is a bar, not an
    authentication"); hashing in process needs a stdin-capable capture this script lacks.
  - improvements 3 (merge the two adjacent Run-key subtests): they test different readers.

### Round 5

Round `4fca795c87f8-1791724092` (295 lines), credited from round 4, whose security lens kept no
report: the all-clean fix working live. Security and robustness `no findings`; best-practice,
improvements and misalignment `findings`, all advisory and all one point: which lens reports
are owed is a copy of preserve's rule, and the drift that caused round 4's bug could recur.
- **Applied after the round** (reviewed in `g-`, whose window starts at this round's end):
  robustness's suggestion, which settles that point locally. The owed set is now "every lens
  except `no findings`", the exception rather than preserve's allow-list, so a new state can
  only cause a false decline; if preserve ever keeps `no findings` reports, the exception must
  change with it (corrected after `g-` best-practice review). A test pins the `error`
  report as owed (fixture mode `track => 'round'`); the reflowed comment is fixed.
- **Not applied**: one shared "is this report kept" predicate across `review-report-preserve`,
  `plan-round-resolve`, `CWF::TaskState` and this producer. It edits three helpers outside this
  subtask's design for a rule that, written as the exception here, now fails safe.
- **Rounds stopped here** (five): both blocking-class lenses are clean.

## Blockers Encountered
None. One process slip: an inline `perl -pi` edit to a test file, against the no-inline-scripts
rule; it was checked and is correct, and the rest used Edit.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed (Step 8 is `g-`'s and the retrospective's)
- [x] All success criteria from a-task-plan.md met so far (the live criterion is `g-`'s)
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed (deviations above)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (none)


## Review: implementation-exec

Run key: `4fca795c87f8-1791724092`

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/changeset-reviews/implementation-exec/4fca795c87f8-1791724092/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/changeset-reviews/implementation-exec/4fca795c87f8-1791724092/improvements.md`

### Robustness Review

**State**: no findings

### Misalignment Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/changeset-reviews/implementation-exec/4fca795c87f8-1791724092/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–7 implemented and green; deviations recorded per step.

## Lessons Learned
Two of three defects came from review fixes; re-read a rule's other callers before committing a fix to it.
