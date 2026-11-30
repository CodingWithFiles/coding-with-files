# find repeated helper sequences in cwf skills - Testing Execution
**Task**: 315 (discovery)

## Task Reference
- **Tracker ID**: internal-315
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/315-find-repeated-helper-sequences-in-cwf-skills
- **Template Version**: 2.2
- **Review Anchor**: 39f17afc0c20254589c25f605b7330005ddc7563
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results
**Oracle.** e- planned to compare each output with a hand-written expected file. No
such files were written in f-. Instead, a scratch script, `g-check.sh`, rebuilds every
fixture, runs extract, analyse and deny-scan, and makes 82 assertions: exact-line
matches, exact component lists per call, exact counts and exit statuses. Final run:
`total: 82 pass, 0 fail`. e- is amended to match. The Actual column below is what those
assertions checked. The first run, before the fixes, was read by hand.

**Where the expected values come from.**
- The qualitative ones come from e-: what splits, what is excluded, what breaks an
  n-gram.
- The exact numbers come from how each fixture was built. For example, the not-owner
  strings are planted once each, with the task and hook notifications as two; the
  fixture has 5 main files; and the adherence runs each carry one planted deviation.
- They were written after the first run's output was seen. So they show the output
  agrees with the fixture's design, not that it was predicted blind.

**The oracle fails on broken extract code.** `g-mutate.sh` re-ran it against two broken
copies of extract, with output kept in `g-mutate.log`:
- With the TC-10 marker fix removed, it gave 2 failures.
- With the TC-7 redirection guard disabled, it gave 3 failures (stray `bash:other`
  components).

With the good copy restored, it gave 82 of 82. Analyse and deny-scan were not mutated,
so their checks (TC-6, TC-11, TC-14, TC-16, TC-18, TC-20, TC-21) have not been seen to
fail on broken code. TC-21's clean-scan exit check now uses the populated fixture list
(round 3), so it can fail.

**Not covered by the fixture**: TC-21's staged-diff case. Only the commit-message path
is tested on fixture-d. The staged path is covered by the real pre-commit scans, which
report `hit: staged …` lines (f- Step 8, and below).

All cases ran from the scratch leaf, against synthetic fixtures only. Three fixtures:
- `fixture/` is f-'s fixture.
- `fixture-g/` was added here. Several of `fixture/`'s in-run cases sit after its
  compaction marker, outside any run, so their effect on a sequence was never exercised.
  `fixture-g/` puts each of those cases inside a run (3 sessions), adds the cases
  `fixture/` lacks, and carries a zero-call variant.
- `fixture-d/` holds synthetic project directories for the deny-list.

Every text field in all three carries a marker string. fixture-d gained its markers in
the fix round.

### Functional Tests

