# free text quoting and backlog manager roundtrip - Testing Plan
**Task**: 299 (bugfix)

## Task Reference
- **Tracker ID**: internal-299
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/299-free-text-quoting-and-backlog-manager-roundtrip
- **Template Version**: 2.1
- **Review Anchor**: 493d81457f0dfa819c27f57fc83f1e6f1bf7c8bb

## Goal
Define test strategy and validation approach for free text quoting and backlog manager roundtrip.
Traceability: FR1–FR9, NFR1–NFR5 (`b-requirements-plan.md`), D1–D7 (`c-design-plan.md`),
Steps 1–9 (`d-implementation-plan.md`).

## Test Strategy
### Test Levels
- **Unit** (library): `read_free_text_file`, `canonical_diff`/`_first_line_diff`/
  `canonical_error`, and `$LINE_BREAKING`. They run in-process with
  `local $CWF::Common::SCRATCH_BASE = "$tmp/base"` (the existing `t/common.t:804` pattern),
  so nothing touches the live scratch tree.
- **Integration** (helper CLIs): each helper runs as a subprocess in a throwaway `git init`
  repository under `File::Temp`. That repository has its own scratch parent
  (`/tmp/claude-$>/cwf-<dashed tmp path>`), which the test creates and removes in an
  `END`/guard. Tests never write under this repo's live scratch parent.
- **Acceptance** (FR1): for each covered surface, the **exact command form the shipped
  template prescribes** runs with the FR1 probe, and the resulting artefact is compared
  byte-for-byte. No live model run.
- **Regression**: the full `prove -r t/`, with `t/backlog-roundtrip-live.t`'s assertion
  unchanged.

### Coverage Targets
- Every refusal branch of `read_free_text_file` has a test asserting its message.
- Every FR has at least one test asserting its acceptance criterion.
- The changed Task 140 subtests assert the new behaviour. They are never deleted to go green.

### The FR1 probe (one fixture, shared)
`t/lib` holds no fixture today, so each test file defines the probe the same way. It is
multi-line, UTF-8:
```
it's `echo A` $(echo B) $HOME won't
say "hi" \ back\slash
EOF
-leading dash — em dash
```
Single-line surfaces (description, title, status, identified-in, note, exact-title) use its
first line only. Multi-line on those surfaces is a separate refusal test.

## Test Cases
### Shared reader — `t/common-read-free-text-file.t` (D2, NFR4)
- **TC-R1 success, multi-line**:
  - **Given** the probe written to `<base>/cwf<root>/task-1/body.txt`;
  - **When** read (`single_line => 0`);
  - **Then** the result equals the probe less one trailing `\n`.
- **TC-R2 success, `0`**: a file containing `0\n` returns `"0"`. This guards the decode
  idiom.
- **TC-R3 single-line refuses a newline**: the two-line value is refused with
  `must be one line`.
- **TC-R4 `$LINE_BREAKING`**: each of ESC (`\x1b`), CSI (`\x{9b}`), U+2028 and NUL is
  refused, single-line and multi-line. Multi-line accepts `\t` and `\n`.
- **TC-R5 empty / whitespace-only** are refused.
- **TC-R6 missing file** gives `no such file (did the Write land?)`, never a containment
  message.
- **TC-R7 outside scratch**: a regular file in the temp repo, and one under `$tmp/other`,
  are both refused `not under the CwF scratch directory`. This covers the repo-not-a-base
  exclusion.
- **TC-R8 symlink**:
  - the leaf a symlink to an outside file → refused (open with `O_NOFOLLOW`);
  - a symlink inside scratch pointing out of it → refused (containment).
- **TC-R9 symlinked level**: the `$SCRATCH_BASE` level a symlink → refused, naming the level.
- **TC-R10 writable level**: the parent at 0777 → refused, naming the level and
  `chmod go-w`.
- **TC-R11 umask 022 levels accepted**: both levels at 0755, owned by us → **accepted**.
  This is the default-adopter-host regression guard.
- **TC-R12 non-regular**: a FIFO and a directory are refused, and neither hangs.
- **TC-R13 oversize**: 65537 bytes → refused `oversize`.
- **TC-R14 invalid UTF-8**: `\xff` → `not valid UTF-8`.

