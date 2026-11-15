# Context Tools for Workflow Commands

This document describes the context tools used by workflow commands to provide task resolution and parent context awareness.

## Command Arguments

All workflow commands accept a single argument:
- `<task-num>`: the task's dotted number (e.g., "1", "1.1", "1.1.1"); see
  [task-num](../glossary.md#task-num). It is screened by the preamble's
  [Task-num Validation](../skills/workflow-preamble.md#task-num-validation) before any
  helper is called.

The helpers below accept more than a skill does: any [task-id](../glossary.md#task-id),
including a full or last-element [task-path](../glossary.md#task-path).

## Context Tools

### context-manager hierarchy
**Purpose**: Resolve a task-id to its task directory, with metadata

**Usage**: `.cwf/scripts/command-helpers/context-manager hierarchy <task-num> [--format=json]`

**Returns**:
- Full directory path to task
- Task number, type, and slug
- Template format version (2.1 or 2.2; a task in the v2.0 phase-file names is refused)
- Parent task-num (if subtask; `parent_num` in JSON)
- Task depth in hierarchy

**Exit codes**:
- 0: Success
- 1: Invalid or conflicting identifier
- 2: Task not found, or not uniquely resolvable
- 3: Missing required argument

### context-manager inheritance
**Purpose**: Extract parent task context with headers, line ranges, and status markers

**Usage**: `.cwf/scripts/command-helpers/context-manager inheritance <task-num> [--format=json]`

**Returns**:
- Structural map of all parent tasks
- For each parent workflow file:
  - File path and status marker
  - Section headers with line ranges (Lstart-end)
  - Read tool parameters (offset, limit)
- Token-efficient (~50-100 tokens per parent vs 500-1000 for full files)

**Exit codes** — three outcomes, and a caller must keep them apart:
- 0: Success — the map is on stdout
- 3: No parent tasks (top-level task) — proceed without parent context
- 1 or 2: Failure (missing, invalid or unresolvable identifier; no task tree) — stop and
  report the message. Never treat a failure as "top-level".

**Value**: Enables progressive disclosure - LLM sees document structure and decides what to read in detail

## Context Section Usage in Commands

Workflow commands load context as model-run steps, **after** the task-num screen: see
[Workflow Preamble](../skills/workflow-preamble.md) Steps 1–2. There is deliberately no
`!`-prefixed pre-execution template here. A `!` command runs before any screen can
apply, so it would hand raw arguments to a shell, and its `2>/dev/null || echo` fallback
reported every failure as "no parent context".

## Progressive Disclosure Pattern

1. **Step 1**: `context-manager hierarchy` provides task location and metadata
2. **Step 2**: `context-manager inheritance` provides structural map of parent context
3. **Step 3**: LLM reviews structural map and decides what parent sections are relevant
4. **Step 4**: LLM uses Read tool with offset/limit parameters to read only necessary parent sections

This pattern reduces token consumption while preserving LLM agency to decide what context matters.
