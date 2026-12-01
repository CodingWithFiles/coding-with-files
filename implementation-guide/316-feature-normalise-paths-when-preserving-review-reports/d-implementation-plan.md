# Normalise paths when preserving review reports - Implementation Plan
**Task**: 316 (feature)

## Task Reference
- **Tracker ID**: internal-316
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/316-normalise-paths-when-preserving-review-reports
- **Template Version**: 2.2
- **Review Anchor**: f605cd99775e8ff34f906579905f3c733ef9ef83
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement c-'s D1–D9: a path rewrite inside `CWF::ReportPreserve`, used by both producers
and by the helper's summary read and divergence compare, with tests and docs.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends a little Efficient (two small functions and three call-site
  edits on the preserve path); buys Useful (no private location is committed) and keeps
  Correct (the body bound is still taken over the bytes written).
- **Expected size**: 120
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Common.pm`:
  - Receives `encode_project_dir`, unchanged, beside `scratch_parent`, with its comment
    contrasting the two encodings.
  - Adds it to `@EXPORT_OK`.
- `.cwf/lib/CWF/ActiveHours.pm`:
  - Drops `encode_project_dir` and its `@EXPORT_OK` entry.
  - Imports it from `CWF::Common` for its line-374 use.
- `.cwf/lib/CWF/ReportPreserve.pm`:
  - Adds `private_locations($root)` and `normalise_paths($octets, $locs)`, and exports
    both.
  - `preserve_lens($run, $lens, $state, $body, $locs?)` rewrites the body before
    `compose_header`. It resolves the locations from `$run->{root}` when `$locs` is
    absent, and returns `(undef, 'location-undetermined', $detail)` on a refusal.
  - The comments that call the copy byte-exact say "byte-exact after path
    normalisation".
- `.cwf/scripts/command-helpers/review-report-preserve`:
  - Resolves `private_locations($run->{root})` once. This happens after the per-lens
    states are known (around line 231) and before the summary read (line 244), from the
    same root the hook uses. It resolves only when there is something to rewrite: some
    lens is `findings` or `error`, or a block is due. A clean v2.1 round is not stopped
    by a host fault it cannot leak through. On a refusal it does the following, writing
    nothing:
    - emits `fail('location-undetermined', $detail)`, with c- D6's actionable detail;
    - prints `<lens>: refused (location-undetermined)` for each lens whose state is
      `findings` or `error`;
    - prints `block: refused (location-undetermined)` when a block is due, in the
      existing `block-unwritable` form;
    - prints the tally naming `$key`;
    - exits 3.

    A host fault `preserved_run_dir` reports itself, such as a missing scratch parent,
    keeps its own cause.
  - The summary read (line 244) passes the rewritten body to `verdict_summary`.
  - The divergence compare (lines 301–307) compares the copy's tail with the rewritten
    scratch body.
  - The preserved-copy branch also refuses `source-diverged` when it would stage a copy
    whose body is not already rewritten (`normalise_paths(body) ne body`), whether or
    not a current scratch report exists. "Body" is the region after the header stub:
    the last `body_bound($copy)->[0]` octets, using `body_bound`, which the helper
    already imports (line 60), so no third header parser is written. That region also
    holds any Author Response the author has written, so a re-run after an Author
    Response that names a private location fails closed. This is stated in the D9 docs:
    author text is the author's to keep free of paths (b- Not covered), and the fix is
    to remove the path from the Author Response.

    If `body_bound($copy)` is undef because the stub has been hand-edited, that lens
    is refused `source-diverged` with the detail "Author Response stub not intact".
    The helper does not die, so the rest of the run still reports. The comment at
    lines 290–292, which says a hand-written Author Response "cannot trip it", is
    updated to say what can now trip it. A pre-change copy is therefore never staged
    raw, even when its scratch report has been reaped. The one false refusal is a copy
    hitting c-'s stated `<scratch>/` idempotence exception, which needs a scratch
    directory holding a `home/<user>` subpath. That refusal fails closed, and the
    recovery is a new round.
  - The `preserve_lens` call (line 338) passes the list.
  - The POD gains `location-undetermined` in the cause vocabulary.
  - The header comment (line 26) is updated.

### Supporting Changes
- `t/active-hours.t:23`, `t/cwf-active-hours.t:24`: import `encode_project_dir` from
  `CWF::Common`.
- `t/report-preserve.t`: the unit cases below.
- `t/review-report-preserve.t`: the helper cases below.
- `.cwf/security/script-hashes.json`: refreshed for `Common.pm`, `ActiveHours.pm`,
  `ReportPreserve.pm` and `review-report-preserve`.
- `.cwf/docs/glossary.md` § "preserved report" (lines 322, 337):
  - say what is rewritten, to what, and what is not covered;
  - "relative to the main checkout root".
- `.cwf/docs/skills/plan-review.md` § "Preserving the reports" (lines 793–812):
  - replace "accepted — verbatim preservation is the integrity property" with the
    rewrite;
  - add the Not covered list from b-, plus L2's logical symlinked spelling (c- D2);
  - add the parity case (c- D2) and the straddling round (c- D7);
  - keep "the report is copied without being read": it is about the agent's context,
    and still true.
- `BACKLOG.md`, at j-:
  - retire "Normalise absolute paths when preserving a review report" under 316;
  - its "larger half" (inspecting quoted content) gets a new entry so it is not lost.

## Implementation Steps
### Step 1: Baseline
- [ ] Run `prove -rQ t/` on the branch and record the pass count before any change.

### Step 2: Move the encoder
- [ ] Move `encode_project_dir` to `CWF::Common`. Update the importers at
  `ActiveHours.pm:374`, `t/active-hours.t:23` and `t/cwf-active-hours.t:24`.
- [ ] `prove t/active-hours.t t/cwf-active-hours.t` passes unchanged.

### Step 3: The rewrite (test first)
- [ ] Add the unit tests in Test Coverage to `t/report-preserve.t`. They call
  `normalise_paths` with a synthetic location list, so any username is testable.
- [ ] Implement `normalise_paths`:
  - build one alternation of `quotemeta`'d literals, longest first, ties broken by kind
    (repo, scratch, home, dashed-home);
  - use zero-width lookaround boundaries per c- D4;
  - replace each match from a per-kind table per c- D3, with a trailing `/` deciding
    between the two forms;
  - use byte strings only.
- [ ] Implement `private_locations($root)`:
  - L1 is `scratch_parent($root)` and L2 is `$root`;
  - L3 is `(getpwuid($>))[7]`;
  - add the `realpath` spellings of L1 and L3;
  - L4 is `s{/}{-}gr` and `encode_project_dir` of both L3 spellings, de-duplicated;
  - refuse per c- D6;
  - for a home of `/`, warn once and omit L3 and L4;
  - the user-database lookup goes through one package code ref,
    `our $HOME_OF = sub { (getpwuid($>))[7] }`, so a test can `local`-ise it and
    nothing else assigns it;
  - `Cwd::realpath` is called directly. Its failure cases are reached through existing
    seams: `local $CWF::Common::SCRATCH_BASE` set to a missing directory gives an L1
    whose parent is missing, and `$HOME_OF` returning a path under a missing parent does
    the same for L3. `realpath` of a missing last component under an existing parent
    returns the path, so the missing parent is what makes it fail.
- [ ] `preserve_lens` accepts a supplied `$locs` only as a non-empty arrayref. Anything
  else returns `(undef, 'location-undetermined', 'empty location list')`, so the
  optional argument cannot skip the rewrite.
- [ ] Wire `preserve_lens` per Primary Changes.

### Step 4: The helper
- [ ] Add the helper tests in Test Coverage to `t/review-report-preserve.t`.
- [ ] Make the helper changes in Primary Changes.

### Step 5: Docs and hashes
- [ ] Make the doc edits in Supporting Changes.
- [ ] Refresh the four hashes in the same commit (`hash-updates.md`).
- [ ] Run `cwf-manage validate`.

### Step 6: Full suite
- [ ] `prove -rQ t/` passes, with the count equal to the baseline plus the new tests.

## Code Changes
Shape only. The rules are in c- D3/D4 and are not restated as code here.

```perl
# CWF::ReportPreserve
sub preserve_lens {
    my ($run, $lens, $state, $body, $locs) = @_;
    if (defined $locs) {
        return (undef, 'location-undetermined', 'empty location list')
            unless ref $locs eq 'ARRAY' && @$locs;
    } else {
        (my $why, my $detail);
        ($locs, $why, $detail) = private_locations($run->{root});
        return (undef, $why, $detail) unless $locs;
    }
    $body = normalise_paths($body, $locs);
    # … compose_header and _write_in_run unchanged …
}
```

## Test Coverage
Unit (`t/report-preserve.t`, `normalise_paths` with synthetic locations):
- each location kind:
  - L1, L2 (with `/` and bare), L3, and L4 in both spellings;
  - positions: line start, mid-sentence, backticks, code block, `file://`;
  - followed by `.`, `)` or the end of input;
