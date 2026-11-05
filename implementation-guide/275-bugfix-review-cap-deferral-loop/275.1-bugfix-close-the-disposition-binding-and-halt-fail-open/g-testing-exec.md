# Close the disposition binding and halt fail-open - Testing Execution
**Task**: 275.1 (bugfix)

## Task Reference
- **Task ID**: internal-275.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.1-close-the-disposition-binding-and-halt-fail-open
- **Template Version**: 2.2
- **Review Anchor**: 2e1d1dd593551722a45f46c3e0c159200a1be7a8
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

The cases were written and run during `f-implementation-exec`, in the failing-first order
the plan sets out: each **(fails today)** case was run against the S0 commit and its failure
recorded before the change that fixes it. This phase re-runs the whole set against the
finished tree and records the outcome.

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 | In-record edits detected | `<digest mismatch>` for reason, window, qualifier | as expected, all three sub-cases | PASS | `t/task-state.t` |
| TC-2 | Transplanted records detected | `<digest mismatch>` into another task's `f-`, the subtask's `f-`, the same task's `g-` | as expected | PASS | identity is path-derived, so a verbatim copy cannot verify |
| TC-3 | Edits elsewhere do not invalidate | `verified => 1` | as expected, all three sub-cases | PASS | the binding is over the record, not the document |
| TC-4 | Last-in-file record survives an append | `verified => 1` | as expected | PASS | no-final-newline fixture |
| TC-5 | Absent or truncated integrity | `<no digest>`; closure refused; `review_complete` false | as expected | PASS | **failed at S0** (deleted digest verified); fixed by S1 |
| TC-6 | Malformed record | `<malformed>`; superseded entry `verified => 0` in (c) | as expected | PASS | second fence, second digest line |
| TC-7 | Identity underivable | bare tempdir → `<no identity>`, every writer refused, file byte-identical; relative path round-trips | as expected | PASS | refuse-not-skip |
| TC-8 | Failure-class precedence | `<no identity>`; `<duplicated>` | as expected | PASS | precedence is fixed, not incidental |
| TC-9 | Checked named arguments | croak on missing `identity` / unknown key | as expected | PASS | `_disposition_digest`, `_disposition_render` |
| TC-10 | Reason cannot impersonate a field | refused, exit 2, file unchanged; `off_record_evidence_set` unchanged | as expected | PASS | `t/cwf-record-code-review-disposition.t` |
| TC-11 | Heading match is ASCII | non-ASCII case-fold not located | as expected | PASS | `/aai` on the head regex |
| TC-12 | Halt refuses in every round shape | all four shapes refused; (a)–(c) `code-review-halted`; (d) message unchanged | as expected | PASS | **(a) failed at S0** — `ROUND_PARTIAL` closed over a halt |
| TC-13 | Refusal order | `undecidable-fence`; `disposition-unverified` | as expected | PASS | the undecidable floor still comes first |
| TC-14 | No other refusal class moves | the no-false-refusal matrix still closes | as expected | PASS | fixtures re-sealed under the S0 triage rule |
| TC-15 | Discharge leaves a record | exit 0; `(Reviewed)`; `verified => 1`; one section | as expected, from `(Halted)` and `(Deferred)` | PASS | discharge is a record, not a deletion |
| TC-16 | Waiver untouched; edited waiver not honoured | (a) 0, byte-identical; (b) refused, unchanged | as expected | PASS | |
| TC-17 | Second discharge refused | exit 3 | as expected | PASS | |
| TC-18 | `(Reviewed)` is not evidence | closes / closes-with-false / `evidence-free` | as expected | PASS | discharge does not manufacture lens evidence |
| TC-19 | `(Reviewed)` is not a bar, waiver or lens | no `COMPLETE` bar; tokens do not match; vocabularies byte-identical | as expected | PASS | |
| TC-20 | Every record can be re-halted | `(Waived)`, `(Deferred)`, `(Reviewed)` → `(Halted)`, verifying, closure refused | as expected | PASS | the halt is always reachable |
| TC-21 | Route-to-route still refused | exit 3 for all five | as expected | PASS | only the halt is a universal target |
| TC-22 | Superseded waiver survives a chain | one `superseded waived`; `verified => 1`; status shows it | as expected | PASS | idempotent carry-forward |
| TC-23 | Supersession over a tampered record | ` unverified` tags as specified; never doubled; malformed line dropped | as expected | PASS | history of a tampered record is carried, and marked |
| TC-24 | Reader distrusts history of an unverified record | `<digest mismatch>`; superseded entry `verified => 0` | as expected | PASS | |
| TC-25 | Duplicated section cannot be superseded | refused; message names the manual fix; closure refused | as expected | PASS | the halt path skips verification, so the hard locate is load-bearing |
| TC-26 | Task 275's record has a route out | `<digest mismatch>`; halt succeeds with `superseded halted unverified`; waive succeeds; closure allowed | as expected | PASS | pre-change digest computed in the test by the old recipe |
| TC-27 | Residual risks pinned | (a) closes; (b) verifies | as expected | PASS | both assertions carry an **accepted risk** comment (`b-` NFR4) |
| TC-28 | Window digits are ASCII | writer refused; hand-written line reads `<no window>` | as expected | PASS | **failed at S0** (Devanagari and fullwidth digits were accepted) |
| TC-29 | Windowless halt names its phase | `phase => 'g'`; text prints `phase g` | as expected | PASS | |
| TC-30 | JSON carries the disposition | object, object, `null`; no reason text in the output | as expected | PASS | **failed at S0** (no `code_review` key existed) |
| TC-31 | Text projection wording | `DISCHARGED`, never `REVIEWED`; `unverified` tags printed | as expected | PASS | `t/phase-set-consumers.t` |

