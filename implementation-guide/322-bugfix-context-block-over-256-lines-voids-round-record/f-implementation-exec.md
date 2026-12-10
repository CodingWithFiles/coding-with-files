# context block over 256 lines voids round record - Implementation Execution
**Task**: 322 (bugfix)

## Task Reference
- **Tracker ID**: internal-322
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/322-context-block-over-256-lines-voids-round-record
- **Template Version**: 2.2
- **Review Anchor**: 96873a9b41d5a8b3bcd183379968e495d3d2a933
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment,privacy

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met (baseline suite green apart from the file under edit)
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1 to 4 of d-, sub-steps 2.1 to 2.7. Step 5 is the owner's step at g-.

## Step Results

### 2.1 Bound and writer (D1, D2)
- **Actual**:
  - `CWF::IO`: `our $CONTEXT_MAX_LINES = 256`.
  - `security-review-changeset`:
    - `render_context_block` is split into `context_block_records` (the lines, plus the set-aside paths) and the encoder.
    - Derived-upstream rules are disclosed as one `# excluded <n> files (<pct>%) derived-upstream derived-upstream` record, with the `set-aside-list` frame after the terminator.
    - `refuse_oversize_block` renders the real block with the `keepalive-failed` note counted. It runs before `begin_review_run`, and past the bound it exits 1 with the breakdown. It removes the phase's previous `.out` through the new public `CWF::ArtefactHelpers::unlink_guarded`.
    - `count_production_lines`, `$window` and `$breach` now come before the run boundary.
  - `alignment-resolve`: `changeset_is_block_only` accepts exactly one well-formed frame.
- **Tests**: TC-1/TC-2 (303 set-aside paths: one record, a fully listed frame, a block of under 40 lines); TC-3/TC-4 (255 lines written, 256 with the forced keepalive note, the next one refused with no `.out` and the marker byte-identical); TC-5; NFR3.
- **Deviations**:
  - TC-1 uses 303 paths, not 1000. Any count past the old per-path limit makes the point.
  - Under git 2.43, `git apply --numstat` refuses a file that holds no patch before the helper reaches the block-only check, so every empty round disabled the alignment filter. The defect predates this task. It was logged in BACKLOG.md as "alignment-resolve disables its filter on every block-only changeset". It is now fixed here, after review round 1 (see below), and the entry is retired at j-.

### 2.2 Record family (D3 records)
- **Actual**:
  - `TaskState.pm`: the `rested` kind in `%RUN_RECORD_KIND`.
  - `run_record_files()`.
  - `compose_rest_detail` / `rest_detail_parse` / `rest_detail_read`. The lens must be in the phase's expected set, appear once, and have a bounded length. The reason must pass `record_free_text_ok`. The parser never dies.
- **Tests**: TC-16 in `t/review-round-rest.t`: seven compose refusals and seven parse failures.

### 2.3 Reader filter (D4, D5)
- **Actual**:
  - `phase_rests($task_dir, letter => …)` is the one reader of `rest-<key>`.
  - `phase_round_records` filters out a verified rest, and keeps a failed one with `rested-reports-changed` or `rested-record-unusable`. When `rested` itself is unreadable, every record-less run is marked.
  - `_round_count` adds rested keys that are not runs and not gone discarded runs.
  - `review_runs_unaccounted` skips the phase-level run records, `blank`, `rest-<key>` and rested runs.
  - `%DECLINE_OF` maps the two new reasons.
  - `closure_refusal_explain(REFUSAL_ROUND_END_UNUSABLE)` names the rest route for an earlier round, and states the integrity refusal for a rest that no longer verifies.
- **Tests**: TC-10, TC-11 and TC-18.

### 2.4 Privacy primitive
- **Actual**: `CWF::Privacy::private_findings($root, \@rels, region => {rel => bound})` is check-only. `discard_plan` now calls it. `privacy_fix` in `cwf-checkpoint-commit` checks each rested report's Author Response region and never rewrites it.
- **Deviation**: it takes a list of paths, not one, so a configured scanner runs once per call, as discard ran it.

### 2.5 Rest module and helper (D3)
- **Actual**:
  - New `CWF::RoundRest` (`rest_plan`, `rest_apply`).
  - New `cwf-review-round-rest`, a thin wrapper modelled on discard. It refuses a non-terminal stdin, takes `confirm_typed('rest <key>')` and then a reason line.
  - Both are registered at owner-only modes: lib 0600, helper 0500.
