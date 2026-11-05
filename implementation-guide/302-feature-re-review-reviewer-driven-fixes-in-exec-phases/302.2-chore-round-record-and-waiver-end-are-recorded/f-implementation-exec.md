# Round record and waiver end are recorded - Implementation Execution
**Task**: 302.2 (chore)

## Task Reference
- **Tracker ID**: internal-302.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.2-round-record-and-waiver-end-are-recorded
- **Template Version**: 2.2
- **Review Anchor**: eb2b5a359c9e605c308b684b014b2c11096a98cd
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

Steps 1–6 of `d-`, one commit per step; each step green (`prove -rQ t/`) before its commit, and
each commit refreshes the hashes of the tracked files it changes. Built to parent `c-` D-E as
amended (`7b9aeeb9`) and to `d-` Open Decision 2's recommendation: **no `reason` token** —
the waiver ends ` end <40hex> kind waived`; `reason` is left to 302.3. *That decision is still
the owner's; this implementation is reversible by adding the token in 302.3 or here.*

## Step Results

### Step 1: Shared primitives — `2da1496a`
- **Actual**: `record_identity`/`record_digest` lifted into `ArtefactHelpers` (the disposition
  pair now calls them); Common gains `preserved_run_path`, `round_file_path`,
  `window_record_of`, `@ROUND_LENS_STATES`. TC-2.11 (golden digests captured before the move),
  TC-2.24.
- **Deviations**: `window_record_of` returns `no-record`, not `absent`, for an artefact without
  `# window-record` — `absent` already means the artefact file is missing, and the waiver route
  must tell a reaped artefact from a record-less one.

### Step 2: Waiver end — `59163605`
- **Actual**: one `$WINDOW_PREFIX` builds `$WINDOW_RE` and `$WAIVER_WINDOW_RE`; a waiver must end
  ` end <40hex> kind waived`, halt and defer refuse the suffix. `--waive` requires
  `--from-changeset`; the end comes from `# window-record`, whose window must equal `# breach`'s;
  an absent or record-less artefact is refused naming "re-run security-review-changeset".
  Existing waiver tests migrated. TC-2.7, 2.9, 2.10.
- **Deviations**: none. The new tests caught a real defect: `%+` is block-scoped, so the
  window's phase check was silently skipped — fixed.

### Step 3: Marker `masked` and the mask — `d73f49ae`
- **Actual**: optional marker `masked` (`bad_masked` on write, `malformed` on read);
  `review_record_masked(_hash)` per amended D-E; `plan-mechanical-check` writes `masked=` for
  `implementation` only. TC-2.12, 2.13 (+ `sha256sum` test vector), 2.23, producer half of 2.14.
- **Deviations**: none. Bounding blank lines collapse to one (or none if the run held none);
  duplicated or fenced headings, two `## Plan Review` blocks and two exec `Run key:` lines are
  left unmasked.

### Step 4: Round reader — `7261b5fe`
- **Actual**: `exec_run_key_get` (shares `_run_key_value`), `round_letter`/`round_phase`,
  `round_record_read`, `phase_round_records`, `round_record_of_wf`. TC-2.4–2.6, 2.15, 2.19–2.22.
- **Deviations**: an unknown family or letter croaks (caller fault) rather than returning a
  reason; the walk anchors at the git root when the task dir is under it, else the task dir
  (tempdir fixtures), symlinks refused below either; a refused or missing run dir reads
  `record-unreadable`, not `record-absent` — both unusable.

### Step 5: Round writer — `2d80cd71`
- **Actual**: `compose_round`, `preserve_round`, `_write_once` (divergent bytes at one run key ⇒
  `round-diverged`); `review-report-preserve` writes, stages and verifies the round apart from
  the lens tally and prints `round: recorded | refused (<cause>) | not recorded (<why>)`.
  TC-2.1–2.3, 2.14 (transcriber half), 2.16–2.18.
- **Deviations**: fixture repos now commit with fixed git dates so `<rev>^{tree}` resolves and
  changeset fixtures carry an end and `# window-record`. The existing "same-run re-invocation"
  case now expects exit 3 `round-diverged` (its second run changes a recorded verdict). The
  `stage-unverified` half of TC-2.16 is not exercised: it cannot be induced from outside the
  helper, and the tally excludes the round by construction.

### Step 6: Docs, skills, TC-2.8, live exit — `7d6588d3` + this checkpoint
- **Actual**: `security-review.md` § "Preserving the reports" covers the round file, its stdout
  line and causes, and the `Run key:` line. TC-2.8 in `t/closure-gate.t` runs the real producer
  through an over-cap breach + halt and a clean-filter refusal, then scans every fixture wf file
  for a waiver. Both exec skills gain "Name the round in the same write" (committed with this
  checkpoint). Live exit: see the Changeset Review below.
