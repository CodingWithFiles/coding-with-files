# Add cwf-manage update-phase-baseline - Design
**Task**: 287 (feature)

## Task Reference
- **Tracker ID**: internal-287
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/287-add-cwf-manage-update-phase-baseline
- **Template Version**: 2.1
- **Review Anchor**: 46b6baf07c3e311c7c384b4296af3dc995352010
- **Reviewers launched**: security,improvements,misalignment,robustness,best-practice

## Goal
Define architecture and design decisions for Add cwf-manage update-phase-baseline.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### D1 — Layers, dependencies pointing down
- **Decision**:
  - **`CWF::Common::pinned_git`** (moved from `PhaseSetHistory::_git`, and placed beside
    the `capture_git` it wraps): git run so that it reports history as committed. That
    means `--no-replace-objects`, `--literal-pathspecs`, `GIT_GRAFT_FILE=/dev/null` and
    no `GIT_SHALLOW_FILE`. `PhaseSetHistory` imports it for the replay.
    `task-workflow.d/delete` hand-rolls `--no-replace-objects`, and it stays separate: a
    different command, outside this task's scope.
  - **`CWF::CommittedStore`** (new, generic): a JSON store applied only as committed at
    HEAD. It knows no file name and no schema, because the caller passes a path and a
    parser. It has two functions:
    - `load($git_root, $rel, $parser)` → `{ state => ok|none|unreadable, entries,
      uncommitted, why }`, reading at HEAD only;
    - `load_worktree($path, $parser)` → the entries, or `[]` when absent. It dies with
      `[CWF] ERROR:` when the file does not parse or cannot be read. This is the edit
      read both writers share. Writes call `atomic_write_json(..., mode => 'preserve')`
      directly, with no wrapper (misalignment finding 1, improvements finding 2).
  - **`CWF::WarningBaseline`** (new, generic, the O2 seam): warning records, and a
    baseline of them. It knows no command, no phase set and no kind: the caller declares
    the kinds.
  - **`CWF::PhaseBaseline`** (new, specific to validate):
    - the allowlist (P1);
    - how validate's rows become records;
    - the store file name;
    - the completeness rules;
    - the command body.

    It returns data. It renders no validate report line (D5).

  `CWF::PhaseSetHistory`'s `load_approvals` and `write_approval` keep their names,
  signatures and behaviour, but call `CommittedStore::load` and
  `CommittedStore::load_worktree`.
- **Rationale**: this meets NFR3. There is one committed-store implementation, shared
  with approvals, and the dependency runs phase-set → generic. Git hardening sits beside
  the git runner, not in a store module (misalignment finding 2). The seam can move to
  the backlogged reporting system unchanged.
- **Trade-offs**: two new generic modules, and an approvals refactor inside this task.
  The approvals tests must pass unchanged (AC13). The seam is the owner's O2.

### D2 — The record is the unit: one per (kind, task, item)
- **Decision**: a record is `{ kind, task, item }`:
  - `task` is a full task-path, or undef when the name was withheld;
  - `item` is an optional scalar;
  - off-set gives one record per printable file, with the item set to the file name;
  - history gives one record per task, with no item.

  Coverage is exact equality on the canonical key.
- **Rationale**: FR5 needs no subset logic. A new off-set file is a new, uncovered
  record, and a partly covered history line is its uncovered rows recounted.

### D3 — Withheld names are never records
- **Decision**:
  - a withheld task directory name, or a withheld file name, produces no record. The
    row's `hidden` count, or its unprintable task, still prints through today's code,
    untouched;
  - the header counts never become records.
  - `WarningBaseline` refuses to cover or compute any record whose `task` is undef, as
    a second guard.
- **Rationale**: P1 and FR4 say there is nothing exact to key on (robustness finding 6).

