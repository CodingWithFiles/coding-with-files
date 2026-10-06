# Expand backlog-manager modify beyond --priority - Implementation Plan
**Task**: 301 (bugfix)

## Task Reference
- **Tracker ID**: internal-301
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/301-expand-backlog-manager-modify-beyond-priority
- **Template Version**: 2.1
- **Review Anchor**: f46fd44df336fd3761d4089ebc67ec70bdd51062
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement `c-design-plan.md` D1–D15, which meet `b-requirements-plan.md` FR1–FR16, in the
milestone order of `a-task-plan.md`. Every step leaves `prove -rQ t/` green.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

Patterns to follow:
- `entry_from_text` (`backlog-manager:421`) for build-and-verify;
- `cmd_retire` (`:539`) for two-file write order and symlink refusal;
- `_normalise_one` (`:719`) for the gates;
- `t/backlog-manager.t` `make_isolated` / `run_bm` for end-to-end fixtures, where each
  test runs in a temp git repo and never touches the live files;
- `t/backlog-tree-mutators.t` for library-level tests.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Backlog.pm`. Changes:
  - adds `$UID_RE`, `$UID_COMMENT_RE` (lenient; the only UID-comment recogniser, D1),
    `mint_uid`, `uid_index` and `retired_blocks`. A BACKLOG entry's UID
    is read with the existing `metadata_get($e, 'UID')`, so there is no `entry_uid`
    alias;
  - adds the validators:
    - `BACKLOG-010/011`;
    - `CHANGELOG-008/009`, where `009` also covers a non-canonical, misplaced or second
      comment;
    - `CHANGELOG-010` (duplicate task entry);
    - `validate_uid_uniqueness` (`GLOBAL-004`).

    `CHANGELOG-010` and the D10 refusal share one message builder.
  - `find_changelog_entry_by_task_num` now returns every match (D10);
  - `append_retired_block_tree` now takes a UID and demotes the body's unfenced `####`
    lines (D3, D8);
  - removes `block_exists_in_retired_tree` and its export.
- `.cwf/scripts/command-helpers/backlog-manager`. Changes:
  - adds `%OPTIONS` and makes `parse_args` strict, deriving the free-text names (D11);
  - extends `%FREE_TEXT_KEYS` (D13);
  - `build_entry` replaces `entry_from_text` (D5);
  - `resolve_entry` gains `--uid`, uses `printable`, and lists candidate UIDs. It refuses
    a UID held by more than one live entry (D7);
  - `cmd_add`: duplicate refusal and minting;
  - `cmd_modify`: every option, built in place (D6);
  - `changelog_entry_for_task` is extracted, and `cmd_retire` is rewritten around it
    (D8). Every message `cmd_retire` echoes goes through `printable`:
    - the "not found" message (`:577-578`);
    - the "already present" message (`:608-609`);
    - the new "already retired under Task N" message.

    D7 covered `resolve_entry` alone; this extends the same rule to `cmd_retire`.
    - `retire` also refuses (D8) when the entry has a UID, no block carries that UID,
      and a block with the exact same title exists under this task, **whatever that
      block's UID**. This is the pre-upgrade crash guard. It **amends D8**.
      - After `normalise`, a crash from before the upgrade leaves the entry with `X` and
        the block with `X-2`. A legitimately re-retired second same-title entry looks
        identical on disk, so no stored fact can tell the two apart.
      - The guard therefore fails closed. `retire --allow-duplicate-title` overrides it
        for the legitimate case, mirroring `add`.
      - The refusal names both repairs: `delete --uid=<X>` if the existing block is
        this entry (a crashed retire), or re-run with `--allow-duplicate-title` if it
        is a different entry.
  - `cmd_normalise` checks both files, then writes both, and backfills (D4).
    - It refuses to mint for a UID-less BACKLOG entry whose exact title matches a
      retired block that **already carries a UID**, and names `retire --task=N` as the
      repair.
    - It refuses the whole run while `CHANGELOG-010` holds, through its existing
      post-validate gate.
  - adds `cmd_changelog` (D9);
  - `validate` wiring;
  - the usage texts.

