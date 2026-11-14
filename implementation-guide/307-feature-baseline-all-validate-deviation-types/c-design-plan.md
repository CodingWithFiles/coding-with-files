# Baseline all validate deviation types - Design
**Task**: 307 (feature)

## Task Reference
- **Tracker ID**: internal-307
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/307-baseline-all-validate-deviation-types
- **Template Version**: 2.2
- **Review Anchor**: 82e92577b79e7183f21d4871b438e732d4b841e1
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Define architecture and design decisions for Baseline all validate deviation types.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/phases/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Inputs
`b-requirements-plan.md` (FR1–FR13, NFR1–NFR5, AC1–AC13), its owner decisions OD1–OD2
and the proposals P1–P6 awaiting the owner's confirmation at plan review. This design
assumes P1–P6 are confirmed. Each decision below names the proposal it rests on, so a
rejected proposal maps to the decisions it changes.

Restated prohibitions (b- OD2, P5, P6): no SECURITY line, approvals-store or
baseline-store integrity line, "history not checked" line, `not-committed` line,
internal-error line, "baseline not applied" line, or outside-repository /
not-a-regular-file unscanned file may be hidden by any store content. No baseline
changes a violation or the exit status. Store text is never printed.

## Key Decisions
### D1 — Extend the Task 287 stack in place
- **Decision**: no new module. The three layers keep their roles:
  `CWF::WarningBaseline` (generic records, parse, match, diff),
  `CWF::PhaseBaseline` (validate's kinds, records from validator data, stale rules,
  the update body), `cwf-manage` (every output string). The validators gain accessors
  that list items where they now keep counts.
- **Rationale**: b- NFR3 (one list of kinds); misalignment review r3 (widen, do not
  add a parallel record type). Consistency with Task 287's split.
- **Trade-offs**: `PhaseBaseline`'s name now undersells its scope (P2 keeps it).

### D2 — Widen the record: a subject that is a task or a file
- **Decision**: a kind is declared as `{ subject => 'task' | 'file', item => 'item' |
  'none' }`, in that one form only. The two declarations in `t/warning-baseline.t`
  move to it; its records and assertions do not change (AC10). `baselinable_kinds()`
  returns the new shape, so `t/phase-baseline.t`'s assertion of it changes. A record is
  `{ kind, task, item }` or `{ kind, file, item }`: exactly one subject key, the one
  its kind declares. `key()` joins kind, subject and item. `parse` refuses an entry
  whose subject key is not its kind's (`unknown key`) and never resolves a subject
  against the filesystem. `compute` sorts by subject, then kind, then item.
- **Store compatibility (FR9)**: the JSON stays `{ "baseline": [ entries ] }`. A task
  entry keeps `"task"`; a file entry carries `"file"`. The committed five off-set
  entries parse unchanged.
- **Rationale**: a `"task"` key holding a file path would read wrongly in the
  committed diff the owner reviews; a separate key is self-describing.
- **Trade-offs**: one more key in the parser's allowlist.

### D3 — Kinds, subjects and items (FR2)
Multi-part identity is carried in the kind name or a canonical item string, so the
item stays one scalar and the generic layer stays kind-free.

| kind | subject | item | source |
|---|---|---|---|
| `off-set` | task | file name | Workflow (unchanged) |
| `no-templates`, `root-commit` | task | none | history (unchanged) |
| `approved` | task | `<record names, sorted, comma-joined>` plus `;from=<type>` when the row is `type-changed` | history rows of class `approved` |
| `unrecorded` | task | none | Workflow |
| `malformed-header` | task | none | Workflow |
| `unmigrated` | task | none | Workflow |
| `config-retired` | file | key | Config `obsolete_keys` |
| `config-renamed` | file | `<key>`, or `<key>;both` when the new key is also set | Config `deprecated_keys` |
| `unresolved-citation` | file (citing) | target path as written | SectionRefs: target `absent` only |
| `unscanned-absent` | file | none | SectionRefs: `read_bytes` `absent` |
| `unscanned-unreadable` | file | none | SectionRefs: `read_bytes` `unreadable` |
| `unscanned-undecodable` | file | none | SectionRefs: decode failure |
| `unscanned-unclosed-fence` | file | none | SectionRefs |
| `unscanned-skill-link` | file | none | SectionRefs: skill link body not scanned |

