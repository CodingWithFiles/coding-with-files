# Stop review-block writes double-encoding wf files - Testing Plan
**Task**: 303.1.1 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.1-stop-review-block-writes-double-encoding-wf-files
- **Template Version**: 2.2
- **Review Anchor**: f74a8b049c118d0ee77bfdde40854cd3f3621130

## Goal
Prove b- AC1–AC5: the review-block write keeps the phase file's bytes, transcribes a
summary encoded once, refuses what FR3–FR5 refuse, and leaves 303's trees clean.

## Test Strategy
### Test Levels
- **Unit**: direct `review_block_set` calls on temp phase files (TC-4, TC-6).
- **Integration**: full v2.2 rounds through `security-review-changeset` and
  `review-report-preserve` in a temp git repo, via `one_round` in `t/v22-rounds.t`
  (TC-1–TC-3, TC-5, TC-7).
- **Acceptance**: the grep, `validate` and `git diff` checks over the real 303 tree
  (TC-8), and the full suite (TC-9).

### Test Coverage Targets
- Every changed branch: the strict read (valid, empty, invalid UTF-8, symlink), the report
  decode (valid, invalid), and the summary gate (clean, each FR4 class).
- **Regression**: `prove -rQ t/` green, including every existing `v22-rounds.t` round.

## Test Cases
### Functional Test Cases
- **TC-1 (AC1, FR1, FR2)**: non-ASCII text survives a round
  - **Given**: a v2.2 phase file whose body holds `—`, `–`, `§` and `→`; a security report
    whose `summary:` holds `—`; baseline bytes read in `before_preserve`
  - **When**: the round runs
  - **Then**: the bytes outside the `## Review:` block equal the baseline; the `Summary:`
    line is the summary's UTF-8 bytes (`E2 80 94` once, never `C3 A2 C2 80 C2 94`). Run
    first on the unfixed code: it fails.
- **TC-2 (FR1)**: line ends
  - **Given**: (a) the TC-1 file with CRLF line ends; (b) a file with no `## Status`
    section and no final newline (direct `review_block_set` calls)
  - **When**: the block is written
  - **Then**: (a) CRLF become LF and nothing else outside the block changes; (b) one
    newline is added before the appended block and nothing else changes.
- **TC-3 (AC2, FR3, FR4)**: one five-lens round with bad reports
  - **Given**: security's report holds the byte `\xFF`; three lenses' summaries hold
    U+202E, U+E0041 and U+FDD0; the fifth is clean
  - **When**: the round runs
  - **Then**: exit 0, `block: written`; the four bad lenses have `**State**` and
    `Report:` and no `Summary:`; the clean lens's `Summary:` is present.
- **TC-4 (AC2, FR4)**: every FR4 code point, direct
  - **Given**: a temp phase file; for each of U+202E, 2066, 200E, 200B, FEFF, E0041,
    3164, 034F, FE0F, E000, FDD0, a lens list with that character in one lens's summary
    and a clean summary in another
  - **When**: `review_block_set` is called
  - **Then**: the bad lens has `**State**` and `Report:` and no `Summary:`; the clean
    lens's `Summary:` is present.
- **TC-5 (AC3, FR5)**: invalid phase file through the helper
  - **Given**: a round whose phase file gets `\xFF` appended in `before_preserve`
  - **When**: `review-report-preserve` runs
  - **Then**: `block: refused (block-unwritable)`, exit 3, stderr names the file; the
    file is byte-identical to the state `before_preserve` left it in.
- **TC-6 (AC3, FR5)**: direct refusals
  - **Given**: an empty file; a file holding `\xFF`; a symlink to a valid phase file
  - **When**: `review_block_set` is called on each
  - **Then**: each dies with a message naming the path (`is empty`, `Cannot decode`,
    `symlink`); each target, and the symlink's target, is byte-identical afterwards.
- **TC-7 (regression)**: existing rounds
  - **Given**: the existing `v22-rounds.t` round subtests, unchanged callers of `one_round`
  - **When**: they run
  - **Then**: they pass as before.
- **TC-8 (AC4, FR6)**: 303's trees
  - **Given**: the phase files (`[a-j]-*.md`) of 303, 303.1 and 303.1.1, after f-'s own
    round (the first written by the fixed code)
  - **When**: `LC_ALL=C grep -lP '\xC3[\x80-\xBF]\xC2[\x80-\xBF]'` runs over them, then
    `cwf-manage validate`, then `git diff` over the task's commits
  - **Then**: no file listed; validate passes; no changed line holds a digest, seal or
    recorded hash other than the `script-hashes.json` entries for the three code files.
- **TC-9 (AC5)**: `prove -rQ t/` passes.

### Non-Functional Test Cases
- **Performance (NFR1)**: no separate test; one decode per report and one per phase file
  is the same order of work as today.
- **Security (NFR4)**: TC-3, TC-4 (FR4 refusals), TC-6 (symlink), TC-8 (no digest
  recomputed); `cwf-manage validate` after the hash refresh.
- **Usability (NFR2)**: TC-5 and TC-6 assert the refusal names the file.
- **Reliability (NFR5)**: TC-3 (one bad report does not stop the block), TC-5 and TC-6 (a
  bad phase file stops it before any write).

## Test Environment
### Setup Requirements
- `t/v22-rounds.t`'s `v22_repo` (temp git repo, v2.2 feature task, scratch leaf) and
  `one_round` with the `reports` map and `before_preserve` hook from d- Step 1.
- Reports and phase files written with `write_file` and read with
  `CWFTest::Fixtures::read_file`, both `:raw`.
- Perl 5.38.2, Unicode 15.0 (measured); `\p{Cn}` results may differ on other versions,
  which b- FR4 accepts.

### Automation
- `prove -rQ t/`; TC-8 is run by hand in g- and its output recorded there.

## Validation Criteria
- [ ] TC-1 fails on the unfixed code and passes after the fix
- [ ] TC-1–TC-7 and TC-9 pass
- [ ] TC-8 finds nothing, validate passes, and the diff touches no bound line
- [ ] Every AC1–AC5 maps to at least one passing TC

## Decomposition Check
No signals: one test file, nine cases.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-9 pass (g-); nine mask cases were added beyond the plan.

## Lessons Learned
Perl's strict UTF-8 encoder writes U+FDD0 as U+FFFD; fixtures that must carry a noncharacter use lax `utf8`.