- **Tests**: TC-6 to TC-9, and the wrapper's non-TTY and usage exits.
- **Deviation**: the re-recordable check uses only the current run marker (it names the key); the scratch `.out` is not read for a `window-record`. The marker names the newest run, and the newest run is already refused as latest, so the narrower check refuses the same rounds.

### 2.6 Consumers
- **Actual**:
  - `review-report-preserve` `record_round` refuses a rested key with cause `round-rested` ("round <key> was put to rest by the owner; it takes no record"). It is documented in the POD and security-review.md.
  - `cwf-checkpoint-commit` prints `rested round <key>: <reason> (<n> reports)` after the closure gate.
- **Tests**:
  - The `t/review-report-preserve.t` rested case.
  - TC-12/TC-13 end to end, in `t/review-round-rest.t`:
    - before the rest, the checkpoint refuses and prints the filled-in `! cwf-review-round-rest` command;
    - after it, the phase closes (exit 0) and prints the rest;
    - a location in a rested report's Author Response refuses, names discard, and is not rewritten.
- **Deviation**: TC-13 does not separately assert that `_latest_chain` reaches a mark for both start shapes. The filter removes only runs with no record. Such a run has no `start` or `end`, so it never enters the chain walk, and the chain is the same as before the rest. g- can add the two-shape assertion if wanted.

### 2.7 Protection (D6)
- **Actual**:
  - The built-in review exclusion is narrowed to `<family>-reviews/*/*/**`.
  - `CWF::Privacy::run_record_denies()`, reconciled by `cwf-claude-settings-merge`.
  - The TrustFiles run-record rule.
  - `cwf-review-round-rest` is in `%NO_AGENT_GRANT`.
  - The history scrub:
    - `stash_rests` reads each phase's rest bounds before its runs are walked;
    - `rested_run_dir` rewrites rested reports under those bounds;
    - `rest_blob` reseals `rest-<key>`;
    - `rested` joins the phase-level kinds.
- **Tests**: TC-15 (changeset, denies, the Bash rule, `db/migrated` stays writable, the three-copy consistency test, no grant) and TC-17.
- **Deviation, found by the suite**: with the narrowed exclusion, a phase-level run record written after the latest round (the migration's `migrated`, an owner's discard or rest) read as post-round content. That refused closure for migrated phases (LC-18, LC-37), and would refuse the phase a rest unblocks. So `--probe` alone also excludes `<family>-reviews/*/{migrated,discarded,rested,blank,rest-*}`. The reviewed changeset still carries them (D6b).

### Step 3: Testing
- The full suite is run after each group. validate is OK, with every touched hashed file refreshed: `IO.pm`, `ArtefactHelpers.pm`, `TaskState.pm`, `Privacy.pm`, `RoundRest.pm`, `TrustFiles.pm`, six helpers, and three docs.

### Step 4: Documentation
- `security-review.md`:
  - the Exclusions changes: the aggregate record, the frame, the narrowed built-in rule and the probe exception;
  - the TrustFiles run-record rule and its limits;
  - "The context block's bound";
  - `round-rested`.
- `checkpoint-commit.md`: "A round with no record".
- Both exec skills' round-end handling.
- The glossary: `rested round`.

### Review round 1 fixes (run `fdbebb038c73-1796884703`)
All 16 findings were applied; the Author Response line in each report gives the detail.
- **Shared report reader.** `CWF::RoundRest` reads reports through the new `CWF::TaskState::run_report_octets`, which uses the verifier's reader and its 4 MiB bound, so a rest never binds a report the verifier cannot read back. Lenses come from `rest_lenses`, and paths from `preserved_report_path` and `round_file_path`.
- **One list of run-record names.** `CWF::TaskState::run_record_globs` is the list. The following derive from it:
  - `_is_run_record_file`;
  - the probe exclusion;
  - `CWF::Privacy`'s denies;
  - the history scrub, which uses `run_record_files`.

  `blank` is now covered by the denies and by the Bash rule. TrustFiles keeps its copy, which the test pins to the accessor.
