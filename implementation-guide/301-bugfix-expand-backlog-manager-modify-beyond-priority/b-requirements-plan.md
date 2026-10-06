# Expand backlog-manager modify beyond --priority - Requirements
**Task**: 301 (bugfix)

## Task Reference
- **Tracker ID**: internal-301
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/301-expand-backlog-manager-modify-beyond-priority
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for making every routine
`BACKLOG.md` / `CHANGELOG.md` edit possible through `backlog-manager` (see
`a-task-plan.md` § Goal: the full "Expand backlog-manager modify beyond --priority"
entry including stable UIDs, a CHANGELOG entry writer, and the overlapping
"Extend backlog-manager modify to amend entry bodies" entry).

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements

Grounding, measured on the baseline (`e5beb163`): `BACKLOG.md` holds 330 entries,
`CHANGELOG.md` 274 `## Task N:` entries carrying the retired blocks. `### Status:` appears
on 79 BACKLOG entries with free-text values ("Follow-up from Task 256", …), not an
enumeration. `modify` accepts only `--priority` (`backlog-manager:227-235`, `491-511`).

### A. Editing a live BACKLOG entry

- **FR1 — Metadata edits.** `modify` can set `Task-Type`, `Priority`, `Status` and
  `Identified in` on an existing entry, and can add one the entry does not yet have.
  `Task-Type` and `Priority` are validated against the same value sets `add` uses.
  `Status` and `Identified in` are free text: one line, accepted under the same rules `add`
  applies to them.
- **FR2 — Body append.** `modify` can append text to an entry's body. The appended text can
  include `### Name` subsections, as `add` allows.
- **FR3 — Body replace.** `modify` can replace an entry's whole body, but only when the call
  also carries an explicit confirmation. Without it the call is refused and nothing is
  written. No targeted (partial) replacement: replace covers it, because reading an entry
  is unrestricted, so the caller can read the body, edit it, and write it back.
- **FR4 — Title edit (rename).** `modify` can change an entry's title. The entry's stable
  identifier (FR7) does not change. A new title already used by another entry in either
  file is refused unless explicitly allowed, under the same policy as `add` (FR9).
- **FR5 — Edits are safe.**
  - Every `modify` result is built and checked the way `add` builds and checks a new entry.
    A value or body line that would not read back as given is refused, naming the option
    or body line.
  - The entry keeps its position in the file. No other entry changes.
  - Several fields can be changed in one call. Either all of them apply or none do.
  - A `modify` that changes no field is refused.
  - The UID is never an editable field (FR8a).
- **FR6 — No hand-edit instruction remains; help matches the parser.** `modify`'s usage
  text, the `cwf-backlog-manager` skill and its reference doc no longer tell anyone to edit
  `BACKLOG.md` manually. Every option the parser accepts for a new or changed subcommand
  appears in that subcommand's help text, and a test derived from the declared option set
  checks this, so help and parser cannot drift.

### B. Stable identifiers

- **FR7 — Which entries have a UID.**
  - Every BACKLOG entry has a UID, and so does every retired block in CHANGELOG.
  - A retired block is a `####` heading directly inside a `### Retired Backlog Items`
    subsection. Nothing else gets a UID. That excludes the legacy
    `### BACKLOG Task: …` items, their `#### Background` / `#### Verification`
    sub-headings (`CHANGELOG.md:12700-12784`), and `####` headings anywhere else.
  - A `## Task N:` CHANGELOG entry is identified by its task number, which is already
    stable, and has no UID.
- **FR8 — Mint rule.**
  - The base UID is derived deterministically from the entry's title at mint time: base64url
    of the first 16 bytes of sha256 over the title bytes, which gives 22 characters.
  - A minted UID is unique across both files. If the base is already taken by any stored UID,
    the mint takes the lowest unused ordinal suffix (`<base>-2`, `<base>-3`, …).
    - Checking titles alone is not enough. An entry renamed from "X" still holds
      hash("X"), so a later `add "X"` would otherwise collide.
    - The UID is never rehashed or salted on collision: it stays derivable from the
      recorded title.
  - Minting happens **once**, at one of three points:
    - when `add` creates the entry;
    - when the backfill (FR11) reaches an entry that has none;
    - when `retire` moves an entry that has none, so that an un-backfilled project still
      retires with an identifier (FR10).
  - **No code path may recompute, re-mint or rewrite an existing UID.** That includes
    rename, body replace, normalise, retire and validate. After a rename, a stored UID that
    no longer matches the current title is correct, not drift.
  - The exact input bytes, and any normalisation applied before hashing (trim, NFC, or
    none), must be fixed by the design and pinned by a test.
