# Release prep for v2.0 - Design
**Task**: 308 (feature)

## Task Reference
- **Tracker ID**: internal-308
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/308-release-prep-for-v20
- **Template Version**: 2.2
- **Review Anchor**: 1e17062cc6c900f0628d274fa8bf43028f6d9c27
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Design the removal of v2.0-layout support, the v2.0 refusal, the settings prune and
the docs pass that `b-requirements-plan.md` FR1–FR8 specify. Carried prohibitions,
restated: **do not remove the Task 306 aliases; do not write a v2.0 → v2.1 migration;
do not tag, release or merge to `main`.**

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/phases/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### D1 — The v2.0 name vocabulary stays as data; v2.0 behaviour goes
- **Decision**: `CWF::WorkflowFiles::V20` stays, holding the v2.0 phase-file names and
  per-type sets only. `@CWF::WorkflowFiles::WORKFLOW_MAPPINGS` stays. Everything that
  *acts on* a v2.0 task goes: the two `-v2.0` helpers, the router's v2.0 route,
  `CWF::WorkflowFiles::list`, the TaskLayout fallback to v2.0, and the v1 → v2.0
  migration pair.
- **Rationale**: FR3's detection needs the v2.0 names to recognise positive evidence,
  and FR4's history reads (`CWF::PhaseSetHistory` via `TaskLayout::version_vocabulary`
  and `plan_file_of`) need the same names and sets for `a-plan.md`-era commits.
  `CWF::Validate::TemplateRefs` also requires `e-testing.md` to stay a known name (its
  fail-closed must-list), which it gets from the mappings. One data module serves all
  three. These are FR1's two named exceptions.
- **Trade-offs**: V20.pm is kept, so `Validate::PerlConventions`'
  `%PHASE_SET_EXEMPT`/`%PHASE_SET_OWNER` entries stay too (and `t/validate-perl-conventions.t`
  TC-P2 keeps its one row). The cost is ~150 lines of data that no live task uses.
  Deleting it would mean moving the v2.0 sets into PhaseSetHistory and TaskPath
  separately: two copies of one fact.

### D2 — One detection point: the format detector, unchanged
- **Decision**: a task is a v2.0 task when `CWF::TaskPath::detect_format` (through
  `format_of_phase_files`) returns `'2.0'`. The detector itself is not changed.
- **Rationale**: it is already "THE reader of a task's format version"; every task
  record carries its result in `{format}`; v2.1 names already win over v2.0 names
  (TaskPath 1146–1147) and `format-version-mismatch` already takes precedence. That is
  exactly FR3's pinned definition, so leaving it alone is what keeps the definition
  fixed at `b141fc40`. A `Template Version: 2.0` header with no recognised names also
  reads `'2.0'` and is refused too: a header is positive evidence.
- **Trade-offs**: none found. A second discriminator would be the defect FR3 forbids.

