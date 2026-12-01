# Accept flexible task identifiers in helpers - Requirements
**Task**: 235 (feature)

## Task Reference
- **Task ID**: internal-235
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/235-accept-flexible-task-identifiers-in-helpers
- **Template Version**: 2.2

## Goal
Define what "accept flexible task identifiers" must do: which input forms resolve,
how exact-match and ambiguity behave, and which safety properties are preserved.

## Terminology (canonical forms of one task)
Using this task as the worked example:
- **task-num**: hierarchical number — `235` (subtask: `1.2`).
- **task-path (slug)**: the descriptive slug — `accept-flexible-task-identifiers-in-helpers`.
- **branch-segment** = `{task-num}-{task-path}` — `235-accept-flexible-task-identifiers-in-helpers`
  (the git branch name minus its `feature/` type prefix).
- **dir-basename** = `{task-num}-{type}-{task-path}` — `235-feature-accept-flexible-task-identifiers-in-helpers`
  (a real task directory name; note the extra `type` token the branch-segment omits).

## Existing machinery (grounds the requirements)
The shared resolver already exists: `.cwf/lib/CWF/TaskPath.pm` (the `context-manager
hierarchy` CLI is a thin wrapper over it). Relevant to this task:
- `resolve_num` resolves task-num, but on a multi-match glob it **silently takes the
  first** (`$matches[0]`) — no ambiguity rejection.
- `resolve_branch` / `resolve_path` already accept the branch and dir-basename forms,
  but each **parses out the num and delegates to `resolve_num`, discarding the
  slug/type tail** — so a valid num with a wrong slug still resolves (num-authoritative).
- `parse_dirname` expects `num-type-slug`; the **branch-segment** form (`num-slug`, no
  type) mis-parses through it (reads the first slug word as the type).
- `validate` anchors with `/^…$/` (accepts a trailing newline), and `branch_exists`
  shells out via interpolated backticks.
- Several helpers use the **raw** identifier as a filesystem path component
  (e.g. `best-practice-resolve`, `plan-mechanical-check`: `scratch_dir($task_num)`);
  today the digits-only validator is the path-injection guard.

## Functional Requirements
### Core Features
- **FR1 — Accept four input forms**: every in-scope helper's task-identifier argument
  resolves an input equal to any of: task-num, task-path (slug), branch-segment, or
  dir-basename (incl. a filesystem path whose basename is the dir-basename). Num,
  branch, and dir-basename reuse existing `CWF::TaskPath` resolution; **slug-only and
  branch-segment are net-new** and must not be routed through `parse_dirname`.
  - AC: all four forms resolve to the same task; the <sibling project E>-observed failing input (the
    directory / branch form) now resolves rather than erroring.
- **FR2 — Exact match of the whole identifier**: resolution requires the supplied
  task-num **and/or** task-path to match a task exactly. A form that carries a slug
  (or type) whose value does **not** equal the resolved task's slug (or type) is an
  **error**, not a num-authoritative resolve.
  - AC: `235-feature-WRONG-SLUG` and `235-WRONG-SLUG` error; `23` does not resolve to
    `235`; matching is byte-equal (no prefix/substring/fuzzy/case-fold).
- **FR3 — Add the `--task-num` argument name**: wherever a helper accepts the identifier
  via `--task-path`, it also accepts `--task-num`; both names accept **all** FR1 forms
  identically (synonyms, not narrower subsets).
  - AC: `--task-num=235-accept-…` and `--task-path=235` both resolve identically.
- **FR4 — Reject ambiguity and non-existence**: an input matching **zero** tasks, or
  **more than one** (e.g. two tasks sharing a slug), is rejected — the resolver
  enumerates and rejects rather than first-matching.
  - AC: a non-existent identifier errors; a duplicate-slug fixture (two tasks, same
    slug) errors with a disambiguation message naming the candidates.
- **FR5 — Argument-name handling**: if both `--task-num` and `--task-path` are supplied,
  they must resolve to the **same** task, else error. If **neither** is supplied, the
  helper errors as it does today (behaviour unchanged).
  - AC: same-task duplicates tolerated; a mismatch errors without acting; the
    neither-supplied path is unchanged.
- **FR6 — No echo of rejected input, at every entry point**: malformed or unresolved
  input is rejected without being echoed back in the message, and reaches no shell or
  path construction. This **preserves** `workflow-manager gate`'s behaviour and
  **corrects** the `context-manager hierarchy` entry point, which currently echoes the
  raw input.
  - AC: an input with shell metacharacters / traversal is rejected, is absent from the
    message, and no entry point echoes raw input.
- **FR7 — Resolved-num, not raw input, for all derived paths/commands**: every in-scope
  helper constructs scratch paths, filenames, and shell/git arguments from the
  **resolved canonical task-num**, never from the raw (now non-numeric) identifier.
  - AC: after migration, no in-scope helper interpolates the raw identifier argument
    into any path or command (grep-verifiable).

