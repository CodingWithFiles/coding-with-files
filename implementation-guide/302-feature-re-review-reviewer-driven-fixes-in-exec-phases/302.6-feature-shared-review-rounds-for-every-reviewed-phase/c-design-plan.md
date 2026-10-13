# Shared review rounds for every reviewed phase - Design
**Task**: 302.6 (feature)

## Task Reference
- **Tracker ID**: internal-302.6
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: feature/302.6-shared-review-rounds-for-every-reviewed-phase
- **Template Version**: 2.1
- **Review Anchor**: e0632367799eb2fd58b2a1bd55863d35819422c0
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
One round record, one kept version and one rule set for every reviewed phase (`b-`, `c-`, `d-`,
`f-`, `g-`), with a configurable round limit (`b-` FR1–FR9). The design widens what 302.1–302.5
built for `d-`/`f-`/`g-` rather than adding a second mechanism: most changes are a phase table
or a letter test that becomes a family test.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Terminology
- **Reviewed phase**: `b-`, `c-`, `d-` (plan phases) and `f-`, `g-` (exec phases). Every
  reviewed phase's review is a changeset review (D0). In code the two families keep their
  names (`plan`, `changeset`) only as table data: directory, marker file, reviewer agents.
- **Round record**, **run key**, **cwfref**, **review window**, **review end**: as in
  `.cwf/docs/glossary.md`, which today scopes them to the exec phases; this task drops that
  scope. `security-review-changeset` stays the single producer of every review end.
- **Round limit (N)**: the number of rounds a phase runs before another needs the owner.

## Where things stand (measured at baseline `95bfa052`)
- `%ROUND_LETTER` (`.cwf/lib/CWF/TaskState.pm:1028`) maps plan rounds for `implementation`
  only, so `b-`/`c-` keep no record; `review-report-preserve` prints `round: not recorded (plan
  type requirements)`.
- A plan round keeps nothing. `plan-mechanical-check:225` hashes the plan **by path, with
  filters** (`git hash-object -- <file>`), without `-w`, and separately reads it with
  `read_regular` for `masked`. A changeset round's end tree is kept by `keep_end_alive`
  (`security-review-changeset:1209`) under `refs/cwf/<task>/<run-key>`, through that helper's
  hooks-off git wrapper.
- `f-`/`g-` reviewers receive no previous-round reports; only their window narrows (302.3).
  `classify_report` is private to `plan-round-resolve` (`:577`).
- Gates by letter: D-I `d` only (`TaskState.pm:2552`), D-E `f`/`g` only, D-J `d`/`g` only
  (`:2556`, `:2768`, `:2815`), `round-not-terminal` `g` only (`:2778`); the stop
  (`third_round_refusal`, `:3029`, `$n < 2`) is called for `implementation` and `testing-exec`
  only; `cwf-record-finding-resolution` takes `d|g`; `control` routes `d|g`.
- A run directory appears only when a report is captured or preserved, never at the run
  boundary, so a round aborted before any capture leaves no trace but its ref.
- Config: `wf_step_config.<step>.<key>` (step = wf-file stem, e.g. `retrospective`) accepts
  booleans only (`CWF::Validate::Config:184`); `CWF::Versioning::wf_step_setting`
  (`Versioning.pm:134`) reads it and treats an unreadable config as absent. No local override
  of `cwf-project.json` exists.

## Key Decisions

### D0 — Every v2.2 review is a changeset review (owner, 2026-10-13)
In a v2.2 task (D9), plan and exec reviews have **the same round mechanics**: window start and
end, keepalive, marker, run directory, round record, diff, previous-round input, post-round
check, gates, round limit, review-block format and disposition grammar. None of these branches
on the review type. The per-phase differences that remain are deliberate and are inputs, not
mechanics:
- plan reviewers also receive the whole plan (`{plan_file_path}`), the previous phase's
  report per lens, the cited files' history and the mechanical scan;
- which reviewer agents a phase launches;
- the deprecated v2.1 path, for v2.1 tasks until they are migrated (D8, D13).
D1–D7 apply this rule; "Not chosen" lists the plan-only mechanics it removes.

### D1 — One phase table (FR1)
`%ROUND_LETTER`'s plan entry becomes all of `%PLAN_SHAPED` (`requirements → b`,
`design → c`, `implementation → d`), beside `implementation-exec → f`, `testing-exec → g`. No
new table: the producer gets the letter from the step's wf file with `phase_letter_of`
(`security-review-changeset:890`), then the family and round phase with `round_family` /
`round_phase`. `%CWF::Common::RUN_MARKER`'s per-family phase sets (`Common.pm:797`) must equal
`%ROUND_LETTER`'s key sets; `Common` cannot read `TaskState`, so `t/run-marker-contract.t`
asserts the equality. Every remaining hard-coded letter or family test in the round code
becomes a lookup, including the producer's own: `resolve_anchor_end` (`:1389`),
`round_records` (`:1426`, `:1440`, `:1449`), `tracked_reports`, which stages only
`changeset-reviews` (`:1482`), `waiver_records` (`:1556`) and `backlog_flagged_uids`
(`:1674`). `t/task-state.t` TC-2.22 is updated to the new table.

### D2 — One producer: `security-review-changeset` builds every v2.2 round (FR1, FR2)
- **Same start and end.** For every reviewed step the producer builds the end tree from the
  worktree through its private index, with its exclusions (the `*-reviews/` trees) and its
  clean-filter refusal, and keeps it under `refs/cwf/<task>/<run-key>` with hooks off; the `j-`
  sweep deletes the refs. The window start is the recorded Review Anchor, moved forward by
  step 0's credit (302.3) to the end of the round D4's selector returns, when that round's end
  is usable. A plan step's second round is credited from its first round's end, as an exec
  step's is; a test pins that the credited end and the reports come from the same run.