- **Never declared (P6)**: an unscanned file that fails containment (`abs_path`
  undefined or outside the repository), or whose `read_bytes` reason is `symlink` or
  `not-regular`; a skill link that resolves outside the repository (D4); a citation
  whose target resolves outside the repository (D4). These produce no record, so they
  always print. (`oversize` is not produced: SectionRefs reads with no `max`.)
- **Approved item**: an approval applies only when its phase set equals the task's
  record (`_apply_approvals`), so the row's `record` is the approved set. A
  re-approval to a different set or type changes the item and prints as a delta
  (security r1, robustness r1).
- **A renamed key's variant is in its item**, as an approval's type is: going from
  rename-only to also setting the new key changes the item, so the line prints again.
  The `unscanned-*` reasons stay separate kinds so that a store naming a P6 reason is
  refused as a whole rather than merely never matching.
- **Rationale**: the item is what the line would say, so any change to the line is a
  new key.

### D4 — Validators list their items
- **Workflow**: the three counters become lists of top-level task-paths
  (`unrecorded_tasks`, `malformed_type_header_tasks`, `unmigrated_tasks`), filled where
  the counters are incremented today; `unrecorded_count`, `malformed_type_headers` and
  `unmigrated_count` return their sizes, so nothing else changes. Two completeness
  facts are exposed beside `off_set_scan`: `pool_read` (the pool version was read) and
  `undetected_format_tasks` (tasks whose `detect_format` was refused or unreadable).
- **SectionRefs**: `$SKIPPED++` also records `{ file, target, why }`
  (`unresolved_citations`), where `_resolve` now says why it gave no target:
  `outside` if any of its candidates (repo-relative, then beside the citing file)
  exists but was rejected by `path_contained`, and `absent` only when no candidate
  exists. Each
  `@UNSCANNED` push also records a reason token (`unscanned_detail`: `outside`, the
  `read_bytes` reason, `undecodable`, `unclosed-fence`, `skill-link`). A skill link is
  resolved with `Cwd::abs_path` and checked with `path_contained`: unresolvable or
  outside is `outside`; only a contained link (or a plain file under
  `core.symlinks=false`) is `skill-link`. `scanned_files` exposes the files it scanned.
  `skipped_count` and `unscanned_files` keep their contracts.
- **Config**: unchanged. Its `file` is absolute; `PhaseBaseline` makes it
  repo-relative (`implementation-guide/cwf-project.json` is the only file Config
  reads).

### D5 — Validate order: every source runs before the baseline
- **Decision**: in `_validate_tree`, Config and (when the reader is verified)
  SectionRefs are hoisted above the baseline eval, as Workflow already is, and put
  back into `@all_violations` at their current positions. Violation order and the
  reader gate are unchanged.
- **Per-source loss (NFR5)**: `PhaseBaseline::report` takes one source map —
  `workflow` (off-set rows, scan, the three task lists, or undef when Workflow
  failed), `history` (`$h` or undef), `config` (rows, or undef when Config failed),
  `section_refs` (details, or undef when skipped or failed). An undef source yields
  no records and no stale entries for its kinds; the others apply.
- **Completeness per kind**: a validator can return normally having seen only part of
  its input, so "did not die" is not "complete". Each kind has a predicate, and an
  entry is stale (and the update may drop it) only when it holds:
  - SectionRefs kinds: SectionRefs ran and returned no `(checker unavailable)`
    violation (file enumeration and every target read succeeded);
  - `config-*`: Config ran and returned no parse or unreadable violation;
  - `unrecorded`, `malformed-header`: `scan->{listed}` and the task not in
    `scan->{unchecked}` (as off-set);
  - `unmigrated`: as above, plus `pool_read` and the task not in
    `undetected_format_tasks`;
  - history kinds and off-set: as today.

  Today's "Workflow
  did not run, so no baseline" rule is replaced by this. A fault inside `report`
  itself keeps today's fail-open: no coverage at all, the "baseline not applied"
  line, a stderr reason.