### Supporting Changes
- `.cwf/security/script-hashes.json`: refresh the `sha256` of `CWF::Backlog`,
  `backlog-manager`, `skill-doc-retrospective-extras` and the glossary entry, in the
  commit that changes each file (hash-updates convention).
  - **Every step that edits a hashed file ends** with `sha256sum`, the manifest edit,
    and restoring the file to its recorded mode: `0500` for `backlog-manager`, `0400`
    for `retrospective-extras.md` and `glossary.md`. The lib `.pm` has no mode record.
  - An edit adds owner write first (`chmod u+w`).
  - Step 10 only verifies.
- `.cwf/docs/skills/retrospective-extras.md` (hashed): § 8.1 uses `changelog`; § 8.2
  retires by `--uid` (D14).
- `.cwf/docs/glossary.md` (hashed): a "backlog UID" entry (FR13a).
- `.cwf/docs/skills/reference/cwf-backlog-manager.md`: the new options, rules and
  subcommand.
- `.claude/skills/cwf-backlog-manager/SKILL.md`: the same, plus "prefer `--uid`". The
  Bash sandbox write-denies `.claude/skills/`, so this file is edited with the Edit tool.
- `COMMANDS.md:89-91`: the subcommand list gains `changelog` and `delete`.
- Tests:
  - new `t/backlog-uid.t` (library: mint, index, enumerator only);
  - extended `t/backlog-tree-validate.t`, the home of the existing rule tests, for the
    new rules `BACKLOG-010/011`, `CHANGELOG-008/009` and `GLOBAL-004`;
  - extended `t/backlog-manager.t`:
    - end-to-end `modify`, `add`, `retire`, `changelog` and `normalise`;
    - the D11 help/parser check in both directions;
    - the doc-example smoke test.

    It already holds the `make_isolated` / `run_bm` fixtures, so no new file copies
    them.
  - updated `t/backlog-tree-mutators.t`, `t/backlog-structure.t` and
    `t/backlog-manager.t:1192` for the list-returning lookup and the removed helper;
  - `t/backlog-bootstrap-changelog.t` if its retire assertions see the UID comment.
- Data: `BACKLOG.md` and `CHANGELOG.md`.
  - The Task 243 merge (D16, Step 6a). It is an Edit-tool change in its own commit, with
    `evidence/task-243-merge.diff`.
  - One live `normalise` run (the backfill, Step 6b).
  - In j, the two source entries are retired under 301 and the 301 CHANGELOG entry is
    written through `changelog`. Both go through the retrospective's own Step 8.

- **Deletes**: block_exists_in_retired_tree, entry_from_text

## Implementation Steps
### Step 1: Library UID primitives (D1, D2, D3)
- [ ] Tests first, in `t/backlog-uid.t`:
  - a pinned title → UID vector, computed once with `sha256sum` and `base64url` by
    hand, not with the code under test;
  - the `$UID_RE` accept and reject cases, including a 21- or 23-character base,
    `-1`, `-02` and a trailing newline;
  - `mint_uid` gives the bare UID first, then `-2` and `-3`, and records its result in
    `%taken`;
  - `retired_blocks` skips fenced `####` lines and blocks outside a retired subsection,
    and finds the UID only in first position;
  - `$UID_COMMENT_RE` matches the canonical form and the variants: case, whitespace and
    a missing space. It does not match an ordinary `<!-- Note: … -->`;
  - `uid_index` counts duplicates.
- [ ] Implement them in `Backlog.pm`, with `use Digest::SHA qw(sha256)` and
  `use MIME::Base64 qw(encode_base64url)`.