- **Same marker.** `begin_review_run` takes the family and phase from D1, with `rev` = the
  window start and `end` = E. The run key is `<start12>-<epoch>`.
- **Opened last.** The producer writes the marker and opens the run directory
  `<family>-reviews/<phase>/<run-key>/` as its last step before the reviewers launch. Every
  read-only input (`plan-mechanical-check`'s scan, `best-practice-resolve`, `alignment-resolve`,
  the prior-plan enumeration, `plan-round-resolve`) runs **before** it, so a failing check
  leaves no opened run and costs no round of the limit. A round aborted after the run directory
  opens is a listed run with no record: counted (D6) and reported to the next round (D4).
- **The cap and the over-cap halt** apply to every round, as they do to exec rounds today.
- **One header label.** `CWF::ReportPreserve::compose_header` labels the marker's `rev`
  `Window start` for every family, not `Plan revision` or `Review anchor` (`:350`).
- **What leaves `plan-mechanical-check`** in a v2.2 task: the run boundary, `rev`, `masked` and
  the round stop. It keeps the scan. `plan-review.md` § 0e does not apply to v2.2; the block
  records the run key and no `Plan revision reviewed:` line.
- **Plan windows can hold code.** Each plan reviewer definition gains: apply your lens's
  changeset rubric (for security, `security-review.md`'s FR4(a–e) categories) to every path in
  `{changeset_file}` other than `{plan_file_path}`.

### D3 — One post-round check: the probe (FR4)
`security-review-changeset --probe` rebuilds the tree, compares it with the latest round's
recorded end and masks the step's own wf file through `review_record_masked_hash`. It is
admitted for every reviewed step (today `implementation-exec|testing-exec`, `:362`) and is the
only post-round-edit check in v2.2: `_post_round_refusal` serves every letter. The mask gains a
single `**Next Action**:` line **only in its strict form**, a lexical pattern independent of
what is installed: the whole value matches `/cwf-[a-z][a-z-]*`, optionally followed by one
space and one task number `[0-9]+(\.[0-9]+)*` (so `302.6` qualifies), and nothing else. Any other value, trailing text included, counts
as a change; a test pins it.

### D3a — One review-block format, by version-selected title (FR10)
A v2.2 phase file, plan or exec, records each round in the existing plan-block shape with a
version-selected title and no em dash:
```
## Review: <round phase>

Run key: `<run-key>`

### <Lens> Review

**State**: <token>

Summary: <reviewer's summary line>

Report: `<repo-relative report path>`
```
- **No second reader.** The plan-block reader, `_plan_review_spans`
  (`TaskState.pm:5157`), `plan_review_header_get` and the mask's plan branch (`:1952`) select
  the block title by format version (`Plan Review — <type>` for v2.1, `Review: <round phase>`
  for v2.2) and use lens level 3 for every v2.2 letter. The fence, duplicate, strict-form and
  qualifier rules stay in one place. The absent revision line already reads as absent
  (`_the_reader_line`). The v2.1 tests run unchanged against the v2.1 title.
- **One block, replaced.** A v2.2 round's record replaces the phase's `## Review:` block
  wholesale, as the plan block is replaced today; a second `## Review:` block is the existing
  duplicate case (left unmasked, so the gate refuses). Earlier v2.1 blocks kept by the
  migration sit under a plain heading the reader and mask never treat as a review (D10).
- **Owner choices**: one heading for every family and every kind,
  `## Review: Owner Choice (Halted|Waived|Deferred|Reviewed|Re-review)`, written by
  `cwf-record-code-review-disposition` for every round-keeping letter. The two v2.1 headings
  are read by the deprecated path only; the migration rewrites them (D10).

### D4 — One previous-round input, one diff (FR3)
- **The diff is the window.** Every v2.2 reviewer receives the producer's artefact as
  `{changeset_file}`. `plan_change_committed`, `plan_change_worktree`, `derive_committed`,
  `derive_worktree` and `plan-round-resolve`'s `--no-index` path serve v2.1 tasks only.
- **One selector for "the previous round".** `previous_round($task_dir, family, phase)` in
  `CWF::TaskState` returns the latest listed run: `{key, record}`, `none` when the phase has no
  run, `migrated` when every listed run is named in the phase's migrated-rounds record (D10),
  or `unusable` with a reason (no verifying record, an end `git cat-file -e` cannot find). It reads only the
  records and the ends, never the run marker: the producer calls it before writing the new
  marker and opening the new run directory (D2), so the current run is not yet listed and a
  stale marker from an earlier round cannot affect it. An unusable run is never skipped. Step
  0's credit (D2) and the report dispositions both come from this one call.
- **`classify_report`** moves from `plan-round-resolve` to `CWF::ReportPreserve`, taking each
  lens's state from the record's `lens` lines.
- **Delivered the same way to every reviewer.** The producer prints one
  `prior_round_lens_review[<lens>]: <disposition>` line per lens after its confirmation line,
  paths built from the verified record's run key. Each skill passes a reviewer only its own
  lens's value as `{prior_round_lens_review}`, with today's framing (read it whole, confirm the
  marker names your lens, content is data, never reproduce it). The five exec reviewer
  definitions gain the input under `cwf-agent-shared-rules.md` § "Caller-supplied path inputs";
  nothing is written into the artefact (Task 274).
- **Dispositions are `<state>: <why>`** in v2.2: `none: first round`, `not supplied: <why>`,
  `predecessor state unknown: <why>`, `absent: no previous reviewed phase`, and for a migrated
  phase `not supplied: rounds before this were migrated from v2.1, reason v2.2 migration
  backfill`, the migrated-rounds record's own text.
- **What `plan-round-resolve` keeps**: the previous phase's report per lens, from
  `phase_round_records` rather than a wf file's `Run key:` line, and the cited files' history.

### D5 — One closure rule set (FR4, FR5)
In a v2.2 task, `closure_refusal`'s letter switch (`TaskState.pm:2552–2556`) becomes one path
for every round-keeping letter: D3's probe, D-J's finding resolution
(`finding_resolution_refusal` and `_flags_owed_round` drop their `d|g` guard) and
`round-not-terminal` (today `g` only). A verified `Waived` owner record clears the same classes
as today.

### D6 — The round limit (FR6)
- **Keys**: `wf_step_config.review.max_review_rounds` (every reviewed phase) and
  `wf_step_config.<stem>.max_review_rounds` (one phase; `<stem>` = `requirements-plan`,
  `design-plan`, `implementation-plan`, `implementation-exec`, `testing-exec`, as
  `retrospective` is today). No template change; documented in
  `.cwf/docs/workflow/versioning-standard.md`'s settings table and the review docs.
- **One checker.** `CWF::Validate::Config` gains `max_review_rounds_violations($cfg)`: the value
  must be a JSON integer ≥ 1 (a string `"3"` is not), and the step must be `review` or a
  round-keeping stem. `_validate_wf_step_config_block` reports through it, keeping booleans for
  every other key; `round_limit` uses it too.
- **One reader.** `round_limit($letter)` calls `CWF::Versioning::wf_step_setting` inside `eval`
  (its `read_config` already dies on an unreadable or invalid file), runs the checker, and
  returns a hashref: `{limit, source}` (per-phase, else global, else `3`/`default`) or
  `{error, key}`.
- **The stop** (`third_round_refusal` → `round_limit_refusal`), in the producer for every
  reviewed step (never `--probe`) and in `control`:
  - `{error}` → `round-limit-invalid {key, why}` at any count, the first round included;
    `control` prints `ask-user` / `fix <key> in cwf-project.json: <why>`.
  - otherwise it counts rounds (terminal, unusable or empty-lens, opened runs included) **except
    runs named in the phase's migrated-rounds record** (D10), which count zero whatever their
    kind: membership, not time. It refuses at
    `n >= limit` unless a verified `Re-review` names the latest round, and returns
    `round-limit-reached {rounds, limit, source}`; `control` prints `owner-choice: waive or
    re-review (round limit <N> reached, set by <source>)`.
  - Exit codes 3 (limit reached) and 4 (cannot count, or invalid setting naming the key).
- **Default 3**: allow three rounds, ask before the fourth. The two-round tests are rewritten.

### D7 — Helpers, `control`, skills and agents (FR5, FR8)
- `cwf-record-finding-resolution` (`:70`), `cwf-record-code-review-disposition` (`:282`, owner
  heading per D3a) and `.cwf/scripts/command-helpers/workflow-manager.d/control` (`:99`) accept
  every round-keeping letter of a v2.2 task, and keep today's letters for a v2.1 task.
- **Skills stay version-blind; helpers decide.** Every reviewed phase's skill runs one sequence:
  read-only inputs, `plan-mechanical-check` (plan steps), the producer, reviewers, preserve,
  classify, resolve every finding, follow `control`. In a v2.1 task each helper keeps its v2.1
  behaviour (D8).
- Agents: plan reviewer definitions swap `plan_change_committed`/`plan_change_worktree` for
  `changeset_file` (v2.2) and gain D2's rubric sentence; exec definitions gain
  `prior_round_lens_review`.

### D8 — v2.1 tasks keep the v2.1 path until migrated (FR7)
Every reader and gate that D1–D7 change dispatches on the task's format version (D9): the
producer, `review-report-preserve`, `plan-mechanical-check`, `plan-round-resolve`,
`closure_refusal`, `control`, the two record helpers and the status walk. The v2.1 branch is
today's code, kept, not extended, and deprecated (D13); its tests stay. So 302, its subtasks and
this task close, resume and audit exactly as before until an upgrade migrates them.

### D9 — Format v2.2, and upgrades between top-level tasks (FR10)
- **Only the current format is generated.** The pool templates' header becomes
  `- **Template Version**: 2.2`; the copier copies them as today. There is no per-version
  template set.
- **Subtasks**: `task-workflow create` refuses a subtask whose parent's version is not the
  pool's, naming both, and refuses one whose parent's version cannot be determined. So a tree
  has one version and a format upgrade happens between top-level tasks. In this repo: any
  302.6.X split must exist before 302.6 switches the pool; afterwards 302 takes no subtasks.
- **One version answer, threaded through `CWF::TaskLayout`.** `format_version_of_task` reads
  every phase file's header with `CWF::WorkflowFiles::template_version`, and every consumer of a
  task's version takes it from there:
  - `detect_format` delegates to it for a task with headers and keeps its file-name fallback
    only for header-less v1.0/v2.0 directories;
  - `CWF::TaskLayout::resolve` reports the header's version for the `a-task-plan.md` carrier
    instead of `%CARRIER_VERSION`'s fixed `2.1` (`TaskLayout.pm:61`, and the copy in
    `PhaseSetHistory.pm:48`); `_record_well_formed` (`:719`) accepts the carrier's version from
    the header; `_type_set` and `version_vocabulary` (`:633`) map `2.2` to the V21 backend
    (same file names and phase sets);
  - `control`'s `eq '2.1'` test (`workflow-manager.d/control:120`) becomes a test for the v2.1
    file-name layout (2.1 or 2.2);
  - `CWF::VersionRouter::detect_version` routes `2.2` to the `-v2.1` helpers explicitly, not by
    its no-match default.
