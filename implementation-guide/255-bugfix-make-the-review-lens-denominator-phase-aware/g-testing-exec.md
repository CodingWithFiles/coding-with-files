# Make the review-lens denominator phase-aware - Testing Execution
**Task**: 255 (bugfix)

## Task Reference
- **Task ID**: internal-255
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/255-make-the-review-lens-denominator-phase-aware
- **Template Version**: 2.2
- **Review Anchor**: 9bc8623407828b3314b1a1a7105e00192775ffdd
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status

## Test Results

`prove -r t/` — **90 files, 1486 tests, all successful.** `t/checkpoint-anchor.t` carries
39 subtests, up from 34.

### Group A — anti-widening (the forbidden direction)

| ID | Case | Subtest carrying it | Status |
|----|------|---------------------|--------|
| TC-A1 | `g-` with only Security terminal | TC8 | PASS |
| TC-A2 | `g`'s two-lens set must not leak to `f` | TC8 | PASS |
| TC-A3 | out-of-set lens, non-terminal | TC5/TC6 | PASS |
| TC-A4 | out-of-set lens, terminal, dangling `Report:` | TC-A4 | PASS |
| TC-A5 | `deferred` outranks a valid roster and the narrowed set | TC7 | PASS |
| TC-A6 | a phase mapped to `[]` never reads complete | TC-A6 | PASS |
| TC-A7 | a roster is not a back door out of D5 | TC-A7 | PASS |

TC-A3 is the case the expected-set-only draft would have broken, and TC-A4 the one a
terminality-only second loop would have let through. Both pass by running the *existing*
per-lens body over the union rather than a second pass.

### Group B — the fix itself

| ID | Case | Subtest | Status |
|----|------|---------|--------|
| TC-B1 | a `g-` file with its own two lenses terminal is **complete** | TC8 | PASS |
| TC-B2 | the anchor advances to this phase's own commit, end-to-end | TC-B2 | PASS |
| TC-B3 | the D6 record shape (bare token, reason on its own line) completes | TC-B3 | PASS |
| TC-B4 | a qualified token *on* the `**State**:` line is **not** terminal | TC-B4 | PASS |

TC-B2 asserts the provenance string `this phase's checkpoint` and the absence of
`inherited from`, not just the sha — the sha alone passes on a stale inherit whenever the
inherited value happens to be `HEAD`.

**And the mechanism proved itself outside the test suite.** This task's own phase-`f`
checkpoint printed:

```
cwf-checkpoint-commit: recorded review anchor 9bc8623 in …/g-testing-exec.md (this phase's checkpoint)
```

The `e` checkpoint one phase earlier printed `inherited from e-testing-plan.md`, which is
correct — `e` has no review concept. Both directions observed in one task.

### Group C — the recorded roster

| ID | Case | Subtest | Status |
|----|------|---------|--------|
| TC-C1 | valid roster, both sections terminal → true | TC-C1/C3/C4 | PASS |
| TC-C2 | rostered lens with no section → false | TC-C1/C3/C4 | PASS |
| **TC-C3** | **roster naming only `security` is still incomplete** | TC-C1/C3/C4 | **PASS** |
| TC-C4 | a five-name roster on `g` widens the denominator | TC-C1/C3/C4 | PASS |
| TC-C5 | no roster line → judged exactly as the map judges it (both shapes) | TC-C5/C9 | PASS |
| TC-C6 | empty / unknown name → false **and** a diagnostic | TC-C6/C7/C8 | PASS |
| TC-C7 | the diagnostic names a class, never the offending text | TC-C6/C7/C8 | PASS |
| TC-C8 | roster outside `## Task Reference` → invalid, not absent | TC-C6/C7/C8 | PASS |
| TC-C9 | casing and whitespace compose the same denominator | TC-C5/C9 | PASS |
| TC-C10 | a spaced roster agrees across both readers | TC-C10 | PASS |
| TC-C11 | a **fenced example** of the field is documentation, not data | TC-C11 | PASS |

TC-C3 is the one carrying the design decision. It passes as **incomplete**, so the
implementation is a union and not an override.

TC-C11 is **not from the plan** — it comes from the changeset review, where four lenses
independently found that both new scans were fence-blind. See `f-implementation-exec.md`
§ "Changeset review — what changed after it", finding A.

### Group D — the writer

