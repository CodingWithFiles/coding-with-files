# What belongs in the review cap denominator - Testing Execution
**Task**: 276 (discovery)

## Task Reference
- **Task ID**: internal-276
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/276-what-belongs-in-the-review-cap-denominator
- **Template Version**: 2.2
- **Review Anchor**: 7677be5c4ab8aabe1884e9697ab1a974c4313943
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

Seven cases: six artefact/integrity checks over documents this task created, and one measurement.
There is no Perl in this task, so `e-` stated the unit/integration/system levels as *not
applicable* rather than silently dropping them.

**On tooling**: `e-`'s Test Levels name `grep` before `cwf-markdown-reader`, which the
`g-` changeset round of `f-` flagged as the wrong order against
`subagent-tool-selection.md`. Markdown structure here was read with `cwf-markdown-reader
section`; `grep` was used only for line-level presence counts, where it is the right tool.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 | FR7 dispositions recorded | 3 dispositions; all 3 entries still active | 3 `Disposition (Task 276 …)` blocks in `BACKLOG.md`, **0** in `CHANGELOG.md`; entries *"security-review-changeset --wf-step=testing-exec misses tracked-file changes on re-execution"*, *"the review capture hook stores a reviewer's post-hand-back acknowledgement instead of its report"* and *"A re-run within a phase re-reviews the whole phase, because the anchor never moves"* all present | PASS | `retire` deliberately not run |
| TC-2 | Two new entries with their bodies | Follow-on cites D1–D4/D6/D7/D9 + Adversarial Cases and carries producer rule, `TaskState.pm`, ordering, `Deletes`, allowlist; deferred covers D5+D8 | *"Implement the review-window mechanism: one producer, recorded ends"* and *"Adopt a subtask's review end, and record a manual attestation"* both present; all required facts verified by name, plus three review-driven additions | PASS | Scope line widened and the D5 field-type precondition added after review |
| TC-3 | FR8 glossary work complete | 4 new terms + 4 index entries; 5 revisions; `mark` disambiguates | New: *review window*, *mark*, *review end*, *disposition coverage*, all four also in `## Index`. Revised: *changeset context*, *review anchor*, *off-record evidence marker*, *halt discharge*, *code-review waiver*. Disambiguation present | PASS | Concept **not** renamed; the design's fallback was not needed |
| TC-4 | Hash refresh per-file, same commit | Both files in one commit; manifest diff touches only `alignment-glossary`'s `sha256` | `7677be5c` carries both; manifest diff is exactly one `-`/`+` `sha256` pair | PASS | No blanket recompute |
| TC-5 | Recorded permissions restored | `cwf-manage validate` clean, no violation on `glossary.md` | `-r--------` (0400); `validate: OK` | PASS | The `WORKFLOW …` lines are the standing reported-not-a-violation set on tasks 1/5/7/24 |
| TC-6 | AC2 — every (M) requirement answered | Each has an answer or explicit out-of-scope; FR5(a) `[~]` until TC-7 | All FR/NFR rows carry an answer; FR5(a) is the single `[~]`, discharged by TC-7 below | **PASS (conditional)** | See the pass condition note under TC-7 — this row is not self-standing |

### Non-Functional Tests

- **Reliability** — `prove -r t/`: **`Files=113, Tests=2239, Result: PASS`**, all successful. This
  task changes no Perl, so the value of the run is confirming the glossary and manifest edits
  broke nothing; they did not.
- **Reliability** — `backlog-manager validate --all`: clean.
- **Security** — TC-4 and TC-5 are this task's security tests, both PASS. They guard the two
  integrity signals in reach here: a blanket recompute turning tampering into a no-op, and
  permission drift on a recorded file.
- **Performance / Usability** — not applicable; no executable change. NFR1 constrains the
  *designed* mechanism and is the follow-on's to test.

### Measurement (not pass/fail)

**TC-7 — FR5(a): Task 275 under D5's adoption condition.**

**Pass condition, stated because TC-6 leans on it.** `e-` labelled TC-7 "not pass/fail", which
left TC-6 discharged by a case nothing could have failed — a false-confidence construction the
`g-` best-practice lens named. TC-7's real condition, from `e-`'s own text, is: **the design's
predicted outcome is observed, or a contrary result is raised as a finding against `c-`.** Under
that condition TC-7 **passes**: the prediction held. A third outcome — unable to determine the
parent's mark at all — would have failed it and taken TC-6 with it.