- **FR8a — A UID comes only from the mint.**
  - No subcommand accepts a UID as input, except as a selector (FR12).
  - Every write path keeps an existing UID byte for byte. That includes FR3's whole-body
    replace.
  - A supplied value or body line that would read back as a UID is refused, naming it.
  - Why: a forged UID equal to another entry's would take over FR12 resolution, and the
    citations of the real entry would then point at the wrong one.
- **FR9 — Duplicate titles on new entries.**
  - `add`, and a rename (FR4), refuse a title that is byte-identical to the title of any
    entry in `BACKLOG.md` **or** of any retired block in `CHANGELOG.md`.
  - An explicit allow-duplicate option overrides the refusal. The UID is then minted under
    FR8's uniqueness rule.
- **FR10 — Retire carries the UID.**
  - `retire` writes the entry's UID into its retired block. A UID that resolved while the
    entry was live still resolves once it has been retired.
  - `retire`'s already-present check (its crash-recovery path) matches on the UID. It falls
    back to the title only for a block that has no UID.
    - Today the check matches on title alone (`backlog-manager:606`). Once duplicate titles
      are allowed, retiring a second entry with the same title under the same task would
      skip the CHANGELOG write but still delete the BACKLOG entry. The record would be lost.
- **FR11 — Backfill.**
  - The existing upgrade migrator, `normalise`, gives a UID to every BACKLOG entry and
    every FR7 retired block, in both files, that lacks one. A second migrator is not
    added.
    - `normalise` already covers both files, is idempotent, has `--dry-run`, is the
      documented post-upgrade step for installed projects, and already gates on entry
      count and titles.
  - Duplicate titles are resolved by FR8's uniqueness rule, applied in a fixed traversal
    order (the files in a fixed order, then document order within each).
  - The ordinal suffix is justified on its own terms: the traversal order is fixed and
    every input is recorded, so the suffix a title gets is reproducible. That is the
    property a suffix scheme needs, and it is what lets anyone re-derive every
    backfilled UID from the recorded titles.
  - Deterministic and idempotent: a second run writes nothing. A run interrupted after
    writing one file and then re-run gives the same UIDs as a clean run.
  - It never alters an existing UID.
  - Its live run on this repo's `BACKLOG.md` and `CHANGELOG.md` is part of this task.
- **FR12 — Resolve by UID.**
  - Every subcommand that selects an entry (`modify`, `delete`, `retire`) accepts a UID.
  - The UID is given through its own selector. A slug is never read as a UID, and a UID
    never as a slug.
  - Selecting by slug (`--id`) and by exact title keep working unchanged, so existing
    references in committed wf files still resolve.
  - An ambiguous slug or title is refused with a list of the matching entries' UIDs, so the
    caller can select one.
  - When a UID names a retired block rather than a live entry:
    - `modify` and `delete` refuse, naming the task it was retired under; it is not
      reported as "not found".
    - `retire` treats it as already done and exits 0, naming that task. This keeps a
      completed retire safe to re-run.
- **FR12a — Deleted UIDs.** `delete` is for removing typos (unchanged). Once an entry is
  deleted, a later entry may mint the same UID. This is accepted: a deleted entry was never
  meant to exist, so nothing should cite it.
- **FR13 — Validation.**
  - `validate` reports a UID that appears more than once across both files, as an error.
  - It reports an entry or retired block with no UID, naming `normalise`. A project that
    has upgraded but not yet run it must still be able to run every write subcommand, so
    this report must not make the files unwritable.
  - It reports a malformed UID.
  - It never offers to repair a UID that differs from its title's digest.
- **FR13b — Duplicated CHANGELOG task entries** (owner decision, 2026-10-06).
  - `validate` reports, as an error, every `## Task N:` entry that shares its task number
    with another, naming each line.
  - The message says the repair is a **human-mediated edit or merge** of the duplicates,
    and that no command does it. There is no mechanical repair, because choosing which
    status, impact and retired-block text survives is a content decision.
  - `normalise` does not merge duplicates. It also mints no UID for a retired block under
    a duplicated task number. Merging first means the merged block gets exactly one UID
    from a later `normalise`.
  - The repair message says to merge **before** running `normalise`.
  - A retired block carrying more than one UID comment is reported as malformed (FR13).
  - `retire` and the writer both refuse a duplicated task number, and do so **before
    writing either file**. The refusal names the matching lines and the human-mediated
    merge.
    - Both get the check from the one shared task-entry lookup (NFR3), not from separate
      checks in each caller.
    - Today `retire` silently uses the first match (`CWF/Backlog.pm:851-859`), so this is
      a change.
  - Writes that do not touch that task still work.
  - Cause: the duplicate arises when `retire` bootstraps a stub and the retrospective then
    hand-writes a second entry. FR15 removes that cause.
