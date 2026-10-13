# Round record and waiver end are recorded - Implementation Plan
**Task**: 302.2 (chore)

## Task Reference
- **Tracker ID**: internal-302.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.2-round-record-and-waiver-end-are-recorded
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Every review round leaves a verifying `round` record of what it disposed of and each launched
lens's verdict, and a waiver records the end it accepted unread. Design: parent `c-` D-B, D-D,
the producer side of D-I, and D-E's mask function. Scope: parent `d-` § Files to Modify, every
"302.2" clause. Test cases: parent `e-` § 302.2 (TC-2.1–2.15), mapped in this subtask's `e-`.

**Not here** (restated): no `latest_end`, window narrowing or `# credited` (302.3); no
`closure_refusal` clause, probe, `--round`, `--re-review` or finding flags (302.4); no sweep,
audit or glossary (302.5). **No route writes a waiver automatically** (FR7a). **`# breach`
and its cross-check are unchanged**; `end` comes only from `# window-record` (owner decision,
302.1 `d-`).

**Two placements differ from the parent `d-` wording, same intent (one derivation each)**,
recorded here and in the parent `d-` (updated with the D-E amendment): the run-directory and `round`
paths live in `CWF::Common` beside `preserved_report_path` (the one spelling of that layout),
not in `ReportPreserve`, so `TaskState` gains no edge to `ReportPreserve` (`a-` Risk 2 assumed
one existed; it does not); and `begin_review_run` is in `CWF::ArtefactHelpers`, not
`Common.pm`.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/ArtefactHelpers.pm`
  - `record_identity($num, $letter)` → `"task $num phase $letter"` (validates both; undef
    otherwise) and `record_digest($identity, \@lines)`: each piece encoded on its own (the
    reason in `_disposition_digest`'s comment), joined with `"\n"`, first 12 of `sha256_hex`.
    Croaks on a missing identity. The one composer of the identity and the one digest:
    `_disposition_identity`, the round writer and the round reader all call them.
  - `begin_review_run` passes optional `masked` through, as it does `end`.
- `.cwf/lib/CWF/Common.pm`
  - `preserved_run_path($task_dir, %opt)` (`family`, `phase`, `key`; checked as
    `preserved_report_path` checks them) — `preserved_report_path` is rebuilt on it, and
    `round_file_path($task_dir, %opt)` = that `/round`. `ReportPreserve::preserved_run_dir`
    drops its strip-the-lens derivation and calls it.
  - `window_record_of($path)` → `(\%f, undef)` / `(undef, $why)`: the one reader of the
    `# window-record` grammar (`window`, `phase`, `production`, `cap`, `files`, `end`), via
    `read_context_block`, anchored to the producer's sprintf shape, exactly one record and a
    terminated block required. `$why` ∈ the block reader's causes plus `absent`, `duplicate`,
    `unterminated`. Each caller maps `$why` to its own refusal. 302.3 reuses it.
  - `@ROUND_LENS_STATES = ('no findings', 'findings', 'error', 'capture-absent')`, exported:
    the one set the round writer and reader accept (`classify_dir`'s tokens plus the helper's
    `capture-absent`).
  - `run_marker_text` / `parse_run_marker` gain optional `masked` (`\A[0-9a-f]{64}\z`, its own
    regex; `bad_masked` on write, `malformed` on read).
