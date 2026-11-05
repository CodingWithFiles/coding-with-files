# Expand backlog-manager modify beyond --priority - Implementation Execution
**Task**: 301 (bugfix)

## Task Reference
- **Tracker ID**: internal-301
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/301-expand-backlog-manager-modify-beyond-priority
- **Template Version**: 2.2
- **Review Anchor**: 3e96ab165d94a7ae12710a7ab303c98f43e59960
- **Reviewers launched**: security

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Owner Decisions Recorded (2026-10-06)
Both were surfaced at the end of the planning phases and accepted by the owner before
this phase started:
- **`CHANGELOG-010` stays an error**, not the warning one reviewer proposed.
- **`retire --allow-duplicate-title`** is added, and the pre-upgrade crash guard matches
  any same-title block under the task. This amends D8, as `d-implementation-plan.md`
  records.

## Implementation Steps (from d-implementation-plan.md)
Steps 1–10 of `d-implementation-plan.md`, all executed. Results per step below.

## Step Results

### Step 1: Library UID primitives (D1–D3)
- **Actual**: `CWF::Backlog` gains `$UID_RE`, `$UID_COMMENT_RE`, `mint_uid`,
  `retired_blocks`, `uid_index` and `validate_uid_uniqueness`.
  - `retired_blocks` is the one fence-aware enumerator. It reports each block's
    first-position UID comment (`uid_idx`, `uid`, `uid_ok`) and any other UID comment in
    the block (`extra_uid_idx`), and its file line.
  - `append_retired_block_tree` takes a UID and demotes the body's unfenced `####` lines.
  - `block_exists_in_retired_tree` is removed.
  - `find_changelog_entry_by_task_num` returns every match.
- Tests: new `t/backlog-uid.t`. It includes the pinned vectors, computed with
  `sha256sum | xxd | base64`, not with the code under test.
- **Deviations**: none.

### Step 2: Validators (D12)
- **Actual**: `BACKLOG-010`, `BACKLOG-011`, `CHANGELOG-008`, `CHANGELOG-009`,
  `CHANGELOG-010` and `GLOBAL-004`. `duplicate_task_message` is the one message builder,
  shared by `CHANGELOG-010` and the lookup's refusal.
- **Deviation**: `BACKLOG-010` and `CHANGELOG-008` are **one warning per file**, giving
  the count and the first line, not one per entry. The live un-backfilled files would
  otherwise print 491 warning lines. D12 fixes the severity and the repair named, not
  the cardinality.

### Step 3: Options and builder (D5, D11, D13)
- **Actual**:
  - `%OPTIONS` plus `%FREE_TEXT_KEYS` drive a strict `parse_args`. Flags refuse a value,
    and value options require one.
  - `check_single_line_values` applies to the inline form as well as the file form.
  - `build_entry` replaces `entry_from_text`. It takes labelled body segments, so an
    error names `--body line N`, `--append-body line N` or `--changes line N`. It also:
    - refuses a UID-shaped body line or subsection;
    - checks expected subsections;
    - refuses kind-validator errors.
- **Deviations**:
  - `--help` / `-h` is handled in `main` **before** parsing, so a help request is never
    refused for an option it would ignore. The existing test passes `--note-file` to
    `add --help`.
  - `help` is therefore not a declared option.
  - The control-character check for carried values was dropped from `build_entry`.
    Option values are checked by `check_single_line_values`; a carried value comes from
    a file that parsed.

### Step 4: `add` (FR9, D2)
- **Actual**:
  - Parses BACKLOG (written) and CHANGELOG (read-only; it must pass the structure
    rules, and a missing file counts as empty).
  - Refuses a duplicate title against either file unless `--allow-duplicate-title`.
  - Mints the UID, then builds the entry with `UID` first in its metadata.
- **Deviations**: none.

### Step 5: `modify` and selection (D6, D7)
- **Actual**:
  - `modify` takes every option in D6. It builds the replacement from the carried
    metadata and body, with the changes applied, and replaces the entry at its index.
  - It refuses a no-op and `--allow-duplicate-title` on a UID-less entry.
  - `resolve_entry` takes `--uid` and refuses more than one selector.
  - `resolve_entry` refuses a UID held by two live entries, listing the candidates with
    their UIDs. It names the task for a retired UID, or returns it for `retire`.
  - `resolve_entry` echoes every value through `printable`, and never echoes a
    malformed `--uid`.
  - `delete` reads CHANGELOG for the retired-UID case.
- **Deviation**: `delete`'s usage dropped "Refuses on inactive (struck-through)
  entries". `cmd_delete` never checked that, so the sentence was false.

