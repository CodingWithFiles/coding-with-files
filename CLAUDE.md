# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Status

The Coding with Files (CWF) system is **implemented and operational** (released under
`v{major}.{minor}.{task_num}` tags; new tasks use workflow-file format v2.2).
`## Architecture Overview` covers the core mechanisms.

## Development Commands

### CWF System Commands
- **Build**: Not applicable (documentation system)
- **Test**: `prove -rQ -j16 t/`
- **Lint**: File integrity via `/cwf-security-check`

### Available CWF Skills

**Read `COMMANDS.md`, not a list here** — the curated reference for every skill, its
arguments and its phase ordering. Reference it by path, never as an `@` import: an
import is loaded into every turn.

## Conventions

Conventions live in two directories, split by audience:
- **`docs/conventions/`** — conventions for *developing CWF itself* (this repo only):
  commit style, design alignment, and the coding rules for CWF's own source.
- **`.cwf/docs/conventions/`** — conventions shipped to and binding on *all CWF users*
  (this repo included), referenced by the installed skills at runtime.

When adding a convention, place it by who must follow it: a rule only a CWF maintainer
needs goes in `docs/`; a rule any CWF-using project must honour goes in `.cwf/docs/`.

**Read the directories, not a list here.** This section used to enumerate every
convention by name, which made it a second copy of a fact the files already carried —
and it had already fallen a file behind. Each convention states its own summary and its
own applicability in an `## Index Entry` block, and `alignment-resolve` derives the set
from those blocks at review time, so there is nothing here to keep in step.

Two further classes sit alongside them, same shape, same index block:
- **`.cwf/docs/abstractions/`** — the load-bearing abstractions, each naming where it is
  realised **and where it leaks**.
- **`.cwf/docs/system-metaphors/`** — the shared stories used to name things and predict
  what should exist. See `.cwf/docs/skills/alignment-review.md` for the contract, the
  index-entry format, and how a project records its own.

## Architecture Overview

**Hierarchical Workflow System**: Ten lettered workflow phases (a–j) guide tasks from planning through retrospective. Non-linear state machine with dynamic transitions based on step outcomes. Universal decomposition signals (5 criteria) guide task breakdown into subtasks.

**Token-Efficient Context Inheritance**: Parent context via structural maps (~50-100 tokens per parent) instead of full file reads (~500-1000 tokens). LLM receives headers, line ranges, and Read tool parameters, then decides what to read in detail. Status markers indicate parent context reliability.

**Central Template Pool with Symlinks**: Single source of truth in `.cwf/templates/pool/`, with a per-task-type symlink set selecting which of the a–j files that type gets. Read the symlinks for the current per-type sets.

**Script-Based Helper System**: A suite of helper scripts encapsulates deterministic operations - hierarchy resolution, format detection, status aggregation, version parsing, context inheritance, and more (Perl-based). LLM focuses on intelligence, scripts handle file system traversal.

**Progressive Disclosure Pattern**: Skills reference documentation (`.cwf/docs/workflow/`) rather than duplicating content. Helper scripts provide structural information, LLM decides what matters. Reduces token consumption while preserving agency.

**Sealed Review**: a reviewed phase closes only on seal commits (`CwF-Seal` trailers) — a review round's seal or the owner's waiver; `cwf-seal work` is the agent's, `cwf-seal waive` the owner's alone. See the glossary's [seal](.cwf/docs/glossary.md#seal).

**Security Model**: recorded per-file `permissions` are an **upper bound** — `cwf-manage validate` flags a file only when it is *more* permissive than recorded and `fix-security` clamps it back down (`actual & recorded`), never raising a bit; every recorded mode carries **owner bits only**, which is what makes it reachable from a checkout under any umask (see [Recorded permissions are a ceiling](.cwf/docs/conventions/hash-updates.md#recorded-permissions-are-a-ceiling)). SHA256 content verification via `.cwf/security/script-hashes.json`; git-based version tracking.

## System Integration

- **Helper Scripts**: `.cwf/scripts/command-helpers/` with self-documenting names
- **Configuration**: Hierarchical config system with `cwf-project.json`
- **Version Tracking**: Git-based versioning (`git describe` format `<tag>-<commits-since>-g<short-sha>`, e.g. `v1.1.x-<n>-g<sha>`)
- **Task Management**: Support for GitHub/GitLab/JIRA with internal fallback
- **Task Stack**: `.cwf/task-stack` file stores current task context (managed via `/cwf-current-task`)

## File Protection (Advisory)

The following files should not be directly edited with Edit or Write tools. Use the designated skills instead:

### `.cwf/task-stack`
- **Purpose**: Tracks current task context as a LIFO stack
- **Format**: Newline-delimited task dirnames (e.g., `34-feature-add-task-stack-script`)
- **Use instead**: `/cwf-current-task` skill for all operations (push, pop, list, clear)
- **Rationale**: Stack operations require atomic file locking (flock) to prevent corruption
- **Advisory**: If you need to manipulate the stack, use the skill - direct edits may corrupt the file format

## Versioning

CWF uses `v{major}.{minor}.{task_num}` semver tags on the main branch.

- **major**: breaking changes — wf file format changes, removal of installed features,
  install script incompatibilities
- **minor**: new user-visible features (new skills, new workflow phases, new helper scripts)
- **patch = task_num**: CWF task number of the most recently completed task at time of
  tagging; never set manually

**Tagging, pushing tags, and creating GitHub releases are human-only actions.** Models
must not `git tag`, `git push --tags`, create releases, or suggest merging to main.

**This convention is internal to CWF development.** Do not reference this section from
any installed file (`.cwf/docs/`, `.cwf/templates/`, `.cwf/scripts/`, or skills).

## Compact instructions

Applies to auto-compaction as well as `/compact`. Carry forward:

- Every prohibition above — the tagging/merge ban, the file-protection rules, and the
  "surface security signals, never smooth them" position. Summarising these away is a
  session-scoped weakening that leaves no diff to review.
- In-flight workflow state: current task path, current phase, and any decision taken
  but not yet written to a task file.
- Whatever the user has just corrected that is not yet recorded.
- **Any unresolved diagnostic or failing gate** — a `cwf-manage validate` violation, a
  sha256 or permission mismatch, a failing `prove -r t/`, a reviewer `findings` verdict.
  These live only in tool output, so the drop rule below would erase the single record
  that a gate is red. Losing one is how a session resumes believing it is green.

Drop tool output other than the above, superseded approaches, and file contents that
can be re-read.

`.cwf/docs/conventions/session-hygiene.md` owns the full preservation list and the
"do not propose `recompute-hashes` / `validate --fix` / `/clear`-as-gate-bypass" rule;
this section names what must survive, that file explains why.