- `.cwf/lib/CWF/TaskState.pm`
  - `_disposition_digest` keeps its named, checked arguments; becomes slice → `record_digest`.
    `_disposition_identity` calls `record_identity`. No output change.
  - **Waiver window grammar.** One shared `qr//` prefix (`$WINDOW_PREFIX`, `/a`) builds both
    `$WINDOW_RE` (prefix `\z`, halt and defer — unchanged behaviour) and `$WAIVER_WINDOW_RE`
    (prefix ` end (?<end>[0-9a-f]{40}) kind (?<kind>waived)\z`). `code_review_disposition_set`:
    `waived` requires `$WAIVER_WINDOW_RE`; `halted`/`deferred` refuse any `end` suffix. The
    reader accepts either; new fields `end` and `end_kind` come only from
    `$WAIVER_WINDOW_RE`. A pre-design waiver line still parses with `end => undef` (TC-2.10).
    **No `reason` token** (Open Decision 2).
  - **Run key accessors.** `_run_key_value($line)` — the one line parse — shared by
    `plan_review_header_get` (unchanged behaviour) and new `exec_run_key_get(\@lines)` →
    `($found, $key)`: the one non-fenced `Run key:` line outside every `## Plan Review`
    block. None ⇒ `(0, undef)`; more than one, or empty ⇒ `(1, undef)`.
  - **`round_record_read($task_dir, family => …, letter => …, key => …)`** (named, checked) →
    `(\%rec, undef)` / `(undef, $reason)`. Unknown family/letter (not in the step↔letter
    table) or a key failing `$RUN_KEY_RE` ⇒ refused before any path is formed. Reached by
    `CWF::DirWalk::in_dir` from the git root; inside, `lstat 'round'` decides `record-absent`
    (ENOENT) from `record-unreadable` (symlink, not regular, any other error), then
    `read_regular('round', max => 4096)` (oversize ⇒ `record-unreadable`). Grammar,
    whole-line anchored, in order: `task <n> phase <x>`; `start <40hex>` + `end <40hex>`
    (changeset) or `masked <64hex>` (plan); ≥1 `lens <reviewer> <state>` (reviewer via
    `is_changeset_reviewer`, state in `@ROUND_LENS_STATES`, no duplicate); `digest <12hex>`
    last. Verified with `record_digest(record_identity($num, $letter), …)`, where `$num` is
    `parse_dirname(basename $task_dir)` and `$letter` the argument — **from the path, never
    the file** (TC-2.4).
  - **`phase_round_records($task_dir, family => …, letter => …)`** → `(\@runs, undef)` /
    `(undef, $reason)`. The `<family>-reviews/<phase>/` directory is listed inside an
    `in_dir` walk; **only** its absence (ENOENT at that level) yields `([], undef)` — a
    symlinked level, a walk refusal or a read error is `(undef, 'enumeration-failed')`,
    never an empty list. Entries matching `$RUN_KEY_RE`, epoch order, each `{key, epoch,
    record|undef, why|undef}`; an unusable one is returned with its reason (TC-2.15).
  - **`round_record_of_wf($wf_file)`** → the record the wf file names: Run key from
    `exec_run_key_get` (`f`, `g`) or `plan_review_header_get` (`d`), `round_record_read`,
    then: record phase = the file's letter; **record lens set = the `Reviewers launched`
    roster** and each record state = the wf file's state for that lens (a section for a lens
    not launched, e.g. a skipped Best-Practice, is not compared); every `Report:` pointer's
    run-key segment = the key.
  - `round_record_of_wf` and `phase_round_records` are **exported deliberately** with no gate
    caller here: 302.3 (`latest_end`) and 302.4 (`closure_refusal`) are their consumers.
  - **`review_record_masked($content, $letter)`** and **`review_record_masked_hash($content,
    $letter)`** (encode, `sha256_hex`) — the one hash both `plan-mechanical-check` and
    302.4's clause call. Rule per the amended parent `c-` D-E (Open Decision 1); pinned by a test vector.
  - Reasons (detail only, no new refusal class): `run-key-absent`, `run-key-unreadable`,
    `record-absent`, `record-unreadable`, `record-field-invalid`, `digest-unverified`,
    `phase-mismatch`, `lens-mismatch`, `report-key-mismatch`, `enumeration-failed`.
  - A private step↔letter table `(changeset: implementation-exec ⇒ f, testing-exec ⇒ g;
    plan: implementation ⇒ d)`, exported as `round_letter($family, $phase)` /
    `round_phase($family, $letter)`. A test asserts each changeset entry equals
    `phase_letter_of` of the step's wf filename. (Kept as a table: the plan family's
    `implementation` is not the `implementation-plan` stem.)
