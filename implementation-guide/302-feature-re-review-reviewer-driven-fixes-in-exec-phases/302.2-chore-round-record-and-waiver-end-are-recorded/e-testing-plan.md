# Round record and waiver end are recorded - Testing Plan
**Task**: 302.2 (chore)

## Task Reference
- **Tracker ID**: internal-302.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: chore/302.2-round-record-and-waiver-end-are-recorded
- **Template Version**: 2.2
- **Review Anchor**: eb2b5a359c9e605c308b684b014b2c11096a98cd

## Goal
Prove every review round leaves a `round` record that verifies only where it was written, that
an unusable record is named and never read as usable, and that a waiver records its end and
kind. Parent `e-` § 302.2 (TC-2.1–2.15) is the authoritative case list; this file maps those
cases to tests and adds the cases this subtask's `d-` review surfaced. Two parent cases depend
on the owner's answers to `d-` Open Decisions 1–2 (marked below).

## Test Strategy
### Test Levels
- **Unit** (no git): `record_identity`/`record_digest`, marker `masked`, `window_record_of`,
  `review_record_masked(_hash)`, the waiver grammar, the Run key accessors, the step↔letter
  table — in `t/run-marker-contract.t` and `t/task-state.t`.
- **Integration** (synthetic task tree and repo per case): `round_record_read`,
  `phase_round_records`, `round_record_of_wf` (`t/task-state.t`); `review-report-preserve`
  (`t/review-report-preserve.t`); `cwf-record-code-review-disposition`
  (`t/cwf-record-code-review-disposition.t`); `plan-mechanical-check`
  (`t/plan-mechanical-check.t`).