| Test ID | Expected | Actual | Status |
|---|---|---|---|
| TC-1 Start forms | 3 runs; command + tool start merged | `cwf-status` ×2 (one merged, `start-merged: 1`), `cwf-design-plan` ×1; 1 command-form run | PASS |
| TC-2 Run ends | one of each end, counted | `prompt`, `next-start`, `compact`, `end-of-session` all present and counted | PASS |
| TC-3 Not-owner strings | run not ended; each class counted | local-command 1, interrupt 1, notification 2 (task and hook), reminder 1; the run continued to its next start | PASS |
| TC-4 Nesting | outer run ends at the nested start (e- amended) | ends as `next-start` (1). Analyse has no separate nested-end counter, and the next-start count cannot tell a nested start from an ordinary one, so this checks only where the run ends. e- TC-4 is amended to say so | PASS (weaker check) |
| TC-5 Resume duplicates | repeats removed and counted; empty file not a session | `duplicate-entries: 3`; 5 main files, 4 sessions | PASS |
| TC-6 Zero-call guard | mining halts, share reported | `zero-call[tool]: 20 of 21 (95.2%)`, `GUARD … mining halted`, non-zero exit | PASS |
| TC-7 Bash splitting | expected components only | `&&`, `;`, `|`, newline, `||` (fixture-g) and lone `&` split; `2>&1`, `>&2`, `&>` do not; quoted `a && b` and the heredoc body give nothing; `sleep 1` and `FOO=1` dropped | PASS |
| TC-8 Name sets | `cwf:<h>`, `cwf:other`, `Skill:other`, `Agent:other`, `other` | as expected; no unlisted name in any output | PASS |
| TC-9 Subcommands | `cwf:h sub`, `cwf:h`, `cwf:h` | `cwf:task-stack push`, `cwf:task-stack`, `cwf:task-context-inference` | PASS |
| TC-10 Mis-shaped rows | marker rows counted by kind; a marker breaks n-grams | first run: mis-shaped entries gave markers, but an undecodable line gave no row and did not break an n-gram. Fixed (below); re-run: `markers: 3`, and no n-gram spans either break | PASS after fix |
| TC-11 Retries | errored pair collapses, clean pair stays, 1 per pair | `retries-collapsed: 3` over 3 sessions, one errored pair each; the clean `cwf-exec-size` pair stays (5 components per run) | PASS |
| TC-12 Subagent calls | counted, none in main sequences | `subagent-files: 1`; none of its calls in the rows | PASS |
| TC-13 Confinement | outside `cwd` excluded, counted | `cwd-excluded: 1` | PASS |
| TC-14 Mining | 5/3 meets support; 5/2 does not; near only; non-maximal 2-gram dropped | the 5/3 sequence passes; the 5/2 3-gram is absent at default support and present at `--min-sessions=2`; the swapped run counts as near (5) only; `task-context-inference > context-manager location` (same support) is absent | PASS |
| TC-15 Opaque break | no n-gram across `cwf:other`; `Skill:other` runs excluded and counted | no n-gram spans `cwf:other`; a run started by an unknown `cwf-` skill gives `skill-other-runs: 1` and is absent from the tables (case added after the review) | PASS |
| TC-16 Turns and calls | five calls over three turns → turns saved 2, calls saved 4 (e- amended from four calls); overlap counted once; rate by hand | turns saved 2.0, calls saved 4.0; rate 5 × 2 / 6 = 1.67, as printed. Overlap case (added after the review): maximal `X Y X` has 8 occurrences in 8 runs, not 13 | PASS |
| TC-17 Cross-skill | listed with both skills | at support 1: 3 cross-skill sequences, the preamble pair in 4 skills | PASS |
| TC-18 Adherence | one extra, one skipped, one swap; skip notice without a reference | extra 1, skipped 1, reordered 1; without `--reference`: `adherence: skipped (no reference supplied; pass 1)` | PASS |
| TC-19 Cut-off | only rows at or before the cut; half line not malformed; a missing file reported | `after-cutoff: 1`, `partial-last-line: 1`. First run: no shortfall check existed. Fixed (below); a removed file now gives `shortfall: expected 5 main files, read 4` and exit 5 | PASS after fix |
| TC-20 Deny-list build | outside paths full; tracked-text component path-only; fallback counted; tool listed; nothing under root | both outside paths listed; `docs` path-only; `encoded-fallbacks: 1`; the tool listed; the in-root `cwd` absent | PASS |
| TC-21 Deny-scan | hits by file, line, class, no text; clean passes | path, component (with `_`, `.`, `-`) and tool hits on lines 2–4; 0 matched text in the output; clean message 0 hits | PASS |
| TC-22 No text out | no marker string in any output | 0 files with the marker, before and after the fixes | PASS |

### Non-Functional Tests
- **Reproduction (AC6, NFR5)**: PASS. Local-source extract under the f- cut-off
  (2026-11-29T16:21:17Z), without the store: 52 sessions, 63,318 tool calls, 1,331
  duplicates, 1,788 errored calls, 4,812 meta entries, 3,514 notifications, 252
  local-command and 32 interrupt strings. Analyse: 1,023 local runs in 49 sessions,
  29,495 turns, 46,065 calls, 592 retries collapsed. Every figure equals f-. Candidate
  counts were not compared, since they need the store rows, which were deleted after f-
  as planned.
- **Duration (NFR1)**: local extract 404 s.
- **Scratch permissions**: PASS. Leaf group-readable → `leaf is not owned and private`,
  exit 1. Base group-writable → `scratch level writable by group or other`, exit 1.
  Both modes restored to 700 after the test.
