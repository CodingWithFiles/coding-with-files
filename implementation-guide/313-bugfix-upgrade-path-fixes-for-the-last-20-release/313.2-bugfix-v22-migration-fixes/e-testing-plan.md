# v2.2 migration fixes - Testing Plan
**Task**: 313.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.2-v22-migration-fixes
- **Template Version**: 2.2
- **Review Anchor**: a649df162c3a7c73272a5a0e9e0a2822e1d81393

## Goal
Define test strategy and validation approach for v2.2 migration fixes.

## Test Strategy
### Test Levels
- **Unit**: `t/io.t` — `_read_line` on in-memory handles, `read_tty_line`'s context
  and no-terminal paths, `display` and U+061C.
- **Integration**: `t/migrate-v21-to-v22.t` — the script run on fixture repos, as now,
  for FR1–FR4; the prompt cases under script(1) (`$HAVE_PTY`).
- **Acceptance**: each AC1–AC7 maps to a case below.
- **Regression**: the full suite (`prove -rQ t/`) and `cwf-manage validate`.

### Test Coverage Targets
- Every AC has a passing case; every new refusal and branch in c- D1–D6 has one.
- Each regression case is run once with its fix reverted and seen to fail (313.3
  lesson); g- records which.
- No coverage tool; coverage is by AC mapping.

## Test Cases
### Functional Test Cases
- **TC-1 Waiver confirmation (AC1, D1, D2)** — under script(1):
  - **Given** a tree with one waived closure refusal, committed.
  - **When** `--write` runs with stdin the pty and stdout piped to a file, and the
    matching answer is typed.
  - **Then** the prompt is on the pty, not in the file; the tree is written.
  - Refusals, each writing nothing and naming its condition and the remedy: stdin
    `/dev/null` (and nothing reaches any terminal); stdin a pty but no controlling
    terminal (a `setsid` child, D1's `no-terminal`); end of input at the prompt;
    a mismatched answer; a tree name `display` changes (refused before the prompt).
  - g- shows these ran, not skipped (`$HAVE_PTY` true).
- **TC-2 `read_tty_line` unit (D1)**:
  - `_read_line` on an in-memory handle: a line, EOF → undef, invalid UTF-8 → U+FFFD.
  - Scalar context croaks.
  - `no-terminal` in a forked `setsid` child left by `POSIX::_exit`; `$detail` set.
  - No test calls `read_tty_line` with a controlling terminal attached.
- **TC-3 Stopped run at another commit (AC2, D3)**:
  - **Given** a `--write` stopped (a write made to fail), then HEAD moved.
  - **When** report mode runs.
  - **Then** the message states only the remedy that applies, for: HEAD holding a
    record; HEAD holding none; HEAD's record unreadable; git failing. It lists only
    the `migrated`/`blank` files the run created, through `display`, one per line; an
    unrelated untracked file in a review directory is not listed. No command is
    printed. Following the steps literally, then report and `--write`, migrates the
    tree with every committed reason and waiver counted.
- **TC-4 Committed stopped run (D3)**:
  - **Given** a stopped run's output committed, the working record deleted.
  - **When** report mode runs.
  - **Then** the revert message prints, nothing is written, `EX_WRITE`; no round record
    turns `unverifiable`.
- **TC-5 Report mode after the judgement commit (AC3, D4)**:
  - Report mode, and `--write` stopping on open items: the record is byte-identical to
    HEAD, the summary says "record unchanged"; a `--write` then writes the tree with no
    restore step (the original defect).
  - No record at HEAD: report mode writes one.
  - HEAD's record unreadable (invalid UTF-8): writes nothing, names the cause and
    remedy; no commit advice; summary "record not written".
  - Working copy invalid UTF-8, and mode 000: refused naming the cause ("not valid
    UTF-8", "Permission denied"); never overwritten.
  - Working copy missing: written back with HEAD's reasons and waivers; a waiver HEAD
    holds still counts.
  - An item added, one removed, a waived closure item's `found` changed: written; says
    commit it; unchanged items keep their reasons; the changed waiver is cleared and
    named; after commit and `--write` it does not count as waived.
  - Second report run after a reason is typed, before committing: reason kept, nothing
    written, no restore advice, still says commit.
  - A changed `## Changes` line with the same items: rewritten.
  - A record with no `State:` line at HEAD is treated as present.
- **TC-6 Reseal keeps round fields (AC4, AC5, D5)**:
  - v2.1 round records with count + `security` + body; count only; count + body: each
    converts with the same lens line.
  - A preserved report edited before `--write`, and one edited after: each refused by
    `cwf-record-finding-resolution` and by the closure gate.
  - A v2.1 round record failing verification converts to one that grants nothing.

### Non-Functional Test Cases
- **Security (NFR2, NFR4)**: a tree name and a path holding an ESC sequence, a C1
  control, U+202E and U+061C reach the output escaped on: the per-tree summary lines
  (179, 217), the clean-tree refusal, the `roll_back` failure line, the untracked
  listing and the unreadable listing. The stdin test runs before any terminal access
  (TC-1).
- **Usability (AC6)**: no changed message prints a `\` continuation or a command;
  multi-line messages print as separate lines (no `\x{a}`).
- **Reliability (NFR5)**: TC-5's report-then-write with no restore step.
- **Performance**: not tested (b- NFR1).

## Test Environment
### Setup Requirements
- Fixture repos built by the existing helpers in `t/migrate-v21-to-v22.t`.
- script(1) for the pty cases; `POSIX::setsid` for the no-terminal case.
- A mode-000 file: skipped when running as root (the read would succeed).

### Automation
- `prove -rQ t/`, run in the background in g-; `cwf-manage validate`.

## Validation Criteria
- [ ] TC-1 to TC-6 and the non-functional cases pass; none skipped except the
  root-only skip, named in g-.
- [ ] Each regression case seen to fail with its fix reverted.
- [ ] Full suite and validate green.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 313.2
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