- **Deviations**: TC-2.8 is one run-and-scan test rather than a scan after every fixture.

Final: `prove -rQ t/` 157 files, 3262 tests, PASS; `cwf-manage validate` OK.

Live exit (`d-` Step 2 exit, e- system level): after round 1, `round_record_of_wf` on this file
returned the verified record — phase `f`, five lenses `findings`, `start`/`end` trees.

### Changeset review round 1 (`eb2b5a359c9e-1791643304`): all five lenses `findings`
Fixes in `7bbf1582` (+16 net production lines); `prove -rQ t/` 157 files, 3267 tests; validate OK.
- Applied: security 1 / best-practice 1 (the mask removes only the one record line of each kind
  that the reader parses, matched with the readers' own patterns; two of one kind ⇒ none masked;
  new TC-2.13 negatives); robustness 3 (`/a` whitespace; bytes vs characters test); robustness 1
  (round staged only after every lens stages; else `not recorded (lens-refused)`); robustness 2
  (a symlinked/unreadable occupant ⇒ new `round-untrusted`, a provenance refusal; a compose
  failure ⇒ `round-invalid`); misalignment 1, 2, 6 / improvements 1, 2, 4, 6 / best-practice 2
  (`preserved_rel` one path home; one `$REPORT_TAIL_RE`; `$REV_RE`/`$MASKED_RE` shared;
  `compose_round` moved beside `_round_parse`; artefact path rides on `%run`; `_write_in_run`);
  misalignment 3 / improvements 5 (`_plan_review_spans`; a block cut short by a level-1 heading is
  unmasked); improvements 3 (`context_record_of($path, tag)` replaces two context-block readers;
  script −43 lines); misalignment 4 / improvements 7 (TC-2.8 on `make_repo`/`git_in`, one
  `changeset_artefact` fixture, `write_file`); best-practice 4 (skill and doc text no longer
  claim the 302.4 gate).
- Deviation: the `Reviewers launched` match keeps `/i`, because its reader (`$ROSTER_LOOSE_RE`)
  is case-insensitive.
- Not changed: security 2–3 (pattern risks for 302.4: the round digest is unkeyed, so a
  verifying round is not proof that reviewers ran; the reader's tempdir anchor fallback) —
  carried to 302.4's gate design; misalignment 5 (reader/writer containment differ — the
  deviation recorded in Step 4); best-practice 3 (the model copies the run key into the wf file;
  a deterministic writer is a design change, put to the owner); best-practice 5–6 and
  improvements 8 (follow existing patterns; cosmetic).

### Changeset review round 2 (`eb2b5a359c9e-1791645175`): all five lenses `findings`
Fixes in `7fa4e777` (+116 net production lines); `prove -rQ t/` 157 files, 3268 tests; validate OK.
- Applied: security 1 (a disposition is masked only over its digest's scope, and only when it
  verifies for the given task — `review_record_masked` takes the task number); security 2 (the
  qualifier line is masked only under `no findings` and `error`); security 3 (`--waive` refuses
  an artefact whose header names another task, or an `end` that names no tree); robustness 1
  (`rev-parse --verify --quiet`, no `--end-of-options`); robustness 2 (`wf-unreadable`,
  `state-undecidable`); robustness 3 (`context_records_of` reads `# breach` and
  `# window-record` in one read); robustness 4 / best-practice 1 (the mask works on octets;
  U+017F test); best-practice 2–3 / improvements 2 (plain blocks, `_the_reader_line`, shared
  `$SUMMARY_LINE_RE`, one `_exec_run_key`); improvements 1, 3, 4 (`read_regular` alone; the doc
  keeps the line shapes and defers causes to the helper header; one split); misalignment 1–4
  (`round_letter` gates `masked=`; `@REVIEW_STATES` in Common builds the classifier's set;
  `record_identity` on `$TASK_NUM_RE`, TC-2.11 goldens unchanged; `$REPORT_TAIL_RE` in Common).
- Deviation: security 3 uses both checks (header task and tree exists) but not a scratch-location
  check — the header check already refuses a sibling subtask's artefact.
- Not changed: security 4 (pattern risk for 302.4 — a verifying `round_record_of_wf` does not
  prove its `Report:` pointers exist; use `_lens_corroborated`); misalignment 5 (`e-` names
  `window_record_of`, now `context_records_of` — noted for `g-`).

