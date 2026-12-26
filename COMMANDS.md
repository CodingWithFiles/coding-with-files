# CWF Command Reference

A reference for the Coding with Files (CWF) commands. Commands prefixed with `/` are
Claude Code skills under `.claude/skills/cwf-*`; `cwf-manage` is a shell script invoked
directly. For a one-line overview see the **Commands** section of `README.md`; for the
config schema see `CWF-PROJECT-SPEC.md`.

Tasks live under `implementation-guide/<num>-<type>-<slug>/`, numbered with decimal
notation for nesting (`1`, `1.1`, `1.1.1`). Each task runs a subset of the ten lettered
workflow phases `a`–`j`, every phase split into a planning step and a separate execution
step where applicable.

## Core Commands

### `/cwf-init`
Initialise CWF in the current project: create `implementation-guide/`, generate
`implementation-guide/cwf-project.json`, and wire up project configuration.

### `/cwf-new-task [<num>] [<type>] "description"`
Create a new top-level task directory with the template file set for its type, then
create and check out the task branch. `<type>` is one of `feature`, `bugfix`, `hotfix`,
`chore`, `discovery`; when omitted it is inferred from the description. When `<num>` is
omitted it is allocated by `task-workflow next-num` — max+1 at the target level, never
a reused gap, since the number becomes a release-tag and branch-name component.

```
/cwf-new-task 1 feature "Add user authentication"
/cwf-new-task 2 "Migrate Bash helpers to Perl"     # type inferred
/cwf-new-task "Migrate Bash helpers to Perl"       # number and type both resolved
```

