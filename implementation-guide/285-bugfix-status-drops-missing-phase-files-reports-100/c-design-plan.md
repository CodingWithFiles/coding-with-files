# status drops missing phase files, reports 100% - Design
**Task**: 285 (bugfix)

## Task Reference
- **Tracker ID**: internal-285
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/285-status-drops-missing-phase-files-reports-100
- **Template Version**: 2.1
- **Review Anchor**: d7857bb1ee1acc97d2a371ffaa9338945e494635
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Make the task score and the per-phase view account for every phase in a task's phase
set, where the phase set is **the one recorded in the task at creation** (backfilled
for existing tasks), and the type's templates only when nothing is recorded. The
score reads the `missing` list `CWF::TaskLayout::compare` already computes and both
status readers currently discard.

Round 2: the owner widened scope after round 1 (b- § Goal). The round-1 decisions on
a task-number cutover and on moving the gate's exemption into `compare()` are
superseded by D2 and D3 below.

Requirements carried from `b-requirements-plan.md` that bind this design, restated:
- A missing entry's status is a constant; its file is **never opened** (FR4).
- FR2's rows (fresh → 0; undeterminable / nothing measurable → unknown; all
  terminal → 100) **win over** the new counting.
- Off-set files are **not** reported by status (b- D1, recommended; FR6).
- The warning names the **task number**, never the directory name; **no warning this
  task adds** starts with `Warning: Unknown status` (FR5).
- A recorded set is **applied in `CWF::TaskLayout` and nowhere else**; no consumer
  reads the record (FR11, NFR3).
- The no-record default, Task-260 carve-out included, has **one** home; the gate's
  copy is **removed**, not duplicated (FR13).
- The backfill **never overwrites** an existing record, **runs no git**, **ships** as
  an installed migration, **writes nothing by default**, and has **no parser,
  writer or enumeration of its own** (FR12, b- D4).
- `cwf-manage validate` prints the owner's FR15 line **verbatim**, counting exactly
  the tasks the migration would record, from **its existing per-task pass** (FR15).

Round 3: the backfill ships instead of being deleted (D7), and validate reports
recordable tasks (D8). The owner has also settled "phase" as the CwF term (a
BACKLOG entry covers the wider rename), so this task's new names stay as they are.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### D1 — The record: one Task Reference line, written by the copier, read by one reader
- **Line**: `- **Phase Set**: a-task-plan.md, b-requirements-plan.md, …` in the plan
  file's `## Task Reference` — `a-task-plan.md` (v2.1) or `a-plan.md` (v2.0). Names
  comma-separated, in phase order.
- **Writer at creation (FR8)**: `template-copier-v2.1` gains a `phaseSet` variable,
  the `wf_file` names of the templates `discover_templates` returned — the list
  after refusals, so exactly what is copied. `a-task-plan.md.template` gains
  `- **Phase Set**: {{phaseSet}}` after `**Template Version**`. This is the
  `{{baselineCommit}}` path: a variable computed in code, substituted into the
  template, never written by a model.
- **One locator, moved down**: `CWF::TaskState::_task_reference_locate` — THE Task
  Reference locator for the existing three writers and three readers — moves to
  `CWF::WorkflowFiles::task_reference_locate` unchanged. It needs only
  MarkdownParser's `fence_map`/`section_bounds`/`headings` and `$TASK_REFERENCE_RE`,
  which `WorkflowFiles` already owns. `TaskState` calls it from there;
  `t/fence-converged-sites.t` follows it. No second locator is written.
