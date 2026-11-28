# v2.2 migration fixes - Design
**Task**: 313.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.2-v22-migration-fixes
- **Template Version**: 2.2
- **Review Anchor**: aeba2783fad7f4b44aca1e31db3e9e8561dac8d4
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define architecture and design decisions for v2.2 migration fixes.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- `.cwf/scripts/migrations/migrate-v2.1-to-v2.2`: changes — `owner_confirms` (FR1), the
  stopped-run branch of the main loop (FR2), the report branch and `plan_tree`'s reason
  source (FR3). Everything else stays: the closure gate, the waiver carry rule, the
  clean-tree check, `roll_back`.
- `migrate_round_record` in `.cwf/lib/CWF/TaskState.pm`: changes — one argument (FR4).
- `cwf-manage validate`: stays — FR4 carries the fields forward, so there is no loss to
  report (b- owner decision).
- `t/migrate-v21-to-v22.t`: changes — new cases (e-).
- `.cwf/security/script-hashes.json`: changes — sha256 of each edited recorded file.
- Added, not named in a-: `.cwf/lib/CWF/IO.pm` gains the terminal read (NFR3) and
  U+061C in `display`'s escape class (D6, owner decision); stays otherwise.

### Architecture Choice
- **Decision**: four local edits inside the existing script and converter, plus one
  `CWF::IO` function. No new module, no new record field, no new planner pass.
- **Rationale**: each defect is one branch or one dropped argument; the record format,
  gate and carry rule are correct and are reused as they are.
- **Trade-offs**: Simple and Efficient are served at no cost to Correct. The one added
  path (the controlling-terminal read) is the owner's choice of Useful over Simple (b-
  Trade-offs).

### Technology Stack
- Core Perl, as the script and modules already are. No new dependency.

## System Design
### Component Overview
- **D1 `CWF::IO::read_tty_line($prompt)`** (FR1, NFR3): croaks unless called in list
  context, taking the file reads' shape (`read_bytes`, `read_text`) because it must
  return a reason; `read_stdin_line` and its scalar return stay as they are. Opens `/dev/tty` with three-argument `open`,
  read-write, `:raw`; writes `encode_text($prompt)` and flushes; reads one line. Returns
  `($line, undef, undef, undef)`, or `(undef, $why, undef, $detail)` (the file reads'
  slots: `$detail` fourth) with `$why` a token as the
  module's other reads use: `no-terminal` (the open failed; `$detail` is `$!`),
  `write-failed` (the print or flush failed, returned before any read; `$detail` is
  `$!`), or `eof`. The caller owns the prose. `read_stdin_line`'s body becomes
  `_read_line($fh, $name)`, which both call, so the answer is decoded the same way
  (invalid UTF-8 → U+FFFD). Taking the handle in `_read_line` lets a test drive the EOF
  and decode cases without a terminal.
  - Trade-off: one function and one shared helper (Simple, small cost) against a second
    decoder that could drift (Correct).
- **D2 `owner_confirms`** (FR1, NFR4): tests, in order:
  1. `-t STDIN`, before anything touches the terminal. Refusal: "N closure refusal(s)
     waived; the owner confirms them by typing at a terminal, and stdin is not one: run
     --write yourself in your own terminal, not through an agent or Claude Code's `!`
     prefix (its output may be piped)".
  2. The tree's name prints safely (`display($tree) eq $tree`). If not, refuse: "its
     directory name does not print safely, so it cannot be confirmed; rename it or
     --exclude it". The owner then never types, or is shown, a name the terminal could
     render as something else.
  3. `read_tty_line`, the prompt built from `display` forms only. `no-terminal`,
     `write-failed` and `eof` each refuse with their own condition ("no controlling
     terminal", "cannot write to the terminal", "no answer (end of input)") and the same
     remedy.
  4. Match and the existing HEAD / tree / record rechecks, unchanged.
  Every `"$tree: …"` line the main loop prints, including D3's and D4's, prints the
  tree through `display` (today they print it raw).
  The `-t STDOUT` test goes. The comment loses "the same inline test cwf-manage's owner
  commands use" and says the migration departs from it so piped output works (owner
  decision); "friction, not a control" stays.
