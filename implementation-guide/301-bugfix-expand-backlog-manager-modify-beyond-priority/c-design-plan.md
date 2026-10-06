# Expand backlog-manager modify beyond --priority - Design
**Task**: 301 (bugfix)

## Task Reference
- **Tracker ID**: internal-301
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/301-expand-backlog-manager-modify-beyond-priority
- **Template Version**: 2.1
- **Review Anchor**: 24743474a535da9b9d64ecf41ca7e5e33df64349
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define the architecture and design decisions that meet `b-requirements-plan.md` FR1–FR16:
every routine `BACKLOG.md` / `CHANGELOG.md` edit goes through `backlog-manager`, and entries
get stable UIDs.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

**Measured on the baseline** with a one-off, fence-aware enumeration over the parsed
CHANGELOG (`<scratch>/task-301/retired-blocks.pl`):

- CHANGELOG holds 162 retired blocks. These are the unfenced `####` headings inside a
  `### Retired Backlog Items` subsection.
- None of them is a body sub-heading posing as a block.
- The only duplicate title is the Task 243 pair.
- BACKLOG has no duplicate titles, and no BACKLOG title also appears in a retired block.

### Architecture Choice
- **Decision**: Extend the existing two-layer split. Primitives over the parsed tree go in
  `CWF::Backlog` (the parser, validators and mutators). Subcommands, option handling and
  messages stay in `backlog-manager`. No new module and no new script.
- **Rationale**: Every new behaviour is a tree operation followed by `write_tree`, which
  already enforces the round trip before any I/O. Matches R3 and the reuse requirement
  (NFR3).
- **Trade-offs**: `backlog-manager` grows by one subcommand plus `modify`'s options, and is
  already ~890 lines. A split would add a second place to look and no new boundary, so the
  growth is accepted.

### D1 — UID representation
- **BACKLOG**: a metadata line `### UID: <uid>`, placed **first** in the leading block.
  - It is a metadata key like any other (`$METADATA_KEY_RE` admits it), so the parser,
    serialiser and canonical form need no change.
  - Placing it first keeps it in a fixed position: `set_metadata_field` appends keys added
    later after it.
  - An HTML comment is not an option: `BACKLOG-004` forbids them.
- **CHANGELOG retired block**: an HTML comment line `<!-- UID: <uid> -->`. It is the first
  non-blank line after the block's `#### <title>` heading, separated by one blank line on
  each side.
  - Retired blocks have no metadata grammar.
  - A `##### UID:` heading would be indistinguishable from a body subsection that the
    retire demotion has produced.
  - `retire` already writes `<!-- Note: … -->` comments into these blocks, so this follows
    precedent.
  - **Trade-off**: the UID does not show in rendered Markdown. It is still visible in the
    source and found by grep, which is where references get resolved.
- **Position is the rule.** Only a UID comment in that first position is the block's UID.
  - A UID-shaped comment anywhere else in the block is `CHANGELOG-009`, which is an error.
    It is never read as "missing", so `normalise` never adds a second comment.
  - A `<!-- Note -->` stays where `retire` puts it, after the body.
- **One comment recogniser.** `$UID_COMMENT_RE` in `CWF::Backlog` matches any HTML
  comment whose first word is `UID` followed by a colon. It ignores case and tolerates any
  whitespace.
  - It is lenient on purpose, and it is the only definition used, by:
    - retired-block UID reading;
    - `CHANGELOG-009` detection, which then also requires the strict form;
    - D5's FR8a body-line refusal;
    - the D16 scan.
  - A variant form therefore cannot slip past one check and be adopted by another.
  - The **written** form is always the exact canonical `<!-- UID: <uid> -->`. A lenient
    match that is not canonical is `CHANGELOG-009`.
- **Grammar** (one `$UID_RE` in `CWF::Backlog`): `\A[A-Za-z0-9_-]{22}(?:-([2-9]|[1-9][0-9]+))?\z`.
  The base is always exactly 22 characters, so a `-N` suffix cannot be confused with a `-`
  inside the base.

### D2 — Mint rule and input bytes (FR8)
- `base = encode_base64url(substr(sha256(encode('UTF-8', $title)), 0, 16))`. The title is
  the exact recorded title string, and no normalisation is applied.
