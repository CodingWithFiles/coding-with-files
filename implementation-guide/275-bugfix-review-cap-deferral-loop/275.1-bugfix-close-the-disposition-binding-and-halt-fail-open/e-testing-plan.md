# Close the disposition binding and halt fail-open - Testing Plan
**Task**: 275.1 (bugfix)

## Task Reference
- **Task ID**: internal-275.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.1-close-the-disposition-binding-and-halt-fail-open
- **Template Version**: 2.2
- **Review Anchor**: ead017ff45909f37be5b64950715ba418d6b2cda

## Goal
Prove `b-requirements-plan.md` AC1–AC13 against the mechanisms of `c-design-plan.md`, with
the negative cases — the refusals and the fail-opens that must stop — as the substance.

## Relationship to the parent's testing plan

Task 275's `e-testing-plan.md` planned tests for its S1–S6, of which this subtask takes S1,
S2, S3 and S6. **For those steps this file supersedes it**: the design here changed the
mechanism (fence-bounded scope, path-only identity, `verified` state, carry-forward
supersession, `DISCHARGED`), so the parent's cases for them are not executed as written. The
parent's § A inversions TC-46c/d/e are covered here by TC-7 and by S0's fixture triage. Parent
cases for S4/S5 stay with 275.2. Numbering below is this subtask's own.

## Test Strategy
### Test Levels
- **Unit** (`t/task-state.t`): `_disposition_state`, identity, block, digest, render, transitions,
  supersession, the reader. Most cases live here.
- **Integration** (`t/closure-gate.t`, `t/checkpoint-anchor.t`): `closure_refusal` and
  `review_complete` over real wf files — refusal classes, order, anchor advance.
- **System** (`t/cwf-record-code-review-disposition.t`, `t/phase-set-consumers.t`): the helper's
  argv, exit codes and file effects; `status-aggregator-v2.1` JSON and text output.
- **Regression**: the full `prove -r t/` suite at every commit, plus the re-sealed fixtures of
  implementation step S0.

### Test Coverage Targets
- **Every AC** in `b-` has at least one case below (traceability table at the end).
- **Every verification-failure class** in `c-` D3 has a case that produces it, and each
  consumer (closure, round judgement, reader) has a case showing its outcome for a failure.
- **Every row of `c-` D6's transition table** has a permitted-or-refused case.
- **Failing first**: each case marked **(fails today)** is run against the pre-change code
  and its failure recorded before the change; a case marked so that passes before the change is
  a broken test, not a green one.
- **Regression**: no existing test disabled. A fixture changed by S0 is changed under its triage
  rule (re-seal unless the test is about the absent-digest or tamper case; window tests always
  re-sealed) and the rule applied is noted in the commit.

## Test Cases

All fixtures live under a parseable task directory (`<tmp>/<n>-bugfix-fixture/`) unless the
case says otherwise; records are written through `sealed_disposition` unless the case is about
a hand-edited record.

### Functional Test Cases — the binding (FR1)

- **TC-1 — in-record edits are detected** (AC1)
  - **Given**: a sealed `(Waived)` record with reason and window.
  - **When**: the reason text, the window line, or the heading qualifier is edited (three
    sub-cases).
  - **Then**: `_disposition_state` → `verified => 0`, `why => '<digest mismatch>'`.

- **TC-2 — transplanted records are detected** (AC1)
  - **Given**: a sealed `(Waived)` record in `275-…/f-…md`.
  - **When**: its section is copied verbatim into (a) another task's `f-`, (b) its subtask
    `275.1-…/f-…md`, (c) the same task's `g-`.
  - **Then**: each → `<digest mismatch>`.

- **TC-3 — edits elsewhere do not invalidate** (AC2)
  - **Given**: a sealed record.
  - **When**: (a) the `**Status**:` line changes, a review round and `## Actual Results` are
    written below; (b) `- **Review Anchor**:` is rewritten; (c) prose is added above the record.
  - **Then**: each → `verified => 1`.

