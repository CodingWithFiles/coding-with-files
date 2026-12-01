# Normalise paths when preserving review reports - Testing Plan
**Task**: 316 (feature)

## Task Reference
- **Tracker ID**: internal-316
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/316-normalise-paths-when-preserving-review-reports
- **Template Version**: 2.2
- **Review Anchor**: 4d6fc086be773f6b1d80fefbb041726bcbad1303

## Goal
Show that b-'s AC1–AC6 hold, using the cases listed in d- § Test Coverage. Each test case
below maps to one AC and names the d- cases that carry it. The cases themselves are not
restated here.

## Test Strategy
### Test Levels
- **Unit** (`t/report-preserve.t`):
  - `normalise_paths` over a synthetic location list, so any username, home or
    near miss can be built;
  - `private_locations` on the real host, with the `$HOME_OF` and `$SCRATCH_BASE`
    seams;
  - `preserve_lens` argument guards.
- **Integration** (`t/review-report-preserve.t`):
  - the helper run as a subprocess against a throwaway repo, as the existing cases do;
  - for the refusal cases that need a seam, a test-written driver runs the helper
    in-process.
- **Regression**:
  - the existing `t/report-preserve.t`, `t/review-report-preserve.t`, `t/active-hours.t`
    and `t/cwf-active-hours.t` pass unchanged, apart from the two import lines;
  - the full `prove -rQ t/`.
- **Acceptance**: AC5 is checked on this task's own f- and g- review rounds, by a grep
  of their preserved reports.

### Test Coverage Targets
- Every location kind (L1–L4) and every replacement form, at each position and
  boundary listed in d-.
- Every refusal path:
  - `location-undetermined` (user database, each `realpath`, an empty or invalid list);
  - `source-diverged` (changed scratch report, raw copy with and without a scratch
    report, Author Response naming a location, stub not intact).
- The pass count equals the Step 1 baseline plus the new tests.

## Test Cases
### Functional Test Cases
- **TC-1 (AC1)**: rewrite of every location and near miss.
  - **Given**: a plan report, a changeset report and a summary line, each holding every
    location kind, both L4 spellings, a dotted username, and the d- near misses.
  - **When**: they are preserved, or rewritten with `normalise_paths`.
  - **Then**:
    - no location literal remains;
    - each is replaced by its D3 form;
    - every near miss is unchanged;
    - the longest-match and tie cases give the d- results;
    - a second pass is a no-op, except for the stated `<scratch>/` case.
- **TC-2 (AC2)**: integrity after the rewrite.
  - **Given**: a preserved, rewritten report.
  - **When**: a flag is recorded, then one byte of the body is edited.
  - **Then**:
    - the flag records;
    - `verdict_detail` equals the raw report's, with no fence or `state:` line created at
      any join;
    - the edited report is refused.
- **TC-3 (AC3)**: both producers agree.
  - **Given**: one scratch report.
  - **When**:
    - it is preserved by `preserve_lens` (the hand-back path), and the helper is re-run;
    - separately, `private_locations` runs under `HOME=/nonexistent` and a different
      `TMPDIR`.
  - **Then**:
    - the re-run is accepted;
    - the location list equals the real-environment one;
    - a changed scratch report is refused `source-diverged`;
    - a raw pre-change copy is refused `source-diverged`, both with its scratch report
      present and with it absent.
- **TC-4 (AC4)**: the docs say what is rewritten.
  - **Given**: the D9 doc edits.
  - **When**: the shipped docs are searched for "verbatim", "byte-exact" and "copied
    without being read".
  - **Then**:
    - every remaining hit is qualified by the rewrite, or is about the agent's context
      and not the bytes;
    - the Not covered list appears in `plan-review.md`, with the straddling round and the
      parity case.
- **TC-5 (AC4a)**: undetermined locations refuse.
  - **Given**: the `$HOME_OF` and `$SCRATCH_BASE` seams.
  - **When**: the home is undef, empty or relative; a `realpath` fails; or the home is
    `/`.
  - **Then**:
    - the first three refuse `location-undetermined`, naming the cause;
    - through the helper, nothing is written and the exit is 3, with the `fail` line, the
      per-lens lines, the block line and the tally;
    - a clean v2.1 round is not refused;
    - a home of `/` warns once and still rewrites L1 and L2.
- **TC-6 (AC5)**: this task's own rounds.
  - **Given**: the f- and g- review rounds, run with the change in the working tree.
  - **When**: their preserved reports are searched for the real L1–L4 literals of this
    host.
  - **Then**:
    - there are no hits in reviewer text;
    - the b- to e- reports are not checked (accepted history).
- **TC-7 (AC6)**: `prove -rQ t/` passes, with the count equal to the baseline plus the
  new tests.

### Non-Functional Test Cases
- **Security**:
  - TC-2's join cases cover forged verdict syntax;
  - TC-3's raw-copy cases and TC-5 cover the fail-open paths;
  - invalid UTF-8 passes through byte-identical;
  - every replacement form passes `record_free_text_ok`.
- **Reliability**:
  - a stub that is not intact refuses that lens without dying, and the other lenses are
    still reported;
  - `preserve_lens` with `[]` or a non-arrayref refuses.
- **Performance**: not tested. There is one regex pass per report, and reports are
  capped in size.

## Test Environment
### Setup Requirements
- A throwaway git repository per case, using the existing fixtures in
  `t/lib/CWFTest/Fixtures.pm`.
- Synthetic location lists for the unit cases. These never use the real home in an
  assertion, apart from TC-3's equality and TC-6.
- The scratch base is `local`-ised to a test directory, as in
  `t/common-read-free-text-file.t`.

### Automation
- `prove -rQ t/`, run in the background at g-.
- `cwf-manage validate` for the four refreshed hashes.

## Validation Criteria
- [ ] TC-1 to TC-7 pass
- [ ] Every refusal path in the coverage targets has a passing case
- [ ] `prove -rQ t/` passes and `cwf-manage validate` is OK
- [ ] TC-6 finds no private location in the f- and g- reports

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