- **Why no NFC or trim**:
  - A UID is never recomputed, so normalising would only matter for comparing titles. Two
    titles that differ in whitespace or Unicode form are different titles.
  - The rename diagnostic that would have needed normalisation was dropped in
    requirements (FR13).
  - Recorded titles already have no outer space: `entry_from_text` and the parser trim
    heading text.
  - So "hash the recorded bytes" is the rule with the fewest steps that a re-derivation
    can follow.
- `mint_uid($title, \%taken)` returns `base` if it is free in `%taken`, otherwise the
  lowest free `base-N` for N ≥ 2. It records its result in `%taken`.
- `%taken` comes from `uid_index($bl_tree, $cl_tree)`, which collects every stored UID in
  both files.
- `mint_uid` is the **only** function that produces a UID. Nothing else calls `sha256` on a
  title.

### D3 — Retired-block enumeration (FR7)
- `retired_blocks($cl_tree)` is one fence-aware walk. For each entry's
  `Retired Backlog Items` subsection, it finds the unfenced `^#### ` lines in `body_raw`
  (`fence_map`). For each it returns `{entry, sub, line_idx, title, uid_idx, uid}`.
- These users read from it: `uid_index`, the backfill, `validate`, `retire`'s
  already-present check, and UID resolution.
- `block_exists_in_retired_tree` is **removed** and folded into `retired_blocks`, both
  the function and its export. Its one caller, `retire`, filters the walk instead (D8).
  That leaves one fence-aware enumerator. Today's check is not fence-aware, and it
  compares titles case-folded.
- **New invariant**: every unfenced `####` line under that subsection is a block heading.
  - `retire` now also demotes the body's own unfenced `####` lines to `#####`, as it
    already does for subsections.
  - Without this, a BACKLOG body containing `#### Foo` (allowed since Task 132) would read
    as a retired block once retired. A later `normalise` would then mint a UID for it.
  - The measurement shows no such line in the history, so the backfill can rely on the
    invariant today.

### D4 — Backfill lives in `normalise` (FR11)
`cmd_normalise` parses **both** files up front, then:
1. converts legacy entries in each tree with `_convert_legacy`. This must come before
   minting: an entry given a UID would no longer count as legacy, and would never be
   converted.
2. builds `%taken` from both trees;
3. mints for every BACKLOG entry with no UID, in document order, inserting `UID` first in
   its metadata;
4. mints for every retired block with no UID, in CHANGELOG document order, inserting the
   comment line;
   - A duplicated task number never gets this far. `CHANGELOG-010` is an error, so the
     step-5 post-validate gate refuses the whole run until the human merge is done. The
     rule's message already says "merge before running `normalise`".
     - A skip-and-continue exception was considered and dropped: the gate would make it
       unreachable.
     - Refusing outright is what guarantees that a merged block gets exactly one UID.
   - Step 3 refuses, naming `retire`, for a UID-less BACKLOG entry whose exact title
     matches a retired block that **already carries a UID**.
     - Only a crashed post-upgrade `retire` leaves that state: D8 mints, then writes the
       block with its UID.
     - A pre-upgrade retired block has no UID, so a legitimate re-added entry with the
       same title is not blocked.
     - Minting in the crashed case would split one entry across two UIDs.
5. runs the existing AC5a–d and post-validate gates on **both** trees;
6. only when both pass, writes **BACKLOG, then CHANGELOG**.

- A refusal from either gate therefore leaves both files byte-identical. A refused run is
  never half-applied; only a crash can stop a run between the two writes, and a crash is
  covered by the next point.

- **Traversal order equals write order.** That is what makes an interrupted run
  reproducible. If the run stops after writing BACKLOG, the re-run finds BACKLOG's new
  UIDs already stored, so they are in `%taken` exactly as they were in step 4 of the
  original run, and CHANGELOG's mints come out identical.
- `_normalise_one` is split into a check step and a write step, both over trees that are
  already parsed.
- The existing `canonical_diff` early return already covers minted UIDs, because a new
  UID changes the serialisation. It needs no change.
- The `--dry-run` line gains the number of UIDs that would be added in each file.
- The AC5a/b/c/d gates still hold. The changes only add bytes, and add no entry or title.

