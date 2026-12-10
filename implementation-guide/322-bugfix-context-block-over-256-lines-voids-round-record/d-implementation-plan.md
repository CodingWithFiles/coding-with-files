# context block over 256 lines voids round record - Implementation Plan
**Task**: 322 (bugfix)

## Task Reference
- **Tracker ID**: internal-322
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/322-context-block-over-256-lines-voids-round-record
- **Template Version**: 2.2
- **Review Anchor**: cca5f7cfb158c91a340838581f52a13cc5e1df4c
- **Reviewers launched**: security,robustness,improvements,misalignment,privacy,best-practice

## Goal
Implement c- pass 2. The bound becomes a constant (D2). An owner waiver of the latest round settles the phase's record-less rounds through one rule, `waiver_cover` (D3, D4). The rest route is removed (D5). D1 and the writer side of D2 have been in the tree since pass 1.

### Pass 2 (2026-12-10)
Pass 1's plan built the rest route. The route is in the tree (`95491102`), and this pass removes it. The sections below replace pass 1's. The pass 1 review round, `e1d074fdce84-1796834042`, is kept under its run directory.

## Trade-offs
- **Spends / buys:**
  - Buys Simple: about 700 production lines of the rest route go, along with one owner helper, one module, a record grammar and a deny family.
  - Spends Correct, by the owner's act: a waiver accepts reports that no record corroborates (c- D4 trade-off). Integrity still holds for any record git ever held.
  - Buys Useful: a phase stuck on a record-less round closes with the owner's one waiver.
- **Expected size**: 920
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

**Two review rounds in f-.** 920 edit-lines is close to the 1000-line cap. If one window held both the removal and the new code and went over, the phase would halt. So f- runs Step 8 after the removal (Steps 2.1–2.2, about 720 lines), and again after the waiver work (Steps 2.3–2.6, about 200). f- already has three rounds, so each round opens on the owner's Re-review (exit 3 → `--question`).

## Files to Modify
### Primary Changes
- **`.cwf/lib/CWF/IO.pm`** (D2): `our $CONTEXT_MAX_LINES = 256` (l.326) becomes `use constant CONTEXT_MAX_LINES => 256`. `read_context_block` (l.344) and the l.315 comment read the constant.
- **`.cwf/scripts/command-helpers/security-review-changeset`:**
  - D2: l.2469 reads `CWF::IO::CONTEXT_MAX_LINES()`.
  - `round_records` (l.1587), D4. After `latest_run`, it calls `waiver_cover($abs, $runs)` under `eval`; a die gives `$whole->('record-unreadable')`. Then:
    - a `deleted` answer gives `$whole->('record-deleted')`;
    - the gate's run-key check (l.1616–1618) also passes when the cover's key is the latest run's;
    - the loop drops every covered run, the latest included;
    - it returns the cover with the records, for `waiver_records`.
  - `waiver_records` (l.1712) takes that cover. A current round waiver with no `round_digest` goes to the existing window branch (l.1731–1735), which builds the waived record with `start` (through `tree_of`) and `end`. It is flagged `latest => 1, cover => 1` when the cover names `$latest_key`. The record is built in this one place.