Full run of the six files the task touches: **205 tests, all PASS**.

### Non-Functional Tests

| NFR | Method | Result |
|---|---|---|
| NFR1 Performance | inspection in review of `_judge_round`/`closure_refusal` — one `_read_lines` per judgement | PASS — no new read at a point of reliance; no benchmark, as planned |
| NFR2 Usability | `disposition-unverified` explain text matched in `t/closure-gate.t` | PASS — and now names a **per-class** remedy, after a robustness finding showed two classes were being pointed at a route that refuses them |
| NFR3 Maintainability | `git grep` for the four deleted symbols, outside `implementation-guide/` | PASS — no hits; `_marker_digest` untouched (3 occurrences, `TaskState.pm`, unchanged) |
| NFR4 Security | TC-1, 2, 5–11, 16, 23–27, 30 | PASS |
| NFR5 Reliability | TC-5(b), TC-7, TC-25 | PASS — each refuses rather than skipping |

### Whole-suite and gate checks

| Check | Result |
|---|---|
| `prove -r t/` | **PASS** — 110 files, 2169 tests, 116s |
| `cwf-manage validate` | **OK** — no sha256 drift, no permission violation |
| AC11 doc grep (no installed sentence states the pre-change contract) | clean — the one "whole document" hit is `workflow-steps.md` telling a reader not to read a whole index, unrelated to the digest recipe |
| Deleted-symbol grep | clean outside historical wf files |

## Test Failures

None in this phase. The four **(fails today)** cases (TC-5, TC-12a, TC-28, TC-30) failed
against the S0 commit as the plan required and pass against the finished tree; that
failing-first evidence is recorded in `f-implementation-exec.md`, not repeated here.

One failure occurred *during* `f-` and is worth carrying forward because it was a defect in
the change, not in a test: four `t/closure-gate.t` cases failed after S1–S3 because the
identity string carried Perl's UTF-8 flag (the path arrives through `@ARGV` under `-CA`)
while the record's own lines are read as bytes, so the join upgraded the bytes as Latin-1
and double-encoded an em dash. Fixed by encoding each piece before the join, with a
regression case pinning a record whose reason contains non-ASCII.

## Coverage Report

- **Every AC has a passing case**: the `e-` traceability table maps AC1–AC13 onto TC-1–TC-31
  plus the two non-test checks (AC11's doc grep, AC12's suite + validate). Every row is green.
- **Every verification-failure class in `c-` D3 has a case producing it** — `<unreadable>`,
  `<duplicated>` (TC-8b, TC-25), `<no identity>` (TC-7, TC-8a), `<no digest>` (TC-5),
  `<malformed>` (TC-6), `<digest mismatch>` (TC-1, TC-2, TC-24, TC-26), `<no window>` (TC-28) —
  and each consumer (closure, round judgement, reader) has a case showing its outcome.