- **TC-4 — last-in-file record survives an append** (AC2)
  - **Given**: a file with **no final newline**, and a record sealed at its end.
  - **When**: a non-heading line is appended.
  - **Then**: `verified => 1`.

- **TC-5 — absent or truncated integrity** (AC3) **(fails today)**
  - **Given**: a sealed record.
  - **When**: (a) the `digest` line is deleted; (b) the closing fence is deleted.
  - **Then**: `<no digest>`; closure refused `disposition-unverified`; `review_complete` false.

- **TC-6 — malformed record** (AC5)
  - **Given**: a sealed record.
  - **When**: (a) a second fenced block is appended in the section; (b) a second `digest` line
    is added; (c) the second block carries `superseded waived`.
  - **Then**: `<malformed>`; in (c) the reader's superseded entry is `verified => 0`.

- **TC-7 — identity cannot be derived** (AC5)
  - **Given**: a wf file in a bare tempdir; a wf file reached by a **relative** path.
  - **When**: read, and written with `set` (`halted`, `waived`) and `clear`.
  - **Then**: bare → reader `<no identity>`; every writer refused, file byte-identical. Relative →
    identity derived, round-trip verifies.

- **TC-8 — failure-class precedence** (AC5)
  - **Given**: (a) an unsealed record in a bare tempdir; (b) two disposition headings, one with
    a second fenced block.
  - **When**: read.
  - **Then**: (a) `<no identity>`; (b) `<duplicated>`.

- **TC-9 — checked named arguments** (AC5)
  - **When**: `_disposition_digest` is called without `identity`, or with an unknown key;
    `_disposition_render` likewise.
  - **Then**: each croaks.

- **TC-10 — reason cannot impersonate a field** (AC4)
  - **When**: `set --reason 'window …'`, `set --reason 'digest …'`, `clear --reason 'digest …'`.
  - **Then**: each refused, exit `2`, file unchanged. `off_record_evidence_set` with the same
    reason text behaves as before this change.

- **TC-11 — heading match is ASCII** (AC5)
  - **Given**: a heading whose qualifier uses a non-ASCII case-fold of `Waived`.
  - **Then**: not located as a disposition section.

### Functional Test Cases — the halt refusal (FR2)

- **TC-12 — halt refuses in every round shape** (AC6)
  - **Given**: a sealed `(Halted)` record plus (a) earlier terminal lens sections making
    `ROUND_PARTIAL` **(fails today: closes)**; (b) no roster and no lens states (`ROUND_NONE`);
    (c) complete lens sections; (d) no lens evidence (`ROUND_EVIDENCE_FREE`).
  - **When**: `closure_refusal`, and `cwf-checkpoint-commit`/`cwf-set-status … Finished`.
  - **Then**: all refused; (a)–(c) class `code-review-halted`; (d) class **and message**
    unchanged from before; helpers exit `4` and write nothing.

- **TC-13 — refusal order** (AC5, AC6)
  - **Given**: (a) unclosed fence + `(Halted)`; (b) a sealed `(Halted)` whose window line was
    edited.
  - **Then**: (a) `undecidable-fence`; (b) `disposition-unverified`.

- **TC-14 — no other refusal class moves** (AC6)
  - **Given**: the existing no-false-refusal matrix in `t/closure-gate.t`, fixtures re-sealed.
  - **Then**: every legitimate round still closes; configured `deferred`/`waived` tokens still
    refuse on a verified record of that kind.

### Functional Test Cases — discharge and supersession (FR3, FR4, FR5)

- **TC-15 — discharge leaves a record** (AC7)
  - **When**: `--clear` on sealed `(Halted)`; on sealed `(Deferred)`.
  - **Then**: exit `0`; section heading `(Reviewed)`; `verified => 1`; exactly one section.

- **TC-16 — waiver untouched; edited waiver not honoured** (AC7)
  - **When**: (a) `--clear` on an honest `(Waived)`; (b) `--clear` on a sealed `(Halted)` whose
    heading was edited to `(Waived)`.
  - **Then**: (a) returns 0, file byte-identical; (b) refused, not 0, file unchanged.