- **Retired kinds (FR13)**: `%KINDS` may mark a kind `retired`. A retired kind is
  declared (its entries parse), its source counts as complete with no items, so its
  entries are stale and counted; the update drops them.

### D6 — Rendering in `cwf-manage`
- **Coverage lookup**: `report` returns `covered_list`; `cwf-manage` builds
  `%covered` keyed by `WarningBaseline::key`, and the private `_cov_key` is deleted
  (one key function). Each report line filters its own items through `$is_covered`.
- **The lookup is the trapped component**: `$is_covered` takes the kind and the row's
  raw parts, builds the record and its key (through `PhaseBaseline::record_for`, the
  same builder `records` uses) and does the lookup, all inside one eval; on a fault it returns 0 (uncovered, so the item prints) and sets a flag, and
  the flag adds the "not applied" line and one stderr reason. Every line then fails
  open through the path it already has. The one new rendering helper (the count-only
  naming, `: <first 10 items>, and N more`) is trapped the same way: on a fault the
  line prints without the names. The history lines keep their existing trap, whose
  fault is today's internal-error WORKFLOW violation. No filtering fault can cost the
  SECURITY report.
- **Clamps**: path-shaped subjects and items (task-paths, repository files,
  citation targets) go through `CWF::TaskLayout::clamp_task_path` (segment-wise
  `[A-Za-z0-9._-]`); an approved item is rendered component by component through
  `clamp_name`; a `config-*` item likewise (the key through `clamp_name`, then the
  literal `;both` when present). Anything that fails is counted as
  withheld, never printed. The same clamps serve validate's lines, the listing and the
  update's `adding:` lines.
- **Lines with lists** (approved, off-set, CONFIG, unscanned): print only uncovered
  items, with today's wording; a line with none left is not printed.
- **Count-only lines** (unrecorded, malformed header, unmigrated, unresolved
  citations): the count is of uncovered occurrences (for citations, `$SKIPPED`'s
  occurrences minus covered ones, so the no-store line is byte-identical). When at
  least one item of that kind is covered, the line appends `: <first 10 items>` and
  `, and N more` past 10; otherwise the line is today's exactly (FR3, AC1). A task
  item is its task-path; a citation item is `<file> (<target>)`, with the target
  withheld when it fails the clamp.
- **Summary (FR4)**: `validate: BASELINE - N item(s) baselined (reported, not a
  violation); view with --verbose-baseline`, printed last among the report lines,
  replacing Task 287's count line. `log_msg` adds the `[CWF] ` prefix.
- **Baseline's own lines** move under `validate: BASELINE - `: stale entries
  (`phase baseline entry for <subject> (<kind>) is stale; run cwf-manage
  update-phase-baseline`), the withheld count (`N phase baseline entr(y|ies) name no
  existing subject (withheld); …`), unreadable and uncommitted store lines, and the
  "not applied" line. Wording otherwise as today.
- **One listing renderer (NFR3, P1)**: `_baseline_listing`, replacing the verbose
  branch of `_phase_baseline_lines`, prints
  `validate: BASELINE - N item(s) baselined in <store>:` and then one line per item,
  `validate: BASELINE -   <kind> <subject>[ (<item>)]`, clamped. Both `--verbose` and
  `--verbose-baseline` call it, so Task 287's one-line `--verbose` listing becomes this
  multi-line form.
- **Flags (FR5)**: `--verbose-baseline` is parsed beside `--verbose`. Plain and
  `--verbose-baseline` apply the baseline; `--verbose` (alone or with
  `--verbose-baseline`) applies none and prints the listing of what it would cover.