- **FR13c — Repair the live Task 243 duplicate** (owner decision, 2026-10-06: merge).
  - `CHANGELOG.md` has a bootstrap stub at `:7416` and the full hand-written entry at
    `:7508`. These are merged into one entry:
    - it keeps the full entry's `Status`, `Duration` and `Impact`;
    - it has one retired block holding the original `retire` output (the body and the
      `<!-- Note -->`), with the hand-written summary appended under it;
    - the stub is removed.
  - It is a one-off, human-approved merge, the edit FR13b's message prescribes. It is done
    before the backfill, and its diff is kept as evidence.
  - The backfill evidence (AC6) is measured against the commit made after this merge, so
    this diff stays a separate artefact.
- **FR11a — No adopted UIDs.** The baseline files contain no UID-shaped line: 0 matches
  for `### UID:` or `<!-- UID:` in either file at `e5beb163`. So on the live run every
  UID comes from the mint.
  - The FR13c merge result is checked by the same scan before the backfill runs.
  - An installed project's files could contain a hand-planted UID-shaped line, which the
    backfill would keep as an existing UID. This is an **accepted residual risk**:
    planting one needs write access to the repository, at which point anything in it can
    be changed. A UID is a public identifier, not an authenticator.
  - `GLOBAL-004` still reports a planted UID that duplicates a real one.
- **FR13a — Terminology.** The glossary defines the backlog UID and distinguishes it from a
  backlog slug and from the task identifiers (`task-num`, `task-id`, `task-path`).

### C. Writing a task's CHANGELOG entry

- **FR14 — CHANGELOG entry writer.**
  - A `backlog-manager` subcommand creates a task's `## Task N: <title>` entry from
    file-supplied text: `Status`, `Impact`, and optionally `Changes` / `Notable` subsection
    bodies.
  - If that task's entry already exists, it updates those parts in place, including the
    stub `retire` bootstraps (`Status: In Progress`). Its `### Retired Backlog Items`
    subsection is left untouched.
  - It works for top-level tasks and subtasks.
  - The task number must pass the same check `retire` applies (`canonical_task_num`).
  - The title comes from a file. A top-level task may instead take the title derived from
    its directory, as `retire`'s bootstrap already does. A subtask whose entry does not yet
    exist needs its title supplied, because no derivation exists for subtasks.
  - When the task number matches more than one `## Task N:` entry, the writer refuses,
    names the matches and points to FR13b's human-mediated merge. It does not pick one.
  - Re-running it with the same input writes nothing.
  - The result passes `validate`, including the canonical subsection order
    (`CHANGELOG-003`).
- **FR15 — Retrospective uses it.** `retrospective-extras.md` Step 8 writes the CHANGELOG
  entry through FR14. It no longer contains a hand-edit instruction for `CHANGELOG.md` and
  no longer says "No `backlog-manager` subcommand writes this entry". Step 8.1 and the
  retire in 8.2 give the same result whichever order they run in.

### D. Close-out

- **FR16 — Retire the sources.** Both source entries, "Expand backlog-manager modify beyond
  --priority" and "Extend backlog-manager modify to amend entry bodies, not just priority",
  are retired under Task 301 through the helper.

### User Stories
- **As a** CwF agent folding a new finding into an existing entry **I want** to append to
  its body through the helper **so that** I neither hand-edit `BACKLOG.md` nor
  `delete` + `add` and lose the entry's position (Tasks 248, 258, 259, 273, 300).
- **As a** wf-file author citing a backlog entry **I want** a reference that survives the
  entry being renamed or retired **so that** the citation still resolves after the work
  ships.
- **As the** retrospective step **I want** to write the task's CHANGELOG entry through the
  helper **so that** the one documented hand edit of a CwF-managed file goes away.
- **As a** maintainer of an installed project **I want** to add UIDs to my existing files
  with one command **so that** upgrading does not leave me unable to write.