### D4 — Store: `implementation-guide/phase-baseline.json`
- **Decision**: the store sits beside `phase-set-approvals.json`. Shape:
  `{ "baseline": [ { "kind": "off-set", "task": "<task-path>", "item": "f-rollout.md" }, { "kind": "no-templates", "task": "<task-path>" } ] }`.

  The caller declares each kind with its item rule, as `{ kind => 'item' | 'none' }`.
  `WarningBaseline::parse` fails closed, returning `(undef, $reason)` with a short fixed
  reason (best-practice finding 3). It fails for:
  - a top-level key other than `baseline`;
  - an entry key other than `kind`, `task` and `item`;
  - a `kind` the caller did not declare (FR6);
  - a `task` that is missing, empty, or not a plain string;
  - an `item` present for a `none` kind, or absent or empty for an `item` kind
    (robustness finding 7);
  - two entries with the same canonical key.

  JSON::PP cannot detect a duplicated JSON object key, so that is not claimed. The
  reason is a fixed vocabulary, such as `unknown key` or `duplicate entry`. It never
  echoes store text.

  The writer sorts entries by (task, kind, item). `atomic_write_json` is already
  pretty-printed and canonical, so the committed diff is small and stable.
- **Rationale**: this follows the approvals pattern for FR7 and FR9. P2 fixed the name,
  so the owner's deny rules have a target.

### D5 — Filter today's loops; the wording stays in `cwf-manage`
- **Decision**: `PhaseBaseline::report` returns data, not lines (improvements finding 1,
  misalignment finding 3):
  ```
  { covered      => { <canonical key> => 1 },   # empty under --verbose
    covered_list => [ records ],                # for the verbose listing and the count
    stale        => { named => [ { kind, task } ], withheld => n },
    store        => { state, uncommitted, why } }
  ```
  `cmd_validate` and `_phase_set_lines` keep every existing format string, and each
  gains one filter:
  - **Off-set loop**: drop covered names from each row's `names`. The line prints when
    uncovered names **or** `hidden` remain. A row with an unprintable task is never
    filtered.
  - **`@PS_UNVERIFIABLE_REPORTED` loop in `_phase_set_lines`**: the existing `grep`
    gains `&& !$covered->{ key }`, so the count and number list are recomputed for free.
    The loop stays whole, including `not-committed`, which is never covered.
  - **New lines**, from the new data:
    - the plain-run count line:
      `validate: WORKFLOW - N warning(s) baselined (reported, not a violation); --verbose lists them`
      (P5);
    - the verbose listing:
      `validate: WORKFLOW - N warning(s) baselined in <store>: <kind> <task-path>[ (<item>)], ...`,
      rendered from the live records in `covered_list`, never from store entries;
    - the stale lines (D6);
    - the store lines (unreadable or malformed with its reason; uncommitted).

    Each new line names its remedy (NFR2).
- **Rationale**: "wording unchanged" becomes true by construction. There is one emitter
  per line family, and no per-command text in the library.
- **Trade-off**: two loops in `cwf-manage` learn about the covered set, so the baseline
  is not wholly contained in one module. That is cheaper than duplicated format strings.

### D6 — Stale entries, completeness, and which tasks are known
- **Decision**: completeness is decided per kind and per task (robustness findings 2
  and 4).
  - **History kinds**:
    - complete when `$h->{repo_wide}` is empty and the history eval succeeded;
    - known tasks are the task-paths in `$h->{tasks}`;
    - an entry is stale when its task is known and has no matching record, or when its
      task is not known at all.
  - **Off-set**:
    - `CWF::Validate::Workflow` gains `off_set_scan()`, which returns
      `{ listed => 0|1, unchecked => { <dir> => 1 } }`. `listed` is false when the
      top-level `opendir` failed. `unchecked` is each task directory whose `opendir`
      failed or whose `compare` was not `determined`, which covers an unreadable
      template pool;
    - both are reset at the start of `validate()`, beside `@OFF_SET`;
    - the known tasks are the directories Workflow listed;
    - an off-set entry is stale only when `listed` is true and its task is not in
      `unchecked`, and then either the task is not listed or it has no matching record.
  - **Naming**: a stale entry is named, by clamped task-path and kind, only when its
    task is known under its own kind's source. Otherwise it is counted:
    `N phase baseline entr(ies) name no task (withheld)`. An entry's `item` is never
    printed.
  - **Lines**:
    `phase baseline entry for <task-path> (<kind>) is stale; run cwf-manage update-phase-baseline`.