### User Stories
- **As an agent** invoking a CWF helper, **I want** to pass the task directory or branch
  name I already hold **so that** I stop hitting `Invalid task-path format`.
- **As a maintainer**, **I want** one shared resolver **so that** every helper accepts
  identifiers identically and the safety guarantee lives in one place.

## Non-Functional Requirements
### Performance (NFR1)
- Resolution is local-only (enumerate task directories; no network) with no per-call
  process fan-out beyond directory globbing; added latency is imperceptible.

### Usability (NFR2)
- Failure messages state the accepted forms and, for ambiguity, name the candidates —
  consistent wording across all in-scope helpers. The numeric form stays the
  zero-surprise default; no caller is forced to change.

### Maintainability (NFR3)
- Resolution lives in exactly one place — `CWF::TaskPath` — reused by every in-scope
  helper and unit-testable in isolation (input string → resolved task-num | error).
  Library-level errors use caller-located reporting (`Carp::croak`) so the failing
  helper, not the resolver internals, is blamed.

### Security (NFR4)
- Rejected input is never echoed (FR6); resolution never constructs a path from raw
  input nor passes raw input to a shell; the supplied path form is reduced to its
  basename **string** and compared by equality — never `stat`/opened/`rel2abs`'d.
- Any reject-malformed screen anchors with `\A…\z` (not `$`/`\Z`) and matches with
  ASCII semantics (`/aa`); the match step itself uses string `eq` against enumerated
  canonical forms, not a fixed-pattern regex.
- Raw input is never routed through `branch_exists` (shell backticks); existence checks
  use exact, list-form git (the `parent_branch_ancestry` pattern).
- Any hashed script modified is hash/permission-refreshed in the same commit
  (`hash-updates.md`).

### Reliability (NFR5)
- Backward compatible: every input that resolved before resolves to the same task;
  success/failure exit-code contracts are unchanged. Resolution is deterministic —
  ambiguity is rejected, never first-matched.

## Constraints
- Perl core-only, POSIX; existing conventions (`perl.md`, `git-path-output.md`,
  `shell-hygiene.md`, `hash-updates.md`).
- Extend `CWF::TaskPath`; do not reimplement num → directory mapping elsewhere.
- No change to the public success-path output contract of the helpers.

## Resolved decisions
- **Scope** = all helper command entry points that today accept a task identifier and
  reject non-numeric forms; exact enumeration is a design deliverable.
- **Both-names-supplied** = must-agree, else error (FR5) — owner-confirmed.
- **Subtasks** in scope; all forms resolve for nested tasks by exact match.
- **Full `feature/`-prefixed branch name** = in scope — `parse_branch` already strips the
  `type/` prefix, so the cost is low.
- **dir-basename form** = in scope (FR1) — `resolve_path` already accepts it; the added
  work is FR2's tail-equality check, not new parsing.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [x] **Complexity**: 3+ concerns? Yes (resolver changes, helper migration, security,
      docs) — cohesive around one capability; single task retained (see a-task-plan).
- [ ] **Risk**: isolate? No — security is intrinsic to the resolver.
- [ ] **Independence**: separable? Partially; not worth splitting.

## Acceptance Criteria
- [ ] AC1: All four forms resolve the correct task across in-scope helpers; numeric form
      unchanged; the <sibling project E>-failing directory/branch input now resolves.
- [ ] AC2: `--task-num` and `--task-path` are synonyms accepting all forms identically;
      both-supplied-must-agree and neither-supplied behave per FR5.
- [ ] AC3: Wrong-slug/type tails error (FR2); near-miss, ambiguous (duplicate-slug
      fixture), and non-existent inputs error clearly; rejected malformed input is never
      echoed at any entry point.
- [ ] AC4: Backward-compatibility regression suite (existing numeric callers) passes.
- [ ] AC5: A pinned literal fixture reproducing an <sibling project E>-observed failing input (e.g.
      `--task-path=234-bugfix-capture-exec-review-verdicts-in-subagentstop-hook`) resolves;
      the test is written to fail against current code first.
- [ ] AC6: No in-scope helper interpolates the raw identifier into a path or command
      (FR7, grep-verifiable).

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All acceptance criteria met on the migrated helper surface: four identifier forms under either flag (FR1/FR2), exact-match-or-error (FR3), must-agree when both supplied (FR5), backward-compat for bare-num incl. subtasks (AC4), no-echo on rejection (FR6/NFR4), canonical num flows downstream (FR7), and the AC5 <sibling project E>-form sample resolves. The in-scope helper set excluded the version-router trampoline family (deferred).

## Lessons Learned
Resolving the three open scope questions (in-scope set, both-args = must-agree, subtask support) up front let design pick the enumerate-and-`eq` approach cleanly. "Exact match against enumerated tasks" made the FR3 no-fuzzy rule fall out for free.
