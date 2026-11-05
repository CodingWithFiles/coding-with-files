# Expand backlog-manager modify beyond --priority - Testing Plan
**Task**: 301 (bugfix)

## Task Reference
- **Tracker ID**: internal-301
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/301-expand-backlog-manager-modify-beyond-priority
- **Template Version**: 2.2
- **Review Anchor**: 3e96ab165d94a7ae12710a7ab303c98f43e59960

## Goal
Show that `b-requirements-plan.md` AC1–AC10 hold. The per-step test lists in
`d-implementation-plan.md` Steps 1–8 are the cases. This file maps them to acceptance
criteria, and adds the checks that are not suite tests.

## Test Strategy
### Test Levels
- **Unit** (`t/backlog-uid.t`, new): the UID primitives. These are `$UID_RE`,
  `mint_uid`, `uid_index` and `retired_blocks`, tested over in-memory trees from
  `parse_tree_string`.
- **Unit** (`t/backlog-tree-validate.t`, extended): the new rules `BACKLOG-010/011`,
  `CHANGELOG-008/009` and `GLOBAL-004`.
- **Unit** (`t/backlog-tree-mutators.t`, `t/backlog-structure.t`): updated for the
  list-returning task lookup and for the removed `block_exists_in_retired_tree`.
- **System** (`t/backlog-manager.t`, extended): each subcommand is run as a subprocess
  through `make_isolated` / `run_bm` in a temporary git repository. This covers `add`,
  `modify`, `delete`, `retire`, `changelog`, `normalise`, the option table and the
  doc-example smoke test.
- **Acceptance on live data** (g-phase, manual, recorded as evidence):
  - the Task 243 merge (d Step 6a): `evidence/task-243-merge.diff`, one `## Task 243:`
    entry, the merged block holding both texts, and no `CHANGELOG-010` or `GLOBAL-003`;
  - the pre-backfill scan, which must be empty;
  - the `normalise` backfill (d Step 6b), measured against the merge commit, with every
    live UID bare;
  - the live round-trip test `t/backlog-roundtrip-live.t`.

### Test Coverage Targets
- **No line-coverage percentage.** The project has no coverage tooling, and adding it is
  out of scope.
- **Every FR has at least one test**, through the AC mapping below.
- **Every refusal has a test**, and it asserts both the exit code and that the files are
  byte-identical afterwards. The refusals added in the design are D6's, D7's, D8's, D9's
  and D12's.
- **Every crash and order path has a test**:
  - an interrupted `normalise`;
  - a crashed `retire`, both with and without a UID;
  - a crash followed by `normalise` and a re-run;
  - writer then retire, and retire then writer.
- **Regression**: every existing `t/backlog*.t` stays green without its assertions being
  weakened. `t/backlog-roundtrip-live.t` passes on the backfilled live files.

## Test Cases
### Functional Test Cases
Each TC is one AC. Its sub-cases are listed in d Steps 1–8.

- **TC-1 (AC1)**: metadata edits.
  - **Given**: a fixture entry with known metadata.
  - **When**: `modify` sets each of task type, priority, status and identified-in, and
    adds the one that is absent. The test then repeats with an invalid value, and with
    a multi-field call that includes one bad value.
  - **Then**: values change in place; the entry's index is unchanged; `validate`
    passes; each bad call exits 1 and leaves the bytes unchanged.
- **TC-2 (AC2)**: body edits.
  - **Given**: an entry that has a body and one subsection.
  - **When**: the test runs four calls:
    - `--append-body-file` with a new `### Sub`;
    - `--body-file` without `--confirm`;
    - `--body-file` with `--confirm`;
    - a body containing a heading-shaped line.
  - **Then**:
    - the append lands at the end;
    - the call without confirm is refused;
    - the confirmed replace replaces the body;
    - the bad line is refused, and the message names it.
- **TC-3 (AC3)**: rename and duplicates.
  - **Given**: entries "X" and "Z", with a retired block "R".
  - **When**: the test runs:
    - rename "X" to "Y";
    - `add` "X";
    - rename "Z" to "R";
    - `add` "R" with `--allow-duplicate-title`.
  - **Then**:
    - "Y" keeps X's UID;
    - the new "X" gets `<hash(X)>-2`;
    - the rename to "R" is refused;
    - the allowed duplicate is suffixed.
- **TC-4 (AC4)**: mint rule and immutability.
  - **Given**: a pinned vector, computed independently with `sha256sum` and a base64url
    transform in the test's setup comment.
  - **When**: `mint_uid` runs on the vector, and the UID-changing subcommands run over a
    fixture: rename, body replace, `normalise`, `retire` and `validate`.
  - **Then**: the vector matches, and every pre-existing UID is byte-identical
    afterwards. A UID-shaped value, subsection or comment line is refused.
- **TC-5 (AC5)**: selection and retire.
  - **Given**: entries with UIDs, and one that is retired.
  - **When**: `modify`, `delete` and `retire` are given `--uid`, a retired UID, a slug, an
    exact title or an ambiguous slug. The retire variants are also run: same-titled
    entries, the cross-task UID case, a title mismatch, and the crash cases.
  - **And also**:
    - a `--uid` held by two live entries;
    - the pre-upgrade crash state (entry `X`, same-title block `X-2`), with and without
      `retire --allow-duplicate-title`;
    - `retire` under a duplicated task number.
  - **Then**: the behaviour follows D7 and D8.
    - The duplicate `--uid` is refused, listing its candidates.
    - The pre-upgrade guard refuses, names `delete --uid=X` and
      `--allow-duplicate-title`, and writes nothing. The override then retires.
    - A duplicated task is refused with both files byte-identical, while unrelated
      tasks still work.
    - Every crash re-run leaves:
    - CHANGELOG byte-identical;
    - the BACKLOG entry gone;
    - `validate` clean;
    - exactly one block per retired entry.