### D5 — Building and checking an entry (FR5, FR8a)
`entry_from_text` generalises to
`build_entry($kind, $header_line, \@metadata, $body_text)`, returning the parsed entry.
Every refusal is mapped to an option name or body line, as today. It adds two checks:
- it validates the one-entry string with the kind's validator, and refuses any error.
  This closes a gap that exists today: `add` can store a `<!--` line, which `BACKLOG-004`
  then flags on the next `validate`.
- it refuses a subsection named `UID: …` (any case) and a body line matching the
  retired-block UID comment. That makes FR8a hold whatever text arrives.
- it checks the **title and every single-line value** the same way, whether the value
  came inline or from a file:
  - one line;
  - no control characters;
  - it reads back exactly as given.

  Today `parse_args` accepts a newline in an inline value (`/s`), and the one-line rule
  is enforced only on `-file` values.

**`add`** calls it unchanged in behaviour. It then also:
- refuses a duplicate title (FR9);
- mints a UID (D2) and prepends it to the metadata.

**`modify`** builds the replacement from the entry's current state with the requested
changes applied, then replaces the entry **in place** at the same index:
- **metadata**: the current list, with changed values substituted and new keys appended.
  The `UID` value is carried over unchanged.
- **body**: the current body plus its subsections, serialised as `_serialize_entry` does,
  then either appended to or replaced.
- Errors in carried-over lines are not possible, because they came from a file that
  parsed. Errors in new text are reported as `--append-body line N` or `--body line N`.

### D6 — `modify` interface (FR1–FR4, FR12)
```
modify (--id=SLUG | --uid=UID | --exact-title[-file]=…)
       [--title[-file]=…] [--allow-duplicate-title]
       [--task-type=TYPE] [--priority=PRI]
       [--status[-file]=…] [--identified-in[-file]=…]
       [--append-body[-file]=… | --body[-file]=… --confirm]
```
- A call must give at least one change. A call whose result serialises to the same bytes
  is refused as "no change".
- `--body` without `--confirm` is refused. `--append-body` with `--body` is refused.
- `--allow-duplicate-title` is refused on an entry that has no UID.
  - The title is the only identity such an entry has, and retire's title fallback (D8)
    must never see two of them.

### D7 — Selection by UID (FR12)
- `resolve_entry` gains `--uid`. It validates the value against `$UID_RE` before anything
  else, then looks it up in the BACKLOG `UID` metadata.
- On a miss it parses CHANGELOG, read only, and looks the UID up in `retired_blocks`:
  - **found**, under `modify` or `delete`: refuse with "retired under Task N".
  - **found**, under `retire`: print `info` "already retired under Task N" and exit 0.
  - **not found**: "entry not found", as today.
- A UID that matches more than one BACKLOG entry is refused, as an ambiguous slug or
  title is, with the candidates listed through `printable`. Otherwise D8's
  same-UID-same-title skip could delete the second entry with no record.
- An ambiguous slug or title is refused with each candidate's title and UID. A candidate
  with no UID shows `(no UID — run normalise)`.
- Exactly one selector is allowed.
- Every value echoed by `resolve_entry` goes through `printable`: the selector value, the
  candidate titles, and the not-found message.
  - An `--uid` value that fails `$UID_RE` is not echoed at all. The message says only
    that it is not a UID.
  - Today `--id` and `--exact-title` values are echoed raw (`backlog-manager:474-486`).

### D8 — Retire (FR10)
The order inside `cmd_retire`:
1. Resolve the entry.
2. Find or bootstrap the task entry with `changelog_entry_for_task` (D9).
3. **Already-present check**, over `retired_blocks` for the **whole** CHANGELOG:
   - **If the entry has a UID**, look for a block with that UID under any task.
     - **Under this task, with the same title**: skip the CHANGELOG write. This is the
       crash-recovery case, as today.
     - **Under this task, with a different title**: refuse. A duplicate UID must never
       cost an entry its record.
     - **Under another task**: refuse with "already retired under Task M".
   - **If the entry has no UID**, fall back to an **exact** title match under this task.
     - Exact is safe because the crash-recovery case writes byte-identical titles. Today's
       case-folding is what lets `Foo` match `foo`'s block.
     - Two UID-less live entries cannot share a title: `add` always mints, and D6 refuses
       `--allow-duplicate-title` on a UID-less entry. So the fallback cannot match the
       wrong entry.
     - An installed project's own hand-made duplicates remain possible. When more than
       one UID-less BACKLOG entry has that exact title, retire refuses and names
       `normalise`.
   - **If the entry has a UID and no block matches it,** but a block with the exact same
     title exists under this task, refuse. This names the case: an un-upgraded crash state
     that a backfill gave two UIDs. Appending would write a second block for the same
     entry.
