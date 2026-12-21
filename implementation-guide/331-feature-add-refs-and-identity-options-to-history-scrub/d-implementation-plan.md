# add refs and identity options to history scrub - Implementation Plan
**Task**: 331 (feature)

## Task Reference
- **Tracker ID**: internal-331
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/331-add-refs-and-identity-options-to-history-scrub
- **Template Version**: 2.2

## Goal
Implement `--refs-from=FILE` and `--identities` for `cwf-history-scrub rewrite`, the detached-`HEAD` fix and the strict report and map reads, as [c-design-plan.md](c-design-plan.md) D1–D5 decide, meeting [b-requirements-plan.md](b-requirements-plan.md) FR1–FR9 and AC1–AC10.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends Simple (about 150 lines more in one owner tool, two more report kinds) and a little Efficient (one extra gc on a selection run, scanner runs per distinct name and address on an identity run); buys Correct (the selection, identity, detached-`HEAD` and lost-file guarantees) and Useful (the two options the downstream project asked for).
- **Expected size**: 160
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/cwf-history-scrub` — options, usage and header comment; D1 selection; D2 identity redaction; D3 detached `HEAD` and the reachable-old-commit check; D4 report option and strict reads; D5 identity scan; fixed messages for both ref transactions.

### Supporting Changes
- `t/history-scrub.t` — the subtests e- plans (AC1–AC8, AC10), and one fixed-date fixture for AC7.
- `.cwf/security/script-hashes.json` — the helper's sha256, refreshed by the hash-updates convention once the helper is final.

Nothing is deleted.

## Implementation Steps
Every stop below goes through `stop()` (exit 1) after the clone, or `return fail2()` (exit 2) before it, and no message holds a ref name, a FILE line or an identity value (FR7): line numbers and object ids only.

Every new git call names its wrapper:
- History and ref reads go through `git_read` (pinned: no replace refs, grafts or shallow file; any non-zero exit stops).
- A read whose non-zero exit is an answer uses `pinned_git` and reads the code.
- A change to DEST whose stderr could name a ref goes through a new `git_quiet($why, $stdin, @args)` (`$stdin` undef for none). It is `git_ok` with stderr captured and dropped, and it stops with the fixed `$why`. Both `update-ref --stdin` transactions and every `reflog expire` / `gc` pair use it.

### Step 1: AC7 baseline first (FR6)
- [ ] Add the fixed-date fixture to `t/history-scrub.t`: `create_git_repo(..., unborn => 1)`, content with the term but no path from the temporary directory (a path would change the ids per run), commits through `commit_all` with fixed epochs, an annotated tag with fixed `GIT_COMMITTER_DATE`, and the branch named explicitly (`checkout -b`), not left to git's default.
- [ ] Run the unchanged tool on it (the helper is byte-identical to the Baseline Commit's, `git diff 499fd6d8 --` is empty) and record DEST's ref ids, report and map into the subtest as literals. The subtest asserts them; it never runs old code.

### Step 2: Options and usage (NFR2)
- [ ] `Getopt::Long` gains `refs-from=s@` and `identities`. More than one `--refs-from` is a usage error, and so is either option on `verify` (exit 2), as `--reseal-broken` is.
- [ ] Update `$USAGE` and the header comment: both options, the identity stop's reason (non-UTF-8: convert the history first), the new `verify` checks, and the exit-2 case for FILE.

### Step 3: D1 — selection
- [ ] `read_refs_file($path)` → `(\%listed)` or `(undef, $why)`, called at the top of `rewrite()` (after `main`'s integrity check, before the clone) as `return fail2($why)`. It reads with `read_bytes` (unreadable is a `$why`), splits the lines, drops blanks, and requires each line to start `refs/` and pass `check-ref-format` (`capture_git`, stderr captured and dropped). Exit 1 gives "--refs-from line <n> is not a full ref name"; any other non-zero exit is a fault `$why`. Duplicates are removed, and none left is a `$why`.
- [ ] `detached_head()`, called once in `rewrite_clone` right after `remote remove`, on every run; its results are kept in `$R{head_ref}` (the branch `HEAD` names, or undef) and `$R{head}` (the detached commit, or undef), which `select_refs` and Step 5 read; nothing else reads `HEAD`:
  - `pinned_git` `symbolic-ref -q HEAD` exit 0 → its output is `$R{head_ref}` (a branch, or unborn); exit 1 → detached; any other exit stops ("reading HEAD failed").
  - Detached: `pinned_git` `rev-parse --verify -q HEAD` gives the raw id, and `git_read` `cat-file -t <id>` must say `commit`: the id is returned. Anything else stops ("HEAD is detached at an object that is not a commit").
- [ ] `select_refs(\%listed)`, right after `detached_head()`:
  - one `git_read` `for-each-ref --format=%(refname)`; a listed name not in it stops, by line number. A mirror clone stores every symbolic ref but `HEAD` as a plain ref (probed at d- review: `refs/heads/alias -> refs/heads/main` arrives as a plain `alias`), so the clone holds no other symbolic ref and none is checked or handled;
  - `$R{head_ref}` set, present in the `for-each-ref` list and not listed → stops;
  - detached: one `git_read` `for-each-ref --contains=$R{head} --format=%(refname)`, no patterns, intersected with the listed set in Perl; empty intersection stops;
  - `git_quiet` with stdin: one `update-ref --stdin` transaction deleting every unlisted ref ("removing the unlisted refs failed");
  - `git_quiet` `reflog expire --expire=now --all` and `gc -q --prune=now`.

### Step 4: D2 — identity redaction
- [ ] `transform_identity($value, $id)`: `\n` → stop; NUL or not UTF-8 → stop with the reason; split on the last `<…>` into name, address and rest; each part through `redact_part`, memoised in `$R{ident}` per part, which calls `fix_clear` (an undef result stops with its reason, as `transform_text` does at line 948) and, only when the part changed, strips `<` and `>` from it; no `<…>` → whole value through `redact_part`, changed → stop; result checked against `\A[^<>\n]*<[^<>\n]*>` before rest.
- [ ] `rewrite_commit` (`author`, `committer`) and `rewrite_tag` (`tagger`) call it only when `$o{identities}`; a changed value notes `identity\t<old id>`.

### Step 5: D3 — detached `HEAD`
- [ ] In `rewrite_clone`, `$R{head}` (when set) joins `%is_commit`. The ref transaction prepends `option no-deref` and `update HEAD <new> <old>` when that commit changed.
- [ ] The existing transaction goes through `git_quiet` with stdin and the fixed "moving the refs failed" (replaces today's stderr pass-through at line 291); the existing `reflog expire` and `gc` after it (lines 294–295) go through `git_quiet` too, since their failure could also name a ref.

### Step 6: D4 — report and strict reads
- [ ] `write_report` adds `option\tidentities` through `note` when the option is on.
- [ ] `verify`: report and map read with `read_bytes`; missing or unreadable → fail naming the file; each line matched against the D4 patterns; malformed → fail naming the file and line number. The parsed map feeds the check below; the parsed report feeds Step 7.
- [ ] In `verify`, every map line of type `commit` or `tag` with new ≠ old is looked up in the existing `rev-list --objects --all` listing; a hit fails, naming the old id.

### Step 7: D5 — identity scan
- [ ] `verify_roots` returns, beside the roots, a hash of identity value → first object, taken from the commit and tag data it already reads, parsed with `split_headers` as the rewrite parses it (author and committer of each commit; tagger of each tag on each chain), so continuation lines join exactly as D2 saw them.
- [ ] When the report holds `option\tidentities`: the acceptance-record check (`diff-index --cached --quiet HEAD -- .privgrep-allow` through `pinned_git`: exit 1 fails, other non-zero is a fault; unborn `HEAD` with the file in the index fails); values with `\n` or not text fail by object; the rest written sorted as `i:<value>` lines, 0600, with `write_bytes` under `DEST/.git/cwf-history-scrub/`, scanned once in `message` mode with the tool's capture pattern (lines 181–182: `my $r = eval { …; 1 }; my $e = $r ? undef : $@;`), then the file unlinked, then `die $e if $e`; a result with `ran` false pushes its `broken` reason onto `@fail`, as line 1060 does for the history scan, so a broken scanner never reads as clean; each finding fails naming the object (from its line number), rule and id.

### Step 8: Hash and gates
- [ ] Refresh the helper's entry in `.cwf/security/script-hashes.json` per `.cwf/docs/conventions/hash-updates.md`; mode stays as recorded.
- [ ] `prove -rQ -j16 t/` and `cwf-manage validate` (AC9).

## Code Changes
None illustrated: each step names its existing pattern (`transform_name`'s memo, `transform_ref`'s `check-ref-format` call, the line-289 transaction, `verify_roots`' tag loop, `write_report`'s `write_bytes`), and the design states the rules.

## Test Coverage
**See e-testing-plan.md for complete test plan.** The design's four integration points are each confirmed by an e- test, not a separate probe: `gc --prune=now` on the mirror pack (AC1), `update-ref --stdin` `option no-deref` (AC10), `fix_clear` on a name and an address including an unnamed term (AC3), and `scan(… 'message' …)` over the `i:` lines (AC6).

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All eight steps done. The tool changed by 344 lines against 160 expected.

## Lessons Learned
The size estimate counted the options and missed most of the checks and stops around them.