- **System** (live, this subtask's `f-` round): a verifying `round` file found through the
  wf file's `Run key:` (parent `d-` Step 2 exit).

### Test Coverage Targets
- Every parent § 302.2 case has a test (TC-2.12 as amended with parent `c-` D-E).
- Every reader reason has a case that produces it, and none produces a usable record.
- Regression: `prove -rQ t/` green at every step checkpoint; `cwf-manage validate` OK.

## Test Cases
### Functional Test Cases
Parent cases, as `d-` refines them:
- **TC-2.1** — Given an all-`no findings` changeset round; When preserved; Then a `round`
  file is written, staged (`ls-files`) and verifies; stdout `round: recorded <rel>`.
- **TC-2.2** — Lens lines equal the states passed from the helper's classification, one per
  launched lens; a `missing` lens is `capture-absent`.
- **TC-2.3** — Given marker `end` ≠ the artefact's `# window-record` end, the marker without
  `end`, an artefact with no `# window-record`, or with two; Then no `round`, `round: refused
  (end-uncorroborated)`, lens reports still preserved, exit 3.
- **TC-2.4** — A `round` file copied to another phase's or task's run directory does not
  verify; an edited `end` does not verify.
- **TC-2.5** — `round_record_of_wf` is unusable on: phase mismatch; a record state ≠ the wf
  state; record lens set ≠ the `Reviewers launched` roster; `Report:` run-key segment ≠
  `Run key:`; a key failing `$RUN_KEY_RE`; symlinked `round` file or run directory.
- **TC-2.6** — Run key accessor: backticked and bare forms; a fenced `Run key:` ignored; none
  ⇒ `(0, undef)`; two, or empty ⇒ `(1, undef)`; a `Run key:` inside a `## Plan Review`
  block is not the exec key.
- **TC-2.7** — A breached round with `$members == 0` and a verified over-cap waiver reads
  `kind waived`, never reviewed.
- **TC-2.8** — After each degraded-path fixture in this file and §302.1, no waiver record
  exists (scan of the fixture's wf files).
- **TC-2.9** — `--waive` with `--from-changeset`: records `… end <E> kind waived`, `# breach`
  cross-check unchanged; refused without `--from-changeset`, with no or two `# window-record`,
  with a `# window-record` window ≠ `# breach` window; the reaped-artefact refusal names the
  recovery. (`kind`/`reason` closed-set cases move to 302.3 per Open Decision 2; the library
  refuses an `end` suffix on halt and defer.)
- **TC-2.10** — A pre-design waiver line (no `end`) parses; `end` undef.
- **TC-2.11** — Golden disposition digests, captured before the move, unchanged after.
- **TC-2.12** (amended D-E) — `review_record_masked`: a file with no record and the same
  file with its round recorded hash equal, for a `d-` plan block and for exec lens sections
  with their `Run key:` line; a re-run replacing the block hashes equal; a `**Status**:`-only
  change hashes equal; a degraded lens (qualifier line) and a skipped Best-Practice section
  hash equal to the unrecorded file. Keeping a superseded block hashes **unequal**; a
  non-lens heading (e.g. `## Notes`) is never masked.
- **TC-2.13** — Mask negatives: new prose or a new `###` under a lens or plan-review heading
  changes the hash; a `**Next Action**:` change changes it; a duplicated lens heading and a
  fenced lens heading with content beneath are not masked.
- **TC-2.14** — `plan-mechanical-check` writes `masked=` for `implementation` only, equal to
  `review_record_masked_hash` of the file; `review-report-preserve --family=plan` writes a
  verifying plan `round` every round, all-`no findings` included; `design` ⇒ `round: not
  recorded (plan type design)`.
- **TC-2.15** — `phase_round_records`: epoch order; a run directory with a missing `round`,
  a bad digest, a phase mismatch or a symlink is returned with its reason, not dropped.

Added by this subtask's `d-` review:
- **TC-2.16** (tally) — With a round present, `preserved <n> of <m> lenses` counts lenses
  only, in the normal path and the `stage-unverified` exit.
- **TC-2.17** (lens refused) — A lens refused (e.g. `destination-exists`) ⇒ no `round`,
  `round: not recorded (lens-refused)`.
- **TC-2.18** (re-run) — An identical re-run re-stages the round; a re-run whose round bytes
  differ ⇒ `round: refused (round-diverged)`, exit 3.
- **TC-2.19** (enumeration fail-closed) — A symlinked or unreadable `<family>-reviews/<phase>/`
  ⇒ `enumeration-failed`, never an empty list; an absent one ⇒ empty list.
- **TC-2.20** (size) — A `round` file over 4096 bytes ⇒ `record-unreadable`.
- **TC-2.21** (unknown family/letter) — Refused before any path is formed.
- **TC-2.22** (table) — Each changeset step↔letter entry equals `phase_letter_of` of that
  step's wf filename.
- **TC-2.23** (marker) — `masked` round trip; invalid `masked` refused `bad_masked` on write,
  `malformed` on read; absent still parses.
- **TC-2.24** (window-record reader) — `window_record_of`: one record parsed; absent,
  duplicate, unterminated block and a legend-indented line each refused with its `$why`.

### Non-Functional Test Cases
- **Security**: TC-2.4, 2.5, 2.19–2.21 (path-bound identity, symlinks, size cap, fail-closed
  enumeration); TC-2.8 (no automatic waiver).
- **Reliability**: TC-2.3, 2.17, 2.18 (no round over uncorroborated or partial evidence).
- **Performance**: none — one small file per round; no measurement planned.

## Test Environment
### Setup Requirements
- Synthetic repos and task trees only (`File::Temp`), using the existing fixture builders in
  each test file; changeset artefacts written by hand with `# window-record` / `# breach`.
- Symlink support (POSIX).

### Automation
- `prove -rQ t/` at each `d-` step checkpoint and in `g-`.

## Validation Criteria
- [ ] TC-2.1–2.24 passing (2.9 and 2.12 as the owner's answers shape them)
- [ ] `prove -rQ t/` green; `cwf-manage validate` OK
- [ ] Live exit observed: this subtask's `f-` round verifies through `Run key:`

## Decomposition Check
No signals: four existing test files plus the unit file.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec (after the owner answers `d-` Open Decisions 1–2)
**Blockers**: None for planning

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-2.1–2.24 all pass (`g-`). `window_record_of` became `context_records_of` in review round 1.

## Lessons Learned
Most added negatives came from reviewers, not the plan: the mask negatives were widened in four rounds.