4. If no block matched, mint a UID when the entry lacks one, then append the block with
   its UID comment. Minting happens *after* the check, so a crashed run that minted,
   wrote CHANGELOG and stopped is caught by the exact-title fallback on re-run. It does
   not mint a second, suffixed UID.
5. Body demotion (D3): subsections become `#####` as today. The body's unfenced `####`
   lines also become `#####`.

A subtask with no CHANGELOG entry is still refused, as today. The refusal now names the
next step: `changelog --task=N --title-file=…`.

### D9 — CHANGELOG entry writer (FR14)
New subcommand **`changelog`**:
```
changelog --task=N [--title[-file]=…] (--status[-file]=… and --impact[-file]=… when creating)
          [--changes[-file]=…] [--notable[-file]=…]
```
- `--task` must pass `canonical_task_num`. `--status` and `--impact` are one line each.
  `--changes` and `--notable` are bodies for those `###` subsections.
- **One path: find or bootstrap, then update.** `changelog_entry_for_task($cl_tree,
  $task, $title)` holds the whole lookup. It is moved out of `cmd_retire`
  (`backlog-manager:592-600`) and shared by `retire` and `changelog`:
  - it finds the task's entries, and refuses if there is more than one (D10);
  - when the task has none, it bootstraps the **unchanged stub** (`In Progress` /
    `Task in progress.`). The title is the given one or, for a top-level task, the one
    derived from its directory. A subtask with no title is refused.
- `changelog` then always runs **Update** on that entry:
  - sets `Status` and `Impact` (`set_metadata_field` replaces values in place, so their
    order is kept);
  - replaces the given subsections' bodies, creating any that are missing in canonical
    order (`@CANONICAL_SUBSECTIONS`);
  - sets the title when `--title` is given;
  - never touches `Retired Backlog Items` or unknown subsections.
- When the entry has to be created, `--status` and `--impact` are required. This is
  checked before anything is built, so a stub is never written on its own.
- The given parts are checked through `build_entry('changelog', …)` (D5) before being
  applied, so a title or body line that would start a subsection or an entry is refused,
  naming the option.
- If the result serialises to the current bytes, nothing is written ("no change").
  Re-running is therefore a no-op.

**Order independence (FR15) holds by construction.**
- Both orders run the same code: find or bootstrap, then update, and retire's append.
- `_ensure_retired_subsection` places `Retired Backlog Items` after Notable and Changes
  whichever comes first. The writer creates Changes and Notable in canonical order.
- So the node, and the bytes, are the same.
- This holds for top-level tasks. A subtask cannot be retire-first, because there is no
  derivation for its title (D8). Its retrospective writes the entry first.

`bootstrap_changelog_entry` stays as it is: the only constructor of a `## Task N:` node,
with the stub signature unchanged.

### D10 — One task-entry lookup, refusing ambiguity
- `find_changelog_entry_by_task_num` is **replaced**, not joined by a plural twin. It now
  returns every matching `(entry, idx)` pair, and its test callers are updated:
  `t/backlog-tree-mutators.t`, `t/backlog-structure.t` and `t/backlog-manager.t`.
- `changelog_entry_for_task` refuses more than one match, naming the lines.
  - It is the only route by which `retire` and `changelog` reach a task entry, and both
    call it **before building or writing anything**. A refusal therefore leaves both files
    byte-identical.
  - The message names the lines and says a human-mediated edit or merge is needed, as
    `CHANGELOG-010` does (D12). One message builder serves both.
- Today `retire 243` silently uses the first entry. It now refuses, which matches the
  writer's behaviour. After the D16 merge, no duplicate remains in this repository.

### D11 — Declared options per subcommand (FR6)
- A `%OPTIONS` table maps each subcommand to its **non-free-text** option names, plus
  `help`.
