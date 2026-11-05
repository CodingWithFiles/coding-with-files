# Expand backlog-manager modify beyond --priority - Testing Execution
**Task**: 301 (bugfix)

## Task Reference
- **Tracker ID**: internal-301
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/301-expand-backlog-manager-modify-beyond-priority
- **Template Version**: 2.2
- **Review Anchor**: 495f76175cd84ed00bf8dc35fc9af4867aacb3e6
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps (none failed)
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results
The suite was run at commit `495f7617`: `prove -rQ t/` gave **157 files, 3219 tests,
PASS**. Every case below is a subtest of that run.

### Functional Tests
| TC | AC | Tests (`t/…`) | Status |
|----|----|----------------|--------|
| TC-1 | AC1 | `backlog-manager.t` "T301 TC-1: modify sets and adds each field in place; a bad value writes nothing" | PASS |
| TC-2 | AC2 | `backlog-manager.t` "T301 TC-2: append, and replace only with --confirm" | PASS |
| TC-3 | AC3 | `backlog-manager.t` "T301 TC-3/TC-4: add mints…", "T301 TC-3: rename keeps the UID…" | PASS |
| TC-4 | AC4 | `backlog-uid.t` "TC-4: the mint is pinned…", grammar, `mint_uid`; `backlog-manager.t` "T301 TC-4: a supplied line that would read back as a UID is refused", "T301 TC-4: no subcommand changes an existing UID" | PASS |
| TC-5 | AC5 | `backlog-manager.t` "T301 TC-5: …": selection, broken CHANGELOG, carries or mints, two same-titled entries and the pre-upgrade guard, crash recovery, malformed file UID / UID-shaped note / same-title different entry, retire refusals, duplicated task | PASS |
| TC-6 | AC6 | `backlog-manager.t` "T301 TC-6: normalise backfills both files, in order, once"; live evidence below | PASS |
| TC-7 | AC7 | `backlog-tree-validate.t` "TC-7 BACKLOG-010/011, CHANGELOG-008/009/010, GLOBAL-004"; `backlog-uid.t` `$UID_COMMENT_RE`; `backlog-manager.t` "T301 TC-5/TC-7: a duplicated task number…" | PASS |
| TC-8 | AC8 | `backlog-manager.t` "T301 TC-8: changelog creates, updates and is order independent", "T301 TC-8: changelog refusals" | PASS |
| TC-9 | AC9 | `backlog-manager.t` "T301 TC-9: every declared option is in its help…", "…every documented example parses and runs" (10 examples), "…options are strict…" | PASS |

**AC9 grep**: "hand Edit", "edited manually" and "No `backlog-manager` subcommand
writes" over `.cwf/docs`, `.claude/skills` and `COMMANDS.md` give 0 hits. The glossary
has one `## backlog UID`.

**Live acceptance (AC6, AC7)**. The evidence is in `evidence/` and was produced in f:
- the Task 243 merge (`a8a3a0bb`, `task-243-merge.diff`) leaves one `## Task 243:`, as
  re-checked here;
- the pre-scan (`prescan.txt`) found 0 UID-shaped lines;
- the backfill diff (`backfill.diff`) adds 491 bare UID lines and nothing else;
- the checks (`backfill-checks.txt`) show unchanged counts, 0 suffixed UIDs, a second
  run that changes nothing, and `validate --all --strict` exiting 0;
- `t/backlog-roundtrip-live.t` passes on the backfilled files.

**Open, j-phase by design**: FR16 / AC9's "both source entries retired under Task 301".
They are retired through the retrospective's Step 8.

### Non-Functional Tests
- **NFR1, live files, by hand**:
  - `validate --all --strict`: 0.21 s;
  - `normalise --dry-run`: 0.22 s;
  - `modify` (to the not-found refusal, which parses both files): 0.14 s;
  - `list`: 0.08 s.

  All are under 2 s. The live `normalise` write in f took 0.30 s.