## Non-Functional Requirements
### Performance (NFR1)
- Any subcommand on files the size of this repo's (~13k lines in each file) finishes in
  under 2 s. This is a bound against an accidental quadratic scan, not a target to
  optimise toward. It is checked once by hand in g-testing, not as a suite test, because a
  timing assertion would be flaky.

### Usability (NFR2)
- Option names and value rules match `add`'s. Each free-text key takes either the inline
  form or `--<key>-file`, and fixed values are inline.
- Every refusal names the option, body line or entry at fault, and the next step to take.
- One read of `modify --help` is enough to use any option.

### Maintainability (NFR3)
- Reuse `add`'s build-and-verify path (`entry_from_text`) and the existing tree mutators
  rather than writing a second entry builder.
- One UID mint function and one UID grammar, used by add, backfill, retire, validate and
  resolution.
- One CHANGELOG entry-creation path. The writer and `retire`'s bootstrap must not diverge.
  The one shared task-entry lookup also carries the duplicate-task refusal (FR13b).
- Net new code is justified per component, under "juice worth the squeeze".

### Security (NFR4)
- Every new free-text key has a `--<key>-file` form, read through
  `CWF::Common::read_free_text_file` (scratch leaf, no symlinks, strict UTF-8, size
  bounded).
  - The inline form stays as `add` has it, for text the caller typed character by
    character.
  - The skill and reference doc direct agents to the file form, as they already do for
    `add`.
  - This is the rule the code enforces today (`%FREE_TEXT_KEYS`, `parse_args`). The
    requirement does not claim a stricter one.
- A UID supplied on the command line is validated against the UID grammar before it is
  used or echoed. A task number passed to the CHANGELOG writer passes `canonical_task_num`.
- Text taken from a caller's file or from either managed file is echoed in messages only
  through `printable`, as existing refusals do.
- The existing symlink refusals and atomic writes apply to every new write path, and to the
  backfill in particular.
- Changes to hash-recorded files go through the hash-update convention
  (`.cwf/docs/conventions/hash-updates.md`). No `recompute-hashes` shortcut.

### Reliability (NFR5)
- Every write is all-or-nothing per file. A two-file write (retire, backfill) is ordered so
  that a crash leaves a state a re-run completes, as `retire` already does.
- Every mutator still refuses a non-canonical or structurally invalid file (`GLOBAL-003`,
  `BACKLOG-008/009`, `CHANGELOG-006/007`).
- The backfill's live run changes nothing but UID additions. This is shown by a diff whose
  only added lines are UIDs, and by an unchanged entry count.

## Constraints
- Core Perl modules only (`Digest::SHA` and `MIME::Base64` are core), portable to macOS
  system Perl.
- `BACKLOG.md` forbids HTML comments outside fences (`BACKLOG-004`), so the UID's
  representation in a live entry cannot be an HTML comment.
- Not in scope:
  - merging or consolidating entries;
  - changing `delete` semantics;
  - an automatic repair of duplicated task entries (FR13b). The one live instance is
    merged once by FR13c;
  - migrating existing slug references in committed wf files (FR12 keeps them resolving).
- Tagging and releasing are human-only. Version bump per the retrospective step.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No (~15 active hours).
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: A, B and C above.
- [ ] **Risk**: Are there high-risk components that need isolation? The backfill, bounded
      by NFR5.
- [x] **Independence**: Can parts be worked on separately? Yes: A (except FR4) and C do
      not depend on B.

The owner chose a single task at the planning phase (`a-task-plan.md` § Decomposition
Check). The requirements raise no new signal.

## Acceptance Criteria
- [ ] AC1 (FR1, FR5): each metadata field is set and added by `modify`; the file passes
      `validate`; the entry's index is unchanged; an invalid value is refused with no
      write; a multi-field call with one bad value writes nothing.
- [ ] AC2 (FR2, FR3): append adds text (including a subsection) at the end of the body;
      replace without confirmation is refused, and with it replaces the body; a body line
      that would read back as a heading or as metadata is refused, naming the line.
- [ ] AC3 (FR4, FR9): a rename keeps the UID; a rename or `add` to a title that already
      exists in either file is refused, and with the allow option succeeds with a suffixed
      UID; renaming "X" to "Y" and then adding "X" gives the new entry a suffixed UID, not a
      duplicate.
- [ ] AC4 (FR8, FR8a): a test pins the mint rule against a fixed title → UID vector; no
      subcommand changes an existing UID (asserted across rename, body replace, normalise,
      retire and validate); a value or body line that would read back as a UID is refused.