- For each key in `%FREE_TEXT_KEYS`, both the inline name and the `-file` name are derived
  from its `subs`. Each subcommand's free-text options are therefore declared once.
- `parse_args` refuses an option the subcommand does not declare. Today a typo such as
  `--priorty` is silently ignored, and `modify` then writes nothing.
- Every option the baseline handlers read stays declared, so strict parsing refuses
  nothing that works today: `all`, `all-items`, `strict`, `dry-run`, `confirm`, `task`,
  `note` and `h`.
- The FR6 test checks both directions:
  - every declared option appears in its subcommand's `usage_*` text;
  - every `--option` named in that text is declared.
- A smoke test runs the worked examples from the SKILL and the reference doc against a
  fixture.

### D12 — Validation (FR13)
| Rule | Severity | Meaning |
|---|---|---|
| `BACKLOG-010` | warning | entry has no `UID` (message names `normalise`) |
| `BACKLOG-011` | error | `UID` value fails `$UID_RE`, or the key appears twice |
| `CHANGELOG-008` | warning | retired block has no UID comment |
| `CHANGELOG-009` | error | malformed UID comment, a UID comment not in first position, or more than one in a block |
| `CHANGELOG-010` | error | a task number with more than one `## Task N:` entry. The message names every line and says: "merge these by hand (a human-mediated edit); no command repairs this; merge before running `normalise`" |
| `GLOBAL-004` | error | the same UID stored more than once across both files |

- **`CHANGELOG-010` is an error, by owner decision.** Severity does not make the file
  unwritable, because `assert_structure` gates only on structure rules (`%STRUCTURE_RULE`).
  Three commands refuse while a duplicate exists:
  - `retire` and `changelog` for that task (D10);
  - `normalise`, through its error gate (D4).

  Every other write works.

- **Severity**: a missing UID is a warning, so an upgraded but un-backfilled project is
  not refused by any mutator. `assert_structure` gates only on structure rules, and
  warnings do not fail `validate`.
- `GLOBAL-004` is cross-file. `cmd_validate` calls `validate_uid_uniqueness($bl, $cl)`
  with both trees it already holds.
  - When one occurrence is a live BACKLOG entry and the other a retired block, the state
    is a crashed `retire`. The message then names the repair:
    `retire --uid=<uid> --task=<N>`.
- No rule compares a UID with its title's digest.
- **Read-only inputs fail closed.** Any file that feeds `uid_index` or a retired lookup
  must pass the structure rules of `assert_structure` first. This applies to the
  CHANGELOG that `add`, `modify` and `delete` read but do not write.
  - The canonical-form check is not required of a file that is only read.
  - A partial index would let the mint hand out a UID that already exists.

### D13 — Free-text keys (NFR4)
`%FREE_TEXT_KEYS` gains the following `subs` entries:

| Key | Subcommands | Lines |
|---|---|---|
| `title` | `modify`, `changelog` | — |
| `status` | `modify`, `changelog` | — |
| `identified-in` | `modify` | — |
| `body` | `modify` | — |
| `append-body` | `modify` | multi-line |
| `impact` | `changelog` | single |
| `changes` | `changelog` | multi-line |
| `notable` | `changelog` | multi-line |

- The inline forms remain, as for `add`. Single-line values pass D5's one-line and
  no-control-character check, whichever form they arrive in.
- All echoed text goes through `printable` (see D7 for `resolve_entry`).

### D14 — Docs and retrospective (FR6, FR13a, FR15)
- `retrospective-extras.md`:
  - **§ 8.1** becomes:
    1. Write `status.txt`, `impact.txt` and, optionally, `changes.txt` / `notable.txt`.
    2. Run `backlog-manager changelog --task={N} …`.

    The "one hand Edit" sentence and its follow-up normalise advice go.
  - **§ 8.2** retires by `--uid` where the entry has one.
- The `cwf-backlog-manager` SKILL and `reference/cwf-backlog-manager.md` document
  `modify`'s options, `--uid`, `changelog`, the backfill in `normalise`, and the new
  rules. "Prefer `--id`" becomes "prefer `--uid`".
- `COMMANDS.md`'s list of `backlog-manager` subcommands (lines 89-92) gains `changelog`,
  and the `delete` it already leaves out.
