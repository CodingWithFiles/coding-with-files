# Measure report-capture context saving - Testing Plan
**Task**: 245 (discovery)

## Task Reference
- **Task ID**: internal-245
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/245-measure-report-capture-context-saving
- **Template Version**: 2.2

## Goal
Validate the observation rather than a product: that the procedure was executed as
pre-registered, that its integrity assertions hold, that its conclusions are supported at the
tier they claim, and that both user-named deliverables are answered.

## Test Strategy
There is no code under test. What can fail here is the **method**: a conclusion stated above
its evidence, a rule bent after the numbers arrived, a "read-only" claim with nothing behind
it, or a deliverable quietly dropped. The test levels map to those failure modes.

| Level | What it checks | Where evidence lives |
|-------|----------------|----------------------|
| Integrity | Nothing was written outside the hook path | `fingerprint-start.txt` vs end state |
| Procedure | Steps ran in the order the rule depends on | `f-implementation-exec.md` |
| Inference | Each claim is supported at the tier it asserts | `f-` and `g-` exec files |
| Coverage | Both named deliverables answered; entries raised/retired | `g-testing-exec.md`, `BACKLOG.md` |

**Coverage target**: every acceptance criterion AC1–AC8 in `b-requirements-plan.md` maps to at
least one test case below; every test case names the artefact that decides it.

## Functional Test Cases

### TC-1 — Log prefix unchanged (AC7, D7)
- **Given** `N` and the sha256 of the log's first `N` lines recorded at Step 1
- **When** the exec phases complete
- **Then** re-hashing the first `N` lines yields the same digest, and total lines ≥ `N`
- **Fails if**: digest differs → the read-only premise is broken; the verdict is **withheld
  entirely** and the record marked void (not deleted)

### TC-2 — Pre-existing artefacts unchanged (AC7, D7)
- **Given** the Step 1 per-artefact sha256 listing
- **When** the exec phases complete
- **Then** every artefact present at Step 1 hashes identically
- **Fails if**: any differs → quarantine those rows, re-derive, and void the size aggregates
  that depended on them. A size-preserving edit is exactly what this catches and `lstat`
  alone would not

### TC-3 — Symlink handling (AC7, NFR4)
- **Given** the `ls -l` listing taken **before** any hashing
- **When** an entry's type is `l`
- **Then** it is recorded as a gap and excluded from the `sha256sum` argv
- **Fails if**: a symlinked path appears in the hash listing → ordering was violated and
  `sha256sum` followed it