| ID | Case | Subtest | Status |
|----|------|---------|--------|
| TC-D1 | idempotence — two calls leave one line | TC-D1/D2 | PASS |
| TC-D2 | injection — a name carrying a newline writes **nothing** | TC-D1/D2 | PASS |
| TC-D3 | `anchor_set`'s three branches survive the extraction | TC4 / TC4b / TC4c | PASS |
| TC-D4 | an all-comma roster is invalid, not absent | TC-D4 | PASS |
| TC-D5 | the POD parses | TC-D5 | PASS |

TC-D3 needed no new test: `anchor_set` keeps its own three pre-existing subtests, and they
are what guarded the refactor onto `_task_reference_set`. TC-D4 and TC-D5 are review
findings (C and K), not plan cases.

### Group E — the contract

| ID | Case | Subtest | Status |
|----|------|---------|--------|
| TC-E1 | an absent or malformed phase letter **croaks** | TC-E1/E2/E3 | PASS |
| TC-E2 | a valid letter for a review-less phase returns false without croaking | TC-E1/E2/E3 | PASS |
| TC-E3 | `@REVIEW_LENSES` and `CWF::Common::changeset_reviewers()` agree | TC-E1/E2/E3 | PASS |

### Non-functional

- **Security**: TC-D2 (injection into `## Task Reference`) and TC-C7 (untrusted text in an
  agent-read diagnostic) both PASS. TC-C11 is a third, added by the review: the writer no
  longer mutates prose at a location chosen by an unscoped grep.
- **Reliability / failure direction**: Groups A and C are the reliability suite, and every
  case names the direction it pins. No case in either group changed direction under the
  review fixes.
- **Error-message clarity**: TC-C6, TC-C7, TC-D4 and TC-E1 all assert that a rejection
  *says why*. The defect this task fixes was invisible for a whole task precisely because a
  stalled window and an advancing one looked identical.
- **Performance**: not applicable — one extra pass over at most five hash keys.

## Red before green

Every table above says PASS, which on a **bugfix** is not by itself evidence: a test that
passes before the fix is testing the wrong thing. So the suite was run against two
deliberately broken implementations, each isolating one design decision, and each restored
immediately afterwards. `cwf-manage validate` passing after the restore is the proof the
source is byte-identical to its recorded hash — the experiments left no residue.

**Experiment A — the pre-fix denominator.** `my $expected = \@REVIEW_LENSES;`, ignoring
`%PHASE_LENS_OVERRIDE`. This is the defect as it shipped. Six subtests go red:

| Subtest | Why it fails |
|---------|--------------|
| TC8 | `g`'s two-lens record reads incomplete — **the bug itself** |
| TC-A4 | the out-of-set corroboration cases depend on `g`'s narrower set |
| TC-C1/C3/C4 | every roster case is judged against five |
| TC-C5/C9 | the casing round-trip completes a `g-` file |
| TC-C11 | the fenced-example case ends by asserting the phase completes |
| TC-B2 | end-to-end: the anchor inherits instead of advancing |

**Experiment B — the rejected override design.**
`my %want = map { $_ => 1 } (@$recorded ? @$recorded : @$expected);` — the roster
*replaces* the map rather than being unioned with it. Four subtests go red, and these are
the ones that separate this implementation from the design the reviewers rejected:

| Assertion | Why it fails |
|-----------|--------------|
| **TC-C3** — a roster narrower than the map does not shrink it | **the decisive case** |
| TC5/TC6 — an errored lens outside the phase's own set | dropped from the denominator |
| TC-A4 — a dangling pointer on an out-of-set lens | same |
| TC-A7 — a roster is not a back door out of D5 | an `a-` file with a one-name roster reads complete |

TC-A7's red is the sharpest: under an override, recording `security` on an unreviewed
planning phase makes it read **complete**. That is the narrowing the union exists to
forbid, and it is why "the map is a union term, not a default the roster replaces".

## Static gates

| Gate | Result |
|------|--------|
| `prove -r t/` | 90 files, 1486 tests, PASS — nothing disabled or skipped |
| `.cwf/scripts/cwf-manage validate` | OK (hashes and permissions) |
| POD, all 16 POD-bearing files under `.cwf/` | pod syntax OK — now TC-D5, not a manual step |
| five-lens sweep of `.cwf/` and `.claude/` | clean — the only two hits are the corrections |

