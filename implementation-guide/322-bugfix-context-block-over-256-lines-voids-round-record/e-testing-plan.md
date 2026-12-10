# context block over 256 lines voids round record - Testing Plan
**Task**: 322 (bugfix)

## Task Reference
- **Tracker ID**: internal-322
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/322-context-block-over-256-lines-voids-round-record
- **Template Version**: 2.2
- **Review Anchor**: 96873a9b41d5a8b3bcd183379968e495d3d2a933

## Goal
Prove three things:
- the context block no longer grows with the number of set-aside files, and one constant bounds it;
- one owner waiver of the latest round closes a phase whose rounds have no record, and covers nothing a git-held record, a later edit or a later round would need;
- the rest route is gone, and the run-record protections still hold for `migrated`, `discarded` and `blank`.

### Pass 2 (2026-12-10)
Pass 1's TC-6 to TC-13 and TC-16 to TC-18 tested the rest route. They go with it (d- D5); f- keeps their pass 1 history. TC-1 to TC-5 are unchanged and pass in the tree. TC-14 and TC-15 are rewritten. Pass 2's cases start at TC-19, so no number means two things.

## Test Strategy
### Test Levels
- **Unit:** called in process with fixture bytes and fixture repositories:
  - `waiver_cover`, `known_to_git`, `record_in_git`, `record_deleted_text`;
  - the owner-record grammar (`_owner_round_set` and its parser);
  - `OwnerDialog::question`;
  - `CWF::Privacy::run_report_files` and `private_findings` in whole mode;
  - `changeset_is_block_only` (pass 1).
- **Integration:** each helper as a subprocess against a fixture git repository:
  - `security-review-changeset` (gate mode, `--probe`, the bound);
  - `cwf-record-code-review-disposition` (`--question`, `--waive`, `--dialog`);
  - `cwf-checkpoint-commit` (`privacy_fix`, the cover lines);
  - `cwf-review-round-discard`;
  - `review-report-preserve`, `cwf-history-scrub`, `cwf-claude-settings-merge` and the TrustFiles plugin, for the removal.
- **System:** closure end to end through `closure_refusal`, the probe and `cwf-checkpoint-commit`, in the seven c- Data Flow shapes (TC-29).
- **Acceptance:**
  - `prove -rQ -j16 t/` passes;
  - `cwf-manage validate` is OK;
  - the owner steps (below).

### Test Coverage Targets
- **Overall:** every new or changed refusal has a test that names its cause and its next step.
- **Critical paths, each 100% covered:**
  - every `waiver_cover` answer: `undef`, `cover`, `blocked`, `deleted`, and a die;
  - every `at` of a deleted record: index, HEAD, a history commit;
  - each consumer's branch on each answer: the recorder, `round_records`, `_limit_decision`, `_audit_owner`, `_post_round_refusal`, `privacy_fix`;
  - the 255/256 boundary (pass 1, TC-3).
- **Edge cases:**
  - a record renamed in, then deleted;
  - an unreadable baseline, and git output that is neither empty nor one sha;
  - a covered report that is unreadable, or a symlink;
  - a digestless waived round with no window;
  - a waiver recorded before this change (TC-31).
- **Regression:** the suite is green, including `t/closure-gate.t`, `t/latest-end.t`, `t/privacy-round.t`, `t/checkpoint-anchor.t`, `t/history-scrub.t` and `t/limit-decision-units.t`. No assertion is weakened except those that tested the rest route, which go with it.

### Requirement corrections carried from c- and d-
- AC4 speaks of a "new bound" above 256. D2 keeps 256. A v2.0.321 artefact past it reaches closure as `record-absent` and closes by the FR4 waiver (TC-14).
- "No record" is `record-absent` alone. Every other decline is an integrity refusal that no waiver clears (TC-19, TC-21, TC-29).
- FR4's first relaxation is in the recorder and the grammar. `owner_round_record` is unchanged, so a record-less waiver never suppresses post-round content (TC-29 case f).
- A record-less latest round under the cap is redone, not waived. The record-less waiver needs `--window` and `--from-changeset` from an over-cap halt (TC-21).

