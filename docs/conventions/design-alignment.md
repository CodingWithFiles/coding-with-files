# Design Alignment

## Index Entry
- **Summary**: Single-source-of-truth locations and naming patterns for CWF skills, helper scripts, templates and rules, plus the audit checklist for renaming or removing any of them.
- **Applies-when**: a change renames, removes, or adds a skill, helper script, template, rule or agent — anything with a name that other artefacts refer to.

No `Applies-to` glob: the violation is a reference left behind somewhere else, so the
files that matter are precisely the ones the changeset does *not* contain.

This document describes the conventions that keep CWF skill, helper-script,
template, and rule names consistent across the codebase, and the audit
procedure to follow when renaming or removing any of them.

Scope: CWF *development* (this repository). Conventions that need to
ship with installed CWF copies — because adopters' agents face the same
constraint in their own repositories — live under
`.cwf/docs/conventions/` (e.g. `subagent-tool-selection.md`,
`tmp-paths.md`), with no dev-repo mirror.

## Convention

### 1. Single source of truth

Every named CWF artefact has exactly one canonical location. All other
mentions are *references*.

| Artefact      | Canonical location                            |
|---------------|-----------------------------------------------|
| Skill         | `.claude/skills/<name>/SKILL.md`              |
| Helper script | `.cwf/scripts/command-helpers/<name>`         |
| Top-level CLI | `.cwf/scripts/<name>` (e.g. `cwf-manage`)     |
| Migration     | `.cwf/scripts/migrations/<name>` — named for what it does, exempt from §2's `cwf-` prefix (e.g. `record-phase-sets`) |
| Template      | `.cwf/templates/pool/<file>.template`         |
| Install template | `.cwf/templates/install/<file>` (copied into a project by `cwf-apply-artefacts`) |
| CwF git hook part | `.cwf/templates/install/githooks/<hook>.d/1N-cwf-<name>` (installed as a copy at `.githooks/<hook>.d/`) |
| Rule          | `.claude/rules/<name>.md`                     |
| Workflow doc  | `.cwf/docs/workflow/<name>.md`                |
| Convention    | `.cwf/docs/conventions/<name>.md` (shipped) or `docs/conventions/<name>.md` (CWF-development only) |
| Helper reference doc | `.cwf/docs/reference/<name>.md`        |
| Abstraction   | `.cwf/docs/abstractions/<name>.md`            |
| System metaphor | `.cwf/docs/system-metaphors/<name>.md`      |

A rename means moving the canonical file; everything else is a reference
update (Step 3 below).

### 2. Naming patterns

- **`cwf-` prefix** on every CWF-owned skill, helper script, top-level
  CLI, and rule. The prefix is what distinguishes CWF artefacts from
  user or third-party ones in the same directory.
- **kebab-case** throughout. No camelCase, no underscores.
- **Phase-letter prefix** (`a-` … `j-`) on workflow files and on the
  phase skills that drive them. The letter encodes the phase
  position; renaming a phase requires updating the letter table in
  `.claude/rules/cwf-workflow-files.md`.
- **Version suffix `-v<major>.<minor>`** on helper scripts only, and
  only for genuine version-dispatch (e.g. `status-aggregator-v2.1`,
  routed by `CWF::VersionRouter`; a future layout's backend gets its own
  suffix). **Never on skills.**
  Skill versioning is tracked by the repo's git tag, not the filename.
- **`<name>.d/` subdirectory pattern** for helper-script subcommand
  dispatch (e.g. `context-manager` + `context-manager.d/location`).
  The dispatcher and its subcommand files share a single canonical
  base name.
- **No legacy aliases**. CWF eats its own dog food and is the only
  consumer of these names; the post-rename name is the only name
  (see *Deprecation* below for the exceptions: `cwf-manage`
  subcommands, and the Task 306 phase renames of helper flags, a config
  key, output fields and doc paths).