- [ ] AC5 (FR10, FR12): an entry selected by UID while live, then retired, is reported by
      that UID as retired under its task by `modify`/`delete`, and `retire` re-run on it
      exits 0 naming the task; two same-titled entries retired under one task each leave
      their own block; an un-backfilled entry retires with a minted UID; slug and
      exact-title selection still work, and an ambiguous one lists the candidates' UIDs.
- [ ] AC6 (FR7, FR11, NFR5):
  - `normalise` run twice on this repo's files gives one diff that only adds UIDs,
    followed by a no-op.
  - The diff and the counts are measured against the commit made after the FR13c merge.
  - Before the run, no UID-shaped line exists (FR11a).
  - After FR13c the live files hold no duplicate titles, so every live UID is bare. The
    `-2` rule is covered on fixtures (AC3, the backfill fixture tests).
  - Legacy `### BACKLOG Task:` items and their `####` sub-headings get no UID.
  - A run interrupted after one file and then re-run gives the same UIDs as a clean run.
  - `validate --all --strict` passes afterwards.
- [ ] AC7 (FR13, FR13b, FR13c):
  - A duplicate UID and a malformed UID are reported.
  - A file with no UIDs is reported, but stays writable.
  - A duplicated `## Task N:` entry is an error, naming both lines and calling for a
    human-mediated edit or merge.
  - `normalise` leaves the duplicate untouched and mints no UID under it.
  - `retire` and the writer, run against the duplicated task, exit non-zero and leave both
    files byte-identical.
  - An `add`, `modify` or `retire` that does not touch that task still succeeds while the
    duplicate is present.
  - A retired block with two UID comments is reported as malformed.
  - After the Task 243 merge, the live CHANGELOG has one `## Task 243:` entry, and the
    merged retired block contains both texts.
- [ ] AC8 (FR14, FR15):
  - The writer creates an entry for a task that has none.
  - It updates a bootstrapped stub and keeps the stub's retired items.
  - It handles a subtask number when given a title.
  - It refuses an ambiguous task number.
  - Re-running it with the same input writes nothing.
  - Running the writer then retire, and retire then the writer, gives byte-identical
    output.
  - The result validates.
  - `retrospective-extras.md` contains no instruction to hand-edit CHANGELOG.
- [ ] AC9 (FR6, FR13a, FR16):
  - No usage, skill or reference text tells anyone to edit either file by hand.
  - A test shows every option the parser accepts appears in its subcommand's help.
  - The glossary defines the UID.
  - Both source entries are retired under Task 301.
- [ ] AC10: `prove -rQ t/` passes; `cwf-manage validate` is OK.

## Plan Review — requirements

Plan revision reviewed: `4743dc6863404f262fe5ee4a4f67acce24641d99`
Run key: `4743dc686340-1791270700`

### Security Review

**State**: findings

Summary: the UID backfill keeps any pre-existing UID-shaped line as an existing UID, so a planted or hand-merged line becomes a permanent forged identifier the write-path refusal never saw

Report: `implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/plan-reviews/requirements/4743dc686340-1791270700/security.md`

### Best-Practice Review

**State**: no findings

Summary: requirements consistent with Perl testing and CLI best practice; the earlier help-text drift gap is closed by a parser-derived help test, and duplicate task entries now get a validate check plus fixture tests

### Improvements Review

**State**: findings

Summary: the new validate check for duplicated CHANGELOG task entries is an error, but the retire and writer refusals already stop the only harmful case, so on upgraded installed projects it would demand a manual merge of history nobody is editing; a warning suffices unless the owner chose error deliberately

Report: `implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/plan-reviews/requirements/4743dc686340-1791270700/improvements.md`

### Robustness Review

**State**: findings

Summary: retire's refusal on a duplicated CHANGELOG task number is untested and not required to happen before any write; normalise-before-merge on installed projects leaves two UIDs for one merged block; backfill evidence baseline ambiguous after the Task 243 merge

Report: `implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/plan-reviews/requirements/4743dc686340-1791270700/robustness.md`

### Misalignment Review

**State**: findings

Summary: the plan says retire refuses a duplicated CHANGELOG task entry, but no requirement or acceptance test specifies it, and today retire silently picks the first match through the shared lookup that should carry the refusal for both callers

Report: `implementation-guide/301-bugfix-expand-backlog-manager-modify-beyond-priority/plan-reviews/requirements/4743dc686340-1791270700/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Delivered as planned; see `j-retrospective.md` for outcome and variance.

## Lessons Learned
*To be captured during implementation*