- **The repo's own config.** The declared `plan-reviews/**` and `changeset-reviews/**` review rules are removed from `implementation-guide/cwf-project.json`; they hid the run records again. The template note names the narrowed rule.
- **Rested keys.** In `review_runs_unaccounted`, a rested key is skipped only when its entry is a directory whose rest verifies. A failed rest whose run directory is gone still refuses closure. An unreadable `rested` record gives its own reason, `rested-list-unreadable`. Every restore advice is now the owner's `!` step.
- **`alignment-resolve`.** Block-only is now tested before `git apply`. The frame's path count must match its header. TC-5 and TC35 now run the helper.
- **Smaller fixes.** `unlink_guarded` is a plain rename (the `goto` alias is gone), and a POD row's alignment is restored.
- **Tests added:** an over-bound report refused at the plan; the rested-list explanation; a rested run directory gone; a symlink named with a rested key.

### Review round 2 fixes (run `2fceb7e5d8ba-1796885681`)
All three findings were applied:
- **A rested round that is later discarded.** It no longer blocks closure. Discard is the route for private text in a rested report, and it removes the run directory, which round 1's gone-directory refusal had turned into a dead end. If the `discarded` record cannot be read, nothing counts as settled and closure still refuses. Both cases are tested.
- **`CWF::Privacy` loads lazily again.** The deny list is the function `run_record_denies`, which loads `CWF::TaskState` only when called. The privacy scanner's unattended callers therefore never compile it. This resolves two reports' findings at once.
- A stale comment in `security-review-changeset` is corrected.

### Review round 3 fixes (run `472692912064-1796886342`, the owner's re-review)
All four findings were applied. Three were the same overlap bug as round 2: a round can be both rested and discarded. The owner asked why separate records existed. No reason outweighed the cost, so the fix removes the cause instead of adding another precedence rule:
- **The `rested` key list is removed.** A round is rested while its `rest-<run-key>` file exists. `cwf-review-round-rest` writes and stages only that file.
- **A discard removes the rest file first.** It runs before `discarded` is written, so an interrupted discard leaves a record-less round that still counts, and no round is ever both. The round 2 settlement rule and its unreadable-record case are deleted.
- `phase_round_records`, `_round_count`, the rest route and `review-report-preserve` all read rests through `phase_rests`. The `rested` kind is gone from `run_record_globs`, TrustFiles and the deny list.
- `.claude/settings.json` still holds the four `rested` denies from the earlier merge; the merge helper never removes entries, so the owner removes them with a staged script.
- This file's § 2.7 and Blockers name `CWF::Privacy::run_record_denies()`.
- BACKLOG: "Simplify phase review records into one disposition record", which would merge `migrated` and `discarded` too, plus why no review lens raised the design.

## Pass 2 Results

Pass 2 carries out d- pass 2: the bound becomes a constant, the rest route goes, and one owner waiver of the latest round settles the phase's record-less rounds. Pass 1's results above stay as history.

### 2.1 Constant bound (D2)
- **Actual**: `CWF::IO` declares `use constant CONTEXT_MAX_LINES => 256`. `read_context_block`, the producer's `refuse_oversize_block`, `t/io.t`, `t/security-review-changeset.t` and the security-review.md text all read it. The NFR3 source-scan subtest is removed: a constant cannot be reassigned, so the scan no longer guards anything.

### 2.2 Rest route removed (D5)
- **Actual**:
  - Deleted `CWF::RoundRest`, `cwf-review-round-rest` and `t/review-round-rest.t`, with their two manifest entries.
  - `TaskState.pm`:
    - `phase_round_records` lists each run with its own reason again;
    - the rest functions are gone (`rest_lenses`, `run_report_octets`, `compose_rest_detail`, `rest_detail_parse`, `rest_detail_read`, `phase_rests`), as are their `%DECLINE_OF` reasons, the `_round_count` term and the `review_runs_unaccounted` skip;
    - `run_record_globs` becomes `run_record_names` (the kinds plus `blank`, no glob), and `_is_run_record_file` is an exact match.
  - The record-absent explanation drops the rest command. For an earlier round it says the owner's waiver of the latest round covers it; for the latest round it says to re-run Step 8. The waiver itself is Steps 2.3–2.6.
  - `CWF::Privacy`: `private_findings` judges files whole only, and now refuses a file it cannot read; the region mode, the discard's rest unlink and the `rest-*` denies are gone.
  - `cwf-checkpoint-commit` (the rested-round print and scan), `review-report-preserve` (`round-rested`), TrustFiles (`rest-*`), `cwf-history-scrub` (the rest bindings and resealing) and `cwf-claude-settings-merge` (the no-grant entry) lose their rest code. The template note and the tests follow.
  - Docs: the glossary loses "rested round", and its code-review waiver entry says a latest-round waiver covers earlier record-less rounds. The checkpoint-commit.md "A round with no record" and both exec skills describe the waiver route, written ahead of Steps 2.3–2.6 so the docs change once.
