# cwf-backlog-manager — reference

The `cwf-backlog-manager` skill shows or manipulates the project's BACKLOG
and CHANGELOG (active items, priorities, retirement to CHANGELOG). Invoke
it via the Skill tool when the user asks about backlog/changelog state or
asks for an entry to be added, modified, retired, or deleted.

## Example user phrasings

- "what's in the backlog?"
- "show me the high-priority items"
- "add a backlog item for X"
- "retire that backlog entry — it shipped in task N"
- "delete the typo'd backlog entry titled Y"
- "append this finding to the backlog entry for X" / "rename that entry"
- "write the CHANGELOG entry for task N"

## Not this skill

- Editing `BACKLOG.md` / `CHANGELOG.md` directly with Edit/Write — the
  helper enforces the heading-tree contract; direct edits skip validation.

## Structural contract (`BACKLOG-000`)

The backlog manager tracks entries as `## Task: <title>` / `## Bug: <title>`
blocks. Everything *before the first such entry* is the preamble; for a file
with no entries at all, the whole file is preamble. The preamble may contain
only blank lines, prose, and at most one leading `# ` title — it must **not**
carry other headings (`##`–`######`) or list items, because the manager does
not parse or manage that structure and `add`/`modify`/`delete`/`retire` would
silently ignore it.

`validate` reports any such content as `BACKLOG-000` (error), and the four
mutation subcommands refuse to run on a file that trips it — so a foreign-format
`BACKLOG.md` (e.g. sprint headings + flat task lists) is rejected up front
rather than mutated into an inconsistent state. An empty file, or a
title-plus-prose intro with no entries yet, is conformant and passes.

## Inside the entries (`BACKLOG-008`/`009`, `CHANGELOG-006`/`007`)

After the first entry, a `#` or `##` heading that is not an entry heading is an
error (`BACKLOG-008`, `CHANGELOG-006`): every other Markdown reader in CwF ends
the entry there, so the parser does too. Use `###` for a section of an entry,
and `####` or deeper below that. A fence that never closes, or an entry heading
inside a fence, is `BACKLOG-009` / `CHANGELOG-007`. The mutation subcommands
refuse to run on a file with any of these, and refuse to write a result that
would have one. Lists are fine anywhere in an entry. A preamble of pure prose
with no headings/lists is not detected (an accepted boundary).

A `### Key: value` heading is metadata only in the block directly under the
entry heading. After body text it is an ordinary section, and `validate` warns
(`BACKLOG-007`, `CHANGELOG-004`) when its name starts with a metadata key.

`retire --task` takes a task number such as `131` or `275.3`, with no leading
zeros. A subtask's `## Task <num>:` entry must already exist in `CHANGELOG.md`:
only a top-level task's entry is created on demand. Write a subtask's entry first
with `changelog --task=<num> --title-file=…`.

## Editing an entry (`modify`)

`modify` changes an entry in place: it keeps its position and its UID. It can set
or add `--task-type`, `--priority`, `--security-impact`, `--status` and `--identified-in`, rename with
`--title`, add text at the end with `--append-body`, and replace the whole body
with `--body` plus `--confirm`. Several changes in one call all apply or none
does, and a call that would change nothing is refused. The result is built and
checked as `add` builds a new entry. An option a subcommand does not declare is
refused, so a typo is never silently ignored.

## Backlog UIDs (`BACKLOG-010`/`011`, `CHANGELOG-008`/`009`, `GLOBAL-004`)

Every entry carries a UID (see the glossary's "backlog UID"): `### UID: <uid>`
first in its metadata, carried into its retired block as `<!-- UID: <uid> -->`
directly under the `####` heading. `add` mints one; `normalise` gives one to
every entry and retired block that has none (BACKLOG first, then CHANGELOG, in
document order); `retire` mints one for an entry that has none. Nothing changes a
UID once minted, and none is ever accepted as input except as the `--uid`
selector, which `modify`, `delete` and `retire` take. Prefer `--uid` to `--id`:
a slug changes when the title does.

A title already used by a BACKLOG entry or a retired block is refused by `add`
and by a rename unless `--allow-duplicate-title` is given; the UID then takes the
next free suffix.

`validate` warns once per file about entries or blocks with no UID
(`BACKLOG-010`, `CHANGELOG-008`; the repair is `normalise`, and every write still
works), and reports as errors a malformed UID (`BACKLOG-011`), a malformed,
misplaced or second UID comment in a block (`CHANGELOG-009`), and a UID stored
twice (`GLOBAL-004`; when the pair is a live entry and its retired block, a
retire that stopped half-way, the message names the `retire` that finishes it).

## Security issues (`BACKLOG-012`, `CHANGELOG-011`)

An entry with `### Security-Impact: Low|Medium|High` in its metadata is a known security
issue. The levels are the glossary's [security impact](../../glossary.md#security-impact).
`add` and `modify` write it with `--security-impact=`; the [release
check](../../glossary.md#release-check) reads it.

- The entry must have a UID, because the check follows an issue by it. `modify` and
  `retire` refuse one that has none: run `normalise`.
- No option takes the field off. An entry that is no security issue is retired with
  `--not-fixed` and the reason.
- `retire` needs `--fixed`, or `--not-fixed` with a note. The retired block then carries
  `<!-- Security-Impact: High; fixed -->`, or `…; not fixed -->`, directly under its UID.

`BACKLOG-012` reports an impact with another value (it counts as High; repair it with
`modify --security-impact=`), one that is not a metadata field, a second one, and one on
an entry with no UID. `CHANGELOG-011` reports a malformed or misplaced line in a retired
block. Correct those by hand.

## Writing a task's CHANGELOG entry (`changelog`)

`changelog --task=N` creates Task N's entry, or updates it in place — including
the stub `retire` creates — setting `Status` and `Impact` and replacing the
`Changes` and `Notable` bodies it is given. `### Retired Backlog Items` is never
touched, so the entry comes out the same whether it is written before or after
the retire. Re-running with the same input writes nothing.

## Duplicated task entries (`CHANGELOG-010`)

Two `## Task N:` entries with one number are an error that no command repairs:
which Status, Impact and retired text survive is a content decision. Merge them
by hand into one entry, before running `normalise`. Until then `retire` and
`changelog` refuse that task, and `normalise` refuses to run; every other write
works.