## Test Cases
### Functional Test Cases
- **TC-1 to TC-5 (FR1–FR3, D1):** unchanged from pass 1, and passing (f- Step 2.1). In short:
  - TC-1: many set-aside paths make one `excluded` record, and the round is recorded;
  - TC-2: the `set-aside-list` frame lists every path once, with a matching count;
  - TC-3: 255 lines are written; 256 with the forced keepalive note read back; one more is refused with no run marker;
  - TC-4: a refusal leaves no `.out`, and the marker is byte-identical;
  - TC-5: an empty diff with a list is block-only; a second frame is not.
- **TC-14 (NFR5, AC4): backward compatibility.**
  - **Given:**
    - a v2.0.321 artefact with per-path `excluded` lines within 256;
    - one past 256, for a non-latest round.
  - **When:** each is read and recorded.
  - **Then:**
    - the first records as before;
    - the second is refused `oversize`, and closure declines its round `record-absent`;
    - a waiver of the latest round covers it (TC-29 case c);
    - existing round records keep their meaning.
- **TC-15 (D5 kept protections).**
  - **Given:** the narrowed built-in exclusion, `@RUN_RECORD_DENIES` and the TrustFiles rule, with `rest-*` removed.
  - **When:**
    - a changeset includes a new `migrated`;
    - a merge writes settings;
    - an agent Bash call names `…/plan-reviews/f/blank`;
    - a project file named `db/migrated` is edited.
  - **Then:**
    - phase-level records appear in the changeset, and run-directory contents do not;
    - the denies are present, and none names `rest-`;
    - the Bash call is refused;
    - `db/migrated` stays writable;
    - `t/trust-files.t` asserts every `%RUN_RECORD_KIND` name plus `blank` is covered by all three.
- **TC-19 (D4): `waiver_cover`.**
  - **Given:** a fixture phase and runs in each shape.
  - **When:** `waiver_cover` runs.
  - **Then:**
    - (a) no waiver, or a waiver naming another key: `undef`;
    - (b) a digest waiver of a recorded latest run: `cover`, with the record's start and end, and `covered` empty;
    - (c) a digest waiver whose digest no longer matches the record: `undef`;
    - (d) a record-less latest run with a window waiver: `cover`, with the waiver's start and end, and the latest key in `covered`;
    - (e) a record-less earlier run under (b) or (d): its key is in `covered`;
    - (f) an earlier run declined other than `record-absent`: `blocked`, naming that run and its reason;
    - (g) a covered run's `round` file known to git: `deleted` (TC-20);
    - (h) a round started after the waived key: `undef`;
    - (i) `records_only => 1`: no git is spawned (a `PATH` with a failing `git` stub), and no `deleted` answer is given;
    - (j) `key => $k`: the not-yet-recorded waiver is judged as if recorded.
- **TC-20 (D4): a record known to git.**
  - **Given:** a covered run's `round` file:
    - staged in the index;
    - committed, then removed with `git rm` (staged deletion);
    - committed, then removed in a later commit;
    - renamed in from another path, committed, then removed;
    - and separately, an unreadable baseline, and a `git` stub printing a non-sha line.
  - **When:** `waiver_cover` runs.
  - **Then:**
    - the first four answer `deleted` with `at` = `index`, `HEAD`, the commit, the commit;
    - `record_deleted_text` prints, per `at`, `git show :<rel>` / `git checkout -- <rel>`, `git show HEAD:<rel>` / `git checkout HEAD -- <rel>`, and `git show <sha>:<rel>` / `git checkout <sha> -- <rel>`;
    - the baseline and stub cases die, and no consumer reads a die as `undef`.
