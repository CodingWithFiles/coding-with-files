# Baseline all validate deviation types - Testing Plan
**Task**: 307 (feature)

## Task Reference
- **Tracker ID**: internal-307
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/307-baseline-all-validate-deviation-types
- **Template Version**: 2.2
- **Review Anchor**: 1b4603766b26f11d68914909086e7d445f45fbd2

## Goal
Define test strategy and validation approach for Baseline all validate deviation types.

## Test Strategy
### Test Levels
- **Unit**: `t/warning-baseline.t` (record shape), `t/phase-baseline.t` (kinds,
  `record_for`, `sources`, completeness, staleness, update), `t/validate-workflow.t`
  and `t/validate-section-refs.t` (item lists, `_resolve` reasons).
- **Integration**: `t/cwf-manage-phase-baseline.t` runs `cwf-manage validate` and
  `update-phase-baseline` against throwaway git fixtures with a committed store;
  `t/security-review-changeset.t` for the review floor.
- **System**: `prove -rQ t/` and `cwf-manage validate` on this repository (AC10).
- **Acceptance**: AC11, an owner step on the task branch at `g-`.

### Coverage Targets
- Every AC1–AC13 has at least one named test below; every D3 kind has a covered and an
  uncovered case (AC1) and a "new item still prints" case where AC2 names one.
- Every never-baselinable line (OD2, P5, P6) has a refusal case (AC6).
- Regression: the existing suites stay green after every d- step, not only at the end.

## Test Cases
### Functional Test Cases
- **TC-1 Kind coverage (AC1)** — `t/phase-baseline.t`, `t/cwf-manage-phase-baseline.t`
  - **Given**: a fixture producing one item of each D3 kind and a store covering one
  - **When**: plain validate
  - **Then**: the covered item is absent from its line; the uncovered one prints with
    the uncovered count; with no store every line is byte-identical to `main`.
- **TC-2 New items surface (AC2)** — same files
  - **Given**: a store baselining a task, config file and citing file
  - **When**: a new approval, a re-approval to another set, a new off-set file, a new
    retired key, a renamed key now also setting the new key (`;both`), a new absent
    citation, or a changed unscanned reason appears
  - **Then**: each prints as an uncovered item; a count-only line names it.
- **TC-3 Summary line (AC3)** — `t/cwf-manage-phase-baseline.t`
  - **Given**: covered items of two kinds / of none
  - **When**: plain validate
  - **Then**: exactly one `validate: BASELINE - N item(s) baselined …` line with the
    total and no Task 287 count line / no summary line.
- **TC-4 Flags (AC4)**: none, `--verbose`, `--verbose-baseline`, both — each prints
  what FR5 says; the listing names each item as its uncovered line would.
- **TC-5 Staleness and refusal (AC5, AC13)** — `t/phase-baseline.t`
  - **Given**: an entry whose item no longer occurs; an entry of a retired kind; a
    source that ran partially (unreadable task, undetected format, pool unread,
    Config parse violation, SectionRefs not allowed)
  - **When**: validate, then update
  - **Then**: the gone item and the retired kind are stale with the remedy; only the
    partial task's/source's entries are withheld (TC-10 per-task kept); update refuses
    on a partial source, writing nothing, and drops the retired-kind entry otherwise.
- **TC-6 Never-baselinable (AC6)** — `t/phase-baseline.t`, `t/validate-section-refs.t`
  - **Given**: a store naming SECURITY, either store's integrity line, "history not
    checked", `not-committed`, internal-error, "not applied", or an undeclared kind
  - **When**: validate
  - **Then**: the store is refused whole and every warning prints. Rows with reason
    `outside`/`symlink`/`not-regular`, outside citations, outside or dangling-outside
    skill links, and dangling or directory citation symlinks out of the repository
    build no record.
- **TC-7 Exit status (AC7)**: every warning covered plus a violation → violation
  printed, exit 1; no violation → `validate: OK`, exit 0.
- **TC-8 Store text never printed (AC8)**: stale entries with a missing subject, an
  outside subject, or a never-reported subject are counted; one with a computed subject
  and an instruction-shaped item prints kind and subject only; update's `dropping:` line
  likewise.
- **TC-9 Fail open and per-source loss (AC9)** — `t/cwf-manage-phase-baseline.t`
  - `report` stubbed valid, `record_for` faulted only from `$is_covered` → the trap's
    stderr reason, every line printed, "not applied" shown, violations intact; same for
    the naming helper.
  - Reader unverified / Workflow failed / SectionRefs `(checker unavailable)` → that
    source's kinds print in full, no stale entries for them, the others stay covered.
- **TC-10 Existing store (AC10)**: this repository's committed store applies unchanged;
  `t/warning-baseline.t` passes on task-keyed records.
- **TC-11 `_resolve` contract** — `t/validate-section-refs.t`: returns a pair; dies in
  scalar context; a missing target still increments `skipped_count`.
- **TC-12 Review floor and documents (AC12)** — `t/security-review-changeset.t`: a rule
  matching the store, or an approvals store under a non-default base, is dropped as
  `floor` and disclosed; same-named file elsewhere floored; over the cap the diff is
  still in the `.out`; base-path moved in the window. Documents checked by reading
  against AC12's list.
- **TC-13 Owner acceptance (AC11)**: the owner runs `update-phase-baseline` and commits
  the store on the branch; a plain validate then prints no static report line, only
  the summary (and `not-committed` while uncommitted).

### Non-Functional Test Cases
- **Performance (NFR1)**: the f- changeset review confirms no git call is added beyond
  Task 287's one HEAD read of the store.
- **Security (NFR4)**: TC-6, TC-8, TC-12; `cwf-manage validate` free of sha256
  violations after every hashed-file edit.
- **Usability (NFR2)**: TC-4 listing terms match the uncovered lines; TC-13.
- **Maintainability (NFR3)**: `validate` and `update` both take their map from
  `sources(...)` (TC-5 asserts update and validate agree on one fixture).
- **Reliability (NFR5)**: TC-9.

## Test Environment
- Perl core only; fixtures are `File::Temp` git repos built by the existing helpers in
  each test file. No network, no real store written outside a fixture.
- The update command's terminal guard is exercised through the tests' existing pty or
  env seam; agents never run it on this repository.
- Run with `prove -rQ t/` (background at `g-`).

## Validation Criteria
- [ ] TC-1 – TC-12 pass; `prove -rQ t/` green
- [ ] `cwf-manage validate` on this repository: off-set entries still apply; summary per FR4
- [ ] No sha256 violation from this task's edits
- [ ] TC-13 done by the owner on the task branch

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
Path-containment tests should cover the whole escape class up front; see j-.