### D3 — TaskLayout's no-evidence fallback stops guessing v2.0
- **Decision**: `CWF::TaskLayout::resolve`'s record-less fallback (417–418) becomes:
  `detect_format`, called inside `eval`, says `'2.0'` → version `'2.0'` with the V20
  set (so callers can report it); `'2.1'`/`'2.2'`, `'1.0'` or undef → `'2.1'`; a
  caught error that `is_format_version_refusal` or `is_unreadable` recognises
  (`format-version-unknown` — the empty directory — `-mixed`, `-mismatch`,
  `Unreadable`) → `'2.1'`. Anything else is not a layout answer: the `eval` calls
  `rethrow_if_broken` (TaskPath 478–480's rule for every catch-all on a trapped path)
  and rethrows any other error unchanged. TaskLayout's "nothing throws" contract
  (20–22) covers its own outcomes; it never covered hiding a fault. `_type_set`'s else-branch keeps V20 only for
  `'2.0'`. The module header (30–36), which says layout and format detection are
  separate questions, is updated to say the fallback now asks the format detector
  for its one v2.0 answer and nothing else.
- **Rationale**: today any directory missing both `f-implementation-exec.md` and
  `a-task-plan.md` (empty, damaged v2.1, unreadable) becomes v2.0. After this task that
  would make FR3 refuse a damaged v2.1 task as v2.0, which FR3 forbids. Routing the
  fallback through D2 gives one answer to "is this v2.0".
- **Trade-offs**: a damaged v2.1 task now resolves to the v2.1 set and shows its missing
  files as missing, which is the more accurate report. The symlink-safety comment at
  401–416 is rewritten to match.

### D4 — One refusal, in `CWF::TaskPath`, raised where a named task is resolved
- **Decision**: a fourth refusal class beside `BrokenTree`, `FormatVersion` and
  `Unreadable`, with the module's existing idiom:
  - `$LAST_V20_RELEASE = 'v1.1.307'`; exit code `66`.
  - package `CWF::TaskPath::UnsupportedLayout`, stringifying to the one message;
  - `unsupported_layout($task_path)`: if `$TRAP_BROKEN_TREE` is set, dies with the
    object; otherwise prints the message to STDERR and exits 66 — the shape of
    `broken_tree`, with its own class and code. It honours the **existing** trap
    (improvements-1): every hook and the post-checkout githook already set it, and
    `Validate::PerlConventions` already enforces that, so no hook changes and no new
    variable. The declaration's comment and the glossary say the trap now covers both
    refusals. Broken-tree code tests by class (`is_broken_tree`), so it never mistakes
    one for the other.
  - `is_unsupported_layout($@)`: tests a caught error by class, as `is_broken_tree`
    does. No `trap_*` wrapper: no caller needs one (improvements-2).
  - **Raise site (decided here, robustness-1)**: only the record handed back as *the
    task the caller named* — the `_coalesce` result of `resolve_arg` /
    `resolve_num_first` — plus the direct `resolve_num` callers that act on their
    argument: `cwf-active-hours`, `checkpoints-branch-manager`,
    `migrate-v2.1-file-order`, `CWF::Backlog::resolve_task_title_from_dir`,
    `cwf-record-finding-resolution` (~91), `security-review-changeset` (~415) and
    `CWF::ReportPreserve` (~210, for `review-report-preserve`). The rule is "every
    direct `resolve_num` caller that acts on its argument"; d- greps for them and the
    list above is the floor, not the ceiling. `.cwf/scripts/command-helpers/task-workflow.d/delete`'s existence test
    (~114) is not one (D5, gate).
    `resolve_num`, `resolve_any` and the `find_*` hierarchy walks **do not raise**:
    they return the record with `{format}` `'2.0'`, and their callers (inference,
    task stack, hierarchy, sweeps) treat such a record as "unsupported, skip". So a
    v2.0 sibling, candidate or parent never fails a lookup made for another task.
  - The message (FR3, NFR2): *"Task `<label>` uses the old v2.0 phase-file names,
    which this version of CwF no longer reads. Keep it as history, read it with CwF
    v1.1.307, or remove its directory with `git rm -r`."* Exit 66 is documented once,
    in the glossary beside exit 65 and in TaskPath's POD beside the raise site — not in
    each helper's usage text (improvements-2). `<label>` is produced inside the class from the task path through
    `CWF::TaskLayout::clamp_task_path`; a refused clamp prints `(withheld)`. No caller
    passes a label in, so none can skip the clamp.
- **Rationale**: a check where a named task is resolved cannot be forgotten by a
  future helper (best-practice-2). The existing trap keeps the exit out of hooks: a
  library path reached from a hook dies with an object and never exits 66 (a
  non-blocking exit would let a guarded write through). Exit 66 is unused in `.cwf/`
  and distinct from 65, and the class is distinct from `BrokenTree`, so no
  `is_broken_tree`/`rethrow_if_broken` path sees it (FR3's exclusions).
- **Trade-offs**: the trap's name now covers two refusals (a comment and the glossary
  say so). A caller that ever needs to trap one but not the other adds a variable
  then; none does today. A future lookup added to `resolve_any` callers must check
  `{format}` itself; the "unsupported, skip" rule is stated in TaskPath's POD beside
  the raise site.

### D5 — Who calls the refusal, per tier
- **Single-task tier** (refuse, exit 66): every helper that resolves a named task
  refuses through D4's choke point with no code of its own. The set, which AC3(b)
  runs over the v2.0 fixture in full: `context-manager hierarchy`/`inheritance`,
  `context-inheritance-v2.1`, `status-aggregator-v2.1 <num>`, `workflow-manager
  control`/`status <num>`/`gate`, `task-stack` push, `cwf-set-status`,
  `cwf-checkpoint-commit`, `plan-round-resolve`, `plan-mechanical-check`,
  `review-report-preserve`, `security-review-changeset`,
  `cwf-record-code-review-disposition`, `cwf-record-finding-resolution`,
  `cwf-apply-artefacts`, `template-copier-v2.1`, `task-workflow delete`, and every
  direct `resolve_num` caller D4 lists, plus any d- finds (robustness-2). d- confirms each reaches a raise site; one that
  does not is routed through one.
  - **`CWF::VersionRouter` stays; only its v2.0 route goes** (owner decision,
    2026-11-14, reversing round 1's improvements-1 deletion). The template version is
    bumped on every breaking phase-file change (three so far: v1.0 → v2.0 → v2.1 →
    v2.2), so the next one may need its own backend helpers; the router is where that
    route is added. Not every bump needs one: v2.2 reuses the `-v2.1` helpers, and
    keeps doing so.
    `detect_version` routes a named task by `layout_version_of($t->{format})`, and the
    routable set narrows from `/\A2\.[01]\z/` (37) to `2.1` alone: any other layout,
    and no task named, takes the `v2.1` default as today. So a v2.0 record that ever
    escaped the refusal would still reach the `-v2.1` backend, whose own resolve
    refuses it with exit 66, never an exec of a deleted helper (robustness-1); a
    `t/versionrouter.t` case asserts the router never returns `v2.0`. A named v2.0
    task is refused inside the router's own
    `resolve_num_first` call (D4's `_coalesce` raise site), before any exec, so no
    route to a v2.0 backend remains. The dispatchers
    (`.cwf/scripts/command-helpers/context-manager.d/inheritance`,
    `.cwf/scripts/command-helpers/workflow-manager.d/status`) are unchanged and
    keep calling the router; `route_to_version`'s block-form exec (Task 303.1 A1) and
    `t/versionrouter.t`'s empty-argv test stay. Every v2.0 reference in the module
    (code, comments, POD: the `Returns` line ~22, "the two formats with a backend"
    ~27–28, the regex 37, 42–62, POD ~98–119) and in its test file (comments ~33–41
    and ~63–65, the TC-7 v2.0 rows ~102–104, and the "residual" subtest ~171–213,
    which pins only `status-aggregator-v2.0` and goes with it) is removed or
    rewritten (misalignment-2). The v2.0 routing cases become one subprocess refusal
    assertion (exit 66 through the dispatcher): an in-process `detect_version` over a
    v2.0 fixture would exit the test process. The helpers keep their names (FR1).
  - **d- and e- are superseded on the router** (misalignment-1, robustness-3): both
    were written against the deletion and are re-planned against this D5 before f-
    starts. In d-: the router and its test are not deleted; the dispatchers are not
    changed; Common.pm's POD link stays; four manifest entries are dropped, not five;
    `detect_version`/`route_to_version` leave the Deletes line. In e-: `t/versionrouter.t`
    is re-fixtured, not removed.
  - **Writes into a v2.0 task**: `template-copier-v2.1` refuses (through a raise site)
    to create any phase file in a task that detects as `'2.0'`. Without that, a
    v2.1-named file written into a v2.0 task would make it detect as v2.1, because v2.1
    names win. A direct model Edit/Write into a v2.0 task is **not** guarded (owner
    decision below).
- **Sweep tier** (report, carry on, exit unchanged): sweeps walk records that never
  raise, and test `{format} eq '2.0'` themselves. Every task identifier a sweep prints
  (text or JSON) passes through `CWF::TaskLayout::clamp_name`, with `(withheld)` on
  refusal, as `Validate::Workflow` (235–251) and the aggregator already do for other
  output (security-2).
  - `status-aggregator-v2.1` (whole tree): a v2.0 task prints one line,
    `<num> <slug>: unsupported (v2.0 phase-file names; last read by CwF v1.1.307)`, and
    in JSON an entry `{"num":…,"task":…,"unsupported":"v2.0"}` with no
    `workflow_files`. Its progress does not count toward a parent's.
  - `CWF::Validate::Workflow`: a new `@UNSUPPORTED` list beside `@UNMIGRATED`, filled
    when `detect_format` returns `'2.0'` for **any** task node, subtasks included
    (the `@UNMIGRATED` loop is top-level only; this one walks every node). It does
    **not** depend on the pool-version read — detecting v2.0 needs none — so a pool
    failure cannot make it read zero; it uses line 142's catch rule, with a subtask's
    format refusal going to `@UNDETECTED` rather than being dropped. Read through
    exported `unsupported_tasks()` and `unsupported_count()` as `unmigrated_tasks()`
    is. `cwf-manage validate` prints
    `N task(s) use the unsupported v2.0 phase-file names (reported, not a violation);
    last read by CwF v1.1.307`, as it prints the v2.1 count today (1214–1219).
    `PhaseBaseline` gains it as a source, beside `unmigrated`.
  - `migrate-v2.1-to-v2.2`: it already leaves non-2.1 tasks untouched; its listing
    names each v2.0 task as unsupported instead of passing it silently.
- **Hook tier** (never block an unrelated action): hooks already set
  `$TRAP_BROKEN_TREE`, so no hook path exits 66.
  - **Owner decision (2026-11-14), amending FR3's hook bullet**: the planning-write
    guard gains **no** v2.0 rule. It guards only `.cwf/` and `.claude/`, and phase files
    are outside both; a new per-write task resolution from payload paths in a
    PreToolUse hook is not worth its attack surface. FR3's "a write to a v2.0 task's
    phase files is denied by the planning-write guard" and the matching AC3(c) clause
    are withdrawn; template-copier's refusal and the single-task refusals stand.
  - `CWF::TaskContextInference` (used by the guard): a candidate
    whose record has `{format}` `'2.0'` is skipped, never chosen and never an error
    (robustness-1). The guard therefore classifies every write exactly as today —
    a v2.0 sibling, candidate or parent changes nothing, and a crown-jewel write with
    a v2.0 task on the stack is still denied as today.
  - `CWF::TaskStack`: **one more `_corrupt` class** in `check`, beside "the top task
    has ended" (143–144): `the top task uses the v2.0 phase-file names`, with
    `_corrupt`'s shared repair message unchanged. Everything else is existing
    behaviour: `pop_task` never checks and its lookup does not raise, `sync_head`
    replaces a corrupt stack, `create_allowed` refuses through `checked()`.
    `expected_for_head` treats a branch whose task has `{format}` `'2.0'` as
    unresolved, so checking out an old v2.0 task's branch leaves an empty stack and
    `sync` there is a no-op (robustness-1) — it never writes back the top `check`
    calls corrupt. `.cwf/templates/install/githooks/post-checkout.d/10-cwf-task-stack`
    inherits this through `sync_head`.
  - `CWF::SubtaskGate` (robustness-2): `nonterminal_children` skips a child with
    `{format}` `'2.0'` and reports it in one notice line ("subtask `<label>` uses the
    v2.0 phase-file names and is not counted"). Such a child can no longer be ended or
    deleted by this CwF, so counting it would block its parent for good; it is
    history. The refusal message names `git rm -r` as the way to remove one.
  - The other trap-setting hooks, `userpromptsubmit-context-inject` included, resolve
    no task (inventory § 3; it prints paths only) and are unchanged.
- **Mixed hierarchies**: `context-inheritance-v2.1` over a v2.1/v2.2 subtask whose
  parent is v2.0: the `find_*` walk returns the parent's record without raising; the
  helper omits it, prints the notice on stderr, exits 0, and in JSON marks the parent
  `{"unsupported":"v2.0"}`. A v2.0 subtask named directly is refused at the raise
  site; its v2.1 parent is unaffected.

### D6 — Settings prune covers command helpers
- **Decision**: `is_dead_cwf_allow_entry` in `cwf-claude-settings-merge` also matches
  both shapes `partition_manifest` writes for a command helper —
  `Bash(.cwf/scripts/command-helpers/<name>:*)` and the route-scoped
  `Bash(.cwf/scripts/command-helpers/<name> <scope>:*)` — with `<name>` anchored to
  the helper-name charset `[A-Za-z0-9._-]+` and `<scope>` matched only against
  `%ROUTE_SCOPED_GRANT`'s value for that path, built from the same prefix constant
  the writer uses so the two cannot drift. It tests `-e` on the name alone and reports
  the entry dead when that path does not exist. Because only that narrow shape
  matches, every printed entry is printable (security-2).
  `prune_dead_cwf_entries` returns the list of removed entries, not only the count, and
  the merge prints each one (`removed stale CwF permission: <entry>`).
- **Rationale**: FR5 is Task 239's rule extended. The anchored shape means an adopter's
  own entry naming the same path in any other form is never matched. `cwf-manage
  update` lays down the new `.cwf/` before merging, so a removed helper is genuinely
  absent when the prune runs (security review, round 3).
- **Trade-offs**: an adopter who copied the CwF entry verbatim for their own use loses
  it once its script is gone. It pointed at a missing file, so nothing is lost.

### D7 — Docs and terminology
- The doc set is FR6's list plus `docs/conventions/design-alignment.md` (FR8) and the
  skill bodies under `.claude/skills/` that name v2.0 files (inventory § 7).
- Each statement of a version reads: format v2.2 current; format v2.1 deprecated
  (migrate with `migrate-v2.1-to-v2.2`); the v2.0 phase-file names unsupported since
  `v2.0.x`, last read by `v1.1.307`.
- The skills' "Open X (v2.1) or Y (v2.0) or Z (v1.0)" lines drop the v2.0 and v1.0
  alternatives; `cwf-extract`'s mapping table drops its v2.0 column. The
  "(v2.0 - hierarchical)" description suffixes on four skills mean the CwF 2.0 design,
  not the layout; they are reworded to drop the version, since a v2.0 release now
  means something else.
- `INSTALL.md` § "Format v2.2: migrating task trees" becomes "… migrating tasks", and
  "task trees" → "tasks" where the phase files are meant. `README.md` §219–222 and
  `CLAUDE.md:8` restate the current formats.
- `design-alignment.md` §4: the Task 306 alias rows say "removed one release after
  v2.0.x" (owner decision).
- The `BACKLOG.md` entry "Remove the v2.0 workflow-file format and its aggregator" is
  retired under Task 308.

## System Design

### Removal list (FR1, FR2 — the list AC1/AC2 are checked against)
| Name | Kind | Action |
|---|---|---|
| `.cwf/scripts/command-helpers/context-inheritance-v2.0` | helper | delete |
| `.cwf/scripts/command-helpers/status-aggregator-v2.0` | helper | delete |
| `.cwf/scripts/migrate-v1-to-v2.sh` | script | delete (FR2) |
| `.cwf/scripts/rollback-migration.sh` | script | delete (FR2) |
| `.cwf/docs/migration.md` | doc | delete (FR2) |
| `.cwf/migration-backup/` (one `migration-state.json`) | state | delete (FR2) |
| `CWF::WorkflowFiles::list` | function | delete (only callers are the two helpers) |
| `CWF::VersionRouter`'s v2.0 route and its v2.0 comments; `t/versionrouter.t` v2.0-routing cases | branch, comment, tests | delete (D5); the module, its exec and its other tests stay |
| `BACKLOG.md` items naming `detect_version` (~6552, ~6847, ~6891) | backlog | read each; rewrite through `backlog-manager` where it names the v2.0 route, retire under Task 308 only where the v2.0 route was its whole subject |
| `TaskLayout::resolve` v2.0 default | branch | replaced (D3) |
| `.claude/settings.json` grants for the two helpers | config | delete |
| `script-hashes.json` entries: `context-inheritance-v2.0`, `status-aggregator-v2.0`, `migrate-v1-to-v2.sh`, `rollback-migration.sh` | manifest | delete |
| skill-body v2.0 file names (inventory § 7) | doc | delete |
| `t/workflowfiles-v20.t` subtests of `list()`; `t/inheritance-task-id.t` TC-5, `t/phase-set-consumers.t` TC-19d/TC-20e, `t/status-aggregator-walker.t` v2.0 loop and 52 golden keys, `t/lib/CWFTest/StatusTree.pm` v2.0 branch | tests | delete; replaced by refusal tests |

**Kept** (FR1's exceptions): `CWF::WorkflowFiles::V20` whole — its names,
`phase_set`, and `get_workflow_files`, on which `phase_set` is built (so the
`%PHASE_SET_EXEMPT`/`%PHASE_SET_OWNER` entries and TC-P2's row stay, protecting a live
call); `@WORKFLOW_MAPPINGS` and `workflow_file_mappings`; `TaskLayout`
`%CARRIER_VERSION` and `version_vocabulary('2.0')`; `PhaseSetHistory`'s carrier maps;
`format_of_phase_files`' `'2.0'` arm; `TaskState` `%KEEPS_ROUNDS{'2.0' => {}}`
(removing it would make `keeps_rounds('2.0')` throw `format-version-unknown` instead of
returning 0, on a path history reads can still reach).

### Component Overview
- **`CWF::TaskPath`** — detection (unchanged); the `UnsupportedLayout` refusal,
  raised only for the named task and honouring `$TRAP_BROKEN_TREE` (D4).
- **`CWF::TaskLayout`** — resolves a layout; fallback routed through detection (D3).
- **Single-task helpers** — refuse through a raise site; no code of their own.
- **`CWF::VersionRouter`** — kept as the place a future format's backend is routed;
  routes every supported layout to `-v2.1` today, and a named v2.0 task is refused
  by its resolve before any exec (D5).
- **Lookups for other tasks** (`TaskContextInference`, `TaskStack`, `find_*`) — skip
  a `'2.0'` record; `TaskStack` gives a v2.0 top a corrupt-class verdict.
- **Sweeps** (`status-aggregator-v2.1`, `Validate::Workflow` + `cwf-manage`,
  `migrate-v2.1-to-v2.2`) — test `{format}`, report v2.0 tasks with clamped labels,
  and carry on.
- **Hooks** — unchanged code; they inherit the skip behaviour from the libraries.
- **`cwf-claude-settings-merge`** — prunes dead CwF command-helper grants (D6).
- **`CWF::PhaseSetHistory`** — unchanged; reads history with the kept vocabulary.

### Data Flow
1. A command resolves the task it was named → record with `{format}` from
   `detect_format` → `'2.0'` raises `unsupported_layout`.
2. Untrapped (a helper): message to stderr, exit 66.
3. Trapped (`$TRAP_BROKEN_TREE` set, e.g. a hook): dies with the object; the caller
   handles it as it handles any refusal.
4. Any other lookup (sibling, candidate, parent, stack line, sweep walk): the record
   comes back with `{format}` `'2.0'` and is skipped or reported, never raised.
5. `cwf-manage update` → new `.cwf/` laid down → settings merge prunes grants whose
   CwF helper is gone → each removal printed.

## Interface Design
- `CWF::TaskPath::unsupported_layout($task_path)` → dies when `$TRAP_BROKEN_TREE`
  is set, else exits 66
- `CWF::TaskPath::is_unsupported_layout($err) → bool` (by class)
- `$CWF::TaskPath::LAST_V20_RELEASE`
- `CWF::TaskPath::UnsupportedLayout` — stringifies to the clamped message
- `CWF::TaskStack::check` — one more `_corrupt` class; no new verdict
- `CWF::Validate::Workflow::unsupported_tasks()` / `unsupported_count()` — exported
  lists, as `unmigrated_tasks()`.
- `status-aggregator-v2.1 --format=json`: a v2.0 task entry is
  `{"num", "task", "unsupported": "v2.0"}`; `context-inheritance-v2.1` JSON marks a
  v2.0 parent the same way.
- `prune_dead_cwf_entries` returns an arrayref of removed entries.
- Exit 66 is documented beside exit 65 in the glossary and in TaskPath's POD.

## Constraints
- FR3's definition is the detector at `b141fc40`; D2 does not change it.
- Hashed files changed: TaskPath, TaskLayout, TaskStack, TaskContextInference,
  SubtaskGate, Validate/Workflow, WorkflowFiles, PhaseBaseline, ReportPreserve,
  Backlog, VersionRouter, the `-v2.1` helpers that print v2.0
  entries, the direct `resolve_num` callers, `cwf-claude-settings-merge`,
  `cwf-manage`; no hook file changes;
  each re-recorded through the project's hash procedure, never `recompute-hashes`.
- Core Perl; linear history; no tagging, releasing or merging.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ concerns? Removal, refusal, settings prune, docs.
- [ ] **Risk**: isolation needed? No; the suite gates it.
- [ ] **Independence**: separable? The docs pass follows the code.

One signal; no decomposition.

## Validation
- [ ] Design review completed
- [ ] Integration points verified (inventory, 2026-11-14)

## Review: design

Run key: `d546ba811d0f-1794683018`

### Improvements Review

**State**: no findings

Summary: keeping the version router with only its v2.0 route removed is already the minimal form of the owner's decision: one pattern narrows, comments are rewritten, and the safe exec and dispatchers stay as they are

### Misalignment Review

**State**: findings

Summary: keeping the version router contradicts the finished implementation and testing plans, which still delete it and exec the v2.1 helpers directly, and the design does not mark them for rework; the router's v2.0 text to rewrite is wider than the cited comment block (regex, POD, test comments and the v2.0 aggregator residual test)

Report: `implementation-guide/308-feature-release-prep-for-v20/plan-reviews/design/d546ba811d0f-1794683018/misalignment.md`

### Robustness Review

**State**: findings

Summary: keeping the version router leaves its routable-version pattern still admitting v2.0, so a missed refusal would try to run a deleted helper instead of refusing; the single-task list still says four direct lookup callers where seven are named, shrinking the refusal tests; the already-written implementation and testing plans still delete the router and nothing marks them for revision

Report: `implementation-guide/308-feature-release-prep-for-v20/plan-reviews/design/d546ba811d0f-1794683018/robustness.md`

### Security Review

**State**: no findings

Summary: keeping the version router keeps its block-form exec and empty-argv test, and a named v2.0 task is refused by the router's own resolve before any exec, so the revision adds no attack surface

### Best-Practice Review

**State**: no findings

Summary: keeping the version router with only its v2.0 route removed fits the Perl practices on exceptions and module interfaces; the refusal still fires before any exec and the safe exec form and its test stay

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*

## Review: Owner Choice (Re-review)

**State**: re-review

Owner reversed the VersionRouter deletion (D5); review the revised design

```text
round 1f93f8457207-1794680309 digest-of-round b60f88c2c465
digest 92d68dceb933
```
