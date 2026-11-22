# CWF Project Configuration Specification

## Goal

Define the schema for the `cwf-project.json` configuration file that adapts the CWF
system to a project's task types and versioning.

This document distinguishes two kinds of keys:

- **Validated keys** — checked by `CWF::Validate::Config` (`.cwf/lib/CWF/Validate/Config.pm`)
  and enforced on every `cwf-manage validate` run. A malformed validated key fails the
  integrity gate.
- **Pass-through keys** — conventionally present in a project config and read by various
  helpers, but **not** checked by the validator. Their shape is by convention only; the
  validator neither requires nor rejects them.

The validator is the single source of truth for what is enforced. If this document and
`CWF::Validate::Config` ever disagree, the code wins.

## File Location

```
<git-root>/implementation-guide/cwf-project.json
```

A project with no config file is a valid pre-init state — the validator treats an absent
file as "nothing to check", not an error.

## Validated Keys

### `supported-task-types` (required)
- **Type**: Array of strings.
- **Rule**: Must be present, must be a JSON array, and must **equal the canonical set**
  exactly — no unknown types, no missing types. The canonical set is derived from
  `CWF::WorkflowFiles::V21::supported_types()`, currently:
  `feature`, `bugfix`, `hotfix`, `chore`, `discovery`.
- **Why exact-match**: each type maps to a fixed workflow-file set (the symlinks in
  `.cwf/templates/<type>/`), so an unrecognised type has no template set and a missing
  type would silently disable a workflow.

### Retired: `source-management`
- No longer read or required. A config that still carries the block is reported by
  `cwf-manage validate` as obsolete (key and file only), not as a violation; remove it.
- Branch names have one fixed shape, `<task-type>/<task-num>-<slug>`, produced by
  `CWF::TaskPath::format_branch`.

### `versioning` (required)
- **Type**: Object. Absent ⇒ a `cwf-manage validate` violation: every version helper needs
  `major_minor`, and without it they fail. `/cwf-init` seeds it on a fresh install
  (`cwf-version-seed`).
- **`major_minor`** (required): string matching `\Av[0-9]+\.[0-9]+\z` (ASCII digits, no
  trailing newline), e.g. `"v1.1"`.
- **`last_released`** (optional): string matching `/^v\d+\.\d+\.\d+$/`, e.g. `"v1.1.232"`;
  validated only if present.
- **`main_branch`** (optional): string, the trunk's branch name. Absent ⇒ `"main"`. Read
  by `CWF::Versioning::main_branch`, which refuses a non-string value; `cwf-manage
  validate` does not check it.

### Retired: `trunk`
- No longer read. A config that still carries it is reported by `cwf-manage validate` as
  obsolete, naming its replacement `versioning.main_branch`, not as a violation; move the
  value there.

### `phase_config` (optional)
- **Type**: Object keyed by phase stem. Absent ⇒ no check.
- **Old name**: `wf_step_config`, a deprecated alias read for one release past v2.0.x;
  `cwf-manage validate` reports it (not a violation). When both are set they merge per setting, `phase_config`
  winning.
- **Rule**: Each phase value must be an object whose every value is a boolean
  (`true`/`false`), except `max_review_rounds`. Used to toggle per-phase behaviour, e.g.:
  ```json
  "phase_config": {
    "retrospective": { "bump_version": true, "tag_version": false }
  }
  ```

### `sandbox` (optional)
- **Type**: Object. Absent ⇒ no check.
- **`enabled`**, **`fail-if-unavailable`**, **`violation-logging`** (optional): each must
  be a boolean if present.
- **`credential-deny-list`** (optional): array of path strings (e.g. `["~/.ssh", "~/.aws"]`).
  An absent list with `enabled: true` is valid.
- **`planning-write-guard`** (optional): enum, one of `off`, `observe`, `enforce`
  (the allowed set is `CWF::PlanningGuard::PLANNING_GUARD_VALUES`). Absent ⇒ `off`.

## Pass-through Keys (not validated)