### 3. Rename audit checklist

Before committing a rename of any artefact in §1 — **and before moving a
responsibility from one artefact to another**, which is a rename in every
respect this checklist cares about. Task 279 moved the review capture from one
hook to another and initially audited by grepping the *payload field* the old
writer read. That answers "which docs name the field", not "which docs name the
writer": the correct grep returned 20 files, two of which the plan had recorded
as unaffected.

1. **Grep the repo** for the old name, excluding task records:

   ```bash
   git ls-files | grep -v ^implementation-guide/ \
     | xargs grep -l '<old-name>'
   ```

   Walk every hit and update.

2. **Phase skills**: if the renamed skill is one of the ten phase-letter
   skills, update the letter → skill table in
   `.claude/rules/cwf-workflow-files.md`.

3. **Templates**: if a template under `.cwf/templates/pool/` is
   renamed, the per-task-type symlinks (`bugfix/`, `feature/`, …)
   must be re-created to point at the new pool file. Verify with:

   ```bash
   .cwf/scripts/cwf-manage validate
   ```

   Validate exits non-zero on broken symlinks and on stale
   `script-hashes.json` entries; both are common rename casualties.
   When a rename or edit touches a hashed file, refresh the entry
   in the same commit — see `.cwf/docs/conventions/hash-updates.md`.

4. **`cwf-manage` and its subcommands**: see *Deprecation* below;
   these are not in-repo references only.

5. **Output artefacts**: re-run a representative skill (e.g.
   `/cwf-status`) and grep its output for the old name. Source-level
   greps miss strings emitted from templates or computed at runtime;
   this caught regressions in Tasks 59 and 90.

### 4. Deprecation

**In-repo artefacts (skills, helpers, templates, rules)**: no
deprecation period. CWF develops itself; there are no external consumers
of these names. Rename + update all references + ship in one task.

**`.cwf/scripts/cwf-manage` and its subcommands**: weak external
contract. Installed CWF copies upgrade independently of upstream
(see `INSTALL.md` and `.cwf/docs/workflow/versioning-standard.md`),
so an installed project may invoke `cwf-manage` subcommands that the
upstream renamed yesterday.

- Renaming `cwf-manage` itself is a breaking change and requires a
  major version bump.
- Renaming a subcommand: keep the old subcommand name as an alias
  for one minor version, with a one-line stderr deprecation warning
  pointing at the new name. Remove the alias in the next minor.

**Helper flags, config keys, output fields and doc paths an installed
project's own scripts or config may name** (Task 306): the same weak
contract as a `cwf-manage` subcommand, because an installed copy's
skills, CI or memories can name them. Rename with the old name kept as
an alias that warns once on stderr naming the new one, through one
helper (`CWF::Common::resolve_renamed_flag`); remove it in the next
minor. The Task 306 aliases are the exception (owner decision, Task 308):
they stay for one release past `v2.0.x`, because `v2.0.x` is itself a major
release whose other breaking change is the dropped v2.0 format. The Task
306 rows:

| Old | New | Old name, until removed |
|---|---|---|
| `security-review-changeset --wf-step` | `--phase-stem` | warns |
| `alignment-resolve` / `best-practice-resolve --phase` | `--phase-stem` / `--phase-glob` | accepted as `--phase-glob`; warns |
| `security-review-classify --phase <token>` | `--phase-stem <stem>` | warns |
| `review-report-preserve --phase <token>` | `--phase-stem <stem>` | warns |
| `workflow-manager control --current-step` | `--current-phase` | warns |
| `workflow-manager control` line `Next workflow step:` | `Next phase:` | none: renamed outright (read by the model, not parsed) |
| config `wf_step_config` | `phase_config` | read and merged; only `cwf-manage validate` warns |
| `task-context-inference` `workflow_step(s):` | `phase(s):` | both printed |
| `.cwf/docs/workflow/workflow-steps{/,.md}` | `phases{/,.md}` | relative symlinks, **permanent**, checked by validate |