- **TC-21 (D3): the recorder.**
  - **Given:** a phase whose latest run has no record, and a halted `.out` with its `# window-record`.
  - **When:** `cwf-record-code-review-disposition` runs in each variant.
  - **Then:**
    - `--waive --round=<key> --window=<rec> --from-changeset=<.out>` records `round <key>` with no digest, beside `window … end <E> kind waived`;
    - without `--from-changeset`, or without `--window`: refused;
    - a recorded latest run with `--window`: refused;
    - a latest run declined other than `record-absent`: the existing "does not verify … Re-review it instead" refusal;
    - `blocked`: refused, naming the run and reason;
    - `deleted`: refused with the show and restore commands;
    - git dies: exit `EX_IO`, nothing written;
    - `--re-review --round` with `--window`: still refused;
    - `--question` JSON names `covered`, `window` and `end`; `--dialog` writes from those records.
- **TC-22 (D3): the grammar.**
  - **Given:** owner records written by `_owner_round_set` and read by the parser.
  - **Then:**
    - a waived round with no digest and a window with an end round-trips;
    - the same without a window, or with a window and no end, is malformed;
    - a re-reviewed round with a window is malformed.
- **TC-23 (D3): the owner question.**
  - **When:** `OwnerDialog::question` renders a round decision with a window and `covered`.
  - **Then:** the text names the window as the window kind does, and ends "It also covers the rounds with no record: <keys>." `decision_key` is the run key.
- **TC-24 (D4): the gate.**
  - **Given:** the TC-19 (d) phase.
  - **When:** `security-review-changeset` runs in gate mode and `--probe`.
  - **Then:**
    - the run-key check passes on the cover's key, and covered runs are dropped;
    - the waived record is built once, flagged `latest` and `cover`;
    - `latest_end` takes it as L, and `_latest_chain` reaches the steps 1–3 mark in one step (`t/latest-end.t`);
    - a `deleted` answer declines the phase `record-deleted`, which is in `@DECLINE_REASONS`;
    - a die declines `record-unreadable`.
- **TC-25 (D4): the limit decision.**
  - **Given:** a phase at the round limit.
  - **Then:**
    - with a cover, `_limit_decision` answers `not-at-limit`;
    - with a deleted record, owner `unreadable`, its detail from `record_deleted_text`;
    - with `records_only`, it spawns no git (as TC-19 (i)).
- **TC-26 (D4): the status line.** `_audit_owner` shows a record-less waiver as binding, as it does a digest waiver.
- **TC-27 (NFR2): the refusal texts.**
  - **Then:** `closure_refusal_explain`:
    - for a latest `record-absent`, says to re-run Step 8 and names `cwf-record-code-review-disposition --question --round=<key> --window=<breach record> --from-changeset=<.out>` for an over-cap halt;
    - for an earlier `record-absent`, says a waiver of the latest round covers it;
    - for `record-deleted`, prints `record_deleted_text`; when `waiver_cover` no longer answers `deleted`, the generic text.
- **TC-28 (D4): the checkpoint.**
  - **Given:** a covered phase whose reports are in each state.
  - **When:** `cwf-checkpoint-commit` runs `privacy_fix`.
  - **Then:**
    - covered runs are not refused for an unusable record and are never rewritten;
    - each report is scanned whole, through `run_report_files`;
    - an unreadable report, or a symlinked one, refuses;
    - a planted term in the waived latest run refuses, naming the hand fix only;
    - a planted term in an earlier covered run refuses, naming the hand fix and `cwf-review-round-discard`;
    - `cwf-review-round-discard` refuses the waived latest round and, through the shared `run_report_files`, any non-regular report;
    - closure prints `round <key>: no record; covered by the owner's waiver of round <latest key>` per covered key.