- the near misses:
  - `/var/home/<u>`, `https://host/home/<u>`;
  - `/home/<u>.old`, `/home/<u>-old`, `/home/<u>_old`;
  - `-home-<u>x`, `-home-<u>_x`;
  - with a `/root` home, `non-root` and `sort -u`;
- the stated L4 over-match (`-home-<u>-more`);
- a dotted username (`jo.smith`) in both L4 spellings;
- longest match: L2 inside L3, and L4 inside L1;
- the tie when L2 equals L3, which gives the repo form;
- idempotence on every case, except the stated `<scratch>/` case, which is asserted as
  the exception;
- invalid UTF-8 passes through byte-identical;
- no rewrite can create a verdict fence or a `state:` line:
  - fixtures put each form at a join;
  - `verdict_detail` of the rewrite equals that of the raw report;
- every form passes `record_free_text_ok`.

Unit (`private_locations`):
- with the real host, under `HOME=/nonexistent` and a different `TMPDIR`, the result
  equals the result under the real environment;
- each of these refuses `location-undetermined`:
  - a failing user-database lookup (`$HOME_OF` returning undef);
  - a failing L3 `realpath` (`$HOME_OF` returning a path under a missing parent);
  - a failing L1 `realpath` (`local $CWF::Common::SCRATCH_BASE` set to a missing
    directory);