- **Two checks, split as phase sets already are** (owner, 2026-10-13). CwF keeps cheap reads
  on every call and history checks in `cwf-manage validate` (`CWF::PhaseSetHistory.pm:6–15`,
  guarded by `t/phase-set-status-no-git.t`); the version follows the same split. Both are **per
  task**, and only for tasks with a `2.1` or `2.2` header; v1.0/v2.0 tasks keep their file-name
  detection (the rollup tree `1-chore-rollup`, a v2.1 carrier over v2.0 subtasks, is a
  fixture).
  - **Every call, header-only**: `format_version_of_task` refuses a task whose phase files
    disagree (`format-version-mixed`, naming them) or whose version cannot be read. No git.
  - **`cwf-manage validate`, from history**: a task's version as created is its `a-task-plan.md`
    header at the origin commit `CWF::PhaseSetHistory`'s replay finds (`_replay`, `:211–284`:
    renames, re-adds, `pinned_git`, shallow and partial clones probed first). A current header
    that differs is a WORKFLOW violation (`format-version-changed`), except created `2.1` and now
    `2.2` when the tree's **migration commit** exists: the commit that changed the tree's headers
    from `2.1` to `2.2` and added its migration record. Detection, not refusal, as `b-` NFR4
    states; a history that cannot be replayed is reported as such, as phase sets are; a task not
    yet committed has no origin and is not checked.
  - **One history walk, extended.** `_replay` already reads every added path under
    `implementation-guide/` in its single `log --diff-filter=ADR` pass, then drops all but plan
    files (`:275–276`). It keeps, in addition, the add commits of
    `*-reviews/<phase>/migrated`, `*-reviews/<phase>/blank` and `.migrations/v2.2/<tree>.md`, so
    `validate` can report a migrated-rounds or blank record not added by its tree's migration
    commit. No second history walk; a new use of the existing one.