- **`.cwf/lib/CWF/TaskState.pm`:**
  - **New `waiver_cover($file_path, $runs, %opt)`** (D4), exported. It reads the disposition through `code_review_disposition_get`. With `key => $k`, it judges a waiver that is not yet recorded instead (the recorder's check). With `records_only => 1`, it skips `record_in_git`, so it spawns no git. It returns one value:
    - `undef` when there is no verified current `waived` record naming the latest run:
      - for a recorded latest run, the waiver's `round_digest` must also equal the record's digest, as in `owner_round_record` (l.3639–3641);
      - for a record-less latest run, the record must carry a window end;
    - `{kind => 'cover', key, start, end, covered => [keys]}`:
      - `covered` lists every run up to the key that has no record, the latest included when it has none;
      - each such run must be `record-absent`. Any other reason gives `{kind => 'blocked', key, why}`, naming the first such run; it is no cover, and that run's own refusal stands;
      - `start`/`end` are the latest record's, or the waiver window's start commit and end;
    - `{kind => 'deleted', key, rel, at}` when a covered run's `round` file is known to git.

    Every consumer branches on `kind`. It dies when git cannot say.
  - **`known_to_git`** (l.3990) answers `index`, `HEAD` or 0, instead of 1 or 0. It probes the index and `ls-tree HEAD` separately. Its existing callers read it as a boolean and do not change.
  - **New `record_in_git($task_dir, $abs)`** returns `undef` or `{at}`, where `at` is `index`, `HEAD` or a commit. It moves `CWF::RoundRest::_history_check` here:
    - `known_to_git` answers `index` or `HEAD`;
    - otherwise it runs `pinned_git log -1 --format=%H --no-renames --diff-filter=AM <baseline>..HEAD -- <rel>` from the repo root, with the root-relative path. The result names the last commit holding the file.

    It dies when the baseline cannot be read, and when git's output is neither empty nor one 40-hex sha.
  - **New `record_deleted_text(\%deleted)`** is the one wording, used by the recorder, `privacy_fix`, `_limit_decision` and the explain. It names the round and `at`, and prints:
    - for a commit: `git show <at>:<rel>` and `git checkout <at> -- <rel>`;
    - for `HEAD`: `git show HEAD:<rel>` and `git checkout HEAD -- <rel>`;
    - for `index`: `git show :<rel>` and `git checkout -- <rel>`.
  - `_letter_decide` (l.2650): the latest record is `first { $_->{latest} && ($_->{kind} eq 'reviewed' || $_->{cover}) }`. A cover record is `waived`, so `_end_accepted` takes it, and `_latest_chain` walks back from its start.
  - `@DECLINE_REASONS` (l.2339): add `record-deleted`.
  - `_limit_decision` (l.4421) calls `waiver_cover(…, records_only => $records_only)`:
    - a `cover` answer returns `not-at-limit`, as a waived owner answer does;
    - a `deleted` answer returns owner `unreadable`, with `record_deleted_text` as the detail.
  - `owner_round_record` is unchanged. Its `waived` answer suppresses post-round content, and an edit made after a record-less waiver must still be refused (owner, 2026-12-10).
  - `_audit_owner` (l.3946) reads `waiver_cover` as well, so the status line shows a record-less waiver as binding.
  - `_post_round_refusal` (l.3651): for an `end-unusable record-deleted` probe answer, it fills the detail from `waiver_cover`'s `deleted`. If that call no longer answers `deleted`, it uses the generic text.
  - `closure_refusal_explain`, `REFUSAL_ROUND_END_UNUSABLE` (l.4853):
    - `record-deleted` prints `record_deleted_text`;
    - `record-absent` on the latest round says to re-run Step 8, and if that halts over the cap, the owner may waive the round. It names `cwf-record-code-review-disposition --question --round=<key> --window=<breach record> --from-changeset=<.out>`;
    - `record-absent` on a round that is not the latest says the owner may waive the latest round, which covers it.
  - The writer `_owner_round_set` (l.5496–5506) and the parser (~l.6121) accept a `waived` round with no `round_digest` only when the same record carries a window with an end. A round re-review still takes no window.
- **`.cwf/scripts/command-helpers/cwf-record-code-review-disposition`** (D3):
  - `--waive --round` accepts `--window` with `--from-changeset` together. This changes l.208–209 and `decision` l.391–392; `--re-review` still refuses them.
  - The recorder decides on the latest run's `why` first:
    - any reason other than `record-absent` keeps the l.316–318 refusal ("does not verify … Re-review it instead");
    - for `record-absent`, both options are required. The window and end come from `window_records`, exactly as in l.279–304, whose condition becomes "not by round, or by round with no record";
    - a recorded latest run refuses `--window`.
  - Before the write, and in `decision`, it calls `waiver_cover($file, $runs, key => $opt{round})` under `eval`:
    - `cover` writes the record;
    - `blocked` refuses, naming the run and its reason;
    - `deleted` refuses with `record_deleted_text`;
    - a die exits `EX_IO`, with nothing recorded.
  - `decision` adds `covered` (the keys) and, for a record-less round, `window`, `end` and `records`. `--dialog` writes from those records.
- **`.cwf/lib/CWF/OwnerDialog.pm`** `question`: a `round` decision with a window names the window as the window kind does. With `covered`, it appends "It also covers the rounds with no record: <keys>." `decision_key` stays the run key.
- **`.cwf/scripts/command-helpers/cwf-checkpoint-commit`:**
  - `privacy_fix` (l.299): before the run loop, it calls `waiver_cover($wf_file, $runs)` and refuses on a die or a `deleted` answer.
    - A covered run skips the unusable-record refusal and the rewrite.
    - Its reports go through `CWF::Privacy::private_findings($root, \@paths)`, whole and check-only. The paths come from a new `CWF::Privacy::run_report_files($run_dir)`. It is the directory listing `discard_plan` does today (l.772–775), moved out and shared by both. It `lstat`s each entry and refuses any `[a-z-]+.md` entry that is not a regular file.
    - A hit refuses. For the waived latest run, the refusal names the hand fix only, because `discard_plan` keeps a round an owner decision names (l.767–770). For an earlier covered run, it also names `cwf-review-round-discard`.
- **`.cwf/lib/CWF/Privacy.pm` `private_findings`:** in whole mode, a report it cannot read refuses, `(undef, "<rel> cannot be read (<why>)")`, as region mode does now. The region branch itself goes (D5).
  - `rest_lines` (l.288–297) and its print (l.144–146) become `cover_lines`, one line per covered key: `round <key>: no record; covered by the owner's waiver of round <latest key>`.

### Removal (D5)
- Delete `.cwf/lib/CWF/RoundRest.pm`, `.cwf/scripts/command-helpers/cwf-review-round-rest`, `t/review-round-rest.t`, and their two `script-hashes.json` entries.
- **`TaskState.pm`:**
  - the rest branch of `phase_round_records` (l.1724–1747): the loop goes back to pushing each run with its own reason;
  - `rest_lenses`, `run_report_octets`, `compose_rest_detail`, `rest_detail_parse`, `rest_detail_read`, `phase_rests`, and their POD (l.1926–~2110);
  - the rested skip in `review_runs_unaccounted` (l.2182–2187) and its phase-level `rest-` skip;
  - the `rested-*` and `rests-unreadable` entries in `%DECLINE_OF` (l.2360–2362);
  - the rest term in `_round_count` (l.4244–4248);
  - the POD at l.4592–4593;
  - `rest-*` in `run_record_globs` (l.4619). With no glob left, the list becomes `run_record_names`, its comment is corrected, and the trailing-`*` branch of `_is_run_record_file` (l.4627–4629) goes;
  - the explain branches (l.4860–4880), replaced as above.
- **`Privacy.pm`:**
  - the `rest-<key>` unlink in `discard_apply` (l.831);
  - `rest-*` in `@RUN_RECORD_DENIES`;
  - the `region =>` branch of `private_findings`.
- **`cwf-checkpoint-commit`:** the rested-report scan (l.335–358).
- **`review-report-preserve`:** `round-rested` (l.88, l.907–913, l.1312).
- **`TrustFiles.pm`:** `rest-*` in `@RUN_RECORD_NAMES` (l.101), the `*` translation (l.102), and the mentions in its message (l.106–108).
- **`cwf-history-scrub`:** the rest bindings (l.28–29, l.639–660, l.718–726, l.835–875). `rested` is removed from the sealed-record list (l.876).
- **`cwf-claude-settings-merge`:** l.137.
- **`.cwf/templates/cwf-project.json.template`:** the l.46 note loses its rest mention.

### Supporting Changes
- `.claude/settings.json` (sandbox-denied, so this is an owner step): a scratch script, run as `! perl <scratch>/drop-rest-denies.pl`, removes the four `rest-*` denies (l.191–194).
- Docs:
  - `.cwf/docs/glossary.md`: remove the "rested round" entry. The waiver entry says it covers the phase's earlier record-less rounds.
  - `.cwf/docs/skills/checkpoint-commit.md`: the rest route goes. The record-absent refusal, the deleted-record refusal and the cover lines are added.
  - `.cwf/docs/skills/security-review.md`: the rest text goes. The record-less waiver is added beside the over-cap waiver, with its residual (c- D3). The block-bound text (l.1382) names the constant, and `record-deleted` joins the decline list.
  - Both exec `SKILL.md` files: a record-less latest round is redone. If the redo halts over the cap, the owner choice includes waiving the round with `--window`/`--from-changeset`.
- `.cwf/security/script-hashes.json`: every hashed file above refreshed via `task-322/rehash.pl`, then `chmod 0600`.
- Tests: see e-. Files:
  - `t/io.t`, `t/security-review-changeset.t` (the l.4977 source-scan assertion goes), `t/latest-end.t`, `t/closure-gate.t`, `t/cwf-record-code-review-disposition.t`, `t/owner-dialog.t`, `t/privacy-round.t`, `t/limit-decision-units.t`;
  - removals in `t/history-scrub.t` (TC-17, l.436–461), `t/review-report-preserve.t` (l.1281–) and `t/cwf-claude-settings-merge.t` (l.1635–);
  - `t/trust-files.t` l.118–120 is rewritten to assert every kind plus `blank`.

## Implementation Steps
### Step 1: Setup
- [ ] Read the current `round_records`/`waiver_records`, `_owner_round_set` and its parser, and `decision` in the recorder.
- [ ] Run `prove -rQ -j16 t/` in the background for the green reference.

### Step 2: Core implementation (test first in each sub-step)
1. [ ] **D2 constant.** IO.pm and its four readers. `t/io.t` and `t/security-review-changeset.t` read `CWF::IO::CONTEXT_MAX_LINES()`, and the source-scan test is removed.
2. [ ] **D5 removal**, every item above. Then:
   - the FR5 grep (c- D5) under `.cwf/`, `.claude/` and `t/` returns nothing, except `.claude/settings.json` until the owner step;
   - `prove` is green, and `cwf-manage validate` is OK after the rehash.
   - **f- review round 1.**
3. [ ] **`known_to_git`, `record_in_git`, `record_deleted_text`, `waiver_cover`.** Unit tests:
   - none;
   - a digest cover;
   - a record-less cover;
   - an earlier record-less run covered;
   - a non-`record-absent` run gives `blocked`;
   - `deleted` in each case: at the index, at HEAD after `git rm`, and in a history commit;
   - a renamed-in record later deleted;
   - an absent baseline dies;
   - `records_only` spawns no git;
   - a later round gives none.
4. [ ] **Grammar and recorder (D3)**, with `OwnerDialog::question`. Tests:
   - a record-less waiver records `round` with no digest beside `window … end <E> kind waived`;
   - a record-less waiver without `--from-changeset` is refused;
   - a recorded latest with `--window` is refused;
   - a deleted record is refused with show/restore;
   - an unreadable latest record keeps the existing refusal;
   - a `blocked` cover names the run;
   - a git failure exits `EX_IO`;
   - the question names the covered rounds and the window;
   - a digestless round without a window is still malformed.
5. [ ] **Gate (D4):** `round_records`, `waiver_records`, `_letter_decide`, `@DECLINE_REASONS`, `_limit_decision`, `_audit_owner`, `_post_round_refusal` and the explain. Tests:
   - `t/latest-end.t` asserts that a cover record chains back to the steps 1–3 mark in one step;
   - `_limit_decision` with a deleted record;
   - the status line reads a record-less waiver as binding.
6. [ ] **Checkpoint:** `privacy_fix`, `run_report_files`, `cover_lines`, and the read refusal in whole mode. Tests:
   - a covered report that is unreadable, or a symlink, refuses closure;
   - discard is refused on the waived round.

   Then the end-to-end closure tests (c- Data Flow): the sibling's shape, a phase whose only round has no record, a record-less earlier round under a recorded latest round, closure at the round limit, a deleted committed record, an edit after the waiver, a later round. Each runs through `closure_refusal`, the probe and `cwf-checkpoint-commit`. **f- review round 2.**

### Step 3: Testing
- [ ] Run `prove -rQ -j16 t/` in the background after each sub-step; it is green before the next.
- [ ] `cwf-manage validate` is OK, with hashes refreshed in the same commit.

### Step 4: Documentation
- [ ] The docs listed above, in Step 2.2 (removal) and Step 2.6 (waiver).

### Step 5: Validation
- [ ] Owner step in g-: on a sibling copy, one waiver closes the stuck phase.
- [ ] Owner step in f-: drop the `rest-*` denies from `.claude/settings.json`.

## Code Changes
### Before
```perl
our $CONTEXT_MAX_LINES = 256;                       # CWF::IO
# recorder: '--round takes no --window or --from-changeset'
# closure: round <key> has no record … ! cwf-review-round-rest …
```

### After
```perl
use constant CONTEXT_MAX_LINES => 256;              # CWF::IO
# owner record
#   round 0a1b2c3d4e5f-1796832058
#   window <breach record> end <E> kind waived
# closure output
#   round 1a2b3c4d5e6f-1796830000: no record; covered by the owner's waiver of round 0a1b2c3d4e5f-1796832058
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Review: implementation

Run key: `cca5f7cfb158-1796898781`

### Security Review

**State**: findings

Summary: the closure privacy check for waiver-covered rounds counts an unreadable or symlinked report as clean, and the deleted-record history check does not say it fails closed on an unreadable baseline or bad git output, and its add/modify filter can miss a record that arrived by rename

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/plan-reviews/implementation/cca5f7cfb158-1796898781/security.md`

### Robustness Review

**State**: findings

Summary: the deleted-record check cannot tell an index copy from a HEAD copy, so its restore command is wrong after a git rm; the cover check spawns git in the records-only limit decision used by validate and the status walk; the recorder gives no usable refusal when a record-less round cannot be covered

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/plan-reviews/implementation/cca5f7cfb158-1796898781/robustness.md`

### Improvements Review

**State**: findings

Summary: the waived record standing in for a record-less latest round is built in one helper and suppressed in another instead of once where window waivers are built; covered rounds' reports are found by a second method that can miss one; the discard repair cannot apply to the waived round

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/plan-reviews/implementation/cca5f7cfb158-1796898781/improvements.md`

### Misalignment Review

**State**: findings

Summary: the existing latest-round owner-answer reader is left unchanged and still calls a record-less waiver non-binding (the status line shows does-not-bind) while only two of its six callers are patched to ask the new cover rule; the closure privacy scan rebuilds the deleted rest lens list instead of listing the run directory as the discard check already does

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/plan-reviews/implementation/cca5f7cfb158-1796898781/misalignment.md`

### Privacy Review

**State**: no findings

Summary: the implementation plan and its changeset name no people, hosts, accounts, private services, internal URLs or local tool output; the sibling project stays unnamed, and the ids, fixtures and example addresses are generated or synthetic

### Best-Practice Review

**State**: findings

Summary: the new waiver-cover function returns its deleted-record refusal as a second list element, which in scalar context is a true hashref indistinguishable from a cover, so a careless caller accepts a deleted record; the rest-route removal leaves dead trailing-star glob matching in the run-record name check and the Bash rule

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/plan-reviews/implementation/cca5f7cfb158-1796898781/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Pass 1 and pass 2 steps carried out, except 2.4–2.5's latest-round window route, dropped by the owner. Measured 869 production edit-lines against 920 planned.

## Lessons Learned
A drop decision should name the case it served and check it against the motivating case before it is put to the owner.

## Review: Owner Choice (Re-review)

**State**: re-review

The owner chose this in the question dialog.

```text
round e1d074fdce84-1796834042 digest-of-round 93e0002e637d
path dialog session f33ff01f-2078-44e9-be08-b00a525688f7 call toolu_012DPVXexRxdb3jfhxia5yzD
digest 098584e5926b
```