### template-copier — `t/template-copier-description-file.t` (FR1, D3)
- **TC-C1 probe line literal**:
  - **Given** a scratch `description.txt` holding the probe's first line;
  - **When** `task-workflow create --task-type=bugfix --task-num=1
    --description-file=<path>` runs in the temp repo;
  - **Then** the plan files' `{{description}}` render byte-equal to that line, no `A`/`B`
    output or expansion appears, and the file is unlinked.
- **TC-C2**: `--description` together with `--description-file` → usage error, and nothing
  is created.
- **TC-C3**: a multi-line description file → refused, and no directory is created.
- **TC-C4**: a failed copy (an existing destination) → the file is **not** unlinked.
- **TC-C5**: `--help`/usage text names `--description-file`.
- **Regression**: the existing `t/template-copier-*.t` stay green after the `$LINE_BREAKING`
  move.

### cwf-checkpoint-commit — `t/checkpoint-commit-message-file.t` (FR1, D3, D4)
- **TC-K1 probe literal**:
  - **Given** a temp repo with a task at phase `a` and `why.txt` = probe;
  - **When** `cwf-checkpoint-commit 1 a --message-file=<path> --co-developed-by='X y'` runs;
  - **Then** the commit body equals the probe after the documented 72-column wrap (the test
    applies the same wrap to the probe), nothing is executed, and the file is unlinked.
- **TC-K2 early resolution**: a missing or empty message file → exit 1. The wf status is
  unchanged and `git diff --cached` is empty, so nothing was half-closed.
- **TC-K3**: positional and `--message-file` together → usage error.
- **TC-K4 unlink independent of validate**: with validate forced to report (a
  permission-drift fixture), the commit succeeds **and** the file is unlinked.
- **TC-K5**: the usage line names both forms.

### git commit templates (FR1, D3)
- **TC-G1**:
  - **Given** a temp repo and `commit-msg.txt` = `Task 1: <probe line 1>\n\n<probe>\n\nCo-developed-by: X y`;
  - **When** the template's literal form runs: `git commit -F <path> && rm -f <path>`;
  - **Then** `git log -1 --format=%B` equals the file content less git's documented
    `whitespace` cleanup (none applies to this content), and the file is gone.

### backlog-manager — `t/backlog-manager.t` additions (FR1, FR5–FR9, D3, D5–D7)
- **TC-B1 file forms literal**: `add --title-file --body-file --status-file
  --identified-in-file` with probe content gives an entry whose title, metadata values and
  body equal the inputs. The files are unlinked.
- **TC-B2 unknown key**: `--titel-file=…` → refused, naming the flag.
- **TC-B3 both forms**: `--title` with `--title-file` → refused.
- **TC-B4 wrong subcommand**: `delete --body-file=…` → refused.
- **TC-B5 resolution after help**: `add --help --note-file=/nonexistent` prints usage, exit 0.
- **TC-B6 (Task 140, rewritten)**:
  - a `--body-file` under plain `/tmp`, outside scratch → **refused**. This is the
    deliberate reversal (OD2);
  - one under scratch → accepted.
- **TC-B7 FR5 accept branch**: the probe body `Intro line.\n\n### Sub one\n\nText under sub
  one.\n` → accepted. The stored entry has subsection `Sub one` with body `Text under sub
  one.`, the file is canonical (`canonical_diff` undef), and `t/backlog-roundtrip-live.t`'s
  check passes on the result.
- **TC-B8 D7 refusals**, each naming its field or body line, with the file byte-unchanged:
  - a body with `## Heading`;
  - a body opening with `### Key: v`;
  - `--status-file` with trailing space;
  - a CRLF inline `--body`.
- **TC-B9 FR6 validate**:
  - the blank-line-after-`###` fixture → GLOBAL-003 at that line, with the `normalise`
    repair;
  - the canonical fixture → silent.
- **TC-B10 FR7 repair**: on the TC-B9 fixture, `normalise` makes `validate` silent, and
  every other entry's text is unchanged.
- **TC-B11 non-normalisable advice**: a non-canonical fixture also missing `Priority` →
  GLOBAL-003 says "edit line N", not "normalise".