- a symlinked base adds the resolved spelling, as `t/common-read-free-text-file.t:107`
  already builds one;
- a home of `/` warns and omits L3 and L4.

Integration (`t/review-report-preserve.t`):
- a report naming each location is preserved without them, and its body bound verifies;
- a flag records on it;
- a one-byte body edit is refused;
- the `Summary:` line in the block is rewritten;
- a summary near 500 octets is still recorded, or refused by the existing rule;
- a hand-back copy written by `preserve_lens`, then a re-run of the helper: the re-run
  is accepted;
- a changed scratch report is refused `source-diverged`;
- a raw (pre-change) hand-back copy is refused `source-diverged` (c- D7) in two cases:
  with a current scratch report, and with the scratch report absent;
- `preserve_lens` with `$locs = []` or a non-arrayref is refused
  `location-undetermined`;
- a rewritten copy whose Author Response names a location, with the scratch report
  absent, is refused `source-diverged` (the stated fail-closed case);
- a preserved `findings` copy whose stub line has been edited is refused
  `source-diverged` with exit 3, and the other lenses are still reported;
- with locations undetermined and every lens clean:
  - on v2.2 (block due), the run is refused, with the `fail` line and the block
    refusal;
  - on v2.1, the run is not refused;
- with locations undetermined:
  - each `findings` or `error` lens is refused `location-undetermined`;
  - nothing is written;
  - the tally names the key, and the exit is 3.

  The helper runs in a subprocess, so this case uses a small driver script written by
  the test. The driver loads the modules, `local`-ises `$CWF::ReportPreserve::HOME_OF`
  to return undef, and runs the helper in-process with `do`, propagating its exit
  status.

## Validation Criteria
- Every b- AC is met, through e-'s cases.
- `prove -rQ t/` and `cwf-manage validate` pass.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Review: implementation

Run key: `1423ec04c31c-1796046941`

### Improvements Review

**State**: no findings

Summary: path-rewrite implementation plan stays minimal: the raw-copy check reuses the existing body-bound helper, and the new condition on resolving locations reuses two tests the helper already makes, sparing a clean round that writes nothing

### Misalignment Review

**State**: findings

Summary: the check that refuses a raw hand-back copy measures the body from the file itself, where the round record's existing body bound would exclude author text and avoid the accepted false refusal; the helper comment saying author text cannot trip the compare goes stale

Report: `implementation-guide/316-feature-normalise-paths-when-preserving-review-reports/plan-reviews/implementation/1423ec04c31c-1796046941/misalignment.md`

### Robustness Review

**State**: findings

Summary: the new check that refuses a raw hand-back copy reads the copy's body bound without handling its absent case, so a copy whose Author Response heading was hand-edited crashes the preserve helper mid-run instead of refusing cleanly with a cause and exit 3

Report: `implementation-guide/316-feature-normalise-paths-when-preserving-review-reports/plan-reviews/implementation/1423ec04c31c-1796046941/robustness.md`

### Security Review

**State**: no findings

Summary: the round's new gating of the location check skips it only when nothing derived from report bytes is written, and checking the whole body including the author response refuses rather than leaks; every path still fails closed before any write

### Best-Practice Review

**State**: no findings

Summary: the path-rewrite plan now defines the region the raw-copy check reads by reusing the existing body-bound helper, fails closed with a stated fix on author text naming a path, and refuses a location failure with an actionable cause line, all in line with the Perl sources

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