- **Rationale**: this meets FR8 and security finding 2 from the requirements round. The
  known-task rule is the one `_apply_approvals` uses.

### D7 — Faults degrade to today's output
- **Decision**: `cmd_validate` loads `CWF::PhaseBaseline` with `require`, inside its
  own eval. The eval runs **after** the history eval and is separate from it. When the
  history eval failed, it is passed `history => undef`, which counts as incomplete
  (robustness finding 1).
  - If this eval fails, `covered` is empty and no stale or count lines print. The
    existing loops then print exactly what they print today. One line reports the
    failure: `validate: WORKFLOW - phase baseline not applied (internal-error); every
    warning is shown`, with detail on stderr.
  - The fallback is the unfiltered path, not a second renderer.
  - It never changes the violation list or the exit status (FR3, NFR5).
- **No-commit and non-git trees** (robustness finding 3): when `ls-tree HEAD` fails and
  there is no worktree file, `CommittedStore::load` returns `none`, not `unreadable`.
  - A new install before its first commit therefore prints nothing about the baseline
    (FR9).
  - When a worktree file exists, it is reported as uncommitted.
  - The approvals store is unaffected, because `_check` never reaches its load on those
    trees.

### D8 — The command
- **Decision**: `cwf-manage update-phase-baseline` takes no arguments. Its body is
  `PhaseBaseline::update($git_root, $out)`.
  1. **Terminal guard.** It refuses without a terminal on stdin and stdout, using the
     inline test and message shape of `approve-phase-set` (FR11).
  2. **Sources.** It runs `CWF::Validate::Workflow::validate` and
     `CWF::PhaseSetHistory::check`. It refuses, writing nothing, unless the history is
     complete, `off_set_scan()` shows `listed`, and nothing is `unchecked` (FR10). A
     partial source must never drop entries.
  3. **New and old entries.** The new entries are
     `compute(records, kinds)`. The old entries come from
     `CommittedStore::load_worktree`. It refuses when that file does not parse or cannot
     be read, unless it is absent (robustness finding 8).
  4. **Listing** (security finding 1, robustness finding 5):
     - `adding: <kind> <task-path>[ (<item>)]` is rendered from the live record, which
       was clamped when it was collected;
     - `dropping: <kind> <task-path>` is named only when the task is known under its
       kind's source. Its item is never printed. Other dropped entries are counted:
       `dropping: N entr(ies) naming no task (withheld)`.
  5. **Write.** With no changes it prints `phase baseline unchanged; nothing written` and
     exits 0. Otherwise it calls `atomic_write_json(..., mode => 'preserve')` and prints
     `Written to <store>. It applies only once committed.`

  A failed write reports the error and exits 1, and the previous file stays intact. There
  is no confirmation prompt (P3, owner).

### D9 — Security posture, where it lives
- **The allowlist is private.** It is a file-scoped `my %KINDS = (off-set => 'item',
  no-templates => 'none', root-commit => 'none')` in `CWF::PhaseBaseline`, exposed only
  through `baselinable_kinds()`, which returns a copy. The store name is a file-scoped
  lexical, exposed through `store_file()`. Nothing is exported by default
  (best-practice finding 1). The allowlist's comment carries the P1 never-list and the
  NFR4 invariant.
- `CWF::WarningBaseline`'s header states the contract: never declare an integrity,
  security or approvals kind baselinable.
- Never-baselinable lines never become records, so the store cannot name them (AC7).
- The friction-not-control comment sits on the command. The controls are the HEAD-only
  copy and the count line.