- **NFR4, security**:
  - Control characters, ESC and U+2028 in inline values are refused.
  - `--id`, `--exact-title` and the candidate titles are echoed escaped.
  - A malformed `--uid`, and a malformed UID read from the file, are never echoed.
  - A symlinked file is refused, as before, plus `changelog`'s own check.
  - The doc smoke test writes only under the fixture's scratch directory. *(Corrected
    in Pass 2: this line said doc text never reaches a shell. It does — `run_bm` runs
    the argv through backticks — and is safe because each argument is single-quoted
    by `_shell_quote` and `t/backlog-manager.t:1555` first refuses any example
    containing `$`, backtick, `;`, `|`, `&`, `<`, `>` or `(`. That filter is load-bearing.)*
- **NFR2, usability**: every refusal test asserts that the message names the option,
  line or entry and the next step.
- **NFR5, reliability**:
  - Refusal tests assert that the files are byte-identical afterwards.
  - The crash and order cases pass.
  - The live backfill passed checks 5–9 with no restore needed.

## Test Failures
None.

## Coverage Report
There is no line-coverage tooling, which is out of scope per `e-testing-plan.md`.
Coverage is by acceptance criterion: AC1–AC8 and AC10 are each covered above. Within
AC9, everything is covered except the retirement of the two source entries, which is
j-phase.

## Review Coverage Note
The implementation-exec review round ran **before** I applied its fixes. The fixes
landed in the same f checkpoint (`495f7617`), which became this phase's review anchor.
So this phase's changeset does not contain them, and those fixes have not been reviewed
independently. They are listed under `f-implementation-exec.md` § Review Dispositions
and are covered by the passing suite. The `f` file says "the g-phase review covers
this delta"; that is wrong for the reason above. The owner decides whether to re-run
the review.

## Review: testing-exec

### Security Review

**State**: findings

Report: `implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/changeset-reviews/testing-exec/495f76175cd8-1791292751/security.md`

This is the Pass 2 round (see § Pass 2 Results). The Pass 1 report is
`changeset-reviews/testing-exec/495f76175cd8-1791274425/security.md`; its one finding,
the review-coverage gap, was acted on by the owner-directed f Pass 2 re-review.

### Best-Practice Review

**State**: no findings

## Pass 2 Results
Re-run because f changed after g (`b8a81f6c`). Changeset: `495f7617..` working tree,
8 files, 301 lines (10 production) — the `resolve_entry` candidate-list fix, its tests,
the hash refresh and the f/g records.

- **Suite**: `prove -rQ t/` — 157 files, 3219 tests, PASS. No case changed outcome.
- **The 8-line `resolve_entry` fix is now reviewed**: both reviewers read it. Security
  confirmed `valid_uid` limits the printed `--uid=` to `$UID_RE` (ASCII base64url, no
  newline) and that the hash and 0500 mode match.
- **Security findings** (doc accuracy only, no code defect):
  1. f's Pass 2 "not independently reviewed" list names only the finding-1 fix. The
     post-Pass-1 doc fixes (SKILL.md description and UID paragraph, glossary link) were
     also outside the code-only re-review. This reviewer read the SKILL.md delta and
     found nothing; the glossary link edit has still had no reviewer. Correcting f's
     list is an f edit (`/cwf-implementation-exec`) — left to the owner.
  2. NFR4 said the doc smoke test never passes doc text to a shell. Wrong; corrected
     above with the actual mitigations (argv quoting plus the line-1555 filter).
- **Pattern note, not a finding**: `run_bm` interpolates `$dir` unquoted into a
  `2>` redirect; safe because it is a `tempdir`, but not for reuse with arbitrary paths.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned tests pass: TC-1 to TC-9, the non-functional checks and the live acceptance
evidence. The full suite is 157 files and 3219 tests, PASS. The two open items are both
the owner's to call: the FR16 retirements, which happen in j, and the unreviewed f-phase
fix delta. *(Pass 2: the code part of that delta is now reviewed; what remains is the
glossary link edit and f's incomplete not-reviewed list — see § Pass 2 Results.)*

## Lessons Learned
See `j-retrospective.md` § Key Learnings.