### Step 2: Validators (D12)
- [ ] Tests in `t/backlog-tree-validate.t`:
  - each new rule fires, with its severity;
  - a UID-shaped comment not in first position, a second UID comment in a block, or a
    non-canonical variant (for example `<!--uid:x-->`) is `CHANGELOG-009`;
  - a duplicated `## Task N:` is `CHANGELOG-010`. The message names every line and says
    a human-mediated merge is needed, before `normalise`;
  - `GLOBAL-004` names the `retire` repair when the pair is one live entry and one
    retired block;
  - **a file with no UIDs gives warnings only.** That every mutator still runs on such a
    file is already proven by the existing `t/backlog-manager.t` suite, whose fixtures
    have no UIDs.
- [ ] Implement them, and wire `validate_uid_uniqueness` into `cmd_validate`.

### Step 3: Options and builder (D5, D11, D13)
- [ ] Tests, in `t/backlog-manager.t`:
  - **the help/parser check in both directions.**
  - **the doc-example smoke test.** It extracts each fenced `backlog-manager …` example
    from the SKILL and the reference doc, and then:
    - splits it into an argv list with core `Text::ParseWords::shellwords`. An empty
      list, which is how an unbalanced quote comes back, fails the test;
    - requires the first word to name the helper;
    - refuses any unquoted shell metacharacter (`$`, backtick, `;`, `|`, `&`, `<`,
      `>`, `(`);
    - replaces `<scratch>` / `<N>` placeholders with fixture values;
    - passes the arguments to `run_bm`, which quotes each one, inside `make_isolated`.

    Doc text never reaches a shell as written, and never touches the live files.
  - an unknown option is refused.
  - every option the baseline accepts still works: the existing suite stays green.
  - an inline single-line value containing a newline, or a control character, is
    refused.
  - `add` refuses a body line `<!-- x -->`, a subsection named `UID: x`, and a
    UID-comment body line.
- [ ] Implement `%OPTIONS`, the strict `parse_args` and `build_entry`. Port `cmd_add`
  onto `build_entry`.
  - `parse_args` stays hand-written rather than moving to `Getopt::Long`.
    - The `--<key>-file` pairing and the "not both" check need custom code either way.
    - `Getopt::Long`'s defaults (prefix matching, case folding) would have to be
      switched off to keep D11 strict.
    - The existing loop is about 20 lines.
    - The swap adds configuration without removing the custom part.

### Step 4: `add` minting and duplicate refusal (FR9, D2)
- [ ] Tests:
  - a new entry has `### UID:` first in its metadata;
  - a duplicate title against BACKLOG or a retired block is refused, and with
    `--allow-duplicate-title` is accepted with a suffixed UID;
  - a CHANGELOG that is broken but only read refuses the `add` (D12, read-only fail
    closed).
- [ ] Implement.

### Step 5: `modify` and selection (D6, D7, FR1–FR5, FR12)
- [ ] Tests:
  - each field is set or added, and the entry's index is unchanged;
  - an append adds a subsection;
  - `--body` without `--confirm` is refused;
  - a multi-field call with one bad value writes nothing (bytes unchanged);
  - a no-op call is refused;
  - a rename keeps the UID, and rename "X" to "Y" then `add` "X" gives a suffixed UID;
  - `--allow-duplicate-title` on a UID-less entry is refused;
  - a rename to a title already used (live, or by a retired block) is refused without
    `--allow-duplicate-title`;
  - `--uid` selection works; a retired UID is refused under `modify`/`delete` naming the
    task;
  - an ambiguous slug lists UIDs, and a malformed `--uid` is not echoed;
  - a `--uid` held by two live entries is refused, and its candidates are listed;
  - `--id`, `--exact-title` and candidate titles containing an ESC sequence or a control
    character are echoed escaped (`printable`);
  - `modify` and `delete` refuse when the CHANGELOG they only read fails the structure
    rules (D12);
  - **no UID changes** across rename and body replace.
- [ ] Implement.

### Step 6: `normalise` backfill (D4), then the live run
- [ ] Tests on fixtures:
  - legacy conversion happens before minting;
  - a duplicate retired title takes `-2`;
  - fenced or legacy `####` lines get no UID;
  - a second run writes nothing;
  - a failing CHANGELOG gate leaves BACKLOG byte-identical;
  - **interrupted run**: write only BACKLOG, then re-run, and the UIDs equal those of a
    clean run;
  - `--dry-run` reports the UID counts.
  - minting is refused for a UID-less BACKLOG entry whose exact title matches a retired
    block that **has a UID**, naming `retire`;
  - it is **not** refused when that block has no UID (a pre-upgrade re-added title);
  - the whole run is refused, with both files byte-identical, while a duplicated task
    entry exists (`CHANGELOG-010`).