- **Every row of `c-` D6's transition table** has a permitted-or-refused case (TC-20, TC-21).
- **No test disabled**; the task added roughly 20 subtests to `t/task-state.t` and cases to
  five further files, and the suite stands at 2169 tests.

## The changeset this phase reviewed, and why it was wider than the phase

The recorded `**Review Anchor**` was rejected and the window fell back to the task
baseline: `# anchor 867a6d0dee55 step 2 anchor-too-new`. `2e1d1dd5` — the `f` checkpoint
named in the anchor field above — touches `g-testing-exec.md` and `j-retrospective.md`,
because `cwf-checkpoint-commit` writes the next phase's anchor line into that phase's file
and commits it; `security-review-changeset`'s guard (a) then refuses any anchor touching a
wf file lettered at or after this phase. So the commit that wrote the anchor is the reason
the anchor was refused. My own staging widened that commit further, but the mechanism does
not need my mistake to fire.

The effect is a strict superset of the `f` window: **1420 production lines across 46 files**,
the whole task re-measured. Two consequences, neither of which this file will leave implicit:

- **This phase measured over the built-in 1000-line cap and did not halt, because the cap
  had been raised to 2000 mid-task.** `f-` records the raise and the reasoning; the security
  reviewer's finding 3 is that `g-` was silent about inheriting it, and it was right.
  `security-review.md` § Gotchas 4 says raising the cap is not a route — for `f` that was
  honoured, because the raise was an owner decision taken with the halt standing and the
  five-lens round then ran on the full window. For `g` the raised threshold is simply what
  this phase found in the config. It is recorded here so the next reader does not have to
  reconstruct it, and so the standing-policy question stays open rather than settled by
  silence.
- The reviewers re-read `f`'s code. Safe direction — more reviewed, not less — but it is the
  cap pressure this task exists to relieve, produced by the mechanism meant to relieve it.

Filed as a BACKLOG entry during this phase; the security reviewer reached the same defect
independently (its finding 4) and traced the `cwf-checkpoint-commit` half, which the entry
now carries.

## Changeset Reviews

Two reviewers, launched in parallel, classified from disk by
`security-review-classify --expect security,best-practice`. `changeset-context: present`.

**`run-attribution: ledger-absent`** — recorded rather than smoothed. The documented cause is
an unregistered `SubagentStart` hook, but it **is** registered (`.claude/settings.json`), so
this is the hook deployed and correlating nothing. The consequence is narrow and worth
stating: the stale-report refusal was off for this round, so nothing on the helper's side
checked that the reports on disk belong to this run. Both agents were launched this turn and
both returned in it, so the reports are this round's — but that is my observation, not the
gate's.

**Both reports had to be re-requested.** The first capture of each was 17 bytes — the
reviewer's acknowledgement line, not its report — classifying `security: error` until the
re-emit upgraded it. That is the third occurrence in this task of the open BACKLOG entry
"the review capture hook stores a reviewer's post-hand-back acknowledgement instead of its
report", and the second within this phase. Three for three is no longer intermittent.

## Review: testing-exec

### Security Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/changeset-reviews/testing-exec/867a6d0dee55-1789546778/security.md`

Four findings. The reviewer confirmed the fail-open the task set out to close **is** closed —
`_judge_round` computes the disposition after the fence check and returns it on every later
path, `closure_refusal` answers unverified-then-halted before the round shape is consulted,
and `clear` verifies before its waived short-circuit — and found no injection, no unsafe
command construction and no unvalidated git output. Its findings:

1. **Text under the disposition heading but after the record's closing fence is outside the
   digest.** The digest spans heading→closing fence; `section_bounds` runs to EOF for a
   record written last. So a forged reason-shaped line planted below the fence sits under the
   record's own heading, reads as the reason, and verifies. Demonstrated by running the
   library, not by reading it. The reviewer explicitly rejects the obvious fix — widening the
   digest to `$end` reinstates the whole-document binding this task removed, which TC-3 and
   TC-4 pin against — and recommends stating the boundary in the detected/not-detected list
   instead. **Open for decision** (doc change, below).