### Step 6: `normalise` backfill (D4)
- **Actual**: `cmd_normalise` runs the whole job before writing anything:
  - loads both files;
  - refuses `CHANGELOG-010` up front;
  - converts legacy entries in both;
  - backfills, BACKLOG first, in document order. Blocks are inserted bottom-up within a
    subsection, so the indices stay valid;
  - runs the gates on both files (`_normalise_check`).

  Only then does it write BACKLOG, then CHANGELOG.
  - The report line gains `; N UIDs added` (`to add` on `--dry-run`).
  - It refuses to mint for a UID-less entry whose title a UID-bearing block holds,
    naming `retire`.
- **Deviation**: the `CHANGELOG-010` refusal is an explicit check before the gates,
  rather than relying on the post-validate gate. That gate runs only when a file would
  change, so an already-canonical, duplicated CHANGELOG would have slipped past it. The
  rule and the message are the same.

### Step 6a: Task 243 merge (D16, FR13c)
- **Actual**: committed on its own as `a8a3a0bb`, with
  `evidence/task-243-merge.diff`. The merged block is:
  1. the stub body (`:7424-7504`);
  2. the hand summary (`:7517-7541`);
  3. the Note (`:7506`).

  The stub is removed. Afterwards `validate --all` shows no `CHANGELOG-010` and no
  `GLOBAL-003`. Retired blocks went from 162 to 161.
- **Deviation**: the plan said the Edit tool. I used a one-off scratch script
  (`<scratch>/task-301/merge-243.pl`) that checks 17 line anchors before moving any
  line.
  - The metadata lines run to about 5 KB each. Retyping them through Edit risks an
    unnoticed byte change, while moving exact line ranges does not.
  - It is still a one-off, human-approved merge, and no command was added. The evidence
    diff shows the result.

### Step 6b: Live backfill
Evidence is in `evidence/prescan.txt`, `evidence/backfill.diff` and
`evidence/backfill-checks.txt`.

| Check | Result |
|---|---|
| 1. Pre-scan | 330 BACKLOG entries, 273 task entries, 161 retired blocks. `uid_index` is empty and the lenient raw-byte scan finds 0 lines. |
| 2–3. Dry run, then the run | 330 + 161 UIDs. The byte deltas are exactly 330 × 32 and 161 × 38. |
| 5. Diff contains only UIDs | 491 added UID lines (plus blanks), with 0 other added or removed lines. |
| 6. Counts | Unchanged. `uid_index` holds 491 distinct UIDs. |
| 7. All UIDs bare | 0 suffixed UIDs. |
| 8. Second run | "already canonical" for both files. |
| 9. `validate --all --strict` | exit 0. |

NFR1: the live `normalise` took 0.30 s.

### Step 7: `retire` (D8, D10)
- **Actual**:
  - `changelog_entry_for_task` is the one task-entry route, shared with `changelog`. It
    refuses a duplicated number and bootstraps the stub.
  - `retired_block_present` holds the already-present logic:
    - with a UID: skip when the block has the same UID and title; refuse when the UID
      is under another task or the title differs;
    - with no UID: match the exact title, and refuse two UID-less entries that share
      it.
  - The pre-upgrade guard and `--allow-duplicate-title` are as recorded above.
  - The mint happens after the check.
  - A subtask with no entry is refused, naming `changelog --task=N --title-file=…`.
- **Deviations**: none.

### Step 8: `changelog` (D9)
- **Actual**:
  - `cmd_changelog` checks the given parts with `build_entry` (expected subsections;
    `CHANGELOG-001/002` ignored for a part-built entry), then applies them in place.
  - It inserts Changes and Notable in canonical order, and leaves Retired Backlog Items
    alone.
  - A no-op writes nothing.
  - When the writer itself created the entry, the stub's still-empty
    `Retired Backlog Items` is dropped. A later `retire` recreates it in the same
    place, so both orders give the same bytes; TC-8 tests this.
- **Deviations**: none beyond the empty-stub-subsection detail above, which D9 did not
  cover.

### Step 9: Documentation (D14)
- **Actual**:
  - `retrospective-extras.md` § 8.1 writes the entry through `changelog`, with no
    "one hand Edit". § 8.2 retires by `--uid`.
  - The glossary gains "backlog UID", with its index line.
  - The reference doc gains sections on modify, UIDs, `changelog` and `CHANGELOG-010`.
  - SKILL.md (Edit tool) covers every new option and subcommand, and says to prefer
    `--uid`.
  - `COMMANDS.md` gains `delete` and `changelog`.
  - The stale-text grep for "hand Edit", "edited manually", "No `backlog-manager`
    subcommand writes" and "v1 supports" finds nothing in `.cwf/docs`, `.claude/skills`
    or `COMMANDS.md`.