- The glossary gains **backlog UID**, distinguishing it from the backlog slug (`--id`)
  and from `task-num` / `task-id` / `task-path`.

### D16 — One-off data repair and the pre-backfill scan (FR13c, FR11a)
- **Task 243 merge** (owner decision: option (a)).
  - It is an Edit-tool change to `CHANGELOG.md`, because no command does this by design
    (D12).
  - It keeps the full entry, `:7508`, with its `Status`, `Duration` and `Impact`.
  - Its `#### Reviewer writes its own report …` block becomes:
    1. the stub's block body (`:7424-7504`);
    2. a blank line;
    3. the full entry's hand-written summary (`:7517-7541`);
    4. a blank line;
    5. the stub's `<!-- Note -->` (`:7506`), last, as D1 places it.
  - The stub entry (`:7416-7507`) is removed.
  - The merge has its own commit, before the backfill. Its diff is saved as
    `evidence/task-243-merge.diff`.
  - Afterwards `validate --all` shows no `CHANGELOG-010`, and the file is canonical, with
    no `GLOBAL-003`.
- **Pre-backfill scan.** Immediately before the live `normalise`, the scan has two parts,
  and both must find nothing:
  - `uid_index` over the parsed trees of both files. This recognises exactly what the
    parser will read as a UID.
  - A lenient search of the raw bytes with `$UID_COMMENT_RE` (D1) and a lenient
    `UID`-metadata pattern. These are case-insensitive, allow surrounding whitespace, and
    include fenced lines.

  The scan is a one-off script in the task scratch, and its output is recorded in the
  evidence.
  - A non-zero result stops the run, because a UID would otherwise be adopted rather than
    minted.
  - Installed projects get no such scan. This is the accepted residual risk in FR11a.

### D15 — Security note (FR4 a–e)
- **(a) and (b), command and path injection:** no new shell, exec or git-output parsing.
  - Paths are fixed: `repo_paths` and the scratch-bound `read_free_text_file`.
- **(c), prompt injection:** `changelog` text lands in CHANGELOG, which later models
  read.
  - It is data, it arrives by file per the skill, and it is checked by D5.
  - Nothing reads it as instructions.
- **(d), environment:** no environment variables are read.
- **(e), integrity:** the controls are
  - the symlink refusal and the round-trip gate in `write_tree`;
  - atomic writes that preserve the file mode;
  - `printable` on every echo;
  - D8's refusal of a block that does not correspond to the entry being retired;
  - D12's fail-closed read-only inputs.
- **A UID is a public identifier, not an authenticator.** It is a truncated sha256 of a
  public title, so anyone can predict it. Nothing may treat holding a UID as
  authorisation.

## System Design
### Component Overview
**`CWF::Backlog`** (library) adds:
- `$UID_RE`;
- `mint_uid`, `uid_index`, `retired_blocks`, `entry_uid`;
- the UID validators and `validate_uid_uniqueness`.

It changes:
- `find_changelog_entry_by_task_num`, which now returns every match;
- `append_retired_block_tree`, which now takes a UID and demotes body `####` lines.

It removes `block_exists_in_retired_tree`, which is folded into `retired_blocks`.

**`backlog-manager`** (script) adds:
- `%OPTIONS` and the stricter `parse_args`;
- `build_entry`, which replaces `entry_from_text`;
- `changelog_entry_for_task`, moved out of `cmd_retire`;
- the extended `cmd_add` (duplicate check and mint), the full `cmd_modify`, and
  `resolve_entry` with `--uid`;
- the UID-aware `cmd_retire`;
- `cmd_normalise`, now a two-file pass that checks both files and then writes both;
- a new `cmd_changelog`;
- the usage texts.

**Docs:** the skill, the reference doc, `retrospective-extras.md` § 8.1 and § 8.2,
`COMMANDS.md` and the glossary.

**Data:** two changes to the live files, in order:
1. the Task 243 merge (D16);
2. one `normalise` run on `BACKLOG.md` and `CHANGELOG.md` that only adds UIDs. Then both source entries are retired under 301.

### Data Flow
1. Argv goes through `parse_args`, which checks it against `%OPTIONS`. `resolve_files`
   then reads the free-text values from scratch files.