- **Checks**: the FR5 grep finds the rest route only in `.claude/settings.json`'s four `rest-*` denies, which are the owner's step (`! perl <scratch>/task-322/drop-rest-denies.pl`, dry-run on a copy: exactly those four lines removed). validate is OK after the rehash, and the full suite passes (194 files, 4199 tests).
- **Deviation, found by the suite**: `sort run_record_files(), 'blank'` parses `run_record_files` as `sort`'s comparator, so `run_record_names` builds the list first and sorts it.

### Pass 2 review round 1 fixes (run `96873a9b41d5-1796901710`)
All 13 findings were applied; each report's Author Response line gives the detail.
- `unlink_guarded` reports a symlink it leaves in place instead of reading as removed (security-1, important).
- The oversize refusal counts a `dropped-rule` line's class, so a block full of dropped declared rules names the project's config, not a CwF defect. TC-4b tests it (best-practice-1, robustness-1).
- The set-aside list is scrubbed with the rule-class scrub (`scrub_rule_token`, hoisted to file scope) that the old per-path record used (misalignment-2).
- TC-15's `rest-` fixture became a `blank` record, so § 2.2's FR5 claim now holds; the `restore` case in `t/trust-files.t` went with the `rest-*` pattern.
- The record-absent explanation ends with the owner-choice pointer instead of a hand-copied command, and `privacy_fix` passes only the keys it reads.
- The name helpers sort into an array before returning it, and `_is_run_record_file` uses `List::Util::any`.
- The BACKLOG entry "Simplify phase review records into one disposition record" describes the rest route as removed.