- **Leak scan before commit (AC5)**. The first scan after round 1 gave 25 hits: 21 in
  committed files and 4 new ones in that round's best-practice report, all source
  paths. The owner accepted the 4.
  - **Blind spot.** The fix-round security review then found a fifth home-directory
    path in the same report that the scan had not flagged. The deny-list is built from
    transcript `cwd` fields, so a private path that was never a session directory
    passes it. A plain search of the task's files found more of the same kind: 27
    analysis-directory paths, 27 absolute paths into this repo, and 8 files naming the
    scratch directory, whose name encodes the username.
  - **Owner decision: redact all three forms** in every file of this task.
    `redact.pl` made 63 replacements: analysis paths to the directory's base name, repo
    paths to repo-relative, and the scratch prefix to `<scratch>`. After it, a search
    of the phase files for the home prefix finds only a placeholder and an example,
    and the username appears in none of them. This supersedes the earlier acceptances for these
    paths in the working tree.
  - **Reverted in the review reports.** Each round record binds its report body by
    length and hash, so the 29 redacted reports no longer matched their records and
    flag recording refused. The bodies were restored byte for byte from the staged
    copies, keeping the Author Response text; the phase files and scratch notes
    stay redacted (the scratch scripts and logs were never redacted and go at j-). Editing a sealed body, even by recomputing the bound, is
    indistinguishable from tampering, so the reports keep their paths. The fix is to
    normalise paths at preserve time, before the bound is taken (backlog: "Normalise
    absolute paths when preserving a review report"), which the owner chose to do next.
  - **Not redacted**: the review reports (above) and the per-phase checkpoint commits
    already made, which the checkpoints branch keeps at j-.
  - **Fixed-pattern check added** (round 3). Because the deny-list cannot vouch for
    paths that were never a session directory, every remaining commit of this task
    (g-, j-, the squash) also runs `path-scan.sh` on the staged diff and the message.
    It matches the home prefix, the sandbox temp prefix and the scratch parent's name,
    prints only file and count, and counts review-report hits apart as the accepted
    class. Its result is recorded with each commit. It fails closed: an unreadable
    message file or a failing `git diff` exits 2, not 0 (round 4).
    `path-scan-test.sh`, kept in `path-scan-test.log`, ran it on a scratch repository:
    a planted staged file gives 3 hits and exit 4, with a planted review report
    counted as accepted; a clean file and message give exit 0; a planted message
    gives exit 4; a missing message file and a non-repository each give exit 2.
- **Regression**: `prove -rQ t/` PASS: 183 files, 3,832 tests, all successful. A
  verbose re-run (`prove -r t/`) gave the same totals with 0 skipped and 0 failed.

### Acceptance (b- AC1–AC6, against the committed f- record)
- AC1 corpus: f-'s Corpus section gives both sources, date ranges, counts and exclusions.
- AC2 baseline: f-'s Per-skill baseline, all 16 skills with runs.
- AC3 candidates: f-'s Candidates section, ranked by rate against D6, with sensitivity
  and the caller-audit classification.
- AC4 glue/adherence/currency: f-'s Glue, adherence and currency section.
- AC5 leak controls: f-'s Leak controls section; the deny-scan ran before each commit.
- AC6 reproduction: the reproduction above.

### Size against plan
- **Expected size**: 0 (d-)
- **Measured size**: 67 production edit-lines (f-, 4cbf402..39f17af)
- **Outcome**: over
- **Reason**: estimate: all 67 lines are `BACKLOG.md` entries (two downstream bug reports
  and an update folded into an existing entry during f-); no code changed.

## Test Failures
Two cases failed on first run, and one defect turned up outside any case. All three
were fixed in the scratch scripts and re-tested. None changes an f- figure.

1. **TC-10: an undecodable line gave no row.** Reproduce: `fixture-g`, where a
   non-JSON line sits between two helpers in 6 runs. `cwf-active-hours >
   cwf-version-next` was then counted across it. Fix: extract writes a marker row for an
   undecodable line. Corpus effect: none, as the corpus has 0 malformed lines.
2. **TC-19: no shortfall check.** Reproduce: delete one `fixture/` transcript and
   re-run. Extract read the rest silently. Fix: `--expect-files=N` reports `shortfall`
   and exits 5. Corpus effect: none. The reproduction's 52 main files equal f-'s,
   which is the same check made by hand.
3. **analyse divided by zero** when no run held a local turn (fixture-z, and fixture-g
   before its ids were fixed). Fix: the turn-share table prints `n/a`. Corpus effect:
   none, as the corpus has 29,495 turns.

A fixture defect was found on the way: fixture-g's first request and call ids were
shorter than extract's id patterns allow, so every assistant entry was correctly
rejected as mis-shaped. The ids were lengthened.

## Coverage Report
Every D3, D4, D5, D6 and D8 rule has a fixture case that `g-check.sh` asserts. Two
cases were PARTIAL on the first run, and fixture-g gained a case for each:
- **TC-15**: a run started by an unknown `cwf-` skill gives `skill-other-runs: 1`, and
  the run is absent from the tables. So the counter is seen to fire, and the corpus's
  `skill-other-runs: 0` is a real zero.
- **TC-16**: `X Y X Y X` in 5 runs and `X Y X` in 3. `X Y X` is then maximal, with 8
  occurrences in 8 runs; counting the overlapping pair twice would give 13.

TC-4 remains a weaker check than e- first planned (see its row).

## Review: testing-exec

Run key: `1a9a3fbe3d2e-1796042768`

### Security Review

**State**: no findings

Summary: the round-3 changes scope the no-username claim to the phase files, which a search confirms hold no home, temp or scratch path, and add a fixed-pattern path check that prints only file and count, closing the deny-list blind spot for the remaining commits

### Best-Practice Review

**State**: findings

Summary: the new fixed-pattern leak scan for the remaining commits has never been run, would flag the testing record's own sentence quoting the home prefix and so block that commit and the squash, and reports a clean result when it cannot read the message file or the staged diff

Report: `implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/changeset-reviews/testing-exec/1a9a3fbe3d2e-1796042768/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All 22 cases pass under the scripted oracle (82 of 82 assertions). TC-10 and TC-19
passed only after fixes. TC-15 and TC-16 gained fixture cases after the review, and
TC-4 is a weaker check, recorded as an e- amendment. The reproduction matched f-'s
local-source counts exactly. Three scratch-script defects were fixed, none affecting the
f- record.

## Lessons Learned
Read what seals a preserved artefact before editing it: redacting the review reports broke their round records and had to be reverted.

## Review: Owner Choice (Re-review)

**State**: re-review

```text
round f5b0afcf7780-1796041956 digest-of-round d8268171c7e0
digest cb1ba51e1be7
```