### The POD gate found five more instances of the defect it was written for

TC-D5 began as a single hard-coded path. The best-practice reviewer pointed out that a gate
over one hand-picked file has the same weakness as the manual route it replaced — it cannot
catch the next omission unless it lands in that file — and noted that
`cwf-record-reviewers`, **created by this task**, was still on the manual route.

Generalised to a content-classified sweep of `.cwf/lib` and `.cwf/scripts` (`=head1`
present, not file extension — a `.pm`, a `.pl` and an extensionless helper are the same
question), it immediately failed on **five** pre-existing files carrying the identical
one-line defect this task had just fixed in `TaskState.pm`:

```
Non-ASCII character seen before =encoding in '—'
```

`Backlog.pm`, `SecurityReview.pm`, `SubtaskGate.pm`, `Versioning.pm`,
`WorkflowFiles/V21.pm`. All five fixed by adding `=encoding utf8` — no behaviour change,
five manifest digests refreshed. Fixed rather than deferred: the same defect class, one
line each, and a gate cannot ship red. `Test::Pod`'s `all_pod_files_ok` is the standard
answer and is non-core, so the core `Pod::Checker` call generalises instead.

## Test Failures

None outstanding. Three failures occurred during development, all in the tests themselves
rather than the implementation, all fixed and recorded in `f-implementation-exec.md`
§ "Step 2": a stale `plan tests` count, a `sort SUBNAME LIST` mis-parse that made an
assertion vacuous, and a file lexical that could not be `local`ised from a test.

## Coverage Report

Every branch of `review_complete` is reached: each denominator source (map, override,
recorded roster, sections present), each roster rejection class, both record shapes, the
`deferred` short-circuit, the empty-set guard and the phase-letter croak. Both directions
are asserted for every behavioural case — a suite that only asserted the happy path could
not detect a narrowing, which is the failure this whole mechanism exists to prevent.

## Validation Criteria (from e-testing-plan.md)

- [x] Every case in Groups A–E present and passing
- [x] TC-C3 passing — the case that separates union from override
- [x] TC-B2 asserts the provenance string, not just the sha
- [x] `prove -r t/` green, nothing disabled or skipped
- [x] `podchecker` clean on `TaskState.pm` — and on all 16 POD-bearing files, as a test
- [x] `cwf-manage validate` clean, including the new `cwf-record-reviewers` manifest entry
- [x] No file under `.cwf/` still asserts the five-lens denominator
- [x] **Every new case observed RED against the pre-fix implementation** — added after the
      changeset review; see § "Red before green"

## Review: testing-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Summary: the POD gate tested 1 of 16 POD-bearing files and skipped the file this task
created; and the record showed only green results with no red-before-green evidence on a
bugfix task.

**Both applied.** The gate is now a content-classified sweep of every POD-bearing file
under `.cwf/`, which immediately surfaced five more instances of the same defect (§ "Static
gates"). The red-before-green gap is closed by two controlled experiments rather than by
prose (§ "Red before green") — the reviewer was right that the old text argued from designs
that were never built, and it also correctly identified the one piece of genuine observed
evidence in the record, the out-of-band checkpoint output, as supporting TC-B2 alone.

**Changeset context**: `present` — anchor `9bc8623`, step 1, 3 files, 206 lines, 1
excluded. That anchor is the phase-`f` checkpoint rather than the task baseline, which is
this task's own fix working: without it this window would have re-shipped the whole
implementation phase.

**Exec reports are scratch files and are not preserved**, so no `Report:` pointer is
recorded — a pointer that dangles once the scratch is swept would make the lens
non-terminal, and a state with no pointer is the documented legitimate shape.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
Reverting to prove red is cheap, and on a bugfix it is the only thing that distinguishes a
suite that tests the fix from a suite that tests nothing. Experiment B is the one to keep:
it runs a rejected *design*, not a broken line, and TC-A7 catches it.

A static gate should classify by content and sweep the tree. TC-D5 was one hard-coded path
until the review objected; generalised on `=head1` rather than file extension, it failed
immediately on five pre-existing files — including one this task had itself created and put
on the manual route.

`Test::Pod` is the standard answer and is non-core. The core-only constraint had a clean
alternative in `Pod::Checker`; the constraint cost nothing here.