A doc path is the exception to "remove next minor": a link, a bookmark
or a model's memory naming the old path has no deprecation warning to
see, so the old path stays as a link.

**Install methods (`CWF_METHOD` values)**: a weak external contract
like `cwf-manage` — a consumer's CI may pass `CWF_METHOD=<value>`.
Removing a method is therefore migration-backed, not a hard break:

- `subtree` (Task 185): refused at fresh-install method validation
  (`scripts/install.bash`) because `git subtree add --squash` forces a
  merge commit into the consumer's history. There is no alias period —
  the value is refused with an actionable message naming `read-tree`
  (default) and `copy` (fallback). Existing `subtree` installs are
  **migrated** on `cwf-manage update` (the recorded method is
  translated to `read-tree` before laydown), so an installed project is
  moved forward rather than broken. `cwf-manage check-merges` surfaces
  any pre-existing subtree merge commits; CWF never rewrites history.

**Mid-task scope expansion**: if a rename turns out to touch more
surfaces than planned, escalate to the user with an updated
estimate. Do not silently expand scope; do not ship a partial
rename.

### 5. Cross-document references

- **Progressive disclosure** — skills reference docs in
  `.cwf/docs/`; docs do not duplicate skill content. A skill that
  needs deep procedural detail links into a doc; the doc owns
  the prose.
- **The convention directories are the discovery surface**, not a list
  in `CLAUDE.md`. That enumeration was removed in Task 237 precisely
  because it was a second copy that had already gone stale. When adding
  a convention, abstraction or system metaphor, give the new file an
  `## Index Entry` block (`**Summary**`, optional `**Applies-to**`,
  `**Applies-when**`) and it is discovered automatically —
  `alignment-resolve` derives the set from those blocks at review time.
  Add it to no list. See `.cwf/docs/skills/alignment-review.md`.
- **Glossary**: if the convention introduces a new term, add it to
  `.cwf/docs/glossary.md` so other docs can refer to it without
  redefining it.

## Why

Without these conventions, every rename is a search-and-replace
guessing game. Three concrete failures motivate the doc:

- **Task 35**: command references in `.claude/commands/` lagged a
  rename for two task cycles before being noticed.
- **Task 59 → Task 90**: a rebrand passed source-level grep but
  left stale strings in computed output, which only surfaced when a
  user generated a sample artefact a month later.
- **Task 81**: a new file (`c-design-plan.md`) was missed in the
  commit because `git status` was not checked before staging.

The audit checklist (§3) closes each of these.

The single-source-of-truth rule (§1) makes "where is this defined?"
a one-step lookup — important because CWF is read 10× more than
written.

The deprecation policy (§4) is asymmetric on purpose: in-repo
renames are cheap (one task, one PR); `cwf-manage` renames are
expensive (every installed project breaks until they pull). The
asymmetry should not be hidden.

## Existing usage

Phase-skill ↔ phase-letter table that must stay in sync on rename:
`.claude/rules/cwf-workflow-files.md`.

Helper scripts using version-suffix dispatch (one routable layout today, v2.1;
`CWF::VersionRouter` is where a future one is added):
- `.cwf/scripts/command-helpers/status-aggregator-v2.1`
- `.cwf/scripts/command-helpers/context-inheritance-v2.1`

Helper scripts using the `<name>.d/` subcommand pattern:
- `context-manager` + `context-manager.d/{location,hierarchy,inheritance,version}`
- `task-workflow` + `task-workflow.d/{create,delete,next-num}`
- `workflow-manager` + `workflow-manager.d/{control,gate,status}`

Conventions doc style this file follows:
- `docs/conventions/perl.md`
- `docs/conventions/git-path-output.md`
- `docs/conventions/commit-messages.md`

Validation tool used by §3 step 3:
- `.cwf/scripts/cwf-manage validate`
