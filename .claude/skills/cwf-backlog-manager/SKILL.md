---
name: cwf-backlog-manager
description: "Show or manipulate the project backlog/changelog. Examples: \"what's in the backlog\", \"add a backlog entry for X\", \"retire item Y for task N\"."
user-invocable: true
allowed-tools:
  - Bash
---

## Scope & Boundaries

**This step**: Use `.cwf/scripts/command-helpers/backlog-manager` to read or mutate `BACKLOG.md` / `CHANGELOG.md` from the repo root.
**Not this step**: Editing `BACKLOG.md` or `CHANGELOG.md` directly with `Edit` / `Write` (the helper enforces the heading-tree contract; direct edits skip validation and risk corrupting the format).

## Context

**Helper path**: `.cwf/scripts/command-helpers/backlog-manager` (relative to git root).

## Subcommands

**Free text goes in a file.** The Bash tool runs one shell string, so there is no argument list to pass a value through: `$`, backticks, `(…)` and quotes in a title or body are shell syntax before the helper sees them. Every free-text option has a `--<key>-file=PATH` form (`--title-file`, `--body-file`, `--status-file`, `--identified-in-file`, `--note-file`, `--exact-title-file`). Use it for any text you did not choose character by character:

1. `mkdir -m 0700 -p <scratch>/task-<N>`, with `<scratch>` from the `CWF PATHS` block;
2. Write the value to a fixed name there (`title.txt`, `body.txt`, …) with the Write tool;
3. pass `--<key>-file=<scratch>/task-<N>/<name>`.

The helper reads such a file only from the CwF scratch directory, and removes it once the command succeeds. Every value except a body must be one line. Fixed values (`--task-type`, `--priority`, `--task`, `--id`) stay inline. For lookups, prefer `--id=<slug>` over `--exact-title`.

**Canonical form.** A write re-serialises the whole file, so `validate` reports, and every write refuses, a file that is not already in canonical form (`GLOBAL-003`, naming the line, what was expected and what was found). The repair is `normalise`, which changes only the layout; when another error would stop it, the message names the edit to make by hand instead.

### `validate [--all] [--strict]`
Check the format of `BACKLOG.md` and `CHANGELOG.md`. Default: print first error and exit 1. `--all` prints every error. `--strict` escalates warnings to errors. Warnings always print.

```bash
.cwf/scripts/command-helpers/backlog-manager validate --all
```

### `list [--all-items]`
Show active BACKLOG entries grouped by priority. Default: top 20 (no priority band split). `--all-items` shows everything.

```bash
.cwf/scripts/command-helpers/backlog-manager list
```

### `add (--title=TITLE | --title-file=PATH) --task-type=TYPE --priority=PRI (--body=TEXT | --body-file=PATH) [--status[-file]=…] [--identified-in[-file]=…]`
Append a new active entry to `BACKLOG.md`. `--task-type` ∈ feature|bugfix|hotfix|chore|discovery; `--priority` ∈ Very High|High|Medium|Low|Very Low.

The entry is built by parsing the text it will be written as. A body `### Name` line starts a subsection; blank-line placement is canonicalised. A body line that would read back as a heading or as metadata, or a value with outer space, is refused, naming the option or body line.

Worked example, title and body Written to scratch first:
```bash
.cwf/scripts/command-helpers/backlog-manager add \
    --title-file=<scratch>/task-<N>/title.txt \
    --body-file=<scratch>/task-<N>/body.txt \
    --task-type=chore --priority=Low
```
A title of `Test $(date)` in `title.txt` is stored as that literal string: the file never passes through the shell.

### `modify (--id=SLUG | --exact-title-file=PATH) [--priority=PRI]`
Edit an existing entry. v1 supports `--priority` only. `--id` resolves to the slug of the entry's title; `--exact-title-file` (or the inline `--exact-title`, for a title you typed yourself) matches exactly.

```bash
.cwf/scripts/command-helpers/backlog-manager modify \
    --id=add-delete-task-skill --priority=High
```

### `delete (--id=SLUG | --exact-title-file=PATH) --confirm`
Remove an entry outright. `--confirm` is required (use `retire` for completed work; `delete` is for typo cleanup).

```bash
.cwf/scripts/command-helpers/backlog-manager delete \
    --id=bogus-entry --confirm
```

### `normalise [--dry-run]`
Convert legacy Task-131 format (`**Field**:` paragraph metadata + `^---$` separators) to canonical heading-tree form, and repair a `GLOBAL-003` report. Only entries without `### Field:` metadata are converted; the others change only in layout. `--dry-run` lists each entry that would change, with its first differing line. Idempotent — a re-run on canonical files writes nothing. Run this once after `cwf-manage update` if your repo predates the heading-tree refactor; the helper will refuse to validate `**Field**:`-style entries until you have. AC5a-d gates run before any write (cardinality, identity, required-key presence, ≥90% per-entry byte budget).

```bash
.cwf/scripts/command-helpers/backlog-manager normalise --dry-run
.cwf/scripts/command-helpers/backlog-manager normalise
```

### `retire (--id=SLUG | --exact-title-file=PATH) --task=N [--note-file=PATH]`
Move a BACKLOG entry to CHANGELOG. The entry is appended as a `#### <title>` block under the implementing task's `### Retired Backlog Items` subsection (the subsection is created if absent). Two-file atomic write; safe to re-run on crash.

```bash
.cwf/scripts/command-helpers/backlog-manager retire \
    --id=fix-foo --task=132 --note-file=<scratch>/task-132/note.txt
```

## Notes

- All subcommands (read and write) are valid for both LLM auto-invocation and explicit user invocation. There is no skill-side confirmation layer.
- Use `--help` on any subcommand for the canonical usage string from the helper.
- Exit codes: 0 success; 1 validation/argument error; 2 path violation; 3 internal error.

## Success Criteria
- [ ] Free text passed by `--<key>-file` from scratch, never on the command line
- [ ] Helper exit code observed; user informed of failure if non-zero
