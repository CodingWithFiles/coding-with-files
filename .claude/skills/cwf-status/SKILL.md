---
name: cwf-status
description: Show progress across implementation guide hierarchy (v2.0)
user-invocable: true
allowed-tools:
  - Read
  - Bash
---

## Scope & Boundaries

**This step**: Display task progress and workflow status.
**Not this step**: Modifying tasks or advancing workflow phases.

## Context

**Task arguments**: {arguments}

**First**: Run `.cwf/scripts/command-helpers/context-manager location` using the Bash tool to confirm git root.

**Screen the arguments first** — before any of them reaches a Bash command line.
Split `{arguments}` on whitespace. Each word must be one of:
- **at most one** task-num: digits separated by dots (the preamble's
  [Task-num Validation](../../../.cwf/docs/skills/workflow-preamble.md#task-num-validation) rule);
- exactly one of these flags, character for character: `--workflow`, `--no-workflow`,
  `--limit=<digits>`, `--depth=-1`, `--depth=<digits>`, `--sort=numeric`,
  `--sort=date`, `--sort=modified`, `--format=markdown`, `--format=json`.

Anything else — a second task-num, any other word, any shell metacharacter — **stop**
and tell the user the arguments were refused because a word is not a task-num or an
allowed flag. **Do not repeat the offending word.** Why this is a rule the model applies
rather than a script: the hazard is composing a Bash command line from `{arguments}`,
and any script given the raw arguments would itself have to be called through such a
line, so the screen must act before composition.

**Mandatory context** (run before analysis, with the screened words only):
- Run `.cwf/scripts/command-helpers/workflow-manager status <screened words>` using the Bash tool. This is the primary output — display and analyse the results.

## Workflow

**Arguments**: task-num (optional) — specific task to show (e.g., "1", "1.1"), plus
allowed flags

### 1. Resolve the Task (if a task-num was given)
- Use `context-manager hierarchy <task-num>` to verify task exists
- If none: show all tasks from implementation-guide/ root

### 2. Calculate Progress
- **With argument**: `workflow-manager status [task-num]` (auto-enables --workflow)
- **Without argument**: `workflow-manager status` (auto-enables --sort=modified --limit=5)
- Override defaults with explicit flags (--workflow, --no-workflow, --limit=N)

### 3. Display Visual Tree
Format with indicators: check Finished (100%), gear In Progress (1-99%), circle Not Started (0%)

There is a **fourth** state, and it must not be folded into "Not Started". The
helper marks a task whose phase set could not be determined with a `?` indicator
and prints `phase set undeterminable` in place of a percentage (`"progress":
null` in JSON). That is "cannot assess", not "assessed at zero" — report it as
such, and never render it as 0%. Its cause is the task type's template
directory, not the task.

### 4. Provide Context
For tasks in progress: current workflow step, next recommended action, blockers

### 5. Summary Statistics (optional)
If showing all tasks: total by type, overall completion, tasks by status

## Success Criteria
- [ ] Status output retrieved and displayed
- [ ] Progress indicators shown
- [ ] Context provided for in-progress tasks
