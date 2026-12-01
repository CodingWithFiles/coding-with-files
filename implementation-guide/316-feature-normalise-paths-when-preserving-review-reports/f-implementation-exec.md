# Normalise paths when preserving review reports - Implementation Execution
**Task**: 316 (feature)

## Task Reference
- **Tracker ID**: internal-316
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/316-normalise-paths-when-preserving-review-reports
- **Template Version**: 2.2
- **Review Anchor**: 4d6fc086be773f6b1d80fefbb041726bcbad1303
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
Steps 1–6 of d-, results below.

## Step Results

### Step 1: Baseline
- **Planned**: record `prove -rQ t/` before any change.
- **Actual**: the run was started in the background, and the Step 2 edits landed while it
  was still running. It then failed on hash mismatches in the install and validate tests,
  so it measured the edits, not the baseline. The baseline used instead is the full run
  at `bca3f0a6`, this branch's head before any code change: 183 files, 3832 tests, PASS.
- **Deviations**: baseline taken from the preceding commit's run.

### Step 2: Move the encoder
- **Actual**: `encode_project_dir` moved unchanged to `CWF::Common`, beside
  `scratch_parent`, and exported. `ActiveHours.pm` imports it, and so do
  `t/active-hours.t` and `t/cwf-active-hours.t`. Both test files pass unchanged (32 tests).

### Step 3: The rewrite
- **Actual**: `CWF::ReportPreserve` gains `private_locations($root)`,
  `normalise_paths($octets, $locs)` and `our $HOME_OF`, and exports both functions.
  `preserve_lens` takes an optional `$locs`: a supplied value must be a non-empty arrayref,
  and otherwise the locations are resolved from `$run->{root}`. The body is rewritten
  before `compose_header`, so the body bound covers the rewritten bytes. A home of `/`
  warns once and omits L3 and L4. The hook needs no change: its `__WARN__` handler already
  carries the warning, and its failure path already announces any cause.
- `t/report-preserve.t`: 10 new subtests. They cover:
  - every location kind and position, and the near misses;
  - the `/root` home, the repo-at-home tie, and idempotence with the stated `<scratch>/`
    exception;
  - invalid UTF-8, an unchanged verdict, and the forms passing `record_free_text_ok`;
  - `private_locations` on this host, unchanged under a different `HOME` and `TMPDIR`;
  - its refusals: no user-database entry, a relative home, and a failing home or scratch
    `realpath`;
  - symlink spellings, and a home of `/`;
  - the `preserve_lens` guard on a supplied `$locs`.

### Step 4: The helper
- **Actual**: `review-report-preserve` resolves the locations once, after the lens states
  and before the summary read, and only when a lens is `findings`/`error` or a block is due.
  - **On a refusal**: it emits the `fail` line, a per-lens `refused (location-undetermined)`
    line and `block: refused (location-undetermined)`, then prints the tally with the key
    and exits 3, writing nothing.
  - **Summary and compare**: the summary read and the divergence compare use the rewritten
    scratch body.
  - **Preserved-copy branch**: it now refuses `source-diverged` when the region after the
    stub (`body_bound`) would still change under the rewrite, or when the stub is not
    intact. The helper keeps running, so the other lenses still report.
  - **Docs in the file**: the POD gains `location-undetermined` and the extended
    `source-diverged`, and the OUTPUT line becomes `block: refused (<cause>)`. The header
    comment and the lines-290 comment are updated.
- `t/review-report-preserve.t`: 5 new subtests (v2.1). They cover:
  - every location removed, the round's body bound matching the copy, and an Author
    Response line reading against it;
  - a re-run being accepted, and a one-byte edit being refused;
  - a changed scratch report;
  - a raw copy, with and without a scratch report;
  - an Author Response naming a location;
  - an edited stub, with the other lens still reported;
  - undetermined locations: not refused when every lens is clean on v2.1, and refused
    with the key in the tally and nothing written when there is something to preserve.
- `t/v22-rounds.t`: 2 new subtests (v2.2). One checks the `Summary:` line is rewritten and
  a summary near the 500-octet cap is still recorded. The other checks that undetermined
  locations refuse a clean round whose block is due. `one_round` gains a `runner` option
  for the driver.
- **Deviations**:
  - **The one-byte edit**: a one-byte body edit is refused `destination-exists`, not
    `source-diverged`. The edited copy no longer verifies as this round's, so the scratch
    body is written again and meets it; this was already the behaviour.
  - **Where the v2.2 cases live**: they are in `t/v22-rounds.t`, which already has the
    v2.2 round fixture, rather than in `t/review-report-preserve.t`.
  - **The driver**: it takes the helper path as its first argument.

### Step 5: Docs and hashes
- **Actual**:
  - `.cwf/docs/glossary.md` § "preserved report" states the rewrite (a table of the four
    forms), the main-checkout-relative form and the Not covered list, and calls the copy
    "byte-exact after path normalisation".
  - `.cwf/docs/skills/plan-review.md` replaces the "accepted — verbatim preservation"
    paragraph with the rewrite, the Not covered list (with the symlinked root), and the
    parity and straddling-round cases. "Copied without being read" is kept.
  - Hashes refreshed in this diff for six files: `Common.pm`, `ActiveHours.pm`,
    `ReportPreserve.pm`, `review-report-preserve`, `glossary.md` and `plan-review.md`.
    `cwf-manage validate`: OK.
- **Deviations**: six hashes, not four. Both docs are registered too.

### Step 6: Full suite
- **Actual**: `prove -rQ t/` PASS, 183 files, 3849 tests: the baseline 3832 plus the 17
  new subtests.

