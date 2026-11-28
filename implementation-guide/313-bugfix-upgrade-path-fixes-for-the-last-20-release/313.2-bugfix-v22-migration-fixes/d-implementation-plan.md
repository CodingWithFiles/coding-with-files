# v2.2 migration fixes - Implementation Plan
**Task**: 313.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.2-v22-migration-fixes
- **Template Version**: 2.2
- **Review Anchor**: 6a52e8e16b17e149f931a276195711073673a0bd
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Implement v2.2 migration fixes following the approved design and requirements.

## Trade-offs
- **Spends / buys**: spends a little Simple (one IO function, two split-out helpers, four
  message branches) and buys Correct (no lost waiver, no dropped round check, no
  overwritten reason, no unescaped name) and Useful (each refusal names its remedy).
- **Expected size**: 150
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/IO.pm` — D1 `read_tty_line` and the shared `_read_line` (exported
  `read_tty_line`); D6 `\x{061C}` in `$DISPLAY_ESCAPE`.
- `.cwf/lib/CWF/TaskState.pm` — D5: `migrate_round_record`'s lens list passes
  `$rec->{lens_detail}{$_}` as the third element (line 5173).
- `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` — D2 `owner_confirms`; D3 the two
  stopped-run checks and `changed_paths`' extra return; D4 the report-branch
  disposition, `record_text`, the HEAD fallback, `%cause` at file scope; `present` in
  `record_state`; every `"$tree: …"` line and the clean-tree and unreadable listings
  through `display`.

### Supporting Changes
- `.cwf/security/script-hashes.json` — sha256 of the three files above, same commit;
  modes unchanged.
- `t/io.t` — `read_tty_line` / `_read_line` cases and U+061C in `display`.
- `t/migrate-v21-to-v22.t` — the FR1–FR4 cases e- lists.

## Implementation Steps
### Step 1: IO (D1, D6)
- [ ] Factor `read_stdin_line`'s body into `_read_line($fh, $name)`; `read_stdin_line`
  calls it on STDIN, its scalar return unchanged.
- [ ] Add `read_tty_line($prompt)`: croak unless `wantarray`; three-argument `open` of
  `/dev/tty` `+<` → `(undef, 'no-terminal', undef, $!)`; `binmode :raw`; print
  `encode_text($prompt)` and flush, failure → `write-failed` with `$!`; `_read_line`;
  undef → `eof`. Close the handle on every path. Export it.
- [ ] Add `\x{061C}` to `$DISPLAY_ESCAPE`.
- [ ] Tests in `t/io.t` first (fail before, pass after): `_read_line` on an in-memory
  handle (line, EOF, invalid UTF-8 → U+FFFD); scalar-context croak; `display` escapes
  U+061C; `no-terminal` in a forked child that has called `POSIX::setsid` (no
  controlling terminal) and leaves by `POSIX::_exit`. No test calls `read_tty_line`
  with a controlling terminal attached, so `prove` from a terminal never waits on it;
  the prompt paths run under script(1) only.

### Step 2: Round converter (D5)
- [ ] Test first: a v2.1 round record with `findings 3 security 1,2 body 120 <hash>`, and
  the partial forms, converts with the same lens line; an edited body fails the reader.
- [ ] Pass `$rec->{lens_detail}{$_}` in `migrate_round_record`.

### Step 3: Migration script
- [ ] `record_state` returns `present`: at HEAD, the blob exists; in the working tree,
  `read_bytes`' `$why ne 'absent'`. A working record that exists but cannot be read
  (permission, symlink, not a file) gets state `unreadable`, so D4 step 1 refuses
  rather than overwriting it. `record_state` keeps the cause as a `why` key:
  `read_bytes`' detail (its fourth value, e.g. "Permission denied") where it gives
  one, else its token (`symlink`, `not a regular file`), or `not valid UTF-8` for a
  decode failure. D4 step 1's refusal names it: "the working copy cannot be read
  (<why>); fix or remove it". Move `%cause` to file scope.
- [ ] Split `write_record`'s text building into `record_text($tree, $p, $state)`;
  `write_record` calls it.
- [ ] D3: before the stopped branch, HEAD state `writing` → revert-commit message,
  `EX_WRITE`, next. In the stopped-at-another-commit branch, the remedy by HEAD's
  state (`git-failed`/`unreadable`, present, absent) and the `migrated`/`blank`
  untracked listing that `changed_paths` now returns.
- [ ] D4: the ordered disposition (working unreadable; HEAD unreadable/git-failed;
  absent at HEAD; filtered text comparison); HEAD fallback for an absent working copy;
  the commit advice when no refusal fired; summary word unchanged / written / not
  written; `EX_WRITE` on refusal.
- [ ] D2: `owner_confirms` order (stdin, safe name, `read_tty_line`, rechecks); drop
  `-t STDOUT`; correct the comment.
- [ ] Every per-tree line goes through one helper, `tree_line($tree, $text)`, which
  takes one line of text, prints `display("$tree: $text")` and appends the `\n`
  itself; continuation and listing lines are separate prints, each through `display`.
  "Every per-tree line" includes the two `printf` summaries (lines 179 and 217), which
  format their text first and then pass it to `tree_line`. The whole line, not just
  the tree name, is escaped, so a
  reason carrying a path (`roll_back`'s 614 and 618 at line 152, a write failure, a
  record cause) is escaped at one choke point. `display` is idempotent (it does not
  escape a backslash), so text already displayed is unchanged. `changed_paths` builds
  its `@dirty` listing with `display` in place of `diag_path` (lines 588, 597); its
  `(git: …)` entry keeps `error_line`'s first-line rule and passes the result through
  `display` (581), the `?` form there being git's own text, not a path; `@dirty` is display-only, as every caller treats it, and
  `roll_back` keeps using the raw `%head` keys. That one edit covers the clean-tree
  refusal (169), `roll_back`'s message (611, printed at 152) and D3's new untracked
  `migrated`/`blank` listing, which prints each path through `display`, one per line,
  and no command. The unreadable listing (222) swaps `diag_path` for `display`.
- [ ] Tests per e- before each change, failing first; revert-and-run each new
  regression test once to confirm it fails without its fix (313.3 lesson).

### Step 4: Hashes and checks
- [ ] Refresh the three sha256 entries; restore working modes to recorded.
- [ ] `prove -rQ t/` green; `cwf-manage validate` OK.

## Code Changes
See c- D1–D6; no pseudocode beyond it.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

## Review: implementation

Run key: `d5becb3d35da-1795810008`

### Security Review

**State**: no findings

Summary: last round's raw-path finding is applied: every per-tree terminal line, roll-back failure reasons included, now goes whole through the display sanitiser, which is safe to apply to already-escaped text; nothing else in the plan adds unaddressed attack surface

### Best-Practice Review

**State**: no findings

Summary: the single whole-line display helper, the unreadable-record cause in refusals and the terminal-read helper follow core Perl I/O and test-first practice; dropping the stdout terminal check is deliberate under the core-modules-only rule

### Improvements Review

**State**: no findings

Summary: the new per-tree print helper is the smallest way to sanitise every per-tree line, since the reasons come from several places, and the record's read-failure cause reuses the token the file read already returns; nothing in the plan is surplus

### Robustness Review

**State**: findings

Summary: the report and written summary lines print the tree name raw because they use a format string the per-tree escaping step does not name; the unreadable-record refusal would say "cannot be read (unreadable)" for a permission failure; escaping the whole line also escapes line breaks, so multi-line messages would collapse

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.2-bugfix-v22-migration-fixes/plan-reviews/implementation/d5becb3d35da-1795810008/robustness.md`

### Misalignment Review

**State**: no findings

Summary: last round's fix is applied (the git-error row keeps its first-line rule, then the full display sanitiser); the new per-tree print helper and the unreadable-record cause reuse existing sanitiser and read-failure tokens without duplicating any existing mechanism

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 313.2
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