2. **The capture hook's diagnostics log can be silently dropped.** The `$DIAG_LOG` fix made
   this phase's predecessor roots the log at `find_git_root()`, falling back to the
   script-relative path only when that returns undef. In a git repo that is not a CwF
   project, `$root/.cwf/` does not exist, `sysopen` fails, `append_diagnostic` returns 0
   silently, and the fallback never runs. That log is the only record of a refused or skipped
   capture. **Open for decision** (code change, below).
3. **The cap raise's effect on this phase was undisclosed** — recorded above, in full.
4. **The review-anchor carry-forward is self-defeating** — recorded above; already filed.

### Best-Practice Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/changeset-reviews/testing-exec/867a6d0dee55-1789546778/best-practice.md`

Three findings, all advisory, none a correctness defect. The reviewer enumerated all four
configured roots and recorded that the Go and Postgres sets contain nothing applicable
rather than skipping them, and credited the failing-first discipline (PBP 234) and the
negative/boundary coverage (PBP 232/233) explicitly.

1. **No test pins the digest recipe itself.** Every fixture is sealed *and* verified by the
   same production code, so a symmetric change to the recipe leaves all 31 cases green while
   invalidating every record already sealed in the field — which is exactly the migration
   problem TC-26 exists for, and this task's own history shows it is not hypothetical. The
   remedy is one known-answer vector: a fixed record plus a fixed identity asserted against a
   literal 12-hex digest. **This is the finding worth acting on** — it is cheap, and it closes
   a gap the task itself demonstrates is real.
2. **The `<num>-<type>-<slug>` fixture idiom is a magic literal at 10 sites**, duplicated in
   the same changeset that opens the module it belongs in. Already filed in BACKLOG as the
   `task_tempdir()` refactor; the reviewer's addition is that the naming contract is now
   load-bearing for record identity, which raises the cost of the duplication.
3. **Runtime `require` in `t/lib/CWFTest/Fixtures.pm:50-51`**, against the file's own
   convention — a broken dependency surfaces on first call rather than at compile time.

## Findings not yet acted on — owner decision

Recorded here rather than applied, because acting on any of them changes the changeset the
two reviewers just read. None blocks closure; none is a fail-open on the gate.

| # | Finding | Shape of the fix | My view |
|---|---|---|---|
| S1 | Post-fence text outside the digest | one sentence in `security-review.md` § "What the record's binding detects" | take it — the docs currently send a reader at the reason as a bound field, and it is not bound |
| S2 | Diagnostics log silently dropped in a non-CwF root | treat "root without `.cwf/`" as "no root" and take the script-relative fallback | take it — it is a defect in the fix this task shipped, and its failure mode is silence |
| B1 | No known-answer digest vector | one test case | take it — closes a cross-version gap the task itself hit |
| B2 | Fixture idiom duplicated 10× | `task_tempdir()` in `Fixtures.pm` | already in BACKLOG; no need to act under this phase |
| B3 | Runtime `require` in `Fixtures.pm` | move two lines to `use` | trivial, take it with B1 |

S1, S2 and B1 each touch hash-recorded files and so need a hash refresh in the same commit.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 275.1 (this task type has no rollout phase)
**Blockers**: None. Five advisory findings recorded above await an owner decision; none
refuses closure.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All 31 planned functional test cases executed, all PASS; the NFR cases and the three
non-test gate checks ran as planned. Whole suite green at 110 files / 2169 tests;
`cwf-manage validate` clean. One defect was found and fixed here — the UTF-8-flag encoding
fault introduced in `f-` — with a regression case added. The two-reviewer round returned
five advisory findings, recorded for an owner decision rather than applied, because acting
on any of them changes the changeset the reviewers had just read.

## Lessons Learned
The phase's changeset was four times wider than the phase, because the `f-` checkpoint was
staged too broadly and swept the next phase's file in, which made the recorded anchor
`anchor-too-new` and forced the fallback to the task baseline. The helper was not at fault;
the operator staging was. The fallback is reported on stderr but not as a `warning:` line,
which is the only shape the exec skills instruct the model to surface — so a silent widening
reached the operator only because the count was read closely. Both halves are backlogged.