- `.cwf/lib/CWF/ReportPreserve.pm` — `compose_round(%fields)` (validated against
  `@ROUND_LENS_STATES` and the table; sealed with `record_digest`) and `preserve_round($run,
  $bytes)`, sharing `_preserve_here`'s write-once body factored to `_write_once($dest,
  $blob)`. Lens states are **passed in**; still no `CWF::SecurityReview` import.
- `.cwf/scripts/command-helpers/review-report-preserve` — after the lens loop:
  - **A round is composed only if no lens was refused** (otherwise `round: not recorded
    (lens-refused)`): a round must not claim `findings` for a lens whose report is not
    committed.
  - **changeset**: `window_record_of` on the artefact; its `window` = marker `rev`, its `end` =
    marker `end`, its `phase` = `round_letter`; `start` = `rev^{tree}` via `capture_git`
    (`rev-parse --verify --end-of-options`). Any failure ⇒ `round: refused
    (end-uncorroborated)`.
  - **plan**, type `implementation`: `masked` from the marker, absent ⇒ `round: refused
    (masked-absent)`. Other plan types ⇒ `round: not recorded (plan type <t>)`.
  - Different bytes already at the run key ⇒ `round: refused (round-diverged)`; the recovery
    is a new round (the message says so).
  - The round is staged with the reports but tracked **separately** from `@written`: it never
    counts in `$preserved` or the `of <n> lenses` tally, has its own branch in both the
    verify loop and the `stage-unverified` exit, and prints `round: recorded <rel>` only after
    `ls-files` confirms it. Any refused round sets exit 3, like a refused lens; lens reports
    are still preserved (TC-2.3). Usage text and cause list gain `end-uncorroborated`,
    `masked-absent`, `round-diverged`.
- `.cwf/scripts/command-helpers/plan-mechanical-check` — `--plan-type=implementation` only:
  `masked = review_record_masked_hash(<plan file>, 'd')` to `begin_review_run`. An
  unreadable file ⇒ no `masked` (the round then refuses `masked-absent`).
- `.cwf/scripts/command-helpers/cwf-record-code-review-disposition` — `--waive` requires
  `--from-changeset`; `window_record_of` (Common) supplies `end`; its window prefix must equal
  the `# breach` window, else refuse. Recorded window: `"$opt{window} end <E> kind waived"`.
  A refusal on an absent or reaped artefact names the recovery: re-run the producer for a
  fresh artefact. `# breach` cross-check unchanged. POD updated.