### Review round 1 fixes
Every finding was applied; each one's response is in its report's Author Response. These
fixes change the plan in four places:
- **`normalise_paths` reaches a fixed point.** It repeats until the text stops changing,
  capped at 8 passes. A location glued to the scratch parent (`L1/home/<user>`) is
  therefore rewritten in one call, and c-'s stated `<scratch>/` idempotence exception no
  longer exists.
- **`normalise_paths` orders its own list.** The list is sorted inside the function, and a
  missing or empty list croaks instead of passing the text through unchanged.
- **A new cause, `copy-not-normalised`.** The three author-fixable refusals use it instead
  of `source-diverged`: a raw copy, an Author Response naming a path, and an edited stub.
  `source-diverged` keeps its provenance meaning. `security-review.md` documents the new
  cause and `location-undetermined`, and its hash is refreshed.
- **`plan-review.md` links to the glossary** for the forms and the Not covered list,
  instead of repeating them.

### Review round 2 fixes
Every finding was applied:
- **Glued locations match in one pass.** A location written straight after the previous
  match is now matched in the same pass, using `\G` as an alternative left boundary, so a
  chain of any length settles in one pass. Three reviewers had found that a run of nine
  glued scratch parents outlasted the 8-pass cap and came back raw.
- **Reaching the cap fails closed.** The fixed-point loop stays as a check. If the cap is
  reached, `normalise_paths` croaks and `preserve_lens` refuses `location-undetermined`.
- **`private_locations` returns a plain fixed-order list.** Ordering and dedupe live only
  in `normalise_paths`.
- **The croak tests assert the message.**
- **`plan-review.md` links** to `security-review.md` for what each refusal means.

### Review round 3 fixes (round limit; g- reviews them)
The security reviewer found nothing. Four lenses agreed that a rewrite which does not
settle is a defect, not a host condition:
- **`preserve_lens` no longer catches it.** The `location-undetermined` mapping and its
  location-strip regex are gone.
- **The cap raises a plain `die`** that names itself a defect.
- **Every call site behaves the same way.** The die propagates, nothing is written for
  the failing lens, and the hook reports it as `internal-error`.
- **robustness-1 was declined.** It asked for a refusal at each of the helper's call
  sites, the opposite of what the other three lenses asked for.

### Redaction (owner request during the plan review)
Two commits before exec, at the owner's request ("fix anything in this task that doesn't
break anything"):
- `bc123f86` replaced the developer's paths and one private name in committed phase files,
  evidence and shipped docs.
- `bca3f0a6` replaced private project names and a personal address.

Each was checked with: every task's status output byte-identical before and after,
`cwf-manage validate`, `backlog-manager validate`, and `prove -rQ t/`. Lines that a path or
branch name depends on were left, as were the preserved reports. Git history was not
rewritten (the owner's decision).

## Blockers Encountered
None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (AC5 is checked on this task's own
  f-/g- rounds)
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred without user approval
- [x] If work deferred: none

## Review: implementation-exec

Run key: `487f8c8b779a-1796080064`

### Security Review

**State**: no findings

Summary: the path rewrite now matches back-to-back private paths in one pass and refuses rather than writes if it ever fails to settle, so the earlier raw-path leak is closed; every caller fails closed

### Best-Practice Review

**State**: findings

Summary: a path rewrite that fails to settle is refused under the location-could-not-be-determined cause, whose documented fix and whole-run-before-any-write promise are both wrong for it; the internal-defect error uses croak, which forces a hand-rolled location strip a plain die with newline avoids

Report: `implementation-guide/316-feature-normalise-paths-when-preserving-review-reports/changeset-reviews/implementation-exec/487f8c8b779a-1796080064/best-practice.md`

### Improvements Review

**State**: findings

Summary: the new catch-and-refuse wrapper around the path rewrite in the per-lens writer duplicates the hand-back hook's existing catch, adds a third copy of the Perl error-location strip, and gives the location-undetermined cause an undocumented defect meaning; letting the croak propagate already writes nothing

Report: `implementation-guide/316-feature-normalise-paths-when-preserving-review-reports/changeset-reviews/implementation-exec/487f8c8b779a-1796080064/improvements.md`

### Robustness Review

**State**: findings

Summary: glued paths now settle in one pass and the preserve function refuses on an unsettled rewrite, but the preserve helper's three other rewrite calls let the croak die uncaught, skipping its refusal output and the wrote/not-written report

Report: `implementation-guide/316-feature-normalise-paths-when-preserving-review-reports/changeset-reviews/implementation-exec/487f8c8b779a-1796080064/robustness.md`

### Misalignment Review

**State**: findings

Summary: a path rewrite that fails to settle is a code defect, but the preserve step reports it as location-undetermined, whose shipped guidance says a host location was missing and to fix it and re-run; the project's token for a defect is internal-error

Report: `implementation-guide/316-feature-normalise-paths-when-preserving-review-reports/changeset-reviews/implementation-exec/487f8c8b779a-1796080064/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
- Path normalisation is in the one writer, `preserve_lens`, so both producers write the same
  bytes; the helper's summary and divergence compare use the same rewrite.
- New tests: 17 subtests across `t/report-preserve.t`, `t/review-report-preserve.t` and
  `t/v22-rounds.t`.

## Lessons Learned
*To be captured during retrospective*

## Review: Owner Choice (Waived)

**State**: waived

owner waived at the round limit: the post-round fix (preserve_lens drops its eval; the cap dies plainly) is small, tested and validated; g- review covers it

```text
round 487f8c8b779a-1796080064 digest-of-round f7b3955185f8
digest 583fe0f57060
```