- **Open owner action**, carried into h-rollout (security finding 2): until the owner
  adds deny rules for `.cwf/scripts/cwf-manage update-phase-baseline` and
  `Edit`/`Write(**/phase-baseline.json)`, an agent can write and commit the store. The
  count line and the committed diff are then the only signals. This task does not add
  the rules: `.claude/settings.json` is the owner's.

### D10 — Documentation
- **`.cwf/docs/glossary.md`**: a "phase baseline" entry. It cross-references "phase-set
  approval" and the off-set report, and says it is unrelated to the Baseline Commit.
- **`.cwf/docs/conventions/hash-updates.md` § "What NOT to build"**: one added
  paragraph on the distinction. The existing prohibition stays verbatim.
- **`cwf-manage help`**: a line for the command. The `validate` line mentions baselined
  warnings.

### D11 — Tests at each layer
- `CWF::CommittedStore`, `CWF::WarningBaseline` and `CWF::PhaseBaseline` each get their
  own test file, driven through public functions (best-practice finding 2). They cover:
  - every D4 malformed rule, and the reason returned;
  - D3's no-task rule;
  - D6's completeness and known-task rules;
  - D7's `none` on a no-commit tree;
  - the seam with a kind `validate` doesn't use (AC13).
- `cwf-manage` end-to-end tests cover the rendered lines, the fallback, and the
  command.

### Technology Stack
- Perl, core modules only: `JSON::PP`; `capture_git` and `read_regular` from
  `CWF::Common`; `atomic_write_json` from `CWF::ArtefactHelpers`.

## System Design
### Component Overview
- **`CWF::Common`** (changed): `pinned_git`.
- **`CWF::CommittedStore`** (new): `load`, `load_worktree`.
- **`CWF::WarningBaseline`** (new):
  - `key($r)`;
  - `parse($octets, \%kinds)` → `($entries)` or `(undef, $reason)`;
  - `compute(\@records, \%kinds)`;
  - `apply(\@records, \@entries, $is_stale_candidate)` → `{ covered, stale_candidates }`.
    `$is_stale_candidate` is the caller's per-entry completeness predicate, so the seam
    stays unaware of sources;
  - `diff(\@old, \@new)` → `{ added, dropped }`.
- **`CWF::PhaseBaseline`** (new): `baselinable_kinds()`, `store_file()`,
  `records(...)`, `report(...)`, `update(...)`.
- **`CWF::PhaseSetHistory`** (changed): uses `pinned_git` and `CommittedStore`.
  Behaviour is unchanged.
- **`CWF::Validate::Workflow`** (changed): `off_set_scan()`. Off-set rows carry `path`,
  the raw directory name when it clamps, undef otherwise.
- **`cwf-manage`** (changed):
  - the off-set loop and `_phase_set_lines` gain the covered filter;
  - the new lines;
  - the trapped `report` call;
  - the `update-phase-baseline` dispatch and help.

### Data Flow
1. `cmd_validate` runs Workflow, then the history eval, both unchanged apart from
   `off_set_scan`.
2. A separate eval calls `PhaseBaseline::report`, which:
   1. builds records from Workflow's rows and the history rows;
   2. calls `CommittedStore::load`, passing `WarningBaseline::parse` with the kinds;
   3. calls `WarningBaseline::apply`, which returns the covered set and the stale
      candidates;
   4. names the stale candidates or counts them (D6).
3. `cmd_validate` prints the existing lines through the covered filter, then the new
   lines.
4. The violation list is built as today (FR3).
5. `update-phase-baseline` follows D8, steps 1–5.

## Interface Design
### CLI
- `cwf-manage update-phase-baseline`:
  - exit 0 when written or unchanged;
  - exit 1 on refusal: no terminal, an incomplete source, an unreadable or unparseable
    worktree store, or a failed write;
  - exit 2 when given any argument.