- **TC-6 (AC6)**: backfill on fixtures.
  - **Given**:
    - legacy entries;
    - a duplicate retired title;
    - fenced and legacy `####` lines;
    - a UID-less BACKLOG entry whose title matches a retired block that has a UID, and
      another whose title matches a retired block that has none;
    - a duplicated `## Task N:` entry.
  - **When**: `normalise` runs, then runs again. The test also simulates a run
    interrupted after BACKLOG is written, and a CHANGELOG gate failure.
  - **Then**:
    - conversion happens before minting, and the duplicate gets `-2`;
    - the excluded headings get no UID;
    - the entry overlapping a UID-bearing block is refused, naming `retire`;
    - the entry overlapping a UID-less block is minted normally;
    - with a duplicated task entry, the whole run is refused and both files are
      byte-identical;
    - the second run is a no-op;
    - the interrupted run reproduces a clean run;
    - after a gate failure BACKLOG is byte-identical.
- **TC-7 (AC7)**: validation.
  - **Given**: fixtures with:
    - a duplicate UID;
    - a malformed UID;
    - a misplaced, second or non-canonical (`<!--uid:x-->`) comment;
    - no UIDs at all;
    - a crashed-retire pair;
    - a duplicated `## Task N:` entry.

    Also a unit check: `$UID_COMMENT_RE` matches the variants and not an ordinary
    `<!-- Note -->`.
  - **When**: `validate --all` runs.
  - **Then**:
    - each rule fires at its stated severity;
    - `CHANGELOG-010` names every line and calls for a human-mediated merge before
      `normalise`;
    - the crashed-retire `GLOBAL-004` names `retire --uid`;
    - with no UIDs, only warnings are reported, and `add`, `modify` and `retire` still
      succeed.
- **TC-8 (AC8)**: CHANGELOG writer.
  - **Given**: tasks with no entry (top-level and subtask), a bootstrapped stub, and a
    duplicated task number.
  - **When**: `changelog` runs, both with and without a title and with and without
    status and impact. The test re-runs it, and runs it in both orders with `retire`.
  - **Then**:
    - entries are created or updated as D9 says;
    - the stub's retired items are kept;
    - the refusals hold;
    - the re-run writes nothing;
    - both orders give byte-identical CHANGELOGs.
- **TC-9 (AC9)**: docs and parser.
  - **Given**: `%OPTIONS`, `%FREE_TEXT_KEYS` and each `usage_*`.
  - **When**: the help/parser check runs in both directions, and the doc-example smoke
    test runs.
  - **Then**:
    - every declared option is documented, and every documented option is declared;
    - every doc example parses and runs in a fixture repository;
    - a grep for "hand Edit", "edited manually" and "No `backlog-manager` subcommand
      writes" over `.cwf/docs`, `.claude/skills` and `COMMANDS.md` finds no live hits;
    - the glossary has a "backlog UID" entry.

### Non-Functional Test Cases
- **Performance (NFR1)**: in g, time `validate`, `modify` and `normalise --dry-run` on
  the live files by hand, once. Each must finish in under 2 s. It is not a suite test.
- **Security (NFR4)**:
  - control characters and ESC sequences in `--id`, `--exact-title`, titles and inline
    values are echoed escaped or refused (TC-5, TC-8);
  - a malformed `--uid` is not echoed;
  - a free-text file outside the scratch leaf is refused, as today (existing tests);
  - a symlinked BACKLOG or CHANGELOG is refused by every write path, including
    `changelog` and `normalise`;
  - the doc smoke test never passes doc text to a shell.
- **Usability (NFR2)**: the refusal tests assert that the message names the option,
  line or entry, and the next step (`normalise`, `retire`, `changelog`, `--confirm`).
- **Reliability (NFR5)**:
  - the byte-identical-on-refusal assertions;
  - the crash and order cases;
  - the live backfill diff check, d Step 6 checks 5–9, with a restore on failure.

## Test Environment
### Setup Requirements
- **Fixtures**: in-memory trees, or temporary git repositories made by `make_isolated`.
  Tests never touch the live `BACKLOG.md` or `CHANGELOG.md`, except the existing
  read-only `t/backlog-roundtrip-live.t`.
- **Free-text files** are written under the fixture's scratch leaf through
  `CWFTest::Fixtures::scratch_leaf`, as the existing tests do.
- **Crash simulation**: write the CHANGELOG half by hand (one `write_tree`), or run with
  a pre-staged state. No process kill is needed.

### Automation
- `prove -rQ t/` is the suite, and runs bare: `PERL5OPT` already comes from the
  settings.
- No CI is configured. The suite is run locally in f, at every step, and again in g.

## Validation Criteria
- [ ] `prove -rQ t/` passes, including the new and extended files.
- [ ] TC-1 to TC-9 pass. Each AC is ticked in g with its test names.
- [ ] The Task 243 merge evidence is recorded (`evidence/task-243-merge.diff`).
- [ ] The live backfill evidence is recorded: the pre-backfill scan, `evidence/backfill.diff`
      and the d Step 6b check outputs. `validate --all --strict` returns 0.
- [ ] NFR1 timings are recorded.
- [ ] `cwf-manage validate` is OK, with hashes and modes clean.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Delivered as planned; see `j-retrospective.md` for outcome and variance.

## Lessons Learned
*To be captured during implementation*
