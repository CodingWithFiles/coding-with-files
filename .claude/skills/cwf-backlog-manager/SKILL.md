---
name: cwf-backlog-manager
description: "Show or manipulate the project backlog/changelog. Examples: \"what's in the backlog\", \"add a backlog entry for X\", \"append this finding to entry X\", \"rename or reprioritise entry X\", \"retire item Y for task N\", \"write the CHANGELOG entry for task N\"."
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

**Free text goes in a file.** The Bash tool runs one shell string, so there is no argument list to pass a value through: `$`, backticks, `(…)` and quotes in a title or body are shell syntax before the helper sees them. Every free-text option has a `--<key>-file=PATH` form (`--title-file`, `--body-file`, `--append-body-file`, `--status-file`, `--identified-in-file`, `--impact-file`, `--changes-file`, `--notable-file`, `--note-file`, `--exact-title-file`). Use it for any text you did not choose character by character:

1. `mkdir -m 0700 -p <scratch>/task-<N>`, with `<scratch>` from the `CWF PATHS` block;
2. Write the value to a fixed name there (`title.txt`, `body.txt`, …) with the Write tool;
3. pass `--<key>-file=<scratch>/task-<N>/<name>`.

The helper reads such a file only from the CwF scratch directory, and removes it once the command succeeds. Every value except a body must be one line. Fixed values (`--task-type`, `--priority`, `--task`, `--uid`, `--id`) stay inline. For lookups, prefer `--uid=<uid>` (the entry's `### UID:` line), which survives a rename; then `--id=<slug>`; then `--exact-title`. An option a subcommand does not declare is refused.

**UIDs.** Every entry carries `### UID: <uid>`, which the helper mints and never changes; never type one into an entry. Details: `.cwf/docs/skills/reference/cwf-backlog-manager.md`.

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

### `add (--title=TITLE | --title-file=PATH) --task-type=TYPE --priority=PRI (--body=TEXT | --body-file=PATH) [--security-impact=LEVEL] [--status[-file]=…] [--identified-in[-file]=…] [--allow-duplicate-title]`
Append a new active entry to `BACKLOG.md`, with a UID minted from its title. `--task-type` ∈ feature|bugfix|hotfix|chore|discovery; `--priority` ∈ Very High|High|Medium|Low|Very Low. `--security-impact` ∈ Low|Medium|High, for a known security issue only ([security impact](../../../.cwf/docs/glossary.md#security-impact)); Medium and High hold back a release. A title already used by a BACKLOG entry or a retired block is refused unless `--allow-duplicate-title` is given.

The entry is built by parsing the text it will be written as. A body `### Name` line starts a subsection; blank-line placement is canonicalised. A body line that would read back as a heading, as metadata or as a UID, or a value with outer space, is refused, naming the option or body line.

Worked example, title and body Written to scratch first:
```bash
.cwf/scripts/command-helpers/backlog-manager add \
    --title-file=<scratch>/task-<N>/title.txt \
    --body-file=<scratch>/task-<N>/body.txt \
    --task-type=chore --priority=Low
```
A title of `Test $(date)` in `title.txt` is stored as that literal string: the file never passes through the shell.

### `modify (--uid=UID | --id=SLUG | --exact-title-file=PATH) [changes…]`
Edit an existing entry in place; it keeps its position and its UID. Changes, any combination, all applied or none:
- `--task-type=TYPE`, `--priority=PRI`, `--security-impact=LEVEL`, `--status-file=PATH`, `--identified-in-file=PATH`: set the field, or add it if absent;
- `--title-file=PATH`: rename (a used title needs `--allow-duplicate-title`);
- `--append-body-file=PATH`: add text at the end of the entry (a `### Name` line starts a subsection);
- `--body-file=PATH --confirm`: replace the whole body, subsections included. Read the entry, edit it, write it back.

A call that would change nothing is refused. Never Edit `BACKLOG.md` to fold a finding into an entry: append it.

```bash
.cwf/scripts/command-helpers/backlog-manager modify \
    --id=add-delete-task-skill --priority=High
.cwf/scripts/command-helpers/backlog-manager modify \
    --uid=Jf1CqkEnnzcFIi1ZluX7vg --append-body-file=<scratch>/task-<N>/finding.txt
```

### `delete (--uid=UID | --id=SLUG | --exact-title-file=PATH) --confirm`
Remove an entry outright. `--confirm` is required (use `retire` for completed work; `delete` is for typo cleanup).

```bash
.cwf/scripts/command-helpers/backlog-manager delete \
    --id=bogus-entry --confirm
```

### `normalise [--dry-run]`
Convert legacy Task-131 format (`**Field**:` paragraph metadata + `^---$` separators) to canonical heading-tree form, repair a `GLOBAL-003` report, and give every entry and retired block that has none a UID (BACKLOG first, then CHANGELOG, in document order; existing UIDs are never changed). Only entries without `### Field:` metadata are converted; the others change only in layout. `--dry-run` lists each entry that would change, with its first differing line, and the UIDs it would add. Idempotent — a re-run on canonical files writes nothing. Run this once after `cwf-manage update`. Both files are checked before either is written: AC5a-d gates (cardinality, identity, required-key presence, ≥90% per-entry byte budget) and validate. A CHANGELOG task number with two entries (`CHANGELOG-010`) refuses the run: merge them by hand first.

```bash
.cwf/scripts/command-helpers/backlog-manager normalise --dry-run
.cwf/scripts/command-helpers/backlog-manager normalise
```

### `retire (--uid=UID | --id=SLUG | --exact-title-file=PATH) --task=N [--fixed | --not-fixed] [--note-file=PATH] [--allow-duplicate-title]`
Move a BACKLOG entry to CHANGELOG. An entry with a `### Security-Impact:` needs `--fixed`, or `--not-fixed` with a note that says why; any other entry takes neither. The entry is appended as a `#### <title>` block, carrying its UID, under the implementing task's `### Retired Backlog Items` subsection (the subsection is created if absent). Two-file atomic write; safe to re-run on crash. A UID already retired is reported and exits 0. `--allow-duplicate-title` retires a second, different entry whose title a block under the task already has; the refusal says when to use it.

```bash
.cwf/scripts/command-helpers/backlog-manager retire \
    --id=fix-foo --task=132 --note-file=<scratch>/task-132/note.txt
```

### `changelog --task=N [--title-file=PATH] [--status-file=PATH] [--impact-file=PATH] [--changes-file=PATH] [--notable-file=PATH]`
Create or update Task N's CHANGELOG entry. An existing entry — including the stub `retire` creates — is updated in place: Status and Impact replaced, the given `Changes` / `Notable` bodies replaced (created in canonical order if absent); `### Retired Backlog Items` is never touched. Creating needs `--status-file` and `--impact-file`; a subtask also needs `--title-file` (a top-level title is derived from its directory). Re-running with the same input writes nothing. A task number with two CHANGELOG entries is refused: merge them by hand.

```bash
.cwf/scripts/command-helpers/backlog-manager changelog --task=132 \
    --status-file=<scratch>/task-132/status.txt --impact-file=<scratch>/task-132/impact.txt \
    --changes-file=<scratch>/task-132/changes.txt
```

## Notes

- All subcommands (read and write) are valid for both LLM auto-invocation and explicit user invocation. There is no skill-side confirmation layer.
- Use `--help` on any subcommand for the canonical usage string from the helper.
- Exit codes: 0 success; 1 validation/argument error; 2 path violation; 3 internal error.

## Success Criteria
- [ ] Free text passed by `--<key>-file` from scratch, never on the command line
- [ ] Helper exit code observed; user informed of failure if non-zero