2. The subcommand parses BACKLOG, and CHANGELOG too when it needs `%taken`, retired
   lookups or a write. `assert_structure` runs on every file it will write. A file that is
   only read must pass the structure rules (D12).
3. A new or changed entry is built by `build_entry`, which parses and validates it.
   Minting happens against the `uid_index` of both trees.
4. The tree mutation happens in memory, followed by `write_tree` per file. `write_tree`
   checks the round trip and writes atomically, preserving the file mode. Two-file writes
   go CHANGELOG then BACKLOG for `retire` (unchanged), and BACKLOG then CHANGELOG for
   `normalise` (D4).
5. On success, the consumed free-text files are removed (unchanged).

## Interface Design
### CLI
See D6 (`modify`), D7 (`--uid` on `modify`, `delete` and `retire`), D9 (`changelog`) and
D4 (`normalise`, whose usage is unchanged and gains a description). Exit codes are
unchanged: 0 ok, 1 user/validation, 2 path, 3 internal.

### Data Models
```
BACKLOG entry:   ## Task: <title>
                 
                 ### UID: <uid>
                 ### Task-Type: …
                 ### Priority: …
                 [### Status: …] [### Identified in: …]
                 
                 <body> [### <subsection> …]

Retired block:   #### <title>
                 
                 <!-- UID: <uid> -->
                 
                 <body, with #### and ### demoted to #####>
                 [<!-- Note: … -->]
```

## Constraints
- Core Perl only: `Digest::SHA`, `MIME::Base64` and `Encode`.
- Changes to hash-recorded files (`backlog-manager`, `CWF/Backlog.pm` and any recorded
  doc) go through the hash-updates convention.
- `.claude/skills/` is write-denied in the Bash sandbox, so SKILL edits use the Edit tool.
- Out of scope, as in requirements: merging entries, `delete` semantics, an automatic
  repair of duplicated task entries (the one live instance is merged by hand, D16), and
  migrating slug references in committed wf files.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes (A/B/C). The owner chose
      a single task.
- [ ] **Risk**: Are there high-risk components that need isolation? The backfill, bounded
      by D4's ordering and gates.
- [x] **Independence**: Can parts be worked on separately? Yes. Unchanged since the
      requirements.

## Validation
- [ ] Design review completed (plan review below)
- [ ] Integration points verified against the code read in this phase. Line references
      are to the baseline `e5beb163`.

## Plan Review — design

Plan revision reviewed: `405b9570626de33c2e7b025f0b746b345d588ff4`
Run key: `405b9570626d-1791270970`

### Security Review

**State**: findings

Summary: the pre-backfill UID scan uses a grep narrower than what the parser accepts and the UID-comment grammar is undefined, so a variant form can be adopted rather than minted; a UID shared by two backlog entries is not refused at selection, and retire can then delete one with no record

Report: `implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/plan-reviews/design/405b9570626d-1791270970/security.md`

### Best-Practice Review

**State**: no findings

Summary: the backlog UID, modify and changelog design follows the Perl regex, CLI and error-handling practices; the new one-off Task 243 merge and refusals before any write raise no best-practice conflict

### Improvements Review

**State**: findings

Summary: normalise's crashed-retire refusal also fires on legitimate pre-upgrade title matches and blocks the whole backfill; restricting it to retired blocks that already carry a UID catches every real crash at no extra cost; the Constraints section still calls the Task 243 repair out of scope although the design now does it

Report: `implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/plan-reviews/design/405b9570626d-1791270970/improvements.md`

### Robustness Review

**State**: findings

Summary: normalise's error gate refuses the whole run whenever a task's CHANGELOG entry is duplicated, so the promised partial backfill never happens; the crashed-retire title check wrongly refuses un-backfilled projects where a live entry reuses an old retired title; the out-of-scope list still excludes the Task 243 repair the plan now requires

Report: `implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/plan-reviews/design/405b9570626d-1791270970/robustness.md`

### Misalignment Review

**State**: findings

Summary: design's out-of-scope list still excludes repairing the duplicated Task 243 changelog entry, contradicting the one-off merge the design now performs and the updated requirements scope

Report: `implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/plan-reviews/design/405b9570626d-1791270970/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Delivered as planned; see `j-retrospective.md` for outcome and variance.

## Lessons Learned
*To be captured during implementation*