- `cwf-manage validate [--verbose]`: exit status unchanged.

### Data Models
```
record  { kind: string, task: task-path, item: string | undef }
entry   { kind: string, task: task-path, item?: string }       # stored form
store   { "baseline": [ entry, ... ] }                          # sorted, canonical JSON
kinds   { <kind> => 'item' | 'none' }                           # caller-declared
```

## Constraints
- These edited hash-tracked files have their `script-hashes.json` entries refreshed:
  `cwf-manage`, `Common.pm`, `PhaseSetHistory.pm`, `Workflow.pm`, `glossary.md` and
  `hash-updates.md`. The three new modules are registered wherever
  `CWF::PhaseSetHistory` is registered today.
- The approvals behaviour and its tests are unchanged.
- Violations and the exit status are unchanged.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? Borderline. The store, the
      seam and the caller are layers of one concern.
- [ ] **Risk**: Are there high-risk components that need isolation? The approvals
      refactor is guarded by its unchanged tests.
- [ ] **Independence**: Can parts be worked on separately? No: they only function
      together.

No subtasks.

## Validation
- [x] Design review completed (5 lenses)
- [ ] Architecture approved by team
- [ ] Integration points verified

## Plan Review — design

Plan revision reviewed: `dbb9eaffa4672fe1154e53b4ea16479b48c2110e`
Run key: `dbb9eaffa467-1790450023`

### Security Review

**State**: findings

Summary: update-phase-baseline's "dropping" listing prints task-paths and file names read straight from the store, bringing back the attacker-shaped-output risk the stale-entry rule closed; the store's deny rules are not yet in place and not tracked as an owner action

Report: `implementation-guide/287-feature-add-cwf-manage-update-phase-baseline/plan-reviews/design/dbb9eaffa467-1790450023/security.md`

### Best-Practice Review

**State**: findings

Summary: baselinable-kind allowlist exposed as a mutable package variable, undermining its sole-authority claim; reusable baseline seam has no direct contract tests; store parse failure returns undef and loses the reason the remedy line needs

Report: `implementation-guide/287-feature-add-cwf-manage-update-phase-baseline/plan-reviews/design/dbb9eaffa467-1790450023/best-practice.md`

### Improvements Review

**State**: findings

Summary: the design re-implements validate's existing off-set and history line aggregation in a new module where a covered-set filter on today's loops would reuse it; its store write is an alias of atomic_write_json while the shared worktree-store read is left duplicated; a list-key parser parameter has one consumer

Report: `implementation-guide/287-feature-add-cwf-manage-update-phase-baseline/plan-reviews/design/dbb9eaffa467-1790450023/improvements.md`

### Robustness Review

**State**: findings

Summary: a failure in the new baseline rendering would drop the off-set and history warnings, since the design names no trap or fallback; undetermined task layouts (e.g. unreadable templates) make every off-set entry look stale and the update drops them all; a fresh or non-git checkout would print a spurious baseline-unreadable line; the update listing prints store text that the rest of the design forbids

Report: `implementation-guide/287-feature-add-cwf-manage-update-phase-baseline/plan-reviews/design/dbb9eaffa467-1790450023/robustness.md`

### Misalignment Review

**State**: findings

Summary: the new committed-store write merely wraps the existing atomic_write_json preserve-mode helper, the history-hardening git wrapper is moved into a store module instead of beside capture_git, and moving validate line wording into a library splits one report's format strings across two files

Report: `implementation-guide/287-feature-add-cwf-manage-update-phase-baseline/plan-reviews/design/dbb9eaffa467-1790450023/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The design held: `CWF::CommittedStore` (HEAD-only read), `CWF::WarningBaseline` (generic matching) and `CWF::PhaseBaseline` (validate-specific allowlist and command body), with every validate format string kept in `cwf-manage`.

## Lessons Learned
Keeping the allowlist in one validate-specific module left the security boundary in one hashed file.