**Result: no adoption, which is what the design predicts — but `c-` cited the wrong field's
values, and that is a finding.**

D5's condition is stated over `**Baseline Commit**`. The values are:

| Task | Recorded `**Baseline Commit**` |
|---|---|
| 275 (parent) | `202acf42f31460c6a713e51fc5fe4cd86547b2d4` |
| 275.1 | `867a6d0dee553b1a6dcbf0069eb1518d1c55795d` |
| 275.3 | `f0d513aab6897ef4e5fdf31d7fe98ffb41c3c02f` |

The parent's mark at the time either subtask was created was its **baseline**, because its first
`## Changeset Review — Code` record appears in `f-implementation-exec.md:619` and phases `a-`–`e-`
carry none. So the parent had taken no disposition to advance the mark past.

Neither subtask baseline equals `202acf42`, so **the condition does not hold and nothing is
adopted**. Both are *descendants* of it — verified with `git merge-base --is-ancestor`, which
confirms `202acf42` is an ancestor of both `867a6d0d` and `f0d513aa`. Each subtask window
therefore opens strictly *inside* the parent's, exactly as `c-` describes.

**The conclusion `e-` predicted holds: Task 275 is not rescued retroactively, and the mechanism
was right — it simply had nothing yet to credit.** The parent's `f-` round was its first
disposition, and `[baseline, now)` = 5522 production lines was the correct window.