### D7 — Stale naming: exact match to a computed subject (NFR4)
- A stale entry is named by kind and clamped subject only when the subject is in the
  set its source computed this run: task kinds use today's rules (history rows; the
  scan's directories); `config-*` the config file Config read; SectionRefs kinds the
  union of `scanned_files` and the unscanned files. Otherwise it is counted. Its item
  is never printed. No subject is ever looked up on the filesystem.
- The update command's drops go through the same rule (it already does, via `_name`).

### D8 — `update-phase-baseline` collects every source, or refuses
- **Decision**: `cwf-manage` runs the integrity gate before the update, as validate
  does. The reader check is extracted from `cmd_validate` into
  `_reader_gate(\@security, $security_ok)`, which takes Security's results and returns
  verified, flagged and the reason. Validate passes its own Security results (no
  second pass); the update command runs `Security::validate` once and passes its own. `PhaseBaseline::update` takes
  `section_refs_allowed`. It runs Workflow, history, Config and (if allowed)
  SectionRefs, and refuses, writing nothing, when any kind's completeness predicate
  (D5) fails (FR12): history repo-wide token, unlisted tree, unchecked directories,
  failed history rows (all as today), Config died or reported a parse or unreadable
  violation, SectionRefs died, returned `(checker unavailable)`, or was not allowed,
  the pool version unread, or any task in `undetected_format_tasks` (named, as
  unchecked directories are today). A missing config file is complete with no items.
- **Rationale**: SectionRefs executes `cwf-markdown-reader`; the update must not run
  an unverified reader any more than validate does.
- **Output**: adds as `adding: <kind> <subject>[ (<item>)]`; drops by the D7 rule.

### D9 — Store changes always reach the reviewer (FR11)
- **Decision**: `security-review-changeset`'s floor gains a name test beside
  `%protected`: any path in a rule's match set whose last component is
  `CWF::PhaseBaseline::store_file()` or `$CWF::PhaseSetHistory::APPROVALS_FILE` is
  floored. The names come from those definitions, so a rename cannot silently empty
  the floor. A review rule
  matching one is dropped and disclosed, as today.
- **Why by name**: the stores follow different path conventions —
  `phase-baseline.json` is read at the fixed `implementation-guide/` (as
  `cwf-project.json` is), the approvals store under the task base directory
  (`find_base_dir`). A name test covers both, under any base-path, at both ends of the
  window, with no config read. Over-matching a same-named file elsewhere only keeps
  more in the review, the helper's stated failure direction.
- **A base-path change is already present**: `implementation-guide/cwf-project.json`
  is in the floor today.
- **Cap rules**: only discount the count, never remove a diff, so they need no change.
  An over-cap halt stops the whole review, store diff included, and is the owner's
  route; nothing here changes it.
- **Rationale**: improvements r3; the floor is tested and disclosed, a new note kind
  would not be.

### D10 — Documents that change with the behaviour (AC12)
- Glossary: "phase baseline" (kinds, file subjects, `--verbose-baseline`, summary) and
  "phase-set approval" (listed every run unless baselined; baselined ones counted and
  listed under `--verbose-baseline`).
- `cwf-manage`: the approvals-control comment above `cmd_approve_phase_set`; help
  text for `validate --verbose-baseline` and `update-phase-baseline`.
- `.cwf/docs/conventions/hash-updates.md` § "What NOT to build": the compliance record
  extended per b- NFR4; the "never an approvals line" sentence changed to OD1's form.
- `PhaseBaseline.pm`: the NEVER-add comment rewritten to the new never list, plus the
  rule that removing a kind outright ships with a store migration.
- `WarningBaseline.pm`: the caller contract reworded: never declare an integrity or
  security kind; an approvals *store* line is integrity, an applied approval is not.
- `security-review-changeset`: the floor comment names the two stores and why.
- The Task 286 D6 statement is a closed task's record and is not edited; the glossary
  and the `cwf-manage` comment are the live statements of the control.

## System Design
### Component Overview
- **`CWF::WarningBaseline`**: subject-aware records, parse, compute, apply, diff.
- **`CWF::PhaseBaseline`**: `%KINDS` (the one allowlist), `records(sources)`,
  `report($git_root, sources)`, stale and known rules per source, `update`.