- **TC-B12 parse-error gate**: a CRLF fixture → GLOBAL-001 only, no GLOBAL-003. A mutator
  names GLOBAL-001.
- **TC-B13 FR9**: on the TC-B9 fixture, `add` and `modify` are both refused with the
  GLOBAL-003 message, and the file is byte-unchanged.
- **TC-B14 FR8 canonical untouched**: a canonical fixture with body lines `**Repro**: x` and
  `---`. `normalise` (real) → "already canonical", and the bytes are unchanged.
- **TC-B15 FR8 legacy converts**: a legacy fixture (`**Task-Type**:` paragraphs, `---`) →
  converted.
  - The count equals the entries changed.
  - Before and after sizes are both encoded bytes, and "after" equals the size of the
    written file. The fixture includes `—`.
- **TC-B16 slice**: a doubled blank separator between two canonical entries → normalise
  counts exactly 1 entry.
- **TC-B17 intro-only change** is reported as "intro changed", not "0 entries".
- **TC-B18 missing final newline**: the message shows a visible marker, and `got` ≠ `want`
  as printed.
- **TC-B19 escaping**: an ESC byte in a non-canonical line → the GLOBAL-003 message and the
  dry-run line show `\x{1b}`, never the raw byte.
- **TC-B20 usage**: every subcommand's usage lists its `--<key>-file` forms.

### artefacthelpers
- **TC-A1**: `t/artefacthelpers.t` passes with the `:294-328` block and import removed.
  `grep` finds no remaining `validate_read_path_allowlist` in `.cwf/` or `t/`.

### Shipped surface (FR2, FR3, FR4)
- **TC-S1 FR3**: the Step 1 search re-runs at the end. Each remaining hit has a recorded
  reason in `f-implementation-exec.md`.
- **TC-S2 FR2**: `git grep -n "'\\\\''" -- .claude/skills .cwf/docs` → no instruction to
  escape free text.
- **TC-S3 FR4**: `git grep -n -i -E "list-form|array element" -- .claude/skills .cwf/docs`
  → only Perl `system LIST` prose remains.
- **TC-S4**: `cwf-manage validate` is OK. That covers the section-ref anchors and the hashes.

## Non-Functional Test Cases
- **NFR1 performance**: `time backlog-manager validate` on the live files < 1 s (baseline
  0.17 s).
- **NFR2 usability**: covered by TC-R6/R10 and TC-B8/B9/B11/B12 (every refusal names the file
  and line or the flag, and the repair).
- **NFR4 security**: TC-R7–R13 and TC-B6, TC-B19.
- **NFR5 reliability**:
  - TC-B8, TC-B13 and TC-B14 (no silent content change);
  - live files: `normalise --dry-run` → "already canonical" on both, and `git diff --stat
    BACKLOG.md CHANGELOG.md` is empty at the end of exec.

## Test Environment
### Setup Requirements
- Core Perl, `Test::More`, `File::Temp`, `git`. No network.
- Temp repos via `git init` under `File::Temp`. Each test removes the scratch parent it
  created for its temp repo.
- The umask-022 case (TC-R11) sets `umask 022` locally in the test and creates the levels
  with plain `mkdir` to reproduce `mkdir -p` behaviour.
- The FIFO case (TC-R12) uses `POSIX::mkfifo` (core).

### Automation
- `prove -r t/`, bare (no inline `PERL5OPT`).

## Validation Criteria
- [ ] All TC-R, TC-C, TC-K, TC-G, TC-B, TC-A and TC-S cases passing.
- [ ] `prove -r t/` green; `t/backlog-roundtrip-live.t` unchanged and passing.
- [ ] `cwf-manage validate` OK; touched scripts at their recorded mode.
- [ ] NFR1 timing recorded.
- [ ] Live `BACKLOG.md`/`CHANGELOG.md` unchanged by exec.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [x] **Complexity**: two areas.
- [ ] **Risk**: isolation? No.
- [x] **Independence**: yes.

The owner asked for one task.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- Every planned case passes (g-); review fixes added TC-R15, an exit-codes subtest
  and a classifier subtest.

## Lessons Learned
- Exit-code tests covered only two refusal branches; per-branch exit assertions
  should be planned whenever a helper maps refusal classes to exit codes.