- **TC-17 — second discharge refused** (AC7)
  - **When**: `--clear` twice.
  - **Then**: second exits `3`.

- **TC-18 — `(Reviewed)` is not evidence** (AC7)
  - **Given**: `(Reviewed)` plus (a) a complete round; (b) a partial round; (c) no lens evidence.
  - **Then**: (a) closes, `review_complete` true; (b) closes, `review_complete` false;
    (c) refused `evidence-free`.

- **TC-19 — `(Reviewed)` is not a bar, waiver or lens** (AC7, AC12)
  - **Then**: it does not bar `COMPLETE`; configured `waived` and `deferred` do not match it;
    `%REVIEW_TERMINAL` and `%REFUSE_VOCABULARY` are byte-identical to before.

- **TC-20 — every record can be re-halted** (AC8)
  - **When**: `--halt` over sealed `(Waived)`, `(Deferred)`, `(Reviewed)`.
  - **Then**: each → `(Halted)`, verifying; closure refused `code-review-halted`.

- **TC-21 — route-to-route still refused** (AC8)
  - **When**: `--waive` over `(Deferred)`, `--defer` over `(Waived)`, `--waive` over `(Waived)`,
    `--waive`/`--defer` over `(Reviewed)`.
  - **Then**: each exit `3`.

- **TC-22 — superseded waiver survives a chain** (AC8)
  - **When**: waive → halt → clear → halt.
  - **Then**: final record carries exactly one `superseded waived`; reader `verified => 1`;
    status text shows `superseded: waived`.

- **TC-23 — supersession over a tampered record** (AC8)
  - **When**: (a) sealed `(Halted)` hand-edited to `(Waived)`, then `--halt`; (b) sealed
    `(Waived)` hand-edited to `(Halted)`, then `--halt`; (c) (a) followed by a second
    unverified supersession.
  - **Then**: (a) `superseded waived unverified`; (b) `superseded halted unverified`;
    (c) no line carries ` unverified` twice; a malformed carried line is dropped.

- **TC-24 — reader distrusts history of an unverified record** (AC8)
  - **Given**: a sealed record carrying `superseded waived`, then its reason edited.
  - **Then**: `<digest mismatch>`; the superseded entry `verified => 0`.

- **TC-25 — duplicated section cannot be superseded** (AC5)
  - **When**: `--halt` on a file with two disposition sections.
  - **Then**: refused; message names removing the extra section by hand; closure refused.

- **TC-26 — Task 275's record has a route out** (AC9)
  - **Given**: a record in the shape of Task 275's `f-` halt — `(Halted)`, window, and a digest
    computed with the **pre-change whole-document recipe**.
  - **When**: read; then `--halt` with a fresh window; then `--waive`.
  - **Then**: `<digest mismatch>`; halt succeeds and records `superseded halted unverified`;
    waive succeeds; closure then allowed.

- **TC-27 — residual risks pinned** (AC13)
  - **When**: (a) the whole disposition section is deleted from a `ROUND_PARTIAL` file; (b) an
    earlier honest `(Waived)` section is pasted back over a later `(Halted)`.
  - **Then**: (a) closes; (b) verifies. Each assertion is commented as an **accepted** risk
    (`b-` NFR4), so a future change to it is deliberate.

### Functional Test Cases — small fixes and projections (FR6)

- **TC-28 — window digits are ASCII** (AC10) **(fails today)**
  - **When**: `set` with a window whose counts use Devanagari digits; with fullwidth digits.
  - **Then**: writer refused; a hand-written such line reads `<no window>`.

- **TC-29 — windowless halt names its phase** (AC10)
  - **Given**: a `(Halted)` recorded with no window in `g-testing-exec.md`.
  - **Then**: reader `phase => 'g'`; status text prints `phase g`.