These keys appear in the dog-fooded `implementation-guide/cwf-project.json` and are read
by individual helpers, but `CWF::Validate::Config` does **not** check their presence or
shape. Treat the structures below as convention, not contract — do not assume the
validator will catch a mistake in them.

- **`project-name`** / **`description`**: human-readable identification.
- **`task-tracking`**: task-system integration — `system`, `base-url`, `id-format`, and a
  `fallback` block for tasks without an external issue (e.g. `internal-{{number}}`).
- **`directory-structure`**: `base-path`, `max-depth`, and the task-directory `pattern`.
  The task tree is fixed at `implementation-guide`: task creation refuses any other
  `base-path`, under either `directory-structure.base-path` or the legacy
  `directory_structure.base_path` spelling.
- **`integration`**: tool paths (e.g. `claude-code.autoload-config`).
- **`security`**: `canonical-source` for the install/verify origin, `file-integrity`
  globs, `review.max-lines-exclude-paths`, and `version-tracking`. (Hash enforcement
  itself lives in `.cwf/security/script-hashes.json`, not here.) The
  `review.max-lines-exclude-paths` default ships **seeded** in
  `cwf-project.json.template` (generic test/generated/vendored/doc-only globs) for
  new projects. `review.max-lines` is **not** template-seeded — the built-in cap
  default (1000) lives in `security-review-changeset`; set the key only to diverge.
- **`workflow`**: `required-sections`, the `status-values` map used by status
  aggregation, and `closure.refuse-on-states` — the phase-closure strictness knob.
  It is an array of recorded review states (`findings`, `error`, `capture-absent`,
  `deferred`; `no findings` is not a permitted value) that must **refuse** phase
  closure, over and above the unconfigurable floor. Default `[]`, and **not**
  template-seeded — the default is today's behaviour, so set the key only to
  diverge. Any tiering added later **unions** rather than replaces, so a setting
  is a floor another tier can raise but none can narrow. See
  [The closure gate](.cwf/docs/skills/checkpoint-commit.md#the-closure-gate).
- **`templates`**: a legacy per-type filename map. The active template source is the
  per-type symlink set under `.cwf/templates/`; this block is vestigial.

## Minimal Valid Configuration

The smallest config that passes `cwf-manage validate`:

```json
{
  "supported-task-types": ["feature", "bugfix", "hotfix", "chore", "discovery"]
}
```

## Configuration With Optional Validated Blocks

```json
{
  "supported-task-types": ["feature", "bugfix", "hotfix", "chore", "discovery"],
  "versioning": {
    "major_minor": "v1.1",
    "last_released": "v1.1.232"
  },
  "phase_config": {
    "retrospective": { "bump_version": true, "tag_version": false }
  },
  "sandbox": {
    "enabled": false,
    "fail-if-unavailable": true,
    "violation-logging": false,
    "credential-deny-list": ["~/.ssh", "~/.aws"],
    "planning-write-guard": "off"
  }
}
```

## Usage in CWF Commands

### `/cwf-init`
- Creates an initial `cwf-project.json` for the project.

### `/cwf-new-task`
- Validates the requested task type against `supported-task-types`.
- Checks out the branch the template copier prints (`Branch:`), which is
  `CWF::TaskPath::format_branch(<task-num>, <task-type>, <slug>)`.

### `cwf-manage validate`
- Runs `CWF::Validate::Config` against the validated keys above and reports any
  violation with a `field`, `actual`, `expected`, and `fix` line. A retired key is
  reported on its own line and does not fail the gate.

## Validation Summary

1. **Required**: `supported-task-types` (exact canonical set), and
   `versioning.major_minor` (`\Av[0-9]+\.[0-9]+\z`).
2. **Optional, validated when present**: `versioning.last_released`
   (`/^v\d+\.\d+\.\d+$/`), `phase_config` (per-phase boolean flags),
   `sandbox` (boolean switches, string deny-list, `planning-write-guard` enum).
3. **Everything else** is pass-through: read by helpers, not checked here.