- **Deviations**: none.

### Step 10: Verify gates
- **Actual**: the sha256 entries for `CWF::Backlog`, `backlog-manager`,
  `skill-doc-retrospective-extras` and `alignment-glossary` were refreshed. Modes were
  restored to `0500` for the script, `0400` for the docs and `0600` for the lib.
  - `cwf-manage validate`: OK.
  - `backlog-manager validate --all --strict`: exit 0.
  - `prove -rQ t/`: **157 files, 3218 tests, PASS**.
- **Pre-existing tests changed**, with no assertion weakened:
  - `find_changelog_entry_by_task_num` callers now handle the list return.
  - The `block_exists_in_retired_tree` test is rewritten against `retired_blocks`. It now
    also asserts the exact-title match and the `####` demotion.
  - D15 now expects the demoted `##### Detail four`.
  - The CHANGELOG-005 strict check adds `--all`, because `BACKLOG-010` is escalated too.
  - The unknown-key message and the subtask refusal regexes are updated to the new
    messages.
  - The Task 299 layout tests (B9–B19) use UID-bearing fixtures (`with_uids`), so they
    measure layout only. B19's dry-run line number moves from 13 to 14 accordingly.

## Blockers Encountered
None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met, except the j-phase items: the two
      source entries are retired under 301 through the retrospective's Step 8, as
      planned
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable), with the
      deviations above
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (none deferred)

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/changeset-reviews/implementation-exec/3e96ab165d94-1791274976/security.md`

This is the Pass 2 round, an owner-directed re-review of the code. The Pass 1 security
report is `changeset-reviews/implementation-exec/3e96ab165d94-1791273226/security.md`.

### Best-Practice Review

**State**: findings

Report: `implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/changeset-reviews/implementation-exec/3e96ab165d94-1791273226/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/changeset-reviews/implementation-exec/3e96ab165d94-1791273226/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/changeset-reviews/implementation-exec/3e96ab165d94-1791273226/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/changeset-reviews/implementation-exec/3e96ab165d94-1791273226/misalignment.md`

## Review Dispositions
The round reviewed the changeset up to the Step 10 state. The fixes below were applied
after it, then re-verified: `prove -rQ t/` 157 files / 3219 tests PASS, `cwf-manage
validate` OK, live `validate --all --strict` exit 0, and live `normalise` a no-op.
*(Corrected in Pass 2.)* An earlier sentence here said the g-phase review covers this
delta. It does not: the fixes landed in this phase's own checkpoint (`495f7617`), which
became g's review anchor, so g's window starts after them. Pass 2 below reviews them.

**Applied:**
- **Security 1 + best-practice 2.** `retire` echoed a BACKLOG UID it never validated,
  including inside a paste-ready `delete --uid=…` command.
  - A new `entry_uid` refuses a malformed, misspelt or doubled UID (BACKLOG-011) before
    any message or write, in `retire` and `modify`.
  - The value is never echoed. Tested with a `$(touch pwned)` UID.
- **Security 2.** `--note` now refuses a UID comment (FR8a).
- **Security 3.** The doc-example smoke test asserts that every file it writes is under
  the fixture's scratch directory.
- **Robustness 1–2.** This was a data-loss path.
  - The UID-less retire fallback treated any same-title block under the task as a
    crashed retire, and deleted the entry without recording it.
  - It now does so only when `block_holds_entry` shows that the block's text, less its
    UID comment and Note, is what retiring this entry would write.
  - Otherwise it refuses, naming a rename or `--allow-duplicate-title`.
  - `normalise`'s message also names the different-entry case. Both are tested.
- **Misalignment 1.** The inline free-text check now uses `CWF::Common`'s
  `$LINE_BREAKING`, the file form's own rule:
  - one-line values also refuse U+2028 and C1 controls;
  - multi-line values refuse control characters other than tab and newline.

  An existing TC-B8 case now gets that message for inline CRLF.
- **Best-practice 2.** The option-name regex takes `/a`. Tested with a U+200D option
  name.
- **Misalignment 2 + improvements 1.** `_ensure_retired_subsection` is generalised to an
  exported `ensure_subsection($entry, $name)`, ranked by `@CANONICAL_SUBSECTIONS`.
  `retire` and `changelog` share it. The script no longer imports the list.
- **Misalignment 3 + improvements 4.** One recogniser for the UID key, `uid_nodes`
  (any spelling), is used by validate, the index and the backfill. `valid_uid` is the
  well-formed reader for writers.
- **Improvements 3.** `serialize_entry_body` is split out of `_serialize_entry`.
  `modify` uses it, so a carried body has exactly the serialiser's layout.
- **Improvements 5 (part).** `changelog` makes one task lookup, not two.
- **Misalignment 4.** The glossary links `[slug](#slug)`.
- **Best-practice 1.** The dead `is(...) if 0` assertion is replaced by a real case: an
  already-set value alongside a change.
- **Best-practice 7–8.** The SKILL `description` names the new intents. Its UID
  paragraph is cut to the operative rule, with a pointer to the reference doc.

**Not applied:**
- **Improvements 2** (stop `bootstrap_changelog_entry` creating the empty subsection):
  D9 keeps the bootstrap stub unchanged, and TC-U1–U3 pin it. The two-line strip in
  `changelog` is the smaller change.
- **Improvements 5, rest:**
  - `refuse_duplicate_title` already reads clearly.
  - An `_is_blank` helper across six pre-existing regex sites is churn outside this
    task.
- **Best-practice 3:** `retired_block_present` now takes named arguments.
  `append_retired_block_tree`'s fifth positional argument follows its existing
  signature, which its test callers use.
- **Best-practice 4–6:** these follow existing precedent (`our` regex exports,
  `grep`-for-existence, postfix `unless`). Changing them would be a codebase-wide
  style pass.

## Pass 2 Results
The owner directed this pass on 2026-10-06: a security re-review of the fixes applied
after the Pass 1 review, limited to source and test files, plus the correction marked
above under Review Dispositions.

### Changeset and the over-cap halt
- `security-review-changeset` from this phase's anchor (`3e96ab1`) exited 2: 42 files,
  2046 production lines against a cap of 2000. The halt is recorded below.
- The helper reported it as non-narrowing (exit 4), because f was already checkpointed.
- **Route taken: Review.** This is the owner's instruction: split the changeset to code
  only and review it.
  - The slice is `git diff 3e96ab1..495f7617` over `Backlog.pm`, `backlog-manager` and
    `t/`: 2,680 diff lines.
  - Docs, data, wf files and evidence are excluded.
  - Its disclosure was passed to the reviewer.
- One security reviewer reviewed the slice in one run. I did not split it into two runs,
  for two reasons:
  - two runs would write the same capture file, and monotonic capture refuses the
    second;
  - the slice is a quarter of the 9,268-line Pass 1 changeset.

### Review outcome: `findings`. Both were applied.
- **Confirmed fixed**:
  - Security 1, in `retire`/`modify` via `entry_uid`: GLOBAL-004, CHANGELOG-009,
    BACKLOG-011 and `--uid` all echo safely.
  - Security 2: the `--note` UID comment.
  - Security 3: the doc-test containment.
  - The `/a` and `$LINE_BREAKING` fixes.
- **Finding 1 (applied)**: `resolve_entry`'s ambiguous-match list still printed each
  candidate's raw file UID as a paste-ready `--uid=…`. `printable` leaves `$(…)` intact,
  and `delete` never reaches `entry_uid`.
  - The list now shows only a `valid_uid` value, or "malformed UID (BACKLOG-011)".
  - Tested for `delete` and `modify` with a `$(touch pwned)` UID: flagged and not echoed.
- **Finding 2 (applied)**: the doc-test containment check now also refuses a `..`
  segment.
- Re-verified:
  - `prove -rQ t/`: 157 files, 3219 tests, PASS;
  - `cwf-manage validate`: OK, with the `backlog-manager` sha256 refreshed and its mode
    restored to 0500;
  - live `validate --all --strict`: exit 0.
- **Not independently reviewed**: the finding-1 fix itself, which is 8 lines in
  `resolve_entry`, plus its test. A further security run in this round would be refused
  by monotonic capture, because the on-disk report is already `findings`.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned step is delivered: modify's full option set, backlog UIDs end to end,
the `changelog` writer, the duplicate-task rule, the Task 243 merge (`a8a3a0bb`) and the
live backfill (330 + 161 bare UIDs, a diff containing only UIDs, a no-op on re-run, and a
strict validate that passes). Five reviewers returned findings, and the substantive ones
are fixed above. The full suite passes.

## Lessons Learned
See `j-retrospective.md` § Key Learnings.

## Review: Owner Choice (Reviewed)

**State**: reviewed

Owner-directed review: code-only slice (Backlog.pm, backlog-manager, t/) security-reviewed in Pass 2; both findings applied

```text
window 3e96ab165d94a7ae12710a7ab303c98f43e59960 phase f production 2046 cap 2000 files 42
digest d1fe1bd931aa
```