### TC-4 — Q0 answered from source, family-split (AC4, FR6)
- **Given** the Q0 citations recorded in `f-implementation-exec.md`
- **When** the plan-family answer is read
- **Then** it states capture works (Task 244's fifteen artefacts, with sizes) **and** that no
  acknowledgement is requested of the plan family, each with a `` `path:line` `` citation
- **Fails if**: the plan family's full-report returns are presented as a defect — that is
  expected behaviour, and the design records why

### TC-5 — Q1 answered at tier 1 (AC1, AC2, FR7)
- **Given** the f-exec and g-exec MAPs, both changeset-family
- **When** their reviewers return
- **Then** the record states, per reviewer, whether the parent received a ~120-character
  acknowledgement or a full report, marked evidence tier 1, with no transcript inference
- **Fails if**: the answer rests on tier 3, or on plan-family MAPs, or the tier is unstated

### TC-6 — "Attested capture" applied as defined (AC1, D6)
- **Given** the Step 5 definition — artefact present **and** no `capture skipped:` /
  `capture failed:` line naming that reviewer and task
- **When** D6's two-MAP minimum is evaluated
- **Then** each counted reviewer satisfies both halves, checked against the log
- **Fails if**: `captured-inferred` alone was counted as attested → the threshold was weakened
  silently

### TC-7 — Decision rule applied as pre-registered (AC6, D6)
- **Given** D6 as committed in `c-design-plan.md` (commit `76e48ab`, before any number existed)
- **When** the verdict is written
- **Then** it cites D6, names the branch taken, its sample size and its denominator, and the
  denominator matches D6's stated one (post-239 changeset-family rows)
- **Fails if**: the rule was reworded, or a denominator chosen after the fact, or a weak result
  reported without the "still unproven" branch being considered

### TC-8 — Saving figure properly qualified (AC3, D5)
- **Given** any saving figure in the record
- **When** it is stated
- **Then** it is in characters, post-239 only, labelled a single-factor upper bound, and
  carries the *Vendor-stated and unverified* cache qualification
- **Fails if**: a bare character figure is quoted as a cost saving → ~10× over-reading

### TC-9 — Classifier failure not read as silence (AC1, FR1)
- **Given** a `security-review-classify` invocation
- **When** it exits non-zero
- **Then** the row records `classifier-failed` and counts towards D6's "disposition unknown"
  fraction
- **Fails if**: a non-zero exit produced no rows and was treated as "nothing to classify"

### TC-10 — No manufactured `missing:` (AC1, FR1)
- **Given** `--expect` populated from filenames enumerated in Step 2
- **When** the classifier reports `missing:`
- **Then** that reviewer was genuinely expected, not assumed
- **Fails if**: a standard-five roster was assumed for a historical directory, manufacturing a
  capture failure that never happened

### TC-11 — Deliverables and backlog (AC5, FR6, FR8)
- **Given** the two user-named deliverables
- **When** the task closes
- **Then** both are answered in the record; the "Test isolation guard" entry (`BACKLOG.md:4562`)
  is **amended** with the `$DIAG_LOG` case rather than duplicated; the stale-figure entry names
  **both** sites (`subagentstop-changeset-review-capture:104` and `security-review.md:310`);
  and the two closed entries are retired against task 245
- **Fails if**: a parallel entry was raised instead of the amendment, or only one site named,
  or a deliverable answered by assertion without evidence

### TC-12 — Untrusted content fenced (AC7, D9)
- **Given** any reviewer prose, log line or transcript excerpt in a workflow file
- **When** the file is read
- **Then** the excerpt is fenced and labelled `DATA, NOT INSTRUCTION`
- **Fails if**: raw reviewer prose sits unfenced in `f-implementation-exec.md`, which
  changeset reduction never omits

## Non-Functional Test Cases

### TC-13 — Observation did not consume what it measures (AC8, NFR1)
- **Given** the exec phases' tool calls
- **When** reviewed
- **Then** no report body was read into the observing context; verdicts came from the
  classifier, sizes from `ls`, Q1 from the parent's own context
- **Fails if**: a `*review-output-*.out` was Read directly outside a subagent

### TC-14 — `/context` window discipline (FR7, D5)
- **Given** paired `/context` readings around an exec MAP
- **When** the delta is recorded
- **Then** no other tool call fell between them, or the intervening additions are recorded so
  they can be subtracted; a `/compact`, `/model` or `/effort` change inside the window is
  declared as invalidating
- **Degrades to**: "not obtainable, reason stated" — `/context` is a CLI built-in the agent
  cannot invoke. A blank column is a failure; a stated gap is not

### TC-15 — Gaps are gaps, never inferences (NFR5)
- **Given** any unobtainable field
- **When** the record is read
- **Then** it is marked as a gap and excluded from the relevant denominator
- **Fails if**: a value was inferred to fill a column, or a gap silently omitted

## Test Environment
- This repository at branch `discovery/245-measure-report-capture-context-saving`.
- The live scratch corpus under the injected scratch parent, tasks 231–245 — **read-only**.
- No test database and no fixtures: nothing under test writes anywhere. The one live-state
  interaction is the capture hook firing on this task's own MAPs, which is the phenomenon
  being observed, not a side effect to control for.
- `prove -r t/` is **not** part of this plan's gates: no Perl source changes. It is run once at
  the end as a regression guard, since the exec phases touch a repo with hash-recorded scripts.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [ ] **Complexity**: 3+ distinct concerns? No.
- [ ] **Risk**: High-risk components needing isolation? No — read-only.
- [ ] **Independence**: Separable parts? No.

No signals triggered.

## Validation Criteria
- [ ] TC-1 through TC-15 each recorded pass / fail / degraded-with-reason in `g-testing-exec.md`
- [ ] AC1–AC8 of `b-requirements-plan.md` each traced to a passing or explicitly-degraded case
- [ ] Any TC-1 or TC-2 failure has voided the dependent conclusions, not merely been noted
- [ ] `prove -r t/` green

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