- [ ] Implement.

### Step 6a: Task 243 merge (D16, FR13c)
- [ ] With the Edit tool, merge `CHANGELOG.md:7416` (the stub) into `:7508` (the full
  entry), as D16 lists:
  - keep the full entry's metadata;
  - the block body becomes the stub body, then the hand-written summary, then the Note;
  - remove the stub.
- [ ] Check the result:
  - `backlog-manager validate --all`: no `CHANGELOG-010` and no `GLOBAL-003`;
  - the block contains both texts.
- [ ] Commit it on its own, with `evidence/task-243-merge.diff`.

### Step 6b: Live backfill
1. Record the counts and run the pre-backfill scan, with
   `<scratch>/task-301/retired-blocks.pl`, extended:
   - the BACKLOG entry count and the retired-block count, both from the parser;
   - `uid_index` over both parsed trees, which must be empty;
   - a lenient raw-byte search with `$UID_COMMENT_RE` and a case-insensitive
     `UID`-metadata pattern, which must find nothing.

   Do not take the counts from this plan.
2. `backlog-manager normalise --dry-run`.
3. `normalise`.
4. Save `git diff -U0 -- BACKLOG.md CHANGELOG.md` to `evidence/backfill.diff`. It is
   relative to the Step 6a commit.
5. Check the added lines with one pipeline over that diff:
   - keep the added lines;
   - drop the file headers;
   - drop `### UID:` lines, `<!-- UID: … -->` lines and blank lines.

   The pipeline must print nothing.
6. The counts equal those recorded in check 1.
7. Every live UID is bare: no `-N` suffix, since no duplicate title remains.
8. A second `normalise` writes nothing.
9. `validate --all --strict` returns 0.
10. **If any of checks 5–9 fails**, restore both files with
    `git checkout -- BACKLOG.md CHANGELOG.md`, commit nothing, and return to the
    implementation.

### Step 7: `retire` (D8, D10)
- [ ] Tests:
  - the UID is carried into the block, and the block is minted when the entry has none;
  - two same-titled entries retired under one task: the second is refused by the guard,
    and with `retire --allow-duplicate-title` each gets its own block;
  - **crash recovery**, CHANGELOG written but BACKLOG not, in two cases: an entry with a
    UID, and a UID-less entry that `retire` minted for. In each case the re-run:
    - exits 0;
    - leaves CHANGELOG byte-identical, with no second or suffixed block;
    - removes the BACKLOG entry;
    - leaves `validate` clean.
  - **crash, then `normalise`, then re-run**: `normalise` refuses to mint for that entry
    (Step 6); the re-run then completes, and the result has exactly one block.
  - **pre-upgrade crash guard**, on the realistic state: a pre-feature crash, then
    `normalise`, so the entry has `X` and the same-title block has `X-2`.
    - `retire` refuses and writes nothing.
    - The message names `delete --uid=X` and `--allow-duplicate-title`.
    - After `delete --uid=X`, `validate` is clean and exactly one block remains.
  - `retire` under a duplicated task number refuses before writing, leaving both files
    byte-identical;
  - an `add`, `modify` and `retire` for an unrelated task succeed while that duplicate is
    present;
  - more than one UID-less BACKLOG entry with the exact title is refused, naming
    `normalise`;
  - `retire`'s messages echo `--id`, `--exact-title` and titles through `printable`;
  - the same UID under another task is refused;
  - a UID match whose title differs is refused;
  - the exact-title fallback: `Foo` does not match `foo`;
  - a `####` line in the body is demoted;
  - `retire --uid` of a retired entry exits 0 naming the task;
  - an ambiguous task number is refused;
  - a subtask with no entry is refused, naming `changelog`.