- **One line definition**: `WorkflowFiles` declares `our $PHASE_SET_KEY_RE`
  (strict) and `$PHASE_SET_LOOSE_RE` (`^- \*\*Phase Set\*\*:`, case-insensitive,
  as the roster's loose form is). The reader uses both; the writer below uses the
  same two objects, so "absent to the reader" means "no in-section line for the
  writer to replace".
- **One writer after creation**: `CWF::TaskState::phase_set_record_set($plan_path,
  \@names)`, beside `reviewers_launched_set`, over the existing `_task_reference_set`
  (section-scoped, fence-aware, terminator-preserving, refuses a cut-short section,
  and all-or-nothing through `atomic_write_text`'s temp-file-and-rename). It
  validates the names against `$PHASE_SET_KEY_RE`'s value shape before writing, so
  it and the copier's `{{phaseSet}}` produce the same line. Its callers are the
  migration (D7) and the test fixture; FR8 creation stays on the template path.
- **Reader**: `CWF::WorkflowFiles::recorded_phase_set($plan_path)`, beside
  `template_version`. It **never throws**. It opens the file once with `O_NOFOLLOW`
  and requires `fstat` on the handle to be a regular file (the `review-report-preserve`
  pattern), so there is no lstat-then-open window. It returns
  `{ state => recorded | absent | no-section | malformed, names, template_version }`,
  `baseline_get`'s classes plus one: `absent` (a section with no loose match);
  `no-section` (the file was read and has no `## Task Reference`, so nothing can be
  written into it — the migration's `no-task-reference` skip comes from here, not a
  second read); `malformed` (a loose match failing the strict shape, a cut-short
  section, more than one line, or the file unopenable, unreadable or not regular).
  Never `recorded` for a file it could not read. `resolve` treats `no-section` as
  `absent`.
- **Why `WorkflowFiles`, not beside `TaskState::baseline_get`**: `TaskState` uses
  `TaskLayout`, and `TaskLayout` is the one caller; a reader in `TaskState` would be
  a circular use.
- **Trade-offs**: a copier template refusal of `a-task-plan.md` itself leaves a task
  with no plan file and so no record; it falls to D3's default, as every task does
  today.

### D2 — `resolve()` prefers a well-formed record
- **Decision**: `TaskLayout::resolve` picks the plan file by **directory entry**
  (`lstat` succeeds): `a-task-plan.md` if it has any entry, and then it is the only
  candidate; `a-plan.md` only when `a-task-plan.md` has none. It asks
  `recorded_phase_set` of that one file. If the answer is `recorded` and the record
  is well-formed, `files` is the record and `version` the carrying file's.
  Otherwise the result is D3's. A non-regular `a-task-plan.md` therefore never
  falls through to an `a-plan.md` record.
- **Well-formed** (b- FR11, restated): non-empty; every name in the type's template
  set for the record's version; no duplicates; in that set's order; includes the
  carrying file; and the carrying file's `**Template Version**` equals the record's
  version. The last clause is the routing agreement: `CWF::TaskPath::detect_format`,
  which `VersionRouter` uses for a named task, takes that header as authoritative, so
  a record cannot be read under one version and routed under another.
- **Malformed** (reader `malformed`, or `recorded` but not well-formed) → one
  `carp` per directory through the existing `_carp_once`, text
  `[CWF] TaskLayout: task <num>: recorded phase set is malformed; using the task
  type's templates`. `<num>` is from `CWF::TaskPath::parse_dirname`
  (`\d+(?:\.\d+)*`); when it yields none (a caller-supplied type on an unparseable
  name) the `task <num>: ` part is left out. Nothing else is interpolated. The
  prefix is not `Warning: Unknown status`. `_carp_once`'s comment ("the message is
  a fixed literal") is amended to its real rule: the text may carry a
  parse-validated task number and nothing else filesystem-derived.
- **Why here**: `resolve` is the phase-set owner every consumer already goes through
  (`compare`, `next_phase`, `phases_before`, and seven direct callers — § FR9 table).
  Applying the record here is what makes b-'s "covered by FR11" out-of-scope entries
  true without touching those consumers.
- **No new result key.** Which path answered is control flow inside `resolve`; the
  result shape is unchanged. Tests assert behaviour (a record that differs from the
  templates changes `files`), and the backfill asks the reader directly (D7).
- **No-follow, not `-f`, for the plan file**: the record is membership-bearing — it
  decides which phases block — so it falls under `compare()`'s "PRESENCE IS lstat"
  rule. A symlinked plan file's target is never read for a record (`O_NOFOLLOW`);
  the directory gets D3's default, and `compare()` goes on classifying that entry
  `not-a-regular-file`.
- **Cost (NFR1)**: up to two `lstat`s and one read of one file per `resolve` call;
  no git, no cache (the module holds warned-sets only, by its own rule).

### D2a — The review-window too-new guard does not follow the record
- **Problem** (security review): `security-review-changeset`'s
  `later_or_current_wf_files` builds the `anchor-too-new` guard from
  `resolve()->{files}`. A well-formed record that omits later phases would drop them
  from the guard, so a later phase's checkpoint could pass as an anchor and narrow
  the review window past unreviewed content — the under-supply direction that helper
  must never resolve toward. b- D3 weighed only the score.
- **Decision**: the guard lists **every** name in
  `CWF::TaskLayout::phase_names_union()` lettered at or after the step's letter,
  independent of the record and of the type. Extra names only widen the guard
  (more anchors rejected, a wider window), which is that helper's fail-wide
  direction. `phases_before` (the "must touch an earlier file" check) keeps using the
  resolved set: a narrower earlier set makes a valid anchor harder, not easier.
- **Scope**: the one sub in `security-review-changeset`; the "no change to
  security-review-changeset" constraint is lifted for it alone.

### D3 — No record: the type's templates, with the Task-260 carve-out, inside `resolve()`
- **Decision**: with no usable record, `resolve` behaves as today plus two changes.
  - **Discriminator (FR7)**: v2.1 when `f-implementation-exec.md` **or**
    `a-task-plan.md` is present (`-f`), else v2.0. `a-task-plan.md` is v2.1-only
    and written at creation, so a v2.1 task that loses `f-` still resolves v2.1 and
    `f-` is reported missing. `-f` stays a discriminator, not membership: a planted
    link can only select the larger set, which `compare()` then refuses.
  - **Carve-out (FR13)**: for v2.1 `bugfix`/`chore`/`hotfix`, when
    `b-requirements-plan.md` has no directory entry at all (`lstat` fails), `b-` is
    left out of `files`. A `b-` on disk in any form — a dangling symlink included —
    keeps it in, and `compare()` classifies it. Moved from
    `SubtaskGate::_blocking_phases` with its narrowness and comment.
- **Why in `resolve`, not `compare`**: a legacy task was created without `b-`, so it
  is not in that task's phase set at all — for `next_phase` and `phases_before` as
  much as for the gate and the score. Taking it out of `files` gives every consumer
  one answer with no new `compare()` field (the round-1 `exempt` field, which had no
  reader, is not needed).
- **Effect**: `SubtaskGate` deletes its `%skip` and reads `compare()` as is;
  verdicts do not change (its `missing` no longer holds `b-` for exactly the
  directories `%skip` skipped). The gate's POD section "The legacy-directory
  carve-out" is rewritten: its premise, "keyed by task type alone", is now true only
  of unrecorded tasks.
- **Recorded tasks get no carve-out**: a recorded `bugfix` set that includes `b-`,
  with `b-` deleted, counts it missing and blocks.

### D4 — Counting: `zeroes` in `CWF::TaskState`, after FR2's rows
- **Decision**: `_get_all_statuses` adds one integer, `zeroes`: the `compare()`
  `missing` entries plus the present files whose status is `Unknown` (FR10, pending
  b- D2). `state_done` evaluates its existing rows first, unchanged; only with a
  non-empty `@percentages` does it append `zeroes` zeros and apply the MIN-bottleneck
  formula as now.
- **Rationale**: FR2's rows are already early returns, so precedence is statement
  order, not a new condition. "Every other phase Finished + a 0" gives 25 (FR1).
  `state_achievable` reads `state_done` and inherits it. One count, not a name list:
  the view takes names from `compare()` itself (D5).
- **Trade-offs**: the unparsed term is one term in one sum; cutting b- D2 deletes it.

### D5 — The per-phase view is built from the phase set
- **Decision**: `list_v21` walks `layout->{files}` (phase order) and returns every
  name: present ones as now, missing ones carrying `missing => 'absent' |
  'not-a-regular-file'`. `get_workflow_status` gives a missing entry `status =>
  'Missing'`, `percent => 0`, `code_review => undef`, `missing => <reason>`, and
  does **not** call `status_get` or `code_review_disposition_get` on it.
  `calculate_progress`'s unknown-status loop skips entries carrying `missing`.
- **Rationale**: FR4 is enforced by never handing a missing path to a reader, at the
  two places that read. Score and view take `missing` from the same `compare()`, and
  the gate reads the same result (NFR3).
- **`Missing` as the token**: not in `workflow.status-values`, so `plan-review.md`
  0d's closed allowlist classifies it unwritten. Set by code, never parsed.
- **Output (additive)**: JSON entries gain `missing` on every entry — `null` when
  present. Text prints `- j-retrospective.md  Missing\t(0%, absent)`.

### D6 — The warning: once per task, only when zeros were counted
- **Decision**: `calculate_progress($dir, $num)` (`build_tree` holds `$num`,
  constrained by its `[0-9.]+` match) prints
  `Warning: task <num>: phase file(s) counted as 0%: <name> (<reason>)[, …]`,
  keyed `"\0zeroed\0$dir"` in the existing `%_warned_types`, **only when** the score
  is defined, at least one phase file is present, and at least one phase is missing
  or unparsed. `<reason>` is `absent`, `not-a-regular-file` or `no parseable status`.
- **Why that condition**: it is exactly when D4 appended zeros. A fresh task and the
  unknown rows (which print their own warning) print nothing new.
- **Rationale**: the aggregator prints and deduplicates every other status warning;
  the library stays silent apart from D2's malformed-record `carp`, which is about
  the record, not the score. The `--workflow` path does not print it again.

### D7 — The backfill: an installed migration
- **Where**: `.cwf/scripts/migrations/record-phase-sets` (FR15's wording names it),
  beside `migrate-v2.1-file-order`: `#!/usr/bin/env perl`, `use utf8;`, core only,
  hash-recorded with an owner-only ceiling, tested in `t/record-phase-sets.t`.
  Arguments: none (report only), `--write`, `--include=<num>[,<num>…]` (D-C), and
  `--base-dir=<dir>` for tests, passed straight to `enumerate_tasks`, which owns the
  default (`find_base_dir`).
- **One decision function, shared with validate**: `CWF::TaskLayout::record_candidate
  ($task_dir, $type, %opt)` answers, for one task, `{ state, reason, names, lacks }`.
  `%opt`: `base` (the enumeration base, for the symlink walk) and `cmp` (a `compare`
  result the caller already holds, so validate does not compare twice). It **never
  throws**: any failure inside it folds into `skip` (`undeterminable`) — validate
  calls it on every directory, and an advisory line must not become an outage. States:
  - `recorded` — `recorded_phase_set` says so and `resolve` accepted it;
  - `malformed` — any other non-`absent` reader state, or a record `resolve` rejected
    (never overwritten; FR11 already warns);
  - `skip` with a reason token — `task-dir-symlink` (`lstat` finds a symlink on
    **any** path component from `base` down to the task directory: the base itself,
    a parent task directory of a subtask, or the task directory), `plan-not-regular`,
    `no-task-reference` (the reader's `no-section`), `undeterminable`,
    `not-well-formed` (the candidate would fail `resolve`'s rule);
  - `candidate` — `names` is `compare($dir)->{present}` (the resolved set's regular
    files, `lstat`-classified, phase order; the version is `resolve`'s, so FR7's fix
    applies), checked with the same private well-formed predicate `resolve` uses.
  - `lacks` is the full type set for that version minus `names`; the report calls a
    `candidate` **explained** when `lacks` is empty or only the carve-out's `b-`, and
    **unexplained** otherwise.
  No enumeration, parser, predicate or writer lives in the script.
- **Walk**: `CWF::TaskPath::enumerate_tasks($base)` (subtasks included), each task
  through `record_candidate`.
- **Report** (default and `--write`): one line per task, carrying only the task
  number, a state or reason token and phase-set names (NFR4); `malformed` and
  `skip` lines never quote the record or a directory name. Unexplained candidates
  are listed first, under their own heading, with what each lacks. The default run
  ends with `run: .cwf/scripts/migrations/record-phase-sets --write`.
- **Write** (`--write`): explained candidates, plus unexplained ones named in
  `--include` (D-C); `phase_set_record_set`; read back — `record_candidate` must now
  say `recorded` with the same names. A failed read-back means the writer and reader
  disagree — a bug the round-trip test exists to catch — so the migration stops and
  exits non-zero naming the task, without a restore path of its own; the reviewable
  diff shows the one line. A write failure (e.g. an unwritable task directory —
  `rename` does not need the file's own write bit) exits non-zero the same way and
  leaves that file unchanged (atomic); files already written stay written and a
  re-run resumes, because a recorded task is no longer a candidate.
- **This repository**: its first run. The git cross-check stays a scratch script,
  run once here and not shipped. It takes each baseline
  through `CWF::TaskState::baseline_get` (40 hex), confirms it with
  `git cat-file -e`, lists `.cwf/templates/<type>/` at it through
  `CWF::Common::capture_git` with `ls-tree -z --name-only` (NUL-split, per
  `docs/conventions/git-path-output.md`), and diffs that set against the dry-run
  report. Any disagreement other than Task
  260 stops the backfill for the owner. Its output is recorded in `g-`.

### D8 — FR15: validate counts recordable tasks in its existing pass
- **Decision**: `CWF::Validate::Workflow::_collect_off_set` already calls
  `TaskLayout::compare($task_path)` once per task directory (no type, as today). It
  now passes that result to `record_candidate($task_path, undef, cmp => $cmp,
  base => $ig_dir)` and counts `candidate` **before** its existing early return for
  tasks with no off-set files — placed after it, almost every task would go
  uncounted. An accessor `unrecorded_count()` beside `off_set_files()` returns it. `cwf-manage` prints, after the off-set lines and in
  their pattern (Task 265), when the count is positive:
  `validate: WORKFLOW - <N> task(s) have no recorded phase set (reported, not a violation); run .cwf/scripts/migrations/record-phase-sets if you wish to backfill each task's recorded phase set`
  — through `log_msg`, which adds the `[CWF] ` prefix, so the printed line is the
  owner's wording verbatim. Not a violation; exit status unchanged.
- **Why the shared function**: the count and the migration use one predicate, so a
  task the migration skips is never counted and one run clears the line.
- **Scope limit, stated**: validate's pass walks top-level task directories only
  (its existing scope), so `<N>` counts top-level tasks and **may under-count
  subtasks** — it can even read zero while a subtask remains recordable (its parent
  skipped or malformed, or a partial `--write`). The migration's report, which walks
  subtasks, is authoritative. Widening validate's walk is a separate change to a
  shared validator.
- **Cost**: one reader call per task on top of the `compare` validate already makes,
  which is passed in; no extra directory listing (b- NFR1).

### Technology Stack
Core Perl, existing modules. One new installed script (D7); no new module or config
key.

## System Design
### Component Overview
- **`CWF::WorkflowFiles`**: `recorded_phase_set`, the two `Phase Set` regexes, and
  `task_reference_locate` moved in from TaskState (D1).
- **`CWF::TaskLayout`**: `resolve` prefers the record (D2), else D3's default with
  the discriminator and the carve-out; `_carp_once` comment amended; header
  comments updated (the `detect_format` note, the "same detection
  `TaskState::phase_set` carried" line, the phase-set-contract pointer).
- **`CWF::SubtaskGate`**: `%skip` removed; POD rewritten (D3).
- **`CWF::TaskState`**: `zeroes` (D4); calls the moved locator;
  `phase_set_record_set` (D1).
- **`CWF::TaskLayout`** also: `record_candidate` (D7), and the private well-formed
  predicate it shares with `resolve`.
- **`CWF::Validate::Workflow`** and **`cwf-manage`**: `unrecorded_count()` and the
  FR15 line (D8).
- **`security-review-changeset`**: `later_or_current_wf_files` from the union (D2a).
- **`t/fence-converged-sites.t`**: calls the locator at its new home.
- **`status-aggregator-v2.1`**: D5 and D6.
- **`template-copier-v2.1`** and **`.cwf/templates/pool/a-task-plan.md.template`**:
  D1's writer.
- **Docs (FR14)**: glossary — **phase set** (recorded set takes precedence; the
  type's templates are the default, with the carve-out), **layout**, **off-set**
  (relative to the resolved set, recorded or not), new **recorded phase set** and
  **missing phase** (reasons and the D6 warning form).
  `.cwf/docs/abstractions/central-template-pool.md`: the per-type selection is now
  the *default* and what creation records; why a per-task record is not a second
  encoding of the selection (it is a historical fact about one task, written once
  from the selection, never consulted to derive any other task's set — the thing
  `%WORKFLOW_FILES` duplicated was the selection itself); and the refusal leak in
  § "Where it leaks" recorded as closed for recorded tasks.
- **Migration (D7)**: `.cwf/scripts/migrations/record-phase-sets`,
  `t/record-phase-sets.t`; hash-recorded.
- **`docs/conventions/design-alignment.md`** §1: a "Migration" row,
  `.cwf/scripts/migrations/<name>`, exempt from §2's `cwf-` prefix — this is the
  second migration, so the category gets written down rather than inherited.

### Data Flow
1. Create: `task-workflow create` → `template-copier-v2.1` → `phaseSet` →
   `a-task-plan.md`'s `Phase Set` line.
2. Resolve: any consumer → `resolve($dir)` → pick plan file by entry →
   `recorded_phase_set` (no-follow open) → well-formed? record : D3 default.
3. Status: `build_tree` → `calculate_progress($dir, $num)` → `list_v21` →
   `compare()` → present + missing; `state_done` → `_get_all_statuses` → the same
   `compare()` → `zeroes` → score; D6 warning.
4. `--workflow`: `get_workflow_status` → `list_v21` → entries, missing ones as
   constants.
5. Gate: `_blocking_phases` → `compare()` → `missing`.
6. Migration: `enumerate_tasks` → `record_candidate` → report → (`--write`)
   `phase_set_record_set` → `record_candidate` read-back.
7. Validate: `_collect_off_set` → `compare` + `record_candidate` →
   `unrecorded_count()` → `cwf-manage` FR15 line.

### Consumers of the phase set and the per-phase view (FR9)
| Consumer | With a missing entry | With a record differing from the templates |
|---|---|---|
| `plan-review.md` 0d | `Missing` outside the written allowlist → unwritten; name passes the shape check; no `Warning: Unknown status`. A malformed record only changes the set; 0d's enumeration is intact. | Enumerates the recorded phases. |
| Retrospective Step 6 | Task < 100, phase named — the fix. | Judged against the recorded set. |
| `/cwf-status`, `workflow-manager status` | Displayed / passed through. | Same. |
| `SubtaskGate` | Blocks (as today). | Blocks on recorded phases only; no carve-out. |
| `cwf-checkpoint-commit` (`next_phase`) | n/a | Next anchor file from the recorded order. |
| `security-review-changeset` | n/a | `phases_before` (anchor must touch an earlier file): prefix of the recorded set. `anchor-too-new` guard: **not** the record — every union name lettered at or after the step (D2a). |
| `cwf-record-code-review-disposition`, `cwf-active-hours` | n/a | Recorded set. |
| `context-inheritance-v2.1` (`compare`) | Lists present files only, as now. | Recorded set. |
| `CWF::Validate::Workflow` (`off_set`, FR15 count) | n/a | Off-set relative to the record — for every backfilled task that equals today's (the record is `set ∩ disk`). A recorded task is not counted for FR15. |
| `status-aggregator-v2.0` | Per-phase view unchanged (b- out of scope); its score goes through `state_done`. | Same. |
| `t/statusaggregator.t` (`StatusAggregator::Core`) | Not changed — it tests a module no script calls; its disposition is round-1 d- D-B, still open. | Same. |

## Interface Design
### Library
- `CWF::WorkflowFiles::recorded_phase_set($plan_path)` →
  `{ state => 'recorded'|'absent'|'malformed', names => [..]|undef,
  template_version => $v|undef }`.
- `CWF::WorkflowFiles::task_reference_locate($lines, $loose_re)` — moved, same
  contract.
- `resolve` and `compare` are unchanged in shape.
- `CWF::TaskLayout::record_candidate($task_dir, $type, base => $b, cmp => $cmp)` →
  `{ state => 'recorded'|'malformed'|'skip'|'candidate', reason, names, lacks }`;
  never throws.
- `CWF::TaskState::phase_set_record_set($plan_path, \@names)` → 1 written | 0
  unchanged; dies on a cut-short section or invalid names.
- `CWF::Validate::Workflow::unrecorded_count()`.
- `_get_all_statuses` gains `zeroes => N` (private).

### Aggregator output
JSON entry: `{ name, status, percent, code_review, missing }`, `missing` null |
`"absent"` | `"not-a-regular-file"`.

### Plan file
`- **Phase Set**: <name>(, <name>)*` in `## Task Reference`, one line.

## Constraints
- Hash-recorded files among `WorkflowFiles.pm`, `TaskLayout.pm`, `SubtaskGate.pm`,
  `TaskState.pm`, `status-aggregator-v2.1`, `security-review-changeset`,
  `template-copier-v2.1`, `Validate/Workflow.pm`, `cwf-manage`, the pool
  template, `glossary.md` and `central-template-pool.md` have their entries refreshed
  in the commit that changes them; the new migration is added with its mode.
- No change to `cwf-checkpoint-commit` or the v2.0 aggregator;
  `security-review-changeset` changes in D2a's one sub only; `cwf-manage` gains
  the FR15 line only, not a migration runner.
- **FR4 threat categories**:
  - (a) command execution — no committed code gains an exec (the migration runs
    none); the cross-check's git calls go through `capture_git`, in scratch, on
    validated shas.
  - (b) git-output parsing — only the scratch cross-check, which compares names
    against a fixed set and prints no raw output.
  - (c) prompt injection through output — D5 (missing entries never read), D6, D2
    and D7's report (only phase-set names, fixed tokens and `[0-9.]+` reach
    stderr, stdout or JSON; a malformed record and a directory name are never
    echoed); D8's line carries a count only.
  - (a/e) writes through a symlink — the migration writes only after
    `record_candidate` has found no symlink on any component from the base to the
    task directory and a regular plan file, and `atomic_write_text` renames within
    the task directory.
  - (e) the backfill and the gate — D3 keeps the gate's unrecorded verdicts
    identical, and D-C keeps the backfill from flipping a blocking task to terminal
    unless the user names it.
  - (d) integrity — hash refresh above; the record changes only through a committed
    diff (b- D3).
  - (e) gate weakening — D2's well-formed rule keeps a record from promoting an
    off-set file or emptying the set; D3 keeps the gate's unrecorded verdicts
    identical; D2a keeps a narrowed record out of the review window's too-new
    guard. What remains of b- D3's accepted risk is the score and the subtask gate:
    a narrowed record lowers what "complete" means, the same power a model already
    has over `**Status**:` lines, visible in the checkpoint diff.

## Decisions for the owner
Carried from b-, unchanged: D1 (off-set warnings stay in validate), D2 (unparsed
phase counts as 0%), D3 (accept that the record is editable), D4 (disk rule checked
against git). Round-1 c- D-A (four early tasks drop to 25) is superseded: under D7
they keep 100.
- **D-C — unexplained candidates are skipped unless named.** Recording one as it is
  makes a phase lost before the upgrade no longer expected — and that flips the task
  from blocking to terminal in `SubtaskGate`, silently weakening a gate across the
  project (security review). So `--write` records explained candidates only; an
  unexplained one is written only when its number is passed in `--include`, after
  the user has looked. The cost: FR15's line stays on (it still counts them) until
  the user either restores the lost phase or names the task. **Recommendation:
  accept** — the line then points at something genuinely unresolved.
- **D-D — a record cannot survive a phase being removed from its type** (robustness
  review). FR11 requires every recorded name to be in the type's *current* template
  set, so a later removal would make every recorded task of that type malformed,
  falling back to the templates — the change the record exists to survive — and the
  migration never overwrites a malformed record. The alternative is to check names
  against the version's full phase-name set (every type's names for that version):
  it still stops a record naming a non-phase file, but lets a record name a phase
  that is off-set for its type (e.g. `h-rollout.md` in a `bugfix`), which the
  round-2 security review asked to refuse. **Recommendation: keep FR11's rule** and
  accept the consequence — no removal is planned, and a removal would come with its
  own migration.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Borderline — record, resolve, count,
      backfill, over one field.
- [ ] **Risk**: High-risk components needing isolation? No — the gate's verdicts are
      pinned by its tests; the migration is report-only by default.
- [ ] **Independence**: Separable parts? No — the backfill needs the reader, the
      count needs the backfill for the census to hold.

1 signal; no subtasks.

## Validation
- [ ] Design review completed
- [ ] Integration points verified (consumers table above)

## Plan Review — design

Plan revision reviewed: `931e267a0641ecdffc6aac1186831e861bc7a9cc`
Run key: `931e267a0641-1790420859`

### Security Review

**State**: findings

Summary: the shipped backfill migration checks only the task directory and base for symlinks, so a real subtask under a symlinked parent task directory gets its plan file written outside the project; and writing "unexplained" candidates silently flips currently-blocking subtasks to terminal in the subtask gate, an effect the owner decision does not name

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/plan-reviews/design/931e267a0641-1790420859/security.md`

### Best-Practice Review

**State**: no findings

Summary: the design is consistent with the Perl best-practice sources: the installed backfill writes plan files via temp-then-rename with byte restore on a failed read-back, is report-only by default, and shares one decision function with validate instead of parsing on its own

### Improvements Review

**State**: findings

Summary: validate's unrecorded-task count calls the shared candidate function, which reruns the layout comparison validate already made per task (second directory listing and plan read per task) — pass the existing comparison in; the migration's restore-on-failed-read-back adds a script-level writer for a bug path tests should cover (minor)

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/plan-reviews/design/931e267a0641-1790420859/improvements.md`

### Robustness Review

**State**: findings

Summary: the shared recordability check that validate now runs on every task directory has no never-throws contract, and its no-section outcome needs a second, unguarded read; the new count can land after the off-set early return and silently read zero; the subtask coverage claim fails after a partial run or a skipped parent; a template-set shrink would turn every recorded task of that type malformed

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/plan-reviews/design/931e267a0641-1790420859/robustness.md`

### Misalignment Review

**State**: findings

Summary: validate's recordable-task count re-runs the layout comparison it already holds (a second directory listing and plan-file read per task, contrary to the stated no-extra-traversal cost) and needs its off-set early return moved; minor: the migration re-derives the enumerator's default base directory, and migrations lack a canonical-location row in the design-alignment convention

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/plan-reviews/design/931e267a0641-1790420859/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
D1-D8 and D2a implemented. D-C exercised on the real run (four early tasks, owner chose --include). D-D reversed by owner review after exec; the fix is the next task.

## Lessons Learned
record_candidate's explained rule had to be derived from the resolved set, not from names (exec robustness review). See j-retrospective.md.