**The finding — `c-`'s worked example names the wrong field's values.** `c-`'s
[Task 275 measured](c-design-plan.md#task-275-measured-fr5a) cites `0dc151fc` (parent),
`ead017ff` (275.1) and `01aa9e21` (275.3). Those are **window-start / anchor** values taken from
the disposition records, not `**Baseline Commit**` values — and D5's condition is written over
`**Baseline Commit**`. The *conclusion* is unaffected (no adoption either way, and the ancestry
direction is the same on both sets), so this is not the "contrary result" `e-` asked to be
alerted to. But an implementer building D5 from that worked example would compare the wrong
field, and the comparison would be against values that happen to be available in the same record.

**Why this is more than a citation tidy-up — sharpened by the `g-` security lens, and its
reading is the correct one.** Two properties make it dangerous rather than untidy:

1. **The two fields are type-indistinguishable.** Both are 40 lowercase hex, both sit in the same
   task tree and often in the same record. Every validation the anchor resolver applies —
   `\A[0-9a-f]{40}\z`, `--is-ancestor`, not-too-new, is-a-checkpoint — passes on either. A
   wrong-field comparison yields a well-formed, resolvable, ancestry-checkable sha. **The mistake
   is silent by construction**, which is the same failure shape as the one this task exists to
   name: a record whose *kind* is not what its reader assumes.
2. **The failure direction is fail-open, not fail-wide.** If D5 compares window starts and the
   comparison happens to hold, a subtask adopts the parent's mark and the window **narrows** —
   crediting code no reviewer read. Every other fall-through in the resolver is documented as
   failing *wide* precisely so that direction is unreachable by accident. A field-type mix-up in
   D5 would be the single path that reaches it.

So the follow-on must treat the field type as a **precondition to assert**, not a citation to get
right. **Carried to `j-` and recorded in the follow-on backlog entry** in those terms.

It was found only by re-deriving from the source files rather than transcribing `c-`'s numbers.
Safe here because nothing was built in this task; the exposure is any later comparison of a
recorded sha that does not first establish which field it came from.

## Test Failures

> **SUPERSEDED BY PASS 2.** This section is Pass 1's account and is left intact as the audit
> trail. Its "one defect" framing is wrong: Pass 2 withdrew two of its claims and found a
> *structural* defect in D5 instead. The current statement is under
> [Pass 2 Results](#pass-2-results); read that first.

**No test case failed. One defect was found, and it is not in this file's subject — it is in
`c-`.** Recorded here under the heading a reader greps for, rather than only inside the TC-7
subsection, because a reader who checks `## Test Failures` in isolation would otherwise get
"None" over a live finding.

**The defect**: `c-design-plan.md`'s *Task 275 measured* worked example cites **window-start /
anchor** shas where D5's adoption condition is written over `**Baseline Commit**`. Same 40-hex
shape, same records, so a wrong-field comparison is well-formed and silent — and it fails **open**
by narrowing the window. Full statement and the corrected values are under TC-7.

**Status of the fix — surfaced to the owner, not decided here.** The correction is recorded in
the follow-on backlog entry, which is what `d-` names as the follow-on's planning input. It is
**not** fixed at source in `c-`, which still carries the wrong values. The `g-` best-practice
lens is right that recording a reproducible defect downstream while the artefact keeps it is the
weaker disposition, and it found the same shape twice (see below). Fixing it at source means
re-entering a closed phase through `/cwf-design-plan`, which re-triggers that phase's plan
review — a scope decision that belongs to the owner rather than to this phase.

The second instance of the same shape: `e-testing-plan.md` carries the retired `§ "Heading"`
citation form in TC-6's Given, and names `grep` ahead of `cwf-markdown-reader` in its Test
Levels. Both were recorded and worked around here rather than fixed in `e-`. The existing
disposition for the citation regression was to carry it to `j-`; that disposition's stated scope
(`a-`, `b-`, `c-`) **understates it by one file** and should read `a-`, `b-`, `c-`, `e-`.

## Coverage Report

- **Every (D) requirement has one artefact test with a citation** — FR7 → TC-1/TC-2, FR8 →
  TC-3/TC-4/TC-5. This is AC1's second conjunct, the half that makes the gate checkable by
  someone who was not in this session.
- **Every (M) requirement** — no test, by `b-`'s (D)/(M) split; discharged as stated answers in
  `c-` and verified present by TC-6.
- **Regression** — `prove -r t/` green, 2239 tests.

## Pass 2 Results

**Why there is a Pass 2.** The owner questioned TC-7's Pass 1 finding. Checking it falsified my
own reasoning twice over, and the corrected derivation reverses the conclusion. Pass 1 is left
intact above as the audit trail — including its wrong claims — because a record that hides its
own failures cannot be learned from.

**Scope, set by the owner**: fix `g-` and non-plan files only. `a-`–`e-` keep the historic frame
**because they are historic** — `c-design-plan.md` retains its three defects and
`e-testing-plan.md` its retired citation form and stated TC-7 expectation. The newly discovered
reality is recorded here, in `.cwf/lib/CWF/TaskState.pm`'s POD, and in the follow-on backlog
entry; `j-` gets it at the retrospective.

### What Pass 1 got wrong

**Wrong claim A — "plan phases run no changeset review, so the mark stays at the baseline."**
False, and `c-` says so itself. `TaskState.pm`'s POD lists `a`, `e`, `h`, `i`, `j` as reaching
`ROUND_NONE` for free — pointedly **not** `b`, `c`, `d`, which carry `## Plan Review` blocks with
real `**State**:` lines. D7's own worked negative applies the mark rule to `b-`, `c-` and `d-`
explicitly. **Verified on Task 275**: all fifteen plan-review lens states across its `b-`, `c-`
and `d-` are `findings`, which D7 says *confers*. So the parent's plan rounds were terminal and
the mark did advance through them.

**Wrong claim B — "the design would have widened every task's `f-` window."** It rested entirely
on claim A. Withdrawn. There is no across-the-board widening and no argument leaning on the cap
exclusion list.

Both wrong claims were mine, introduced in Pass 1. They are struck here, not edited out above.

### TC-7, re-derived (supersedes Pass 1's TC-7)

Tracing what the baselines actually *are* changed the picture completely:

| Value | What it actually is |
|---|---|
| parent 275 baseline `202acf42` | Task **274**'s release commit |
| parent 275 `f-` anchor `0dc151fc` | the parent's **first** `d-` checkpoint |
| 275.1 baseline `867a6d0d` | **the parent's own `e-` checkpoint** |
| 275.3 baseline `f0d513aa` | **275.2's completion commit** — a *sibling*, not the parent |

**275.1 was created at the parent's own checkpoint** — the ordinary place to decompose, right
before implementation. That is the case D5 exists to serve, and Pass 1 asserted it failed on
values that were not even the ones the condition compares.

**275.3 fails unconditionally on any reading**: its baseline is a sibling subtask's tip, so there
is no join to the parent's mark to evaluate.

**275.1's outcome is undetermined by `c-` as written**, and that is the finding. It turns on a
question `c-` never settles: **does a plan round advance the mark over *content*?** D7's worked
negative says plan rounds count. But a plan round reviews a *plan file*, not a changeset — so
crediting it with a content-state `end` would credit content no reviewer read, which is precisely
the conflation this task exists to end. `c-` asserts both positions and reconciles neither.

### The structural finding this surfaced

**A phase with no review concept moves `HEAD` without advancing the mark — so a subtask created
immediately after one can never satisfy the adoption condition.**

`a`, `e`, `h`, `i` and `j` are all such phases. A new task's `**Baseline Commit**` is `HEAD` at
creation, and `e-`'s checkpoint moves `HEAD` while conferring nothing. So decomposing after `e-`
— which is the natural point, once planning is done and before implementation starts —
**systematically defeats D5**, for structural reasons rather than through anything the author did
wrong. 275.1 is exactly this case.

This is a design finding for the follow-on, not a text fix, and it is recorded in the follow-on
backlog entry. It does not change the *headline* conclusion — Task 275 is still not rescued
retroactively — but it replaces Pass 1's reason with the real one.

### Pass 2 test results

TC-1 to TC-6 are unaffected by the above and stand as recorded in Pass 1; the artefacts they
assert were not touched. Re-run for this pass:

- `cwf-manage validate` — **OK**, after the `TaskState.pm` POD edit and its hash refresh.
- `backlog-manager validate --all` — clean.
- `prove -r t/` — re-run below, because this pass edits a `.pm` for the first time in the task.

**TC-7 — re-derived above. Result: no adoption, for the structural reason, with 275.1's case
recorded as undetermined by the specification.**

### Non-plan files changed in this pass

- `.cwf/lib/CWF/TaskState.pm` — POD only. The `ROUND_NONE` item now states that `b`, `c` and `d`
  are deliberately absent from the free-`ROUND_NONE` list and why, naming the available
  misreading, because this task made exactly that error. Hash refreshed in the same commit.
- `BACKLOG.md` — the follow-on entry's D5 note corrected and extended with the structural finding.
- `g-testing-exec.md` — this section.

`c-design-plan.md` is **deliberately not corrected**, by owner decision.

## Changeset Review — testing-exec

Two lenses, which is this phase's correct denominator (`implementation-exec` runs five; see
`%PHASE_LENS_OVERRIDE`). Changeset: **1 file, 139 lines, 0 production**, anchor `7677be5c4ab8`
resolved at **step 1 — the recorded field**, with *35 files withheld by the anchor*.

**That contrast is this task's own subject, measured on itself.** `f-` resolved at **step 2**
(`no-recorded-anchor`) and reviewed 31 files across the whole task including its own plan phases;
`g-`, with an anchor recorded by `f-`'s checkpoint, reviewed 1. Same task, same day, one recorded
field between them. The fifth data point `a-`'s Risk 4 anticipated.

**Capture: 1 of 2 first time, 2 of 2 after a resume.** The security lens's report was not
captured — the hook stored its post-hand-back acknowledgement instead, and the classifier
correctly returned `error` rather than reading a verdict from it. Worth recording precisely: that
acknowledgement **named a verdict token** (`Report delivered: \`findings\` — …`), which the
capture contract says it must not, exactly so that the party under review cannot author its own
disposition. The classifier refused it anyway, which is the fail-closed design holding.

The documented resume recovered it and `security` reclassified to `findings`. **The cost is
recorded, because it is the trade the backlog entry predicts**: `run-attribution` went from `ok`
to `ledger-absent`, so this round's stale-report age check is spent. Judged worth it here — real
evidence on disk beats an age check, and this task is itself about what a review record must
carry. This is a further occurrence of the open capture-hook entry, now at 1 of 2 rather than the
4-of-5 and 5-of-5 rounds earlier in this task.

Both lenses returned `findings`; both were applied. Security's finding sharpened TC-7's
correction from a citation fix into a fail-open precondition, and that reading is now in the
follow-on entry. Best-practice's five findings: the `## Test Failures` heading, the decaying
line-offset citations and TC-6's unconditional PASS were all fixed above; its two
"fix-at-source-not-downstream" findings are surfaced to the owner under Test Failures rather than
resolved here, because the remedy re-opens a closed phase.

## Changeset Review — testing-exec (Pass 2)

**Round 2 figures, and they are not round 1's.** Changeset: **24 files in scope, 486 lines, 64
production**, anchor `7677be5c4ab8` still at step 1. Pass 1's round saw 1 file / 139 lines / 0
production. The difference is `.cwf/lib/CWF/TaskState.pm` and its manifest entry — **production
code Pass 1's reviewers never saw**.

**The Pass 1 pointers had to be replaced, and the security lens caught why.** `_lens_corroborated`
validates a `Report:` pointer by run-key *grammar*, `-f` existence and git-tracked status — it
never compares the run key's epoch to the current round. Pass 1's reports satisfy all three
(preserved and committed in `e05f35a7`). Had this pass been checkpointed with them in place,
`review_complete` would have returned true and the anchor would have advanced **past Pass 2's 64
production lines on the strength of a preserved review of one markdown file**. A fail-open, in a
task about exactly this class of error. The pointers below name round 2's run key, taken from
`review-report-preserve`'s stdout.

**Pass 1's round is superseded, not deleted** — its reports remain committed under run key
`7677be5c4ab8-1789744309`, and the Pass 1 narrative above stands as the audit trail.

**This phase's re-run is itself shape 1, observed live.** `g-`'s anchor stayed at `7677be5`
(`f-`'s checkpoint) across the re-run, because `g-`'s own Pass 1 checkpoint wrote its anchor
forward into `j-`, not into `g-`. So Pass 2 re-reviewed all of Pass 1's already-reviewed content.
The fifth data point `a-`'s Risk 4 anticipated, and the thing D4 exists to fix.

Both lenses `findings`, `changeset-context: present`, `run-attribution: ok`, 2 of 2 captured with
no resume needed. All findings applied: the backlog splice that orphaned D5's symlink/`.git`/digest
constraints under an unrelated heading, the "two preconditions" header over three items, the POD
clause directing a downstream reader to a CwF-internal task path, the superseded Pass 1 accounts
under `## Test Failures` and `## Actual Results`, and the stale pointers above.

The corroboration gap security raised as a pattern risk — that the gate cannot tell this round's
preserved report from an earlier round's for the same phase — is **recorded as a new backlog
entry**; it is not covered by the existing re-run entry, which is about the window not moving
rather than the pointer still resolving.

## Review: testing-exec

### Security Review

**State**: findings

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/changeset-reviews/testing-exec/7677be5c4ab8-1789812833/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/changeset-reviews/testing-exec/7677be5c4ab8-1789812833/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

**Pass 2 is the current account.** TC-1 to TC-6 pass, unchanged from Pass 1.

TC-7 is **not** what Pass 1 recorded. Pass 1's "the measurement confirms the design's prediction
and returns one correction against `c-`'s worked example" was built on two claims Pass 2
withdrew. The current result:

- **No adoption for Task 275** — the headline conclusion survives, but for a different reason.
- **A structural defect in D5**: a phase with no review concept moves `HEAD` without advancing
  the mark, so a subtask created straight after `e-` — the ordinary decomposition point — can
  never satisfy the adoption condition. Task 275.1's baseline *is* the parent's `e-` checkpoint.
- **275.1's case is undetermined by the specification**, because `c-` asserts both sides of
  whether a plan round advances the mark over content.
- **275.3 fails unconditionally** on any reading: its baseline is a sibling's tip.

Three defects fixed in non-plan files this pass (POD, backlog splice, stale review pointers), two
new backlog entries' worth of findings recorded, and `c-`'s three defects deliberately left in
place as historic record by owner decision.

`prove -r t/` green (113 files, 2239 tests) on both passes, including after the `.pm` edit;
`cwf-manage validate` OK; `backlog-manager validate --all` clean.

## Lessons Learned
*To be captured during retrospective*