### Changeset review round 3 (`eb2b5a359c9e-1791646520`): all five lenses `findings`
Fixes in `519d6e64` (+13 net production lines); `prove -rQ t/` 157 files, 3268 tests; validate OK.
- Applied: security 1 (a section for a lens outside the `Reviewers launched` roster is refused
  `lens-mismatch` by `round_record_of_wf` and is never masked; no roster ⇒ no lens masked);
  robustness 1 (`capture-absent: <reason>` qualifier masked — `plan-review.md` and the skills
  invite it); robustness 2 (a halt/defer record carrying the waiver suffix reads `<malformed>`,
  no `end`); improvements 1 / misalignment 1 (one `_line_text`); improvements 2 /
  misalignment 3 / best-practice 1 (`$STATE_LINE_RE`, `$SUMMARY_LINE_RE`, `$REPORT_LINE_RE` in
  Common, used by the mask and `read_verdicts`); misalignment 2 (`_task_num_of_path`);
  best-practice 3 (`_round_parse` named arguments); improvements 3–4 / misalignment 4 (test
  `slurp`, `make_repo`'s wf list, `context_record_of` dropped).
- Not changed: best-practice 2 (mutable exported arrays — house style); best-practice 4 (the
  model-copied `Run key:` line — owner decision, as round 1).
- Observed: `t/security-review-changeset.t` TC-CONFIGCAP5 failed once in a targeted run when a
  random anchor sha contained `abc`; passes in the full run. Pre-existing flake, not this
  change — backlogged.

### Changeset review round 4 (`eb2b5a359c9e-1791647491`): all five lenses `findings`
Fixes in `f797f1d6` (+50 net production lines); `prove -rQ t/` 157 files, 3270 tests; validate OK.
**These fixes have not been through a further review round** — stopped here for the owner.
- Applied: security 1 (mask a revision line only as a backticked id or `missing`, an anchor
  only in `$ANCHOR_KEY_RE`'s shape, a plan block only under `## Plan Review — <type of this
  letter>`; `plan-review.md` 0e now spells the `missing` form); security 2 (a suffixless waiver
  reads `why => '<no end>'`, still verified); security 3 (TC-2.8 cleanup compares the exact
  scratch parent); robustness 1 (a re-run finding a verified round at its key re-stages it;
  compares lens by lens — `capture-absent` now agrees with any recorded state, anything else is
  `round-diverged`; a reaped leaf re-run exits 0); robustness 2 / misalignment 1 (end-tree check
  `rev-parse --verify --quiet` in `--file`'s repo); robustness 3 (duplicate `--expect` refused);
  improvements 1–2 (one header match; imports; one `%ROUND_STATE_OK`); misalignment 2–3
  (`_check_named_args`; TC-2.8 via `context_records_of`).
- Not changed: best-practice 1–4 (exported package variables and positional private helpers —
  house style; `_write_once`'s return slot; the model-copied run key — owner decision).

## Pass 2 Results

Owner asked for a fifth round before the retrospective (2026-10-10), so `f-` reopened as Pass 2.
The window still runs from `eb2b5a3`, so it covers the round-4 fixes and `09e091a7` (the
"Nothing authenticates it" paragraph committed after `g-`).

### Changeset review round 5 (`eb2b5a359c9e-1791651586`): all five lenses `findings`
- **Robustness 1, owner decision.** Round 3's unlaunched-lens refusal also refuses the shape the
  skills require: a lens skipped when its resolver finds nothing or fails still gets a section.
  The owner chose to record skipped lenses. `cwf-record-reviewers` and `review-report-preserve`
  take `--skipped=<lens>:<reason>`, the file and the digest-bound round both name the skipped
  set, the check and the mask use roster ∪ skipped, and skipped lenses are reported to the
  operator. The alternatives were to accept the direct-record shape (reopens round 3's hole) or
  defer to 302.4.
- To apply: security 1 / robustness 2 (an unverifying round occupant reads `round-untrusted`,
  not `round-diverged`); best-practice 3 (comment); robustness 3 (git fault vs no tree;
  identity reason); misalignment 1–3 / improvements 1–2 (one digest-line pattern, one
  letter↔plan-type table, run-key epoch parser beside `run_key`, `commit_all` in the preserve
  test).
- Not changed: security 2 (masked free-text lines are not bound by the masked plan hash — a
  302.4 gate risk, carried there); best-practice 1, 2, 4 (exported package variables, file-scope
  subs in the helper, the model-copied run key — as in earlier rounds).

Fixes in `f0dcc6c2`: skipped lenses are recorded (owner option A) and reported to the operator
(both exec skills); an unverifying occupant reads `round-untrusted`; the small items.
`prove -rQ t/` 157 files, 3275 tests; validate OK.

### Changeset review round 6 (`eb2b5a359c9e-1791653312`): all five lenses `findings`
Owner: apply all of the following, then run round 7.
- Security 1: a verifying round already at the run key is re-staged without checking its
  `start`/`end`/`masked` against the marker ⇒ compare, refuse `round-untrusted`.
- Robustness 1 / best-practice 1: the lens set is typed twice, and a slip at preserve leaves a
  write-once round repairable only by a new round ⇒ preserve reads the roster and skipped line
  from the phase's wf file, drops its own `--skipped`, and cross-checks `--expect` before writing.
- Small items: misalignment 1–3 (skipped reader returns headings; one canonicaliser and one
  overlap check; a composer beside `$WINDOW_PREFIX_RE`), robustness 2–4 (half-written
  roster/skipped pair named; `masked=` failure warns with its cause; a late
  `capture-absent`→verdict re-run), improvements 2, 4 (one skip-pair grammar; one canonical skip
  string), best-practice 2 (preserve help and argument parsing), improvements 6 (skills link to
  `security-review.md` rather than restating it).
- Carried: security 2 (State line masked as free text) and 3 (`_round_anchor` fallback) to
  302.4; improvements 1 (phase↔letter in `%RUN_MARKER`) and 3, 5, as below the Rule of Three
  or outside this change.

Fixes in `2fe78f13` (+146 net). The skills now link to `security-review.md`, and preserve no longer
takes `--skipped`. `prove -rQ t/` 157 files, 3281 tests; validate OK.

### Round 7: over the cap, halted, owner-directed split review of `2fe78f13`
- The producer breached: 70 files and 2,293 production lines against a cap of 2,000, measured from
  `eb2b5a3`. The cause is the full-phase window: every round re-reviews all of `f-`, and the fix
  commits pushed it over the cap. That is the cost 302.3 removes. The halt was recorded (exit 4,
  non-narrowing, because `f-` was checkpointed in Pass 1).
- Owner's route: **Review**, by a split. The five lenses reviewed only `git show 2fe78f13`
  (1,290 lines), all `findings`. **No `round` was recorded, by owner choice B.**
  `review-report-preserve` takes its window from the run marker, so its `round` file would have
  claimed these verdicts for the full over-cap window, which the reviewers never saw. The reports
  are kept, without a `round` file, under `eb2b5a359c9e-1791655149` (this delta) and
  `eb2b5a359c9e-1791712531` (the `a8e69f52..58d48cfc` delta). The lens
  sections below therefore remain round 6's, the last round preserved honestly.
- Fixes in `f6b81fc0` (+115 net; `prove -rQ t/` 157 files, 3284 tests; validate OK).
  Deviations: a small `CWF::TaskPath::list_md_links` was added so `review_wf_file` can name a
  symlink; Pod::Usage output is written `:raw` to avoid double encoding; the glossary's "header
  comment" wording was updated.
- Applied: security 1 (only resolver-decided lenses may be skipped: best-practice
  `no-applicable`/`resolve-failed`, misalignment `resolve-failed`; never `security`); security 2
  (a pre-existing round is printed `round: re-staged (pre-existing)`, and its comment no longer
  overclaims); robustness 1–2 (the re-run path names `end-uncorroborated` / `masked-absent`, and a
  symlinked wf file has its own reason); reuse (preserve's help from POD via `pod2usage`;
  `review_wf_file` on `list_md_files`; capture-free `$SKIP_PAIR_RE`; one `wf_lens_set`; one
  skipped-set form; one statement of the contract in `security-review.md`).
- **Not reviewed:** the round-7 fix commit itself. Neither it nor the split of `2fe78f13` went
  through the producer's window, because the tooling cannot express a split until 302.3.

## Pass 3 Results
Driven by `g-` Pass 2's findings (run key `1c5fdb3a1bd1-1791659054`). Every round below breached
the cap on the full window from `eb2b5a3` (last measure: 85 files, 2,776 production lines), so
each was an owner-directed split review over a delta, with no `round` recorded. Split B's
`findings` reports are kept under `eb2b5a359c9e-1791712531`; split A's were overwritten in scratch.

- **Fixes** (`4c8e07dc`, `26ccbdf6`, `a8e69f52`):
  - A `best-practice:no-applicable` skip is checked against this run's resolver output and
    refused `skip-unverified` otherwise.
  - `review-report-preserve --help` prints only the operator sections.
  - `cwf-record-reviewers` uses Getopt::Long and pod2usage.
- **Split review A** (`79e1742f..a8e69f52`): all five lenses `findings`, read from the reports. The
  classify refused with `marker-expired`.
- **Fixes** (`cb09801a`, `58d48cfc`):
  - plan-review step 0 renumbered so the marker is written before the resolver runs.
  - The skip check's limit is stated: detection, not authentication.
  - The resolver's output contract is pinned by tests that run the real resolver.
  - The same-second rule is justified.
  - `skip-unverified` names its recovery.
  - Style items.
- **Split review B** (`a8e69f52..58d48cfc`), classified:
  - security `findings`: the advice said "re-run" even when the resolver matched;
  - best-practice `findings`: style only, not applied;
  - improvements `findings`: the Common.pm comment restated the limit;
  - robustness `no findings`;
  - misalignment `no findings`.
- **Fix** `32009aa9`: the advice depends on the cause. It gives the exact re-run command for a
  missing, unreadable or stale output, and "launch its reviewer" for a match, another task or
  another lens. The Common.pm comment is trimmed to a pointer. Unreviewed here; `g-` Pass 3 covers
  it. `prove -rQ t/`: 157 files, 3285 tests; validate OK.
- **Halt discharged by an explicit owner waiver** (record below).

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (live exit observed above)
- [x] All requirements from b-requirements-plan.md addressed (parent FR6, FR7, FR7a)
- [x] All design guidance in c-design-plan.md followed (D-E as amended `7b9aeeb9`)
- [x] No planned work deferred without user approval — `reason` token left to 302.3 per `d-`
  Open Decision 2's recommendation, **pending the owner's answer**
- [x] If work deferred: follow-up is planned subtask 302.3; reviewer pattern risks carried to 302.4

**If deferral required**: Get user approval, document rationale, create follow-up task.


## Review: implementation-exec

Run key: `eb2b5a359c9e-1791653312`

### Security Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.2-chore-round-record-and-waiver-end-are-recorded/changeset-reviews/implementation-exec/eb2b5a359c9e-1791653312/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.2-chore-round-record-and-waiver-end-are-recorded/changeset-reviews/implementation-exec/eb2b5a359c9e-1791653312/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.2-chore-round-record-and-waiver-end-are-recorded/changeset-reviews/implementation-exec/eb2b5a359c9e-1791653312/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.2-chore-round-record-and-waiver-end-are-recorded/changeset-reviews/implementation-exec/eb2b5a359c9e-1791653312/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.2-chore-round-record-and-waiver-end-are-recorded/changeset-reviews/implementation-exec/eb2b5a359c9e-1791653312/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–6 delivered in six commits plus four review-fix commits (`7bbf1582`, `7fa4e777`,
`519d6e64`, `f797f1d6`). Four changeset review rounds, each recording a verifying `round` file
found through this file's `Run key:` line. Findings narrowed from structural (rounds 1–2) to
mask-shape and edge-case items (rounds 3–4). Final suite: 157 files, 3270 tests; validate OK.

Pass 2 (owner-requested): rounds 5–6 on the full window, with fixes `f0dcc6c2` and `2fe78f13`;
round 7 halted over the cap and was reviewed by an owner-directed split of `2fe78f13`; then the
round-7 fixes (see above). Seven rounds in all, with roughly 4M subagent tokens spent on review.

For the owner:
- `d-` Open Decision 2 (waiver `reason` to 302.3) — implemented as recommended, not yet answered.
- The model-copied `Run key:` line (best-practice, every round): a helper could write it.
- Last reviewed by the producer's window: round 6. `2fe78f13` was split-reviewed with its reports
  unpreserved. The round-7 fixes were reviewed by `g-` Pass 2. Pass 3 was split-reviewed in two
  deltas, and its last fix (`32009aa9`) is left to `g-` Pass 3.
- Pattern risks carried to 302.4's gate: the round digest is unkeyed (a verifying round is not
  proof reviewers ran); `round_record_of_wf` does not prove `Report:` pointers exist
  (`_lens_corroborated` does); a `<no end>` waiver must not widen narrowing (302.3).

## Lessons Learned
- Re-reviewing the full window each pass pushed it over the cap; split reviews by delta worked but leave no preserved round. 302.3's narrowing is the fix.
- A late waiver cannot move `g-`'s review window start today (302.3).

## Review: Owner Choice (Waived)

**State**: waived

owner waiver: Pass 3 split-reviewed in two deltas (79e1742f..a8e69f52, a8e69f52..58d48cfc); final fix 32009aa9 left to g- Pass 3

```text
window eb2b5a359c9e605c308b684b014b2c11096a98cd phase f production 2776 cap 2000 files 85 end 1fa9f3a801bae9e496bd3140562b629d7f8f13cf kind waived
digest d3e380c95a24
```