### 2.3–2.6 The waiver covers earlier record-less rounds (D3, D4)
- **Owner decision (2026-12-10), a deviation from d-**: the waiver of a latest round with no record is dropped. That route (the recorder's `--window` path for a round, the round-plus-window grammar, its question wording and its producer branch, about 150 lines) served only a record-less latest round whose re-run halts over the cap, now rare. A latest round with no record is always redone; the dead end is in BACKLOG as "A latest review round with no record has no route when its redo halts over the cap". d- Steps 2.4–2.5 and e- TC-21/23/24/25/26/29 shrink to match; e- is corrected at g-. The code had been written and is reverted.
- **Actual**:
  - `TaskState.pm`:
    - `known_to_git` answers `index`, `HEAD` or 0;
    - new `record_in_git` (the index, HEAD, or the last commit since the baseline that added or changed the file, `--no-renames --diff-filter=AM`; it dies when the baseline or git cannot say), `record_deleted_text` (show and restore per place), and `waiver_cover`;
    - `waiver_cover` answers `cover` only when the latest run has a record and a verified current waiver binds its digest; `covered` is every earlier record-less run, `blocked` names one whose reason is not `record-absent`, `deleted` one git still holds; `key =>` judges an unrecorded waiver and `records_only =>` spawns no git;
    - `record-deleted` joins `@DECLINE_REASONS`; `_post_round_refusal` attaches the deleted answer, and the explanation prints `record_deleted_text`.
  - The recorder checks a `--waive --round` against `waiver_cover` before writing: `blocked` and `deleted` refuse, and git failing exits `EX_IO` with nothing recorded. `--question` names the rounds a Waive also covers (`OwnerDialog::question`).
  - The producer's `round_records` drops covered runs, and declines the whole letter `record-deleted` or `record-unreadable` when the cover says so or cannot be read.
  - `cwf-checkpoint-commit`: `privacy_fix` reads covered rounds' reports whole and check-only through the new `CWF::Privacy::run_report_files` (also used by `discard_plan`; a non-regular report refuses), refuses a deleted record with show and restore, and the closure prints `round <key>: no record; covered by the owner's waiver of round <latest>` for each.
  - `_limit_decision` and `_audit_owner` need no change: a waiver of a recorded latest round already binds through `owner_round_record`.
- **Tests**: new `t/waiver-cover.t`: `waiver_cover` (none, by key, covered, a broken latest record, blocked, a later record-less round); a deleted record in the index, in HEAD, in a commit and renamed in, and a missing baseline; the explanation; the question; the recorder's refusals; and end to end, the stuck phase closing on one waiver, with private text and a symlinked report in a covered round refused and a deleted record refused. The full suite passes (195 files, 4209 tests).
- **Size**: pass 2 so far changes production code by +319/−755 lines.

## Blockers Encountered

- `.claude/settings.json` is tracked, and `cwf-claude-settings-merge` adds the `CWF::Privacy::run_record_denies()` list to it. The sandbox does not let an agent write it. The owner ran the merge, which reported nothing to add: the denies were already in place. The new TrustFiles rule refused one of this phase's own greps that named a run record, which is the behaviour TC-15 tests. After round 1, `blank` joined the denies, so the owner runs the merge again before this phase is committed.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed (Step 5 is g-'s owner step)
- [x] All success criteria from a-task-plan.md met (pending g-)
- [x] All requirements from b-requirements-plan.md addressed (as corrected in c-/d-/e-)
- [x] All design guidance in c-design-plan.md followed (deviations above)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (the alignment-resolve item is a pre-existing defect, not deferred scope)

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `96873a9b41d5-1796901710`

### Security Review

**State**: findings

Summary: the newly public guarded-unlink helper reports success for a symlink it leaves in place, so a caller relying on the path being gone is misled; harmless in the oversize refusal because that path always exits 1

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/changeset-reviews/implementation-exec/96873a9b41d5-1796901710/security.md`

### Best-Practice Review

**State**: findings

Summary: the oversize-block refusal never counts dropped declared rules, so it can blame CwF for a project's config; a test and a backlog entry still describe the removed rest route as live; new name helpers return sort in scalar context and use grep where the module uses any

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/changeset-reviews/implementation-exec/96873a9b41d5-1796901710/best-practice.md`

### Improvements Review

**State**: findings

Summary: a test still creates and asserts the removed rest-route record; checkpoint closure passes three refusal inputs nothing reads; the new record-absent refusal hand-copies the waiver command into four places instead of pointing to the owner-choice procedure, and the copies already omit the phase file argument

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/changeset-reviews/implementation-exec/96873a9b41d5-1796901710/improvements.md`

### Robustness Review

**State**: findings

Summary: the oversize-block refusal never counts dropped declared exclusion rules, so it can tell a project to report a CwF defect for its own config; a changeset test still asserts a removed rest record is reviewed

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/changeset-reviews/implementation-exec/96873a9b41d5-1796901710/robustness.md`

### Misalignment Review

**State**: findings

Summary: removing the rest route left a test that still writes and asserts a rest-<key> file and a backlog entry naming a renamed function; set-aside upstream paths are scrubbed with the path scrubber although rule-class characters admit them; the new latest-round waiver hint omits the required --file and the owner-choice procedure pointer

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/changeset-reviews/implementation-exec/96873a9b41d5-1796901710/misalignment.md`

### Privacy Review

**State**: no findings

Summary: the implementation-exec changeset names no people, hosts, accounts, private services, internal URLs or local tool output; paths are repo-relative or placeholders, the sibling project stays unnamed, and owner-choice ids and fixtures are opaque or synthetic

## Status
**Status**: Finished
**Next Action**: Pass 2: d- Steps 2.1–2.6
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Pass 1: the per-path derived-upstream lines became a count and a list pointer; the alignment-resolve block-only check moved before `git apply --numstat`. Pass 2: the bound is `CWF::IO::CONTEXT_MAX_LINES`; the rest route is removed (+319/−755); `waiver_cover` and `record_in_git` added. The owner waived round `96873a9b41d5-1796901710`.

## Lessons Learned
The record-less latest round was called rare when its route was dropped; it was the sibling's actual state.

## Review: Owner Choice (Waived)

**State**: waived

The owner chose this in the question dialog.

```text
round 96873a9b41d5-1796901710 digest-of-round 6ba3cd76bda6
path dialog session f33ff01f-2078-44e9-be08-b00a525688f7 call toolu_01MidTZf3k7q64RB8Vf7UEEF
superseded re-review
superseded waived round 472692912064-1796886342 digest-of-round e55c31e83e75
superseded re-review
digest 86fceb2111ba
```