- [ ] Implement `changelog_entry_for_task`. Make the lookup return every match and update
  its test callers. Remove `block_exists_in_retired_tree`.

### Step 8: `changelog` subcommand (D9)
- [ ] Tests:
  - create for a top-level task (derived title) and for a subtask (`--title`);
  - a subtask without a title is refused;
  - creating without status or impact is refused;
  - an update of a bootstrapped stub keeps its retired items;
  - a Changes/Notable body containing `### X` is refused;
  - `--title`, `--status` and `--impact` containing a newline or a control character are
    refused, both inline and as a file;
  - a re-run is a no-op;
  - **writer-then-retire and retire-then-writer give byte-identical CHANGELOGs**;
  - an ambiguous task number is refused.
- [ ] Implement.

### Step 9: Documentation (D14)
- [ ] `retrospective-extras.md` § 8.1 and § 8.2. Refresh its hash.
- [ ] The glossary entry. Refresh its hash.
- [ ] The reference doc, the SKILL (Edit tool) and `COMMANDS.md`.
- [ ] `usage_*` text for every subcommand touched. Remove modify's "edited manually"
  sentence.
- [ ] Grep the docs for "hand Edit", "edited manually" and "No `backlog-manager`
  subcommand writes": no live hits outside history.

### Step 10: Verify gates
- [ ] Verify that every hashed file is recorded and at its mode. The refreshes and mode
  restores were done in the step that edited each file.
- [ ] Run `prove -rQ t/`, `.cwf/scripts/cwf-manage validate` and
  `backlog-manager validate --all --strict`.
- [ ] If a permission violation is reported, run `cwf-manage fix-security`. Never change
  a recorded mode.

## Code Changes
### Before (`backlog-manager:503-507`)
```perl
if (defined $opts{priority}) {
    die_user("invalid --priority …") unless $opts{priority} =~ $VALID_PRIORITIES;
    set_metadata_field($target, 'Priority', $opts{priority});
}
```

### After (shape only)
```perl
my $new = build_entry('backlog', $target->{title_new} // $target->{title},
                      \@metadata_with_changes, $body_after_append_or_replace);
die_user('no change') if serialise($new) eq serialise($target);
$tree->{entries}[$idx] = $new;          # same position; UID carried, never minted here
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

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

## Plan Review — implementation

Plan revision reviewed: `de9140c203732fecb62d837ad7b91656becc48c4`
Run key: `de9140c20373-1791271188`

### Security Review

**State**: no findings

Summary: all earlier security findings are applied; the new Task 243 hand merge, duplicate-task refusals and pre-upgrade crash guard fail closed and add no exec, environment-variable or write surface

### Best-Practice Review

**State**: no findings

Summary: the revised plan (lenient UID-comment regex, duplicate-task-entry rule, retire crash guard, separate Task 243 merge commit) is consistent with the Perl best practices, and the hand-written parser choice is now recorded with its reason

### Improvements Review

**State**: findings

Summary: two end-to-end tests are placed in the library validator test file, which has no subcommand fixtures, and one only repeats what the existing suite already proves; the doc-example smoke test hand-writes an argv splitter where core Text::ParseWords shellwords exists

Report: `implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/plan-reviews/implementation/de9140c20373-1791271188/improvements.md`

### Robustness Review

**State**: findings

Summary: retire's guard against a pre-upgrade crash (refuse when a same-title block under the task has a different UID) also refuses legitimately retiring a second same-titled entry under one task, and its test uses a UID-less block although after normalise the real block carries the suffixed UID; the refusal names no repair

Report: `implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/plan-reviews/implementation/de9140c20373-1791271188/robustness.md`

### Misalignment Review

**State**: no findings

Summary: plan reuses existing rule numbering, the single UID-comment recogniser, the structure-rule gate, printable and the evidence-dir practice; no duplicated or parallel helpers

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Delivered as planned; see `j-retrospective.md` for outcome and variance.

## Lessons Learned
*To be captured during implementation*
