# Baseline all validate deviation types - Implementation Execution
**Task**: 307 (feature)

## Task Reference
- **Tracker ID**: internal-307
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/307-baseline-all-validate-deviation-types
- **Template Version**: 2.2
- **Review Anchor**: 1b4603766b26f11d68914909086e7d445f45fbd2
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–8 of `d-implementation-plan.md`; results below. Every hashed file touched has
its `sha256` refreshed in `script-hashes.json`; `cwf-manage validate` is OK.

## Step Results

### Step 1: Generic record layer (D2)
- **Actual**: `WarningBaseline` takes `{ subject, item }` declarations; a record carries
  `task` or `file`; `key` holds both subject slots; `parse` refuses the other subject
  key as `unknown key`; `compute` sorts by subject. `subject()` is exported (used by
  `PhaseBaseline` and `cwf-manage`). Caller contract reworded.
- **Deviations**: none.

### Step 2: Validator item lists (D4)
- **Actual**: Workflow keeps `unrecorded_tasks`, `malformed_type_header_tasks`,
  `unmigrated_tasks`, `pool_read`, `undetected_format_tasks`; the counts are list sizes.
  SectionRefs keeps `unresolved_citations` (`absent`/`outside`), `unscanned_detail`
  and `scanned_files`; `_resolve` returns a pair and dies in scalar context; a symlink
  candidate is containment-checked before `-f`; skill links get `outside` or
  `skill-link`.
- **Deviations**: a symlink candidate is `outside` unless it resolves to an existing
  path inside the repository, so a dangling link is `outside` wherever it points
  (simpler than resolving "as it would point"; errs towards printing).

### Step 3: Kinds, records, report, completeness (D3, D5, D7)
- **Actual**: `%KINDS` holds all 15 kinds with `subject`, `item` and `source`.
  `record_for` is the one record builder; `rows_of`, `records(\%sources)`,
  `sources(...)`, `source_gaps`, `report(sources => …)`. One gap structure (`_gaps`)
  is read per entry by `_complete` and rendered by `source_gaps`. Stale entries are
  `{ kind, subject }`; a retired kind's entries are stale and counted, never named.
- **Deviations**:
  - `sources` also takes `git_root`, `config_violations` and
    `section_refs_violations`, so the parse / `(checker unavailable)` tests live in
    one place.
  - `record_for` returns undef when the subject or item fails its print clamp, so an
    unprintable item can never be covered and always prints.
  - `%KINDS` is a package variable so a test can mark a kind retired with `local`
    (no kind is retired yet).

### Step 4: Validate wiring and output (D5, D6)
- **Actual**: `--verbose-baseline`; Config and SectionRefs hoisted; the source map
  comes from `sources(...)`; `$is_covered` is trapped and goes through `record_for`;
  every line filters its own items; count-only lines name uncovered items once one is
  covered; `_baseline_listing`; all baseline lines under `validate: BASELINE - `,
  printed last; `_cov_key` deleted.
- **Deviations**: the "not applied" line is printed last with the other baseline
  lines, because a lookup fault can happen in any line above it.
  `t/cwf-manage-validator-containment.t` TC-B8 asserted Task 295's "Workflow failed,
  so no baseline"; D5 replaces that rule, so it now asserts per-source loss.

### Step 5: Update command (D8)
- **Actual**: `_reader_gate` extracted; validate and the update command both use it.
  `update` runs Workflow, Config, SectionRefs (if allowed) and history, takes the map
  from `sources(...)` and dies with the first `source_gaps` reason.
- **Deviations**: the update's `dropping: N entries naming no task (withheld)` wording
  is unchanged.

### Step 6: Review floor (D9)
- **Actual**: `security-review-changeset` floors any path whose last component is
  `PhaseBaseline::store_file()` or `PhaseSetHistory::approvals_file()`.
- **Deviations**: none after round 1 (a cap-rule and a moved-base-path case were
  added then).

### Step 7: Documents (D10)
- **Actual**: glossary ("phase baseline", "phase-set approval"), `hash-updates.md`
  § "What NOT to build", `security-review.md` floor section, `cwf-manage` help and
  approvals comment.
- **Deviations**: `COMMANDS.md`'s `validate` row was updated too (not in the plan).

### Step 8: Whole-suite and repository check
- **Actual**: `prove -rQ t/`: 175 files, 3652 tests; the two failures it found
  (TC-B8 above; a raw `open` in two new test cases) are fixed and re-run green. The
  full run is repeated at g-. `cwf-manage validate` on this
  repository: the five off-set entries still apply; the approved-difference line
  still prints in full; the summary reads per FR4.
- **Deviations**: the steps were not committed one per step; they land in this
  phase's checkpoint commit. Each step's tests were run green before the next.
- **Owner step (AC11)**: at g-, the owner runs `cwf-manage update-phase-baseline` in a
  terminal on this branch and commits the store.

### Tests added
- `t/warning-baseline.t`: file subjects, wrong-subject refusals, key separation.
- `t/validate-workflow.t`: the task lists, `pool_read`, `undetected_format_tasks`.
- `t/validate-section-refs.t`: TC-11 `_resolve` contract; `absent`/`outside`
  (link out, dangling, to a directory); every unscanned reason.