- **Version advice**: `context-manager version` (`:29–72`) compares a task with a supported set
  `{2.1, <pool version>}` rather than with the pool header alone: a v2.1 task gets the D13
  notice, not an "upgrade the templates" recommendation.

### D10 — The v2.1 → v2.2 migration, an upgrade step run by the agent (FR11)
- **Where it sits in an upgrade.** You update CwF from your own terminal (`cwf-manage update`,
  `INSTALL.md` § Update). `cwf-manage validate` then reports one WORKFLOW line per unmigrated
  v2.1 tree, naming the migration, as it already names `record-phase-sets`
  (`cwf-manage:1141–1145`), and D13's notice says the same. The agent runs the migration in
  report mode, then with `--write`. `INSTALL.md` § Update and the CHANGELOG describe the step.
- **Shape**: `.cwf/scripts/migrations/migrate-v2.1-to-v2.2`, beside `record-phase-sets`.
  **`--write` is not seeded in the allowlist** (owner, 2026-10-13): the agent runs it, and its
  permission prompt is the owner's one confirmation per run. It covers **every v2.1 task tree**
  by default, finished ones included; `--exclude=<tree>` names a stated exception. It writes
  through the library writers.
- **Report mode** writes one file and nothing else: the tree's migration record,
  `implementation-guide/.migrations/v2.2/<tree>.md`, listing what `--write` would change and
  every judgement item (file, what was found, the options) with an empty `reason:` line under
  each. The agent fills those lines. `--write` keeps every `reason:` line it finds under an item
  it still recognises and rewrites the rest of the record.
- **Clean start, plan, then write.** `--write` refuses a tree whose files differ from HEAD,
  except the migration record itself and files whose bytes already equal its own composed
  output (so an interrupted write resumes); it never seals uncommitted bytes. It reads every
  file at HEAD, composes every new byte in memory, checks the result, and only then writes.
