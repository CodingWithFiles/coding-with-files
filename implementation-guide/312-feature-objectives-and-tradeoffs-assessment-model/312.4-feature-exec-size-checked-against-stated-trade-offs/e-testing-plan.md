# Exec size checked against stated trade-offs - Testing Plan
**Task**: 312.4 (feature)

## Task Reference
- **Tracker ID**: internal-312.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.4-exec-size-checked-against-stated-trade-offs
- **Template Version**: 2.2
- **Review Anchor**: 6d9d2b841f5849792b9cc5a0ebddfc7e11f3709d

## Goal
Show b- AC1–AC6 hold for the measure mode, `cwf-exec-size`, and the g-/j- slots, as
d- builds them (record in g-, per c- DD1).

## Test Strategy
### Test Levels
- **Integration**: `t/exec-size.t` runs both helpers as subprocesses on fixture repos
  built with `CWFTest::Fixtures` (d- Step 1).
- **Regression**: `t/security-review-changeset.t` and `-adapters.t` unedited and green
  after the refactor (d- Step 2), then the full `prove -rQ t/`.
- **Acceptance**: one live run of `cwf-exec-size --task-num=312.4` in g-, pasted into
  g-'s `### Size against plan`; the 312.1 data point (34bb5104..9a1c183d, 62) re-measured.

### Test Coverage Targets
- Every output line form and every `no comparison` token is produced at least once.
- Both sides of the 1.5 boundary.

## Test Cases
### Functional Test Cases
- **TC-1 (AC1)**: whole-window count.
  - **Given**: a fixture whose f- spans two rounds, with a `.review`-excluded path and
    task markdown in the window.
  - **When**: `security-review-changeset --measure --task-num=<n>`.
  - **Then**: `measured <n> <start40> <end40>`, `<n>` the numstat sum over start..end
    with excluded paths and markdown left out; start is f-'s Review Anchor, end the
    newest commit touching f-'s file.
- **TC-2 (AC1)**: read-only and over-cap.
  - **Given**: a window over `--max-lines`, with untracked files.
  - **When**: `--measure`, twice.
  - **Then**: exit 0 and a `measured` line both times, identical; the round count, live
    index bytes, `git status --porcelain`, `refs/cwf/` and the task scratch directory
    are unchanged.
- **TC-3 (AC1, AC5)**: anchor checks.
  - **Given**: no Review Anchor; f- never committed; an anchor naming a later commit; a
    `-`-leading anchor; end equal to start.
  - **Then**: `measurement failed: anchor missing` for the first two;
    `measurement failed: anchor rejected` for the rest; the `-` value never reaches git.
- **TC-4 (`--measure` usage)**: no `--task-num`, an explicit `--phase-stem`, or
  `--probe` alongside → exit 1 with a usage message.
- **TC-5 (AC2)**: outcomes.
  - **Given**: expected 40 with measured 60 (exactly 1.5×) and 61; expected 0 with
    measured 1.
  - **When**: `cwf-exec-size --task-num=<n>`.
  - **Then**: `within`; `over`; `over`. Each `over` block holds the literal
    `<bought: … | estimate: …>` slot.
- **TC-6 (AC2, AC5)**: d- tokens: `unknown: x` → `d- unknown`; no line → `d- missing`;
  two lines → `d- duplicate`; the template placeholder, `-3`, `07`, `1.5` →
  `d- not an integer`; a line inside a code fence is not counted.
- **TC-7 (AC2)**: f- state: Finished on disk but not committed, and f- never committed
  → `no comparison: f- not closed`.
- **TC-8 (AC2)**: helper error, via a stub `security-review-changeset` in an
  `install_cwf` copy: exits 1; prints junk; prints a valid line then a second line → all
  `measurement failed: helper error`. A stub writing stderr and exiting 0 with a valid
  line → the normal comparison. Stderr text absent from stdout in every case.
- **TC-9 (AC3)**: every case in TC-3 and TC-5 to TC-8 exits 0.
- **TC-10 (security, NFR4)**: a bad `--task-num` and an unknown option exit 1 without
  echoing the value; d-'s `unknown:` reason text appears on no output line.
- **TC-11 (AC4)**: the j- template holds `### Overrides` last under
  `## Variance Analysis`; `retrospective.md`'s `**Overrides**` paragraph links Step 6a
  and copies none of its text. The g- template holds `### Size against plan` after
  `### Non-Functional Tests`. Checked by grep in g-.

### Non-Functional Test Cases
- **NFR1**: time `--measure` on this repo over a window of about 2000 production
  edit-lines (an older task's f-); under 5 s.
- **NFR2**: the printed block is at most four lines.
- **NFR3**: the factor appears once in `testing-execution.md`; the helper cites it.
- **NFR4**: TC-3, TC-6, TC-10; the hash refresh is checked by `cwf-manage validate`.

## Test Environment
### Setup Requirements
- Fixture repos under `tempdir(CLEANUP => 1)`, git isolated with `isolate_git`;
  commits by `commit_all` with fixed dates.
- The real helpers from the working tree; the stub only in an `install_cwf` copy.

### Automation
- `prove -rQ t/` (core Perl `Test::More`), started in the background in g-.

## Validation Criteria
- [ ] TC-1 to TC-11 pass.
- [ ] Existing changeset tests pass unedited.
- [ ] NFR1 under 5 s.
- [ ] `prove -rQ t/` green; `cwf-manage validate` no violation (AC6).

## Decomposition Check
No signal triggered: one test file and the existing suites.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-11 pass; TC-7b was added in f- round 2. NFR1 was measured on a synthetic 2000-line fixture.

## Lessons Learned
Plan an NFR timing fixture up front when no historical window may be reachable.
