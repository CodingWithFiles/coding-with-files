# Hours-based estimation and active-hours measure - Testing Plan
**Task**: 280 (feature)

## Task Reference
- **Task ID**: internal-280
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/280-hours-based-estimation-and-active-hours
- **Template Version**: 2.2
- **Review Anchor**: ff5b2db735ddc3d9a86c4e00f659e266d3919521

## Goal
Verify every acceptance criterion in `b-requirements-plan.md` with repeatable `t/` tests
on fixtures, plus one live sanity run that is recorded as evidence, not asserted.

## Test Strategy
### Test Levels
- **Unit** (`t/active-hours.t`): `CWF::ActiveHours` pure functions on fixture transcripts
  written to a tempdir. The unit case lists are `d-implementation-plan.md` Steps 2–5 and
  are executed as written there; this file maps them to ACs and adds nothing to them
  except where marked **(e-)**.
- **Unit** (`t/checkpoint-anchor.t`): `CWF::TaskState::baseline_get`, beside the
  `anchor_get` tests it is modelled on (TC-11).
- **Integration** (`t/cwf-active-hours.t`): the helper as a subprocess against a fixture
  git repo (`CWFTest::Fixtures::create_git_repo` / `create_task_dir`) and a fixture config
  root via `CLAUDE_CONFIG_DIR` (d- Step 6).