- `.claude/skills/cwf-implementation-exec/SKILL.md`, `.claude/skills/cwf-testing-exec/SKILL.md`
  — Step 8b: record ``Run key: `<run-key>` `` (from `review-report-preserve`'s summary) in the
  same write as the lens states, on its own line immediately above the first lens section;
  never compose it. One sentence on `round: refused`/`not recorded`: report it; 302.4's gate
  will refuse closure until a round records.

### Supporting Changes
- `.cwf/docs/skills/security-review.md` § "Preserving the reports" (the `round` file, its
  causes, the `Run key:` line) and the routes table (`--waive` now takes
  `--from-changeset`).
- `.cwf/security/script-hashes.json` — refreshed in each commit that changes a hashed file.
- Tests: `t/task-state.t`, `t/review-report-preserve.t`, `t/run-marker-contract.t`,
  `t/plan-mechanical-check.t`, `t/cwf-record-code-review-disposition.t`, `t/closure-gate.t`
  (TC-2.8 scan only).

## Implementation Steps
Each step is green on its own and checkpointed; hashes refreshed in the same commit.

### Step 1: Shared primitives (TC-2.11)
- [ ] Golden digests from existing disposition fixtures captured **before** the move.
- [ ] `record_identity`, `record_digest`; `_disposition_*` call them. `preserved_run_path`,
      `round_file_path`; `preserved_report_path` and `preserved_run_dir` rebuilt on them.
      `window_record_of`, `@ROUND_LENS_STATES`. Suite green, outputs unchanged.

### Step 2: Waiver end (TC-2.7, 2.9, 2.10)
- [ ] **Migrate** the existing `--waive` tests in `t/cwf-record-code-review-disposition.t` to
      fixture artefacts carrying `# breach` and `# window-record`.
- [ ] New tests: `end … kind waived` recorded; refused without `--from-changeset`, without or
      with two `# window-record`, with a window prefix ≠ `# breach`; library refuses `end` on
      halt/defer; pre-design waiver parses with `end` undef; `$members == 0` breached round +
      waiver reads `kind waived`.
- [ ] Implement grammar, reader fields, CLI; routes table.

### Step 3: Marker `masked` and the mask (TC-2.12–2.14 producer half)
- [ ] Tests: marker round trip and refusal; `review_record_masked` cases including a degraded
      lens (qualifier line) and a skipped Best-Practice section; the hash test vector.
- [ ] Implement; `plan-mechanical-check` writes `masked=` for `implementation` only.

### Step 4: Round reader (TC-2.4–2.6, 2.15)
- [ ] Tests per the reason list; Run key accessor forms (backticked, bare, fenced ignored,
      two lines unreadable, none absent); roster-based lens comparison with a not-launched
      section present; enumeration fail-closed (symlinked or unreadable phase directory);
      oversize record.
- [ ] Implement.

### Step 5: Round writer (TC-2.1–2.3, 2.14 transcriber half)
- [ ] Tests (verified through Step 4's reader): all-`no findings` changeset round written,
      staged, verifying; lens lines equal the passed states (`missing` ⇒ `capture-absent`);
      end mismatch, marker without `end`, artefact without or with two `# window-record` ⇒
      no round, cause named, reports preserved, exit 3; a refused lens ⇒ no round;
      identical re-run ⇒ re-staged; differing re-run ⇒ `round-diverged`; tally unchanged
      with a round present (including the `stage-unverified` exit); plan `implementation`
      round; plan `design` not recorded.
- [ ] Implement `compose_round`, `preserve_round`; wire the helper.

### Step 6: Skills, docs, exit
- [ ] Skill Step 8b text; `security-review.md`; TC-2.8 scan; hashes.
- [ ] `prove -rQ t/` green; `cwf-manage validate` OK.
- [ ] **Live exit**: this subtask's `f-` round, following the new Step 8b by hand (skills are
      session-cached), leaves a `round` file that `round_record_of_wf` verifies.

## Code Changes
Behavioural shapes only.

```text
round (changeset)  task 302.2 phase f\nstart <40hex>\nend <40hex>\n
                   lens best-practice no findings\n…\ndigest <12hex>\n
round (plan)       task 302.2 phase d\nmasked <64hex>\nlens …\ndigest <12hex>\n
waiver window      window <sha> phase f production <n> cap <n> files <n> end <tree> kind waived
helper stdout      round: recorded <rel> | round: refused (<cause>) | round: not recorded (<why>)
```

## Test Coverage
**See e-testing-plan.md** (maps parent `e-` § 302.2).

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Open Decisions (for the owner)
1. **Resolved (owner, 2026-10-10): recommendation adopted.** Parent `c-` D-E, parent `d-`
   and parent `e-` TC-2.12 are amended directly — not through `/cwf-design-plan 302`, as
   child-to-parent phase revisits are not yet supported (backlogged). The text below is the
   case as put to the owner.

   **The mask as the parent specifies it cannot meet its own test.**
   - **The conflict.** Parent `c-` D-E says the mask deletes record lines and "Headings stay".
     It also says a file with no record and the same file with its record must hash equal.
     The round itself *adds* the `## Plan Review — implementation` and `## <Lens> Review`
     headings, so if headings stay, every first round changes the hash. 302.4's gate would
     then refuse every phase.
   - **Lines the mask misses.**
     - The exec `Run key:` line (added by D-B after D-E was written).
     - The qualifier line under a `**State**:` (`no findings: no applicable best practices`,
       `error: …`).
   - **What the plan-review practice adds.** Today's practice also keeps superseded blocks
     with their States rewritten as prose, and sometimes adds round-history prose inside a
     block. Both are post-round content.

   **Recommendation**: amend parent `c-` D-E via `/cwf-design-plan 302`:
   - **Masked set.** Add to it:
     - the phase's own lens headings (from `%PHASE_LENS_OVERRIDE`, not any heading);
     - every `## Plan Review — <type>` heading;
     - the qualifier line under a `**State**:`;
     - the exec `Run key:` line.

     These are deleted unconditionally, not only when their section is empty. Duplicated or
     fenced headings stay unmasked.
   - **Prose still counts.** Prose under these headings is never masked.
   - **Superseded blocks.** Plan review stops keeping them; a re-run replaces the block
     wholesale. The preserved run directories already hold the evidence. TC-2.12's "keeping a
     superseded block" case becomes a negative test.
   - **302.4 obligation.** Because headings are now masked, the `f`/`g` gate must also check
     two things: the `Run key:` names the latest `phase_round_records` entry, and the record's
     lens set equals the roster. Otherwise a retargeted key or a fabricated lens section would
     pass unseen.
2. **Resolved (owner, 2026-10-11): recommendation adopted.** **Waiver `reason <token>` moves wholly to 302.3.** FR7 says a waiver taken after a degraded
   path carries that path's reason. The degraded-path tokens are first emitted by 302.3, and
   today's only waiver route (over-cap) follows no degraded path.
   - **What 302.2 does instead.** It meets FR7's acceptance criterion ("two kinds
     distinguishable from the record alone") with `kind waived`, and ships no `reason`
     grammar.
   - **What 302.3 adds.** The token set, defined once and shared with its emitter, plus the
     grammar and the `--waive` copy, all together.
   - **Why.** Defining the set now would put a closed set in a consumer with no writer, and
     302.3's emitter would then need a second spelling.

   This moves part of FR7 between subtasks, so it is the owner's call.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Decomposition Check
No signals: one record format with one writer, one reader and one digest, seen from two
families; the waiver change is a grammar extension in the same module.

## Plan Review — implementation

Plan revision reviewed: `a16bf3ce7e21cbaa2e681ed626c9b96f6d769e2a`
Run key: `a16bf3ce7e21-1791637769`

### Improvements Review

**State**: findings

Summary: window-record grammar gets two new parsers where one shared Common reader suffices; run-dir path belongs beside preserved_report_path in Common, avoiding a new TaskState-to-ReportPreserve edge; waiver reason grammar has no writer until 302.3 so defer it whole; mask can delete review headings unconditionally

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.2-chore-round-record-and-waiver-end-are-recorded/plan-reviews/implementation/a16bf3ce7e21-1791637769/improvements.md`

### Misalignment Review

**State**: findings

Summary: round run-dir/round path would get a second home outside Common's preserved_report_path; identity string, # window-record reader and lens-state set each gain a second spelling; waiver reason tokens defined before their producer

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.2-chore-round-record-and-waiver-end-are-recorded/plan-reviews/implementation/a16bf3ce7e21-1791637769/misalignment.md`

### Robustness Review

**State**: findings

Summary: round lens-set check fails whenever a reviewer was not launched; the waiver change breaks existing tests and docs without a migration step; the round file inflates the preserved-lens count; the run-directory listing can fail open on an unreadable phase directory; the masked hash is computed in two places; the proposed mask rule still refuses degraded, skipped-lens and prose-bearing plan-review blocks

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.2-chore-round-record-and-waiver-end-are-recorded/plan-reviews/implementation/a16bf3ce7e21-1791637769/robustness.md`

### Security Review

**State**: findings

Summary: the proposed mask widening (deleting review headings, masking the exec Run key line) hides fabricated lens sections and a retargeted Run key unless the f/g gate checks the lens set and that the key names the latest round; round-record reads lack a size cap

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.2-chore-round-record-and-waiver-end-are-recorded/plan-reviews/implementation/a16bf3ce7e21-1791637769/security.md`

### Best-Practice Review

**State**: findings

Summary: new four-argument path and record-reader functions take swappable positional strings although the code they replace uses named arguments; the waiver-window regex should be built from a shared qr prefix with quotemeta on its token table

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.2-chore-round-record-and-waiver-end-are-recorded/plan-reviews/implementation/a16bf3ce7e21-1791637769/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None for planning; Open Decisions 1–2 need the owner before `f-`

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–6 delivered as planned. Open Decision 1 was answered; Open Decision 2 (waiver `reason` to 302.3) was implemented as recommended; the owner confirmed it only after the retrospective (2026-10-11).

## Lessons Learned
The plan did not say what the disposition helper prints to the owner. Its "NON-NARROWING" exit 4 read as a failure; 302.3 now owns a plain, exit-0 message.