- **TC-29 (FR4, AC3): closure end to end.** Each case runs `closure_refusal`, the probe and `cwf-checkpoint-commit`.
  - (a) The sibling's shape: an earlier and the latest round without a record, and the redo over the cap. Before the waiver, the refusal names the waiver (NFR2). After one waiver, the phase closes.
  - (b) A phase whose only round has no record: one waiver closes it.
  - (c) A record-less earlier round under a recorded latest round: one digest waiver of the latest closes it.
  - (d) At the round limit: the waiver is the owner's answer, and closure asks nothing more.
  - (e) A committed `round` file deleted after it was written: refused, with the show and restore commands. After `git checkout <sha> -- <rel>`, the restored record is judged as any other.
  - (f) An edit after the waiver: refused `post-round-change`.
  - (g) A new round after the waiver: not covered; closure judges it.
  - (h) A present record altered after the round: refused, waiver or not.
  - (i) After (a) closes, the next changeset starts at the waiver's end tree and is within the cap.
- **TC-30 (FR5): the rest route is gone.**
  - **Then:**
    - `git grep -E` under `.cwf/`, `.claude/` and `t/` for `RoundRest|round-rest|round-rested|rested round|rested-|rest-\*|rest-<|rest_detail|rest_lenses|run_report_octets|phase_rests` returns nothing, except `.claude/settings.json` until the owner step;
    - `script-hashes.json` names no removed file, and `cwf-manage validate` is OK;
    - `checkpoint-commit.md` and the glossary name the FR4 waiver as the route for a round with no record;
    - `review_runs_unaccounted` notes a stray `rest-x` `malformed`, as any unknown name.
- **TC-31 (D4): a waiver recorded before this change.**
  - **Given:** a digest waiver of a recorded latest round, written by the pre-change recorder, over an earlier record-less round.
  - **Then:** it covers that round, and closure prints its cover line.

### Non-Functional Test Cases
- **Performance (NFR1):** no test. The changeset path adds no per-path subprocess or git call, and `waiver_cover` adds at most one `git log` per covered run, none with `records_only`.
- **Security (NFR4, FR4):**
  - TC-20, TC-21, TC-22, TC-28 and TC-29 (e), (f), (g), (h).
  - TC-1/TC-2 (pass 1): a path outside the safe set stays in the diff, not the list.
  - A die in `waiver_cover` never reads as no cover or as a cover (TC-20, TC-21, TC-24).
- **Usability (NFR2):** TC-27, and TC-29 (a) before the waiver. Every refusal names the round key, the cause and the command.
- **Maintainability (NFR3):** `t/io.t` and `t/security-review-changeset.t` read `CWF::IO::CONTEXT_MAX_LINES()`; `$CWF::IO::CONTEXT_MAX_LINES` is not defined.
- **Reliability (NFR5):** TC-14, TC-31.

## Test Environment
### Setup Requirements
- Fixture git repositories in temporary directories, built by the existing `t/lib/CWFTest` helpers, including `PrivacyFixtures` for planted terms.
- The scratch directory is isolated per test through the existing scratch override.
- A `git` stub on `PATH` for TC-19 (i), TC-20 and TC-25.
- No network, and no real home directory: the privacy home comes from `CWFTest::PrivacyHome`.

### Automation
- `prove -rQ -j16 t/`, in the background after each f- sub-step and at g-.
- `cwf-manage validate` after each hashed-file change.

### Owner steps
- **f-:** the owner runs `! perl <scratch>/drop-rest-denies.pl` to remove the `rest-*` denies from `.claude/settings.json`.
- **g-:** on the task branch, the owner records one waiver on a copy of the stuck sibling task and confirms that its f- checkpoint passes. The agent stops at g- and asks for this. It is never deferred.

## Validation Criteria
- [ ] TC-1 to TC-5, TC-14, TC-15 and TC-19 to TC-31 pass.
- [ ] `prove -rQ -j16 t/` is green.
- [ ] `cwf-manage validate` is OK.
- [ ] Both owner steps are done.
- [ ] No test is disabled or weakened, other than the rest route's, which go with it.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Run in g-. TC-19 (d), TC-21's window cases, TC-22 and TC-26 went with the dropped route; TC-29 (a) was extended to the sibling's shape and found the drop's defect. g- holds the deviation table.

## Lessons Learned
e- was not corrected when f- dropped tested behaviour; correcting it in place would keep the plan readable.