- **Integration** (`t/template-copier-standing-requirements.t`, new subtest **TC-N**):
  creates a feature task from the real pool through `template-copier-v2.1` (existing
  `make_repo`/`create_task`) and checks the new `a-`/`j-` blocks. It goes here because
  this file already copies the real pool through the production copier; `templatecopier.t`
  exercises a module no production script uses (that file's own header). The header
  comment and `plan tests` count are updated.
- **System**: `prove -r t/` and `cwf-manage validate`.
- **Acceptance**: this task's own retrospective uses the measure (AC5) and carries the FR7
  refresh (AC6); checked at j-, not by a test.

### Test Coverage Targets
- Every FR/NFR AC maps to at least one test below; the traceability table is the target.
- Every refusal path in the design (c- "CLI") has an exit-code test.
- Every used key on every used kind (D-E) has a rename, a move and a retype fixture.
- No line-coverage figure: the project has no coverage tooling, and adding one is out of
  scope.
- **Never read live transcripts or `~/.claude`.** Every test sets `CLAUDE_CONFIG_DIR` (or
  passes a projects root) to a tempdir; the helper test also sets `HOME` to a tempdir so a
  fall-through cannot reach the real one (NFR3).

## Test Cases
### Functional Test Cases
- **TC-1 (FR1, FR2 ACs)**: templates carry hours, not days.
  - **Given**: a synthetic repo copying the working `.cwf` tree.
  - **When**: `template-copier-v2.1` creates a `feature` task.
  - **Then**: `a-task-plan.md`'s `## Original Estimate` has the per-phase hours list
    a–j and a `**Total**` line, names the glossary's "active hours", and has no
    `\bdays?\b`; `j-retrospective.md` has `Measured by:`, the
    `| Phase | Estimated (h) | Actual (h) | Variance |` header, `Unattributed` and `Total`
    rows, and no `\bdays?\b` in the Executive Summary or `### Time and Effort`. Run red
    before the template edit, green after (d- Step 7).
- **TC-2 (FR3 AC1)**: hand-computed hours, with and without human-wait gaps.
  - **Given**: fixtures whose turn ends, prompts and gaps have known timestamps (d- Step 4
    list, including a gap of exactly `GAP_CAP` counted active and `GAP_CAP`+1 counted
    wait).
  - **When**: `active_intervals` then `measure`.
  - **Then**: intervals and per-phase seconds equal the hand-computed values.
- **TC-3 (FR3 AC2)**: parallel subagents merge.
  - **Given**: a main file and three subagent files active over overlapping spans.
  - **When**: `measure`.
  - **Then**: the phase total is the merged span, not the sum.
- **TC-4 (FR3 AC3, D-D ordering)**: determinism.
  - **Given**: one fixture; **(e-)** a second copy whose files are written in reverse name
    order, so `readdir` order differs, and entries with equal timestamps.
  - **When**: `measure` on each.
  - **Then**: `is_deeply` on the two reports; the first shape change reported is the same
    file in both.
- **TC-5 (FR4 AC1)**: two tasks interleaved in one file attribute only their own time;
  `280.1` and `2800` branches do not count.
- **TC-6 (FR4 AC2)**: boundary split.
  - **Given**: activity across two checkpoint times; a second fixture with the same
    author time but a later committer time (the amend case).
  - **Then**: both split at the same instant. Timestamps are `%at` epochs and transcript
    `Z` times, so the "mixed offsets" half of the AC is met by construction; **(e-)** a
    `parse_boundaries` input line carrying a boundary is compared with an ISO time of the
    same instant to pin it.
- **TC-7 (FR4 AC3, as realised by design D-B/D-C)**: activity before the first boundary.
  - The requirements AC says "reported as unattributed". Design settled it differently
    and says so (c- D-B "Not counted", D-C "Attribution"): task-branch time before the
    first boundary belongs to that boundary's phase; other-branch time inside the window
    is unattributed; conversation before the branch exists is outside the window and not
    counted. The test pins the design rule, all three parts. Owner decision (2026-09-23): the
  design rule stands; the requirements/design disparity is recorded in j-.
- **TC-8 (FR4 AC4)**: renamed branch (`chore/280-…` → `feature/280-…`) counts as task time;
  a detached-`HEAD` span inside the window is unattributed; the sum of phase seconds plus
  unattributed equals the merged length of all in-window activity (nothing dropped).
- **TC-9 (NFR2 AC)**: last phase with no closing boundary is `open`, ends at last
  activity, and the total is labelled as including an open phase; zero boundaries give
  the first non-terminal phase as open.
- **TC-10 (NFR5 ACs)**: `unmeasured` for a finished phase with no activity (also on an
  empty projects tree and a task with no transcripts); `n/a` for `Skipped` and for phases
  outside the set; rename, move and retype of each used key on each used kind stops with
  `shape change: <key> on <kind> (<file> line <n>)` and **(e-)** the helper prints no
  hours on stdout in that case; kinds that lack `timestamp`/`gitBranch` do not stop; the
  global "no recognised entry kinds" rule and its counter-case (d- Step 3).
- **TC-11 (`baseline_get`)**: present → sha; absent → `(undef, 'absent')`; malformed
  (short, upper-case, `-`-prefixed) → `(undef, 'malformed')`; inside a fence and outside
  `## Task Reference` → ignored; **(e-)** each `%CUT_SHORT` case → the cut-short class in
  list form and a croak in scalar context, as `anchor_get` does (AC5 subtest pattern).
- **TC-12 (helper exits)**: d- Step 6 list — exit 0 report text; exit 1 for each refusal
  (invalid or unknown task; bad `CLAUDE_CONFIG_DIR`; bad or missing `HOME`; missing or
  unopenable projects dir; shape change); non-shape `die` re-thrown; exit 2 on usage;
  absent / malformed / unreachable baseline → pre-filter off, stated, exit 0.
- **TC-13 (boundary parsing)**: d- Step 5 list — phase subjects, the retrospective
  subject with its `— …` suffix, duplicate `(letter, time)` once, unknown stem counted,
  `Task 28:` / `Task 2800:` not matched.
- **TC-14 (FR5, FR6 ACs)**: document checks, by `grep` at g-, recorded in g-: both
  guidance sites name `cwf-active-hours`, point to the glossary entry and state the
  refusal rule (diagnostic in `Measured by:`, Actual `–`, no estimates); the glossary has
  one `## active hours` entry with the rule and undetectable cases; the launch-ledger
  paragraph no longer reads as an unqualified ban; the helper's header and `--help` carry
  the advisory-only limit (the `--help` part is also asserted in TC-12).

### Non-Functional Test Cases
- **Security (NFR4)**:
  - Marker strings in `message.content`, `gitBranch` and a malformed line never appear on
    stdout, stderr or in any `die` text (d- Step 3 unit; Step 6 end to end).
  - Symlinked `<uuid>/`, symlinked `subagents/` pointing outside the tree, and a FIFO
    named `agent-<hex>.jsonl` are not read, and the FIFO does not block (test has an
    `alarm` guard **(e-)**); a file removed between listing and read counts `unreadable`.
  - `cwd_confined`: root, under root, shared-prefix sibling, relative, `.`/`..` segments.
  - Environment: relative, `..`-bearing and empty `CLAUDE_CONFIG_DIR`; relative or
    missing `HOME` (TC-12).
  - No git call carries a bad baseline value (TC-12: the malformed and `-`-prefixed
    cases run with a `git` wrapper first on `PATH` that logs its arguments **(e-)**, and
    the log has no such value).
  - Read-only: **(e-)** the fixture projects tree's file list, sizes and mtimes are
    identical before and after a helper run.
- **Performance (NFR1)**: target only. The live run's wall time at g- is recorded; not
  asserted.
- **Usability (NFR2)**: hours to one decimal place in the report text (TC-12 exit-0
  expectation).
- **Reliability (NFR5)**: TC-10; `malformed`, `cwd_excluded`, `unreadable` and
  `unknown_stems` counts appear on the diagnostics line (TC-12).

### Traceability
| AC | Tests |
|---|---|
| AC1 (FR1, FR2) | TC-1 |
| AC2 (FR3, FR4) | TC-2 – TC-8, TC-13 |
| AC3 (FR5, FR6) | TC-14, TC-12 (`--help`) |
| AC4 (NFR2, NFR4, NFR5) | TC-9, TC-10, NFR4 cases |
| AC5 (own retrospective) | j- |
| AC6 (FR7) | j- |
| AC7 (gates) | System level |

## Test Environment
### Setup Requirements
- Tempdirs only (`File::Temp` with `CLEANUP`); fixture transcripts built from Perl hashes
  and encoded with `JSON::PP` (d- Step 1).
- Fixture git repo with checkpoint commits made under fixed `GIT_AUTHOR_DATE` and
  `GIT_COMMITTER_DATE`, and an a-plan `Baseline Commit` line.
- `CLAUDE_CONFIG_DIR` and `HOME` set in the helper's child environment only.
- Core Perl modules only.

### Automation
- `prove -r t/` (bare; `PERL5OPT` comes from the settings environment). No CI in this
  project; the gate is the local run before each checkpoint commit.
- Step 0 baseline count recorded in f-; the final count must be at least that plus the
  new tests.

## Validation Criteria
- [ ] TC-1 – TC-13 and the NFR4 cases pass under `prove -r t/`
- [ ] TC-14 grep checks recorded in g-
- [ ] Traceability table has no AC without a passing test (AC5/AC6 at j-)
- [ ] `cwf-manage validate` clean (permission drift fixed on sight; any sha256 mismatch
      surfaced, never smoothed)
- [ ] Regression: existing `t/` suite still green
- [ ] Live run of `cwf-active-hours 280` recorded in f- with its wall time; no shape
      change

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every test case passes; see `g-testing-exec.md`.

## Lessons Learned
See `j-retrospective.md` (What Could Be Improved, Key Learnings).