- `t/phase-baseline.t`: one record per kind and none for never-declared rows;
  `source_gaps`; per-task unmigrated completeness; retired kinds; update refusals.
- `t/cwf-manage-phase-baseline.t`: summary, the four flags, count-only naming,
  approvals, the trapped lookup, per-source loss (Workflow, SectionRefs, reader),
  CONFIG.
- `t/security-review-changeset.t`: the name floor (three cases).
- Round-1 fixes added: the naming-helper fault, a part-way lookup fault, a `../`
  escape and an outward directory link, a cap rule and a moved base path.

### Round 1 fixes (run key `11a1f45a2a26-1794661434`)
- `record_for` is now the one adapter from each validator's own row; cwf-manage
  passes rows unchanged (the `$rel` and `;both` copies are gone). The config path
  comes from the new `CWF::Validate::Config::config_rel()` (named so in round 2).
- `%KINDS` is lexical again; tests retire a kind through `%TEST_RETIRED`, which can
  only remove coverage. The floor uses the new `PhaseSetHistory::approvals_file()`
  and `basename`.
- `rows_of` dies on an unknown kind; both new traps pass a broken tree on.
- A lookup fault is "applied only in part" (later lookups uncovered); a naming
  fault claims nothing about coverage.
- The update's refusal names the reader gate's reason; an unreadable approvals file
  is a gap for `approved`.
- A missing citation target whose deepest existing ancestor is outside the
  repository is `outside`.
- improvements-6 (remove the unused count accessors) is in the backlog as "Remove
  the validators' unused count accessors".

### Round 2 fixes (run key `ae341d65c9ee-1794662624`)
- Citation escapes: the ancestor walk became `_escape`, a component walk that
  applies `..` lexically (so through a missing directory too) and checks each
  existing component for an uncontained or dangling link. A link escape on any
  candidate is `outside`; a lexical one when every missing candidate escapes.
- `config_path()` renamed `config_rel()` (not `CWF::Versioning::config_path`, which
  is absolute); `$APPROVALS_FILE` is `my`; `sources` lost its unused `git_root`;
  the broken-tree rethrow lives in the one stderr closure.
- Tests: the unreadable-approvals and reader-reason paths end to end; both ends of
  a moved store floored.
- The moved-store test now moves the baseline past the store's first commit, so
  the old end exists at the anchor and its rule really matches.

### Round 3 fixes (run key `7e9081d12ef6-1794663690`)
- `_escape` distrusts any `..` after a symlink component (the kernel applies it
  to the link's target): such a missing citation is `outside`. Test: an in-repo
  link to a shallower directory, then `..` out. `_resolve`'s header says so.
- `$pb_stderr` renamed `$pb_rethrow_or_warn`; `t/phase-baseline.t` keeps its
  store entries in one list.
- The owner chose a re-review of these post-round fixes (round 4).

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [ ] All success criteria from a-task-plan.md met (AC11 is the owner's, at g-)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `c5a0d81fee94-1794664985`

### Best-Practice Review

**State**: findings

Summary: the prior closure-naming point is fixed; the new rule that distrusts any .. after a symlink in a missing citation is tested only on a path that really escapes, so its deliberate outside verdict for in-repository paths is unpinned

Report: `implementation-guide/307-feature-baseline-all-validate-deviation-types/changeset-reviews/implementation-exec/c5a0d81fee94-1794664985/best-practice.md`

### Improvements Review

**State**: no findings

Summary: round-3 duplicate store literal is now one shared list; the escape-walk fix adds three lines reusing the existing link-containment helper, the closure change is a pure rename, and the new test reuses the existing symlink fixture

### Misalignment Review

**State**: no findings

Summary: last round's stale resolver header is fixed; the escape-walk change, the closure rename and the test refactor all reuse existing helpers, fixtures and naming, and both hash-recorded files have refreshed entries

### Robustness Review

**State**: no findings

Summary: the citation walk now treats any parent-directory step after a symlink as leaving the repository, which closes last round's gap; the only cost is that a rare missing in-repo citation of that shape cannot be baselined; the closure rename and test-list refactor change no behaviour

### Security Review

**State**: no findings

Summary: the citation escape walk now treats any `..` after a symlink component as leaving the repository, so a missing target that climbs out through a contained link to a shallower directory is classed outside and cannot be baselined; the closure rename and hash updates are consistent

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Every in-scope deviation type can be baselined. A plain run prints one BASELINE
summary line, and `--verbose-baseline` lists each covered item.

## Lessons Learned
A `..` after a symlink is applied to the link's target, so a lexical walk cannot judge
it; the escape check took three rounds to cover the class. See j-.

## Review: Owner Choice (Re-review)

**State**: re-review

post-round fixes touch SectionRefs escape detection (security-1) and cwf-manage

```text
round 7e9081d12ef6-1794663690 digest-of-round 4e9083af21e8
digest e293035d45b0
```