- **Validators** (`Workflow`, `SectionRefs`): item lists beside their counts.
- **`cwf-manage`**: flag parsing, source hoisting, per-line filtering, the summary,
  the listing renderer, the reader gate shared with the update command.
- **`security-review-changeset`**: the widened floor.

### Data Flow
1. `cmd_validate` runs Security, then (trapped) Consistency, Workflow, the history
   check, Config and, if the reader is verified, SectionRefs.
2. It builds the source map and calls `PhaseBaseline::report` inside one eval.
3. `report` loads the committed store, builds records from each live source, applies
   the store, and returns `covered_list`, stale entries and store state.
4. `cwf-manage` builds `%covered` (empty under `--verbose` or on a fault), prints each
   report line filtered through it, then the baseline lines and, under
   `--verbose-baseline` or `--verbose`, the listing.
5. Violations are assembled and counted exactly as today.

## Interface Design
### Command line
- `cwf-manage validate [--verbose] [--verbose-baseline]`; any other argument is
  refused as today.
- `cwf-manage update-phase-baseline` (unchanged surface; wider sources).

### Data Models
- Kind declaration: `{ <kind> => { subject => 'task'|'file', item => 'item'|'none',
  retired => 0|1 } }`.
- Store entry: `{ kind, task | file, item? }`.
- `report` result: `{ covered_list, stale => { named => [ { kind, subject } ],
  withheld }, store => { state, uncommitted, why, path } }`.

## Constraints
- Perl, core modules only; `use utf8;` in every touched Perl file.
- Every touched hashed file (`cwf-manage`, `PhaseBaseline.pm`, `WarningBaseline.pm`,
  the two validators, `security-review-changeset`, `hash-updates.md`, the glossary)
  needs its `script-hashes.json` entry updated by the procedure in `hash-updates.md`,
  in the same change.
- Agents never write either store; the owner runs the update and commits it (AC11).

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Borderline: the record
  shape, five sources, rendering, and the changeset floor. They share one data path,
  and the floor (D9) is ~10 lines.
- [x] **Risk**: Are there high-risk components that need isolation? The
  never-baselinable boundary; covered by D3's "never declared" list and AC6.
- [ ] **Independence**: Can parts be worked on separately? Only D9; too small to be a
  task of its own.

Two borderline signals: no decomposition. D9 is the one separable piece, and splitting
it would leave FR11 unmet in this task.

## Review: design

Run key: `c1d1d33e353e-1794657032`

### Best-Practice Review

**State**: no findings

Summary: fail-open coverage traps, per-kind completeness checks and refuse-on-incomplete update follow the Perl error-handling practices; the catch mechanism is left to implementation under the core-modules constraint

### Improvements Review

**State**: no findings

Summary: last round's two simplifications are in (one renamed-key kind, one trapped coverage lookup); the new completeness accessors and the review floor that takes the store names from their definitions answer correctness risks without adding components

### Misalignment Review

**State**: findings

Summary: the extracted reader-verification helper is specified as taking only the repo root, but the existing gate works on validate's own Security results and also yields the flagged reason, so as written it would re-run Security or lose the refusal reason

Report: `implementation-guide/307-feature-baseline-all-validate-deviation-types/plan-reviews/design/c1d1d33e353e-1794657032/misalignment.md`

### Robustness Review

**State**: findings

Summary: a renamed-config-key item carrying the ";both" suffix always fails the strict name clamp, so the baseline listing and update output withhold it; only the coverage lookup is trapped, so a fault while building a line's lookup key can still abort validate before the security report

Report: `implementation-guide/307-feature-baseline-all-validate-deviation-types/plan-reviews/design/c1d1d33e353e-1794657032/robustness.md`

### Security Review

**State**: no findings

Summary: the round's edits keep links and citations that escape the repository unbaselinable, the single trapped coverage lookup still fails open, and the review floor now takes the two store names from their module definitions

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
The citation containment rule needed a symlink-aware walk, settled at f-; see j-.