- **D3 stopped-run message** (FR2, NFR2): two checks at the main loop's top, both
  reading `record_state($tree, 1)` (HEAD's record, its state and presence included):
  - **Committed stopped run**, checked for every tree before `plan_tree`, whatever the
    working copy holds: HEAD's state `writing` means a stopped run's output was
    committed. Write nothing, set `EX_WRITE`, and print "revert the commit that added
    the stopped run's output, keeping later changes, commit the revert, then re-run".
    The plan reads its inputs at HEAD, so the undo must be a commit; and a deleted or
    edited working record must not let the plan re-read its own partial output, which
    would turn converted round records `unverifiable`. This also covers the case b-
    robustness-3 declined, now that it costs one branch.
  - **Stopped at another commit** (the working copy's state is `writing`, as now)
    prints only the remedy that applies:
  - HEAD's state `git-failed` or `unreadable`: the cause text from the file-scope
    `%cause` map (D4), then D4 refusal 2's remedy (commit a valid record, or remove the
    committed one) and "restore the tree's files to HEAD", then "re-run". No
    restore-the-record advice, which would only lead to that refusal.
  - HEAD holds a readable record: "restore the tree's files and its migration record to HEAD";
    holds none: "restore the tree's files to HEAD and remove its migration record".
    Presence comes from the bytes, not the parse: `record_state` returns a `present`
    key (HEAD's blob exists), so a committed record with no `State:` line is still a
    record, and `git-failed` stays separate.
  - The untracked files the stopped run created: `changed_paths` also returns, from the
    status walk it already does, the `??` paths named `migrated` or `blank` directly
    under a `<family>-reviews/<phase>/` directory (the only files `plan_records`
    creates). Any other untracked file is not listed; the clean-tree refusal names it on
    the re-run, so that refusal changes too: `changed_paths` keeps raw paths and the
    refusal (line 169) prints each through `display`, as does the `unreadable` listing
    (line 222). One line each, through `display`, under "then remove these untracked
    files it created:".
  - Kept: "do not commit them", then "re-run".
  - No command is printed, neither `git restore` nor `rm`: each step is said in words
    and its paths listed through `display`, one per line.
  - Trade-off: a listing (Useful) against a few lines in `changed_paths` (Simple); no
    second status pass, no stopped-run planning (owner: no planner check).
- **D4 report branch** (FR3): `plan_tree` returns, beside the items, the record's
  disposition, computed once from `record_state($tree)` (working) and
  `record_state($tree, 1)` (HEAD), checked in this order:
  1. Working copy present but `unreadable`: write nothing; "migration record not
     written: the working copy is not valid UTF-8; fix or remove it". Checked first, so
     an undecodable uncommitted record is never overwritten.
  2. HEAD `unreadable` or `git-failed`: write nothing; "migration record not written:
     the committed record cannot be read (<cause>); commit a valid record, or remove the
     committed one, then re-run". The cause text comes from the
     `%cause` map `plan_tree` already holds (lines 330–331), moved to file scope so both
     messages use it.
  3. HEAD holds none (by D3's `present` key): write as now.
  4. Otherwise compare text with text: the planned record is rendered by
     `write_record`'s formatter (split out as `record_text`) and compared with the
     working copy's decoded text, after removing from both only the `- state:` and
     `reason:` lines, the two the state change and the owner legitimately alter. Every
     other line the plan produces is covered (ids, `kind`, `file`, `found`, `options`,
     `## Changes`, `## Untouched`), so the record the owner merges never describes an
     older plan. The working copy was written by the same formatter, so a lossy
     round-trip cannot arise; a hand-edit outside `reason:` counts as a difference and
     is rewritten, which restores only what the migration writes and never touches a
     reason. No parser is split out. Equal: write nothing. Not equal, or the working
     copy absent: write the record.
  Both refusals set `EX_WRITE`, as a record not written does today.
  - Fallback: when the working copy is absent, `plan_tree` uses HEAD's parsed record in
    place of `$working`, reasons and `found` together, so the waiver rule compares
    against HEAD's `found` and a waiver HEAD holds survives. The disposition (step 4's
    "absent → write") is decided from the real working-copy state before the
    substitution. Whole-record fallback, not per item, so a reason the owner deleted is
    not brought back. A waiver whose `found` changed is still cleared and named
    (security-1/robustness-1 of b- round 2).
  - After the branch, when HEAD holds a record, the working copy's bytes differ from
    HEAD's, and neither refusal fired: "record differs from HEAD; commit it, then run
    --write". Nothing says restore.
  - The summary line is printed in every case, from the plan as now, with "record
    unchanged", "record written" or "record not written" in place of today's bare path.
  - Trade-off: a filtered text comparison (Simple, small cost) instead of comparing
    bytes, which would rewrite the record whenever an item's `state` changes from open
    to resolved — the reported defect.
- **D5 `migrate_round_record`** (FR4, NFR4): the lens list passes
  `$rec->{lens_detail}{$_}` as each pair's third element. `compose_round` already
  writes it through `_lens_detail_text` for a `findings` lens and ignores it otherwise;
  `_round_parse` already fills `lens_detail` under v2.1. Count, `security` list and body
  bound come only from the parsed, verified v2.1 record. The `unverifiable` path is
  untouched.
- **D6 `display` escapes U+061C** (NFR2; owner decision 2026-11-27, c- round 2
  security-2): `$DISPLAY_ESCAPE` in `CWF::IO` gains U+061C ARABIC LETTER MARK, the one
  Trojan Source bidi control it missed. Every `display` caller gains it; D2's
  "prints safely" test and D3's listings rely on it.
  - Trade-off: one character in a shared class (Correct) against a change outside the
    migration (Simple, negligible): `IO.pm` is already edited and rehashed here.

### Data Flow
1. Main loop → `record_state` (working, HEAD) → stopped-run branch (D3) or `plan_tree`.
2. `plan_tree` → items + reason source + disposition (D4) → report branch writes or
   not → summary and commit advice.
3. `--write` with waivers → `owner_confirms` (D2) → `read_tty_line` (D1) → rechecks →
   writes; round records pass through `migrate_round_record` (D5).

## Interface Design
### API Endpoints
- None (CLI script; flags unchanged). New exported function:
  `CWF::IO::read_tty_line($prompt) → ($line, undef, undef) | (undef, $why, $detail)`,
  list context only.

### Data Models
- Migration record: unchanged format.
- Round record: unchanged v2.2 grammar; `lens <name> findings [n] [security …] [body l h]`
  now carries the fields a v2.1 record held.

## Constraints
- Core Perl; every edited recorded file (`migrate-v2.1-to-v2.2`, `TaskState.pm`,
  `IO.pm`) has its sha256 refreshed in the same commit, mode within its ceiling.
- Every path and tree name a changed message prints goes through `display`, which
  also escapes C1 and bidi controls (NFR2); no changed message prints a command.
- Stdin test before any terminal access (NFR4).

## Decomposition Check
- [ ] **Time**: No.
- [ ] **People**: No.
- [ ] **Complexity**: Four small edits in one script, one converter, one IO function.
- [x] **Risk**: D2 and D5; covered by review and tests.
- [ ] **Independence**: Yes, but each is small.

One signal: no decomposition.

## Validation
- [ ] Design review completed
- [ ] Integration points verified against the code read for this phase

## Review: design

Run key: `47105caa6cf5-1795809356`

### Security Review

**State**: no findings

Summary: last round's fixes are in place: the clean-tree and unreadable-file listings now print paths through the full display sanitiser, which gains the Arabic letter mark; the new remedy wording, presence check and record comparison add no attack surface

### Best-Practice Review

**State**: no findings

Summary: the terminal read and the record comparison follow core Perl I/O practice: three-argument open, every write and flush checked, raw read with explicit decoding, a handle argument that tests can drive, and reused formatter and parser

### Improvements Review

**State**: findings

Summary: the record-unchanged check could compare the rendered plan text with the working copy, ignoring only the state and reason lines, instead of splitting out and extending the record parser; this also covers fields the planned comparison skips

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.2-bugfix-v22-migration-fixes/plan-reviews/design/47105caa6cf5-1795809356/improvements.md`

### Robustness Review

**State**: findings

Summary: the committed-stopped-run check fires only while the working record says writing, so deleting that record lets the migration re-plan its own committed partial output and mark converted round records unverifiable; an unreadable committed record is sent through a restore that only reaches the later refusal

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.2-bugfix-v22-migration-fixes/plan-reviews/design/47105caa6cf5-1795809356/robustness.md`

### Misalignment Review

**State**: findings

Summary: the record comparison is said to reuse the existing record parser on the change and untouched lists, but that parser does not read those lists, so it must be extended or a stale change list is still missed

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.2-bugfix-v22-migration-fixes/plan-reviews/design/47105caa6cf5-1795809356/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 313.2
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*

## Review: Owner Choice (Re-review)

**State**: re-review

```text
round d91345ffb06c-1795808299 digest-of-round 3074f44f5778
digest 0bc3dbcbbb5e
```