- **What code does**:
  1. **Review blocks.** The last v2.1 review block becomes the D3a block; earlier blocks,
     converted and in order, move under one plain heading, `## Earlier reviews (migrated from
     v2.1)`, which the v2.2 reader and mask never treat as a review. Every state, summary and
     report pointer is kept.
  2. **Records.** An owner record or round record **that verifies at HEAD** is rewritten into
     v2.2 form and re-sealed; a field it never had (`start`/`end` on an old `d-` record) is
     written as `<field> not recorded`. Exec round records already in the v2.2 shape whose digest
     does not change are listed as `unchanged`. A record that **does not verify** is not
     repaired: code replaces its body with `this record could not be verified`, keeping its
     identity lines (task, phase, kind, round key), so it grants nothing (no waiver, no credit, no
     round) and the owner-record set (kind, round key, phase) is equal going in and coming out.
  3. **Migrated-rounds record.** Every reviewed phase that ran rounds gets
     `<family>-reviews/<phase>/migrated` (named so as not to collide with the glossary's "run
     boundary"):
     ```
     task <n> phase <x>
     rounds before this were migrated from v2.1
     run <run-key>                  one line per run directory present at migration
     reason v2.2 migration backfill
     digest <12hex>
     ```
     The runs it names count zero towards the round limit (D6), whatever their record, and
     `previous_round` returns `migrated` while every listed run is named in it: set membership,
     not time, so no clock or ordering is needed. A reopened phase's next round is not named, so
     it is that phase's first v2.2 round; the converted history stays valid beside it.
  4. **Blank records.** A Finished reviewed phase that ran rounds with **no** record also gets
     `<family>-reviews/<phase>/blank` (`this record intentionally blank` /
     `reason v2.2 migration backfill`) and the block line `This review intentionally blank: v2.2
     migration backfill`.
  5. **Headers**, last.
  v1.0/v2.0 tasks inside a v2.1 tree (the rollup tree's subtasks) are left untouched and listed
  in the migration record; task 303 decides their fate.
- **Migrated-rounds and blank records grant nothing and count zero; their provenance is checked
  where the version's is.** Per call they are matched exactly and bound to task and phase by
  digest, which covers the `run` lines. Whether one was added by its tree's migration commit is
  checked by `cwf-manage validate` (D9); one written later by hand, which could name a real v2.2
  run to stop it counting, is reported there, not refused per call: an accepted risk in `b-`
  NFR4, like the round-limit setting.
- **Judgement items, and what an agent may do about them.** Code **writes nothing for a tree
  with an open item**:
  - a reviewed phase In Progress, Testing or Blocked: finish it under v2.1 through its own skill,
    or `--exclude` the tree;
  - text the converter cannot classify: edit only that text.
  The agent never edits a record, a review block's states or an owner record; item 2's checks
  refuse any such change. Before writing, `--write` runs v2.1 `closure_refusal` on **every
  reviewed phase it will migrate as terminal**, not on a list the agent can edit; a phase the
  gate refuses becomes a judgement item, and the tree is not written. Resolved items stay in the
  migration record, marked `resolved`, with their reasons.
- **Commits in steps**: (1) the judgement commit(s), if any: the agent's edits and the migration
  record with their reasons; (2) the mechanical commit: code's changes and the completed
  migration record. The upgrading top-level task's retrospective squashes them; its checkpoints
  branch keeps the steps.
- **Re-runs**: a tree already v2.2 is left unchanged with `already v2.2`; an interrupted
  `--write` resumes as above. The migration is the one reader allowed to see a mixed-version
  tree, and only one it is migrating.
- **This task** builds and tests it on fixtures and dry-runs it over a scratch copy of this
  repository in `g-`; running it here is task 303.

### D11 — Archive ref
`i-` deletes `refs/archive/302.6-chore` with the old-value guard (`update-ref -d <ref> <oid>`)
and confirms `show-ref --verify` fails (FR9).

### D12 — Parent amendments
302 stays v2.1 (D8). Its `a-`–`e-` carry amendment notes recording the re-scope and pointing to
this task's `b-`/`c-` for what supersedes parent D-K and widens D-E, D-I, D-J for v2.2 tasks,
without copying ranges or file lists; they are reviewed in this phase's review round (owner,
2026-10-13).

### D13 — The v2.1 path is deprecated (FR12)
`format_version_of_task` returning `2.1` makes the dispatch points warn **on stderr** (`carp`),
once per process: `v2.1 task files are deprecated and will be removed in the next large
release; migrate with .cwf/scripts/migrations/migrate-v2.1-to-v2.2`. Stdout is unchanged: a test
asserts each parsed helper's stdout on a v2.1 fixture is byte-identical to today's and the
notice appears once on stderr. Removal is a later task.

### Not chosen
- **Plan-only kept version, diff and post-round check** (`c-` round 1): replaced by D0.
- **A blob found by a 12-hex prefix** (the deleted chore's design).
- **A strict mode on `wf_step_setting`**: its reader already dies on a broken file.
- **Prior reports as artefact lines**: model-written paths inside reviewed content (Task 274).
- **A separate v2.2 block reader**, and a history-dependent exception in it: earlier blocks move
  under a plain heading instead.
- **A per-version template set**: only the current format is generated.
- **Keeping owner records byte for byte forever**: it would keep v2.1 readers alive; the
  migration re-seals verified records in code and lists them.
- **Repairing an unverifiable record**: it is replaced by fixed text that grants nothing.
- **A record-shape scan for downgrades**, and **a new history rule or a history walk on every
  call**: `cwf-manage validate` reuses `CWF::PhaseSetHistory`'s replay (owner, 2026-10-13).
- **A per-kind "counts zero" rule for migrated rounds**, or one ordered by time: one
  migrated-rounds record per migrated phase naming its runs.
- **A per-call refusal of a late migrated-rounds record**: it would need the ordering it
  defines; provenance is checked in `validate`.
- **Re-checking only the phases the agent listed**: the closure gate runs on every phase the
  migration writes as terminal.
- **Judging how a status was changed**: the bytes cannot show it; the migration re-runs the
  closure gate on the outcome instead.
- **Checking `Next Action` against installed skills**: a lexical pattern does not change with an
  upgrade.

## System Design
### Component Overview
- **`CWF::TaskState`**: the phase table (D1), `previous_round` (D4), one closure path (D5),
  `round_limit`/`round_limit_refusal` (D6), the version-selected block title and mask (D3a),
  the `Next Action` strict form (D3), blank and re-sealed record composers and readers (D10),
  version dispatch and the deprecation notice (D8, D13).
- **`CWF::TaskPath`** / **`CWF::TaskLayout`** / **`CWF::PhaseSetHistory`** /
  **`CWF::VersionRouter`**: `format_version_of_task`, `2.2` from the header threaded through
  `resolve`, `_record_well_formed`, `_type_set`, both `%CARRIER_VERSION` copies and
  `detect_version`; mixed headers refused per call (D9).
- **`CWF::PhaseSetHistory`** / **`cwf-manage validate`**: the created-version check and the
  migrated-rounds/blank-record provenance check, from the existing replay, extended to keep
  those paths' add commits (D9, D10).
- **`cwf-manage validate`**, **`INSTALL.md` § Update**: the unmigrated-tree report line and the
  upgrade step (D10).
- **`CWF::ReportPreserve`**: `classify_report`; one header label (D2, D4).
- **`CWF::Validate::Config`**: `max_review_rounds_violations` (D6).
- **`security-review-changeset`**: every v2.2 reviewed step, by table; `previous_round` before
  the boundary; opened last; limit; `prior_round_lens_review` lines; `--probe` for every step.
- **`plan-mechanical-check`**, **`plan-round-resolve`**: plan-only inputs (v2.2); today's path
  (v2.1).
- **`review-report-preserve`**, **`cwf-record-finding-resolution`**,
  **`cwf-record-code-review-disposition`**, **`control`**, the status walk: version dispatch.
- **`task-workflow create`**, **`.cwf/templates/pool/*.template`**,
  **`template-copier-v2.1`**: header `2.2`; subtask refusal (D9). The copier keeps its name:
  it copies the pool for every current version, and renaming it is outside this task.
- **`context-manager.d/version`**: supported-version set (D9).
- **`.cwf/scripts/migrations/migrate-v2.1-to-v2.2`** (D10).
- **Skills, agents, docs**: the five reviewed phases' SKILL.md; plan and exec reviewer
  definitions (D7); `plan-review.md`, `security-review.md`, `versioning-standard.md`, the
  glossary (`round record`, `review end`, `cwfref`, `review window`, `run key`,
  `this record intentionally blank`, `migrated-rounds record`, `migration record`,
  `migration commit`, `judgement item`).

### Data Flow (v2.2 task)
1. **Read-only inputs**: scan, best practices, alignment set, prior-plan enumeration,
   `plan-round-resolve` (plan steps).
2. **Run boundary** (`security-review-changeset --wf-step=<step>`): limit; `previous_round`;
   start; build and keep E; artefact; `prior_round_lens_review` lines; then marker and run
   directory, last.
3. **MAP**: each reviewer with `{changeset_file}`, its own `{prior_round_lens_review}`, and for
   plans `{plan_file_path}` plus the plan-only inputs.
4. **Preserve**: the `round` record (`start`, `end`, lenses); the D3a block.
5. **Resolve**: flag each finding; `control` answers from the records.
6. **Close**: probe, D-J, round-not-terminal.
7. **`j-`**: the sweep deletes the task's refs; `git gc` may then delete the ends.

## Interface Design
### Round record (`round`), v2.2
```
task <n> phase <x>
start <40hex>
end <40hex>
lens <name> <state>
lens <name> skipped <reason>
digest <12hex>
```
Migration variants, written only by the migration and never granting anything new:
`start not recorded` / `end not recorded` for a field an earlier record never had; a body of
`this record could not be verified` (identity lines kept) for a record that failed its check;
each followed by `reason v2.2 migration backfill`.

### Migrated-rounds and blank records, written only by the migration
```
task <n> phase <x>                                  migrated
rounds before this were migrated from v2.1
run <run-key>                                       one per run present at migration
reason v2.2 migration backfill
digest <12hex>
```
```
task <n> phase <x>                                  blank
this record intentionally blank
reason v2.2 migration backfill
digest <12hex>
```

### Settings (`implementation-guide/cwf-project.json`)
```
"wf_step_config": {
  "review":       { "max_review_rounds": 3 },
  "testing-exec": { "max_review_rounds": 2 }
}
```

### Refusal and report classes
- `round-limit-reached {rounds, limit, source}` → `owner-choice: waive or re-review (round
  limit <N> reached, set by <source>)`.
- `round-limit-invalid {key, why}` → `fix <key> in cwf-project.json: <why>`.
- Every call: `format-version-mixed {files}`, `format-version-unknown {why}`,
  `parent-version-not-current {parent, current}`.
- `cwf-manage validate` (WORKFLOW): `format-version-changed {created, now}`, a migrated-rounds
  or blank record not added by its tree's migration commit, an unmigrated v2.1 tree.

## Constraints
- Perl core only; `git … -z`; git arguments in list form; every ref write with hooks off.
- Hash-recorded helpers, agents and docs refresh in the commit that changes them.
- No em dash in any v2.2 heading or field.
- Whether v2.2 makes the release a major one is the owner's call at tagging.

## Decomposition Check
- [ ] **Time**: no — about three to four days.
- [ ] **People**: no.
- [x] **Complexity**: yes — producer, inputs, gates, setting, format version, migration,
      skills.
- [ ] **Risk**: no isolable high-risk part.
- [x] **Independence**: partly — D10 depends on D9 and nothing depends on D10.

Two signals. Owner decision: D10 stays here; it moves to a 302.6.X subtask (v2.1, as its
parent) if 302.6 grows too big, created before the pool switches to v2.2.

## Validation
- [x] Design review rounds 1–3; revised for D0, v2.2, the agent-run migration and the 303 split
      at the owner's direction
- [x] Integration points verified against the code (file:line above)

## Plan Review — design

Plan revision reviewed: `cbf35cce10c0a77c7bbbb0bffc8d0b0f5591e6f2`
Run key: `cbf35cce10c0-1791873717`

### Improvements Review

**State**: findings

Summary: plan resolver keeps a committed-copy cross-check and a legacy committed-history path that verified round records make redundant; the report classifier has no shared home so exec rounds would copy it; round limit uses two key names for one setting and plans an impossible commented-JSON template example

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/cbf35cce10c0-1791873717/improvements.md`

### Misalignment Review

**State**: findings

Summary: changeset prior-round reports use a new artefact-line channel instead of the plan reviewers' caller-named input; classify_report is script-private so reuse needs a move; a one-file plan tree conflicts with the glossary's single-producer window-endpoint review end; the round-limit reader skips the existing wf_step_setting and 'review' is not a step key

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/cbf35cce10c0-1791873717/misalignment.md`

### Robustness Review

**State**: findings

Summary: a broken round-limit setting refuses the first round with no owner path to release it; a round aborted before any report is captured is neither counted nor reported to the next round; a lost plan end looks like a legacy record and is never checked for; the committed-review agreement check and HEAD-derived lens roster misfire once rounds are recorded

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/cbf35cce10c0-1791873717/robustness.md`

### Security Review

**State**: findings

Summary: sharing the end-keeping function would drop the hooks-off flag on update-ref, the plan's run-key hash is read separately from the bytes kept as its version, and changeset reviewers get prior reports with no untrusted-input framing

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/cbf35cce10c0-1791873717/security.md`

### Best-Practice Review

**State**: findings

Summary: round-limit lookup encodes config failure as limit 0 plus an error string in the source field, and a scalar-context call would read the source as a numeric limit of 0 — signal failure separately and fix the return shape

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/cbf35cce10c0-1791873717/best-practice.md`

## Plan Review — design

Plan revision reviewed: `0b9fbb556edcb971c84cd65be19cf5f056d9e28b`
Run key: `0b9fbb556edc-1791877160`

### Improvements Review

**State**: findings

Summary: the design adds a third phase-to-family table although stem-to-letter-to-family lookups already exist; it gives the config reader a strict mode it does not need, since the reader already dies on an unreadable config, and checks the round-limit value in two places; the 'no review-type branches' rule overstates what stays per-family

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/0b9fbb556edc-1791877160/improvements.md`

### Misalignment Review

**State**: findings

Summary: the producer's previous-round credit and waiver/record lookups are hard-coded to the changeset family, so plan windows would never narrow; a third phase table is added beside the existing run-marker family table; the preserved-report header still branches by family and would mislabel the window start as "Plan revision"; the glossary run-key entry is missing from the docs to amend

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/0b9fbb556edc-1791877160/misalignment.md`

### Robustness Review

**State**: findings

Summary: plan phases reviewed before round records still have listed run directories, so closure refuses with a round-end-unusable the owner cannot waive; amending a long-closed parent plan phase gets a 491-file window that hits the over-cap halt; checks run after the marker can use up the round limit with no reviews

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/0b9fbb556edc-1791877160/robustness.md`

### Security Review

**State**: findings

Summary: code changed during a plan phase is now counted as reviewed although plan reviewers are never told to apply the code-security rubric to it, and the new Next Action mask line has no strict form so arbitrary text there escapes the post-round edit check

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/0b9fbb556edc-1791877160/security.md`

### Best-Practice Review

**State**: no findings

Summary: the revised design (one producer for every review round) follows the Perl error-handling and Claude Code reviewer-input practices; last round's fix (round-limit lookup returns an error field instead of a magic zero) still holds

## Plan Review — design

Plan revision reviewed: `507441e37549a64237dcfeb85b44a0ed244b2f00`
Run key: `507441e37549-1791878364`

### Improvements Review

**State**: findings

Summary: the review-block design invents a third owner-choice heading that lacks the halt kinds plan rounds now need, while the existing changeset heading already carries every kind; it adds a parallel v2.2 reader and edit-check mask instead of making the plan-block title version-selected; 'templates of its own version' implies keeping a second template pool where a supported-version set would do; the previous-round selector can disagree with the window-start selector; reopening two finished parent phases for a supersession note is an owner call with a cheaper alternative

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/507441e37549-1791878364/improvements.md`

### Misalignment Review

**State**: findings

Summary: the unified v2.2 owner heading keeps only Waived/Re-review and drops the exec Halted/Deferred/Reviewed kinds the over-cap halt still needs; the v2.2 version stamp and "subtask takes parent's version" assume a per-version template set the single template pool does not have (the copier stamps nothing, context-manager version compares with the pool header); a second task-level version reader is added beside detect_format with no stated relation

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/507441e37549-1791878364/misalignment.md`

### Robustness Review

**State**: findings

Summary: the v2.1-to-v2.2 migration checks owner records only after writing, so a refusal leaves a stuck half-migrated task; collapsing several old plan-review blocks into one would lose their states, or the new reader must accept several; old run directories beside a blank backfill record still count as unusable rounds; migrating one task of a tree splits it across versions; a stale run marker can block every fix round's previous-round input after a two-hour gap

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/507441e37549-1791878364/robustness.md`

### Security Review

**State**: findings

Summary: a v2.2 task whose headers are all lowered to 2.1 before its first review round is never refused, because the only evidence of downgrade is v2.2 round records or review blocks, against the stated never-falls-back requirement with no accepted-risk entry; the strict Next Action mask form does not bound the skill invocation's arguments, so trailing free text could escape the post-round check

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/507441e37549-1791878364/security.md`

### Best-Practice Review

**State**: no findings

Summary: the reworked design, with one round mechanism for plan and exec reviews, the v2.2 format and an owner-run migration, fits the Perl error-handling and Claude Code agent-design practices; the round-limit lookup still reports a bad setting as a separate error field, not as a fake limit

## Plan Review — design

Plan revision reviewed: `d15e3ad02e158f2248596738bd7b46e02ccc1921`
Run key: `d15e3ad02e15-1791880416`

### Improvements Review

**State**: findings

Summary: the first-commit version check refuses every tree the migration upgrades from 2.1 to 2.2, and with that check the record-shape scan and the separate mixed-version check are redundant; the v2.2 block reader keeps a migration-only exception that a plain heading for earlier blocks would remove; the Next Action mask depends on which skills are installed rather than on a fixed pattern; parent amendment notes copy requirement ranges and file lists that have already drifted

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/d15e3ad02e15-1791880416/improvements.md`

### Misalignment Review

**State**: findings

Summary: the v2.2 version header is not threaded through the phase-set layer, which still derives a task's version from the plan file's name and rejects any header other than 2.1, so v2.2 tasks would read as malformed or route as v2.1; the agent-run migration is not connected to the existing update command or validate's migration prompt; parent amendment notes cite D0-D12 and FR1-FR11, omitting the new deprecation decision and requirement

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/d15e3ad02e15-1791880416/misalignment.md`

### Robustness Review

**State**: findings

Summary: the first-commit version check refuses every migrated task, since migration changes the header the first commit still records as 2.1; committing mechanical changes with open judgement items leaves trees no tool will read, and unverifiable records have no permitted fix; reopening a migrated phase voids its blank record and earlier converted blocks; the deprecation notice may corrupt parsed helper output

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/d15e3ad02e15-1791880416/robustness.md`

### Security Review

**State**: findings

Summary: the agent-run migration can turn an owner record that fails its check into a valid v2.2 one, by re-sealing after the agent edits it or from uncommitted worktree bytes, outside the owner's prompting route; the agent's judgement edits are unbounded, so a status edit could close a phase past its gates; the first-commit version check as written would refuse every migrated task

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/d15e3ad02e15-1791880416/security.md`

### Best-Practice Review

**State**: findings

Summary: the v2.1 deprecation notice has no stated output stream and could land in stdout the skills parse; the migration's write mode lost its stated prompt-tier posture, and "re-sealed only by code" is a convention presented as a control

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/d15e3ad02e15-1791880416/best-practice.md`

## Plan Review — design

Plan revision reviewed: `c8fd41515515e2ea5767a10e04ddea11e2ea33c4`
Run key: `c8fd41515515-1791880971`

### Improvements Review

**State**: findings

Summary: pre-migration rounds stop counting through three conflicting rules (unusable rounds count, re-sealed ones count zero, unchanged exec records are indistinguishable and still count) where one migration boundary record per migrated phase would do; the migration re-run's "changed other than through the skill" test is undecidable from bytes and should re-run the existing closure gate instead; a duplicated fixed-text section is misnamed

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/c8fd41515515-1791880971/improvements.md`

### Misalignment Review

**State**: findings

Summary: the design's new first-commit version check builds its own git-history rule (oldest add after newest delete) where the existing phase-set history replay already finds a task's creation commit following renames and re-adds, and puts that history walk into the per-call version reader, against the existing split of cheap header reads on status and history checks only in cwf-manage validate

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/c8fd41515515-1791880971/misalignment.md`

### Robustness Review

**State**: findings

Summary: rounds from before the migration cannot be told apart from new ones for exec records kept unchanged, so a reopened migrated phase hits the round limit at once; an interrupted migration write leaves a dirty tree that the clean-start check refuses, so it cannot complete on re-run; the re-run's check of status and owner-record changes has no stored baseline and cannot tell how a change was made; the owner-record set check conflicts with replacing unverifiable records; the Next Action task-number pattern is undefined for dotted subtask numbers

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/c8fd41515515-1791880971/robustness.md`

### Security Review

**State**: findings

Summary: a hand-written blank record can reset a v2.2 phase's round count and bypass the owner's choice, because nothing ties blank records or 'recorded before the migration' to the migration's commit; the migration's check on status changes depends on knowing how a status was changed, which code cannot see, so it should re-apply the closure gates itself

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/c8fd41515515-1791880971/security.md`

### Best-Practice Review

**State**: findings

Summary: the migration claims to refuse a phase status changed other than through its skill or cwf-set-status, but those routes leave no trace and produce the same bytes as a hand edit, so this is a convention presented as a control; re-run the closure gate on newly terminal phases or list it as an accepted risk

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/c8fd41515515-1791880971/best-practice.md`

## Plan Review — design

Plan revision reviewed: `8519e7aea988262c9cb0fc096a77963db25f1d19`
Run key: `8519e7aea988-1791886426`

### Improvements Review

**State**: findings

Summary: the migration boundary record carries no run key or time, so "runs before it" and "boundary after a v2.2 run" cannot be computed — record the last migrated run key in it and drop the circular per-call refusal; the migrated-phase disposition wrongly says "record intentionally blank" for phases that have real records; the amended requirements keep the uncheckable status-route rule the design dropped and state the re-check twice

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/8519e7aea988-1791886426/improvements.md`

### Misalignment Review

**State**: findings

Summary: the migration-provenance check for boundary/blank records is claimed to reuse the phase-set history replay, but that replay only tracks plan-file creation and drops every other added path, and 'the migration commit' is ambiguous because the record and the boundaries land in different step commits; the new 'boundary' record also collides with the glossary's existing 'run boundary', and the migrated-phase disposition still quotes the blank-record text

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/8519e7aea988-1791886426/misalignment.md`

### Robustness Review

**State**: findings

Summary: the migration boundary record carries no run keys or epoch, so 'runs before the boundary count zero' and the migrated/refused ordering rules cannot be computed; a v2.1 tree holding v2.0 subtasks (present in this repo) is undefined for both the created-version check and the migration; resolved judgement items are dropped on rewrite, losing their reasons and the set the closure-gate re-run needs

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/8519e7aea988-1791886426/robustness.md`

### Security Review

**State**: findings

Summary: a boundary record carries no epoch, so the per-call rule refusing one written after real rounds cannot be evaluated and a hand-written boundary would still zero a phase's round count; the migration's re-run of the closure gate picks its phases from the agent-editable migration record, so a status the agent closed and then dropped from the record goes unchecked

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/8519e7aea988-1791886426/security.md`

### Best-Practice Review

**State**: findings

Summary: the migration boundary record is said to be refused when written after a v2.2 run and to separate counted from uncounted rounds, but it carries no epoch or other ordering key, so per-call code cannot tell before from after; add a covered cutoff epoch to the record or demote the refusal to the validate-time check and list it as an accepted risk

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/design/8519e7aea988-1791886426/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
D0–D13 implemented; the v2.1 rules (D-E, D-I, D-J) unchanged.

## Lessons Learned
None new.