- **TC-30 — JSON carries the disposition** (AC10) **(fails today)**
  - **When**: `status-aggregator-v2.1 --workflow --format=json` over a task with a waived phase,
    a reviewed phase and a phase with no record.
  - **Then**: `code_review` is an object for the first two, `null` for the third; no value in
    the output contains the waiver's reason text.

- **TC-31 — text projection wording** (AC7, AC10)
  - **Then**: `(Reviewed)` prints `DISCHARGED`, never `REVIEWED`; superseded entries print with
    their `unverified` tags.

### Non-Functional Test Cases
- **Performance (NFR1)**: no new file reads at a point of reliance — asserted by inspection in
  review of `_judge_round`/`closure_refusal` (one `_read_lines` call per judgement); no benchmark.
- **Security (NFR4)**: TC-1, 2, 5–11, 16, 23–27 are the security cases. TC-30 covers the
  injection surface of machine-readable output.
- **Usability (NFR2)**: the `disposition-unverified` explain text names the class and the
  re-halt route — asserted by matching both in `t/closure-gate.t`.
- **Reliability (NFR5)**: TC-5(b), TC-7 and TC-25 — failures refuse, never skip.
- **Maintainability (NFR3)**: `git grep` for `_has_unreviewed_code_marker`,
  `_has_waived_code_review`, `_disposition_digest_line` returns only historical wf files;
  `_marker_digest` unchanged (diff check).

## Test Environment
### Setup Requirements
- Perl core only; `PERL5OPT` from settings, `prove -r t/` bare.
- Fixtures in `File::Temp` directories named `<n>-bugfix-fixture` (and `<n>.1-bugfix-fixture`
  nested for TC-2b); no test touches the live `implementation-guide/` tree.
- `sealed_disposition` in `t/lib/CWFTest/Fixtures.pm` for every honest record; hand-written text
  only for tamper, legacy and absent-digest cases.
- TC-26's pre-change digest is computed inside the test by the old recipe (sha256 over the
  document minus the digest line, first 12 hex), not copied from Task 275's file.

### Automation
- `prove -r t/` at every commit of the implementation plan (S0, S1–S3, S4, S5).
- `cwf-manage validate` after every commit that re-records a hash.
- Failing-first evidence for TC-5, TC-12a, TC-28, TC-30: run against the S0 commit, record the
  failure in `g-testing-exec.md`.

## Traceability
| AC | Cases |
|---|---|
| AC1 | TC-1, TC-2 |
| AC2 | TC-3, TC-4 |
| AC3 | TC-5 |
| AC4 | TC-10 |
| AC5 | TC-6, 7, 8, 9, 11, 13, 25 |
| AC6 | TC-12, 13, 14 |
| AC7 | TC-15–19, 31 |
| AC8 | TC-20–24 |
| AC9 | TC-26 |
| AC10 | TC-28–31 |
| AC11 | S5 doc grep (not a test; checked in `g-`) |
| AC12 | TC-19, full suite, `cwf-manage validate` |
| AC13 | TC-27 |

## Validation Criteria
- [ ] Every TC above passes; every **(fails today)** case's prior failure recorded.
- [ ] `prove -r t/` green at every commit; no test disabled.
- [ ] `cwf-manage validate` clean; no sha256 drift smoothed.
- [ ] Deleted-symbol grep clean outside historical wf files.
- [ ] AC11 doc grep clean.

## Decomposition Check
Not triggered beyond `a-`'s assessment: 31 cases, one test framework, no new environment.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 275.1 — **held for owner review of the plans**
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All 31 planned functional test cases executed in `g-`, all PASS, plus the NFR cases and the
three non-test gate checks. Whole suite 110 files / 2169 tests, green. One case was added
beyond the plan: a regression case for the UTF-8-flag encoding defect found during
execution.

## Lessons Learned
The plan's coverage was adequate for what it aimed at, and the `g-` review still found a
real gap it had not: no test pins the digest recipe to a known answer (fixed record plus
fixed identity producing a literal 12-hex digest). A format this task's own migration
invalidated across every existing record is exactly the kind that wants a known-answer
vector, and the plan asked for behaviour tests only.