### `/cwf-new-subtask <parent-num> <num> [<type>] "description"`
Create a nested subtask inside an existing task, inheriting parent context via
structural maps. The subtask directory nests under the parent (e.g. task `1.1` →
`implementation-guide/1-feature-parent/1.1-bugfix-slug/`). Finish the parent's plans first, then do its
subtasks one at a time; creating one out of that order needs a reason
([the order](.cwf/docs/workflow/decomposition-guide.md#parent-first-then-subtasks-in-turn)).

### `/cwf-delete-task <task-num> [--force]`
Delete the most-recently-created task (the reverse of `/cwf-new-task`). Refuses to
delete a task that is not the most recent, has already been merged, or has subtasks.

### `/cwf-status [task-num] [--workflow] [--limit=N] [...]`
Show progress across the implementation-guide hierarchy, aggregating per-phase status
into completion percentages. With a task-num, scopes to that task and its subtasks.
Arguments are screened: at most one task-num, and flags only from a fixed allowlist
(see the skill).

### `/cwf-current-task`
Manage the task stack (`.cwf/task-stack`: task dirnames, bottom first, with an
optional `DETACHED` top) — list, push, pop, peek, size, clear, or sync it to the
checked-out branch. Creating, ending and deleting a task, and switching branch, keep it
in step; its rule is stated in `.cwf/docs/context/state-tracking.md` § "The Task
Stack". Stack operations use file locking; do not edit `.cwf/task-stack` directly.

### `/cwf-extract <task-num> <section-name>`
Extract a named section (e.g. `"Goal"`, `"Success Criteria"`, `"Actual Results"`) from a
task's workflow files without loading the whole document.

## Workflow Phase Commands

Run these in order for a task; each operates on the matching `<letter>-*.md` file. Plan
phases come first, then their execution counterparts.

| Command | Phase file | Purpose |
|---------|-----------|---------|
| `/cwf-task-plan <task-num>` | `a-task-plan.md` | Goals, success criteria, milestones, risks, decomposition |
| `/cwf-requirements-plan <task-num>` | `b-requirements-plan.md` | Functional/non-functional requirements, acceptance criteria |
| `/cwf-design-plan <task-num>` | `c-design-plan.md` | Architecture, components, interfaces |
| `/cwf-implementation-plan <task-num>` | `d-implementation-plan.md` | Files to change, steps, validation criteria |
| `/cwf-testing-plan <task-num>` | `e-testing-plan.md` | Test strategy, test cases |
| `/cwf-implementation-exec <task-num>` | `f-implementation-exec.md` | Write the code; record actual results |
| `/cwf-testing-exec <task-num>` | `g-testing-exec.md` | Run the verifications, record results |
| `/cwf-rollout <task-num>` | `h-rollout.md` | Deployment, monitoring, rollback plan |
| `/cwf-maintenance <task-num>` | `i-maintenance.md` | Ongoing support and optimisation |
| `/cwf-retrospective <task-num>` | `j-retrospective.md` | Variance tracking, lessons learned |

Invoke a phase skill with the task number, e.g. `/cwf-task-plan 1` or
`/cwf-implementation-exec 1.1`.

## Utility Commands

### `/cwf-config [init|list|reset]`
Configure CWF paths and settings.

### `/cwf-security-check [verify|report]`
Verify file integrity and source provenance: compares helper-script SHA256 hashes
against `.cwf/security/script-hashes.json` and the canonical source. `verify` performs a
full check; `report` summarises current status.

### `/cwf-backlog-manager`
Show or manipulate the project backlog and changelog — `list`, `add`, `modify`,
`delete`, `retire`, `changelog`, `validate`, `normalise` — via
`.cwf/scripts/command-helpers/backlog-manager`.
Do not edit `BACKLOG.md` / `CHANGELOG.md` directly; the helper enforces the format.

## Installation Management (`cwf-manage`)

`cwf-manage` is a script, run as `.cwf/scripts/cwf-manage <command>`, that manages the
installed CWF version:

| Command | Purpose |
|---------|---------|
| `status` | Show installed version, method, and source |
| `list-releases [--all]` | List available tagged releases from the CWF remote |
| `update [ref]` | Update to a ref (default: latest tag) |
| `rollback <ref>` | Revert to a previous version |
| `check-merges` | Report merge commits on this branch, and which came from old CWF subtree installs (read-only, advisory) |
| `validate [--verbose] [--verbose-baseline]` | Validate config and workflow files; non-zero exit on violations. `--verbose` adds report lines and shows the warnings the phase baseline covers; `--verbose-baseline` keeps the baseline applied and lists each covered item |
| `approve-phase-set <task-path>` | **Owner only, in a terminal.** Approve a task's recorded phase set where it differs from history; commit `implementation-guide/phase-set-approvals.json` to apply it |
| `update-phase-baseline` | **Owner only, in a terminal.** Make the phase baseline match `validate`'s current reported warnings (workflow, history and approvals, CONFIG and SECTION_REFS); refuses if any source ran only partly; commit `implementation-guide/phase-baseline.json` to apply it |
| `fix-security [--dry-run]` | Restore expected permissions **only when the recorded sha256 still matches**; exits non-zero on tampering. Not a way to clear a warning |
| `source-record <source>` | **Installer-internal.** Print the form of a source `.cwf/version` records: the home directory written as `~` |
| `help` | Show usage |

## Release check (`cwf-release-check`)

`.cwf/scripts/command-helpers/cwf-release-check` says whether a release may be published:
see the glossary's [release check](.cwf/docs/glossary.md#release-check). The `pre-push`
hook runs it for each `v<n>.<n>.<n>` tag you push. By hand, in your own terminal:

| Command | Purpose |
|---------|---------|
| `--release=<rev>` | Check a tag or commit before you push it. `--remote=<name>` when there is more than one remote |
| `--release=<rev> --last=<rev>` | The same, naming the last release yourself: for projects whose releases have another form of name |

It exits 0 when the release may be published, 1 when it is refused, 2 for wrong arguments.

## Review seals (`cwf-seal`)

`cwf-seal` is a script, run as `.cwf/scripts/command-helpers/cwf-seal <command>`. Phase
closure reads only seal commits; see the glossary's [seal](.cwf/docs/glossary.md#seal).

| Command | Purpose |
|---------|---------|
| `work <num> <letter> --co-developed-by='<model> <id>' [--add=<path>]...` | The agent's: commit the work under review before a review round |
| `waive <num> <letter> --end=<sha>` | **Owner only.** Accept a range without review: answer Yes when the agent asks, or type the `!` line a refusal prints ([Putting an owner choice](.cwf/docs/skills/security-review.md#putting-an-owner-choice)) |
| `waive <num> start --start=<sha> --end=<sha>` | **Owner only, in your own terminal.** Confirm a task's start the chain cannot derive. It accepts `start..HEAD` on both chains **without review**: run only the `!` line the refusal prints, never a `--start` you compose, and first check the start is the previous task's squash ([Where a task's chain starts](.cwf/docs/skills/security-review.md#where-a-tasks-chain-starts)) |

## Typical Progression

1. **Set up**: `/cwf-init`
2. **Create a task**: `/cwf-new-task 1 feature "major feature"`
3. **Plan it**: `/cwf-task-plan 1` → `/cwf-requirements-plan 1` → … → `/cwf-testing-plan 1`
4. **Do its subtasks**, if the plan lists any, one at a time: `/cwf-new-subtask 1 1.1 "first component"`, through to its merge, then the next
5. **Carry it out**: `/cwf-implementation-exec 1` → … → `/cwf-retrospective 1`
6. **Track progress**: `/cwf-status` and `/cwf-extract` as needed
