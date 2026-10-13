# Shared review rounds for every reviewed phase - Implementation Plan
**Task**: 302.6 (feature)

## Task Reference
- **Tracker ID**: internal-302.6
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: feature/302.6-shared-review-rounds-for-every-reviewed-phase
- **Template Version**: 2.1
- **Review Anchor**: 6fd2eaa3c5a4af57c69727fab16c8d6ceaeb7263
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Build `c-` D0–D13: format v2.2, in which every reviewed phase (`b-`, `c-`, `d-`, `f-`, `g-`)
keeps rounds through one producer, one record, one block format and one gate set, with a
configurable round limit; the v2.1 path kept and deprecated; the v2.1 → v2.2 migration built
and dry-run (running it here is task 303).

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

Each step below lands green: its tests first, then the code, then `prove -rQ t/` and
`cwf-manage validate` clean, with every hash-recorded file it touches refreshed in the same
commit (`.cwf/docs/conventions/hash-updates.md` § How: `sha256sum`, edit the entry, validate).
The steps are ordered so that no step depends on a later one, and the pool header switches to
`2.2` last (Step 11), once every reader accepts it.

**This task stays v2.1 (D8).** Its own `f-`/`g-` rounds run the producer this task is
changing, through the v2.1 branch. Every v2.1 test stays unchanged (except the empty-stderr
assertions Step 11 widens to the D13 notice) and must pass at each step;
`prove -rQ t/` runs before each review round so a round never reviews a broken producer.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/WorkflowFiles.pm` — one format-to-layout-version map,
  `layout_version_of($format)`, beside `template_version` (`:588`): `2.2 → 2.1`, `2.1 → 2.1`,
  `2.0 → 2.0`, `1.0 → 1.0`, undef for anything else. The one statement that v2.2 keeps the
  v2.1 file layout; every site below asks it rather than special-casing `2.2`. Beside it, one
  exported `pool_version()`, reading the pool's `a-task-plan.md.template` header through **one
  templates locator** moved here from `WorkflowFiles::V21`'s `$TEMPLATES_DIR` (`V21.pm:52–68`,
  resolved from `__FILE__` and deliberately not caller-settable; V21 now reads it), replacing
  the private read in `context-manager.d/version:29–36`; it **croaks**,
  naming the template path, when the header cannot be read. Every "pool's version" below uses
  it; callers check an undefined task `format` (its `format_error`) before comparing, and
  older/newer comparisons use `CWF::Common::version_cmp`, never string `cmp`. `TaskPath` and
  `WorkflowFiles` already import each other with empty lists and call fully qualified
  (`WorkflowFiles.pm:23`, `TaskPath.pm:21`, `:1102`); the new calls follow that pattern.
- `.cwf/lib/CWF/TaskPath.pm` — `detect_format` (`:1092`) is changed **in place** and stays the
  one reader of a task's format version (`c-` D9's `format_version_of_task` is this function;
  no second reader). It reads `template_version` over **the phase files only**
  (`[a-j]-*.md`); other `.md` files in a task directory (`recommendations.md`,
  `audit-appendix.md` and the like in tasks 146, 151, 248, 251, 282) are ignored. Given a wf
  file path it works on that file's directory. No header in any phase file keeps file-name
  detection, but **only on positive evidence**: v2.1 names read as `2.1`, v2.0 names as `2.0`,
  and only `plan.md` as `1.0`; today's fall-through `else { 1.0 }` (`:1108–1116`) goes, so an
  absent directory or one with no phase file is `format-version-unknown`, never "1.0, keeps no
  rounds". Some phase files with a header and some without is mixed; `2.2` is only ever read
  from a header. A refusal is a **typed exception** beside `CWF::TaskPath::Unreadable`
  (`:589`, `is_unreadable` `:514`), carrying its class with an `is_…` test:
  `format-version-mixed` (naming the header-less files and the header line to add),
  `format-version-unknown`, and `format-version-mismatch` when `layout_version_of($header)`
  differs from a file-name layout version that **positive evidence** gives (a 2.1 header on a
  task with no `e-`/`f-` file is not a mismatch). That last check
  replaces today's header-versus-file-name **warning** (`:1106–1131`) with a refusal, so a task
  whose headers were all lowered to `2.0` or `1.0` is refused per call rather than read as
  keeping no rounds (this repository has no such task: tasks 27–29 carry v2.1 names and `2.1`
  headers; Step 1's sweep confirms the rest). `_task_record` (`:685`) traps it as it traps
  `Unreadable` and records `format => undef` plus `format_error => <class>`; callers test by
  type or by that field, never by message text. So the sibling/descendant listings (`:1265`,
  `:1291`, `:1332`) still list every other task. Its documented return set gains `2.2`.
- `.cwf/lib/CWF/TaskLayout.pm` — both `%CARRIER_VERSION` maps (`TaskLayout.pm:61`,
  `PhaseSetHistory.pm:48`) stay as they are: they are the **layout version**, read by
  `resolve` (`:251`), the carrier sort (`:439`, by those values) and `version_vocabulary`, and
  v2.2 does not change the layout. `_record_well_formed` (`:719`) compares
  `layout_version_of($rec->{template_version})` with `$CARRIER_VERSION{$carrier}`. The
  module's existing statement of how `detect_format` differs from `resolve` (`:30–38`) is
  amended to the format-version / layout-version terms; no second comment. This refines `c-`
  D9's "threaded through `resolve`": the layout readers cannot observe the header (rounds 1–6,
  improvements and misalignment).
- `.cwf/lib/CWF/PhaseSetHistory.pm` — `_replay` keeps the add commits of
  `*-reviews/<phase>/migrated`, `*-reviews/<phase>/blank` and `.migrations/v2.2/<tree>.md`;
  `check`/`violations` gain the `format-version-changed` and migrated/blank provenance
  comparisons, so both inherit its "history could not be replayed" path (D9, Step 8).
- `.cwf/lib/CWF/Validate/Workflow.pm` — the unmigrated-tree count beside `unrecorded_count`.
- `.cwf/lib/CWF/VersionRouter.pm` — `detect_version` (`:22`) routes by
  `layout_version_of($format)`, so `2.2` reaches the `-v2.1` helpers explicitly.
- `.cwf/lib/CWF/TaskState.pm`:
  - `%ROUND_LETTER` (`:1028`) stays **one version-independent letter↔phase table**, its plan
    entry widened to all of `%PLAN_SHAPED` (D1). Which letters keep rounds is folded **into the
    lookups themselves**: `round_family($letter, $path)` and
    `round_letter($family, $phase, $path)` take the wf file or task directory, read the format
    version through `detect_format` (so they can never be handed `resolve`'s layout version),
    and return undef where that version keeps no rounds for the letter. Their whole domain:
    `2.1` → `d`, `f`, `g`; `2.2` → `b`–`d`, `f`, `g`; `1.0`/`2.0` → none; anything else, a
    refused read or a missing path included, **throws**: they rethrow `detect_format`'s typed
    refusal unchanged, and throw the same type (`format-version-unknown`) for a readable
    version outside the table, so every caller gets the class through the `is_…` test, never
    by message text. The membership
    table is private to them; `round_phase` stays a pure lookup used after a gate. So every
    existing "no round letter → refuse or skip" site, library or helper
    (`code_review_disposition_set` `:3700`, `compose_round` `:1163`, `resolutions_run_rel` /
    `resolutions_read` `:1337`/`:1388`, `round_record_of_wf` `:1576`, `phase_review_audit`
    `:2848`, the `round_letter` default `:2184`, and the helper sites in Step 2), keeps v2.1
    behaviour with no second check, and a new caller cannot get a family for a letter its
    version does not round-keep;
  - `round_limit($letter)` (D6), reading config through `CWF::WorkflowFiles::load_config` and
    passing that `$cfg` to `wf_step_setting`, with `config_file_present` telling an unparseable
    config from an unconfigured one, as `_configured_cutover` (`:205–214`) does; so a project
    with no `cwf-project.json`, or none with a `versioning` block, gets the default 3, as
    validate accepts it. The `max_review_rounds` validity predicate (JSON integer ≥ 1; step
    `review` or a round-keeping stem, derived from the round tables) is defined and **exported
    here**, beside `round_limit`, and imported by `Validate::Config`, as
    `PLANNING_GUARD_VALUES` is (`PlanningGuard.pm:33–38`, `Config.pm:21`);
  - **one counter**: `third_round_refusal` (`:3021`) keeps its four-argument signature
    (`$task_dir, $family, $letter, $file_path`) and chooses limit, source and class from the
    format version itself: v2.2 → `round_limit($letter)`, `REFUSAL_ROUND_LIMIT_REACHED`, runs
    named in the migrated-rounds record excluded; v2.1 → `2`, `REFUSAL_THIRD_ROUND_NEEDS_OWNER`;
    a refused version throws its typed refusal. Its callers (`control:102`,
    `plan-mechanical-check:141`, `security-review-changeset:440`) are unchanged but for the
    producer's hard-coded `'g'` (Step 5); no wrapper and no caller-side branch.
    `REFUSAL_ROUND_LIMIT_REACHED` /
    `REFUSAL_ROUND_LIMIT_INVALID` sit beside `REFUSAL_THIRD_ROUND_NEEDS_OWNER` (`:155`), with
    their remedies in `closure_refusal_explain`; `owner_question` (`:3005`) words its count
    failure by version;
  - `%ROUND_TREES` (`:1133`) is selected by version: a v2.2 plan record takes the
    `start`/`end` spec with `$REV_RE`, as changeset records do, and the grammar gains the
    migration's `<field> not recorded` form, so writer and parser keep one grammar and
    `not recorded` never reaches git; run keys in `migrated` records by `$RUN_KEY_RE`; git
    only through list-form `capture_git` (as `:719`, `:851`, `:3475`);
  - `previous_round($task_dir, $family, $phase)` (D4) is **the one selector** of the previous
    round, built on `phase_round_records` and `latest_end` (`:1718`; its tip chain and the
    earlier-letter mark, e.g. `g-` credited from `f-`'s end, unchanged), with its `unusable`
    reasons mapped onto `@DECLINE_REASONS`. For a v2.2 task the producer's
    `resolve_anchor_end` (`:1374`) calls it, so step 0's credit and the
    `prior_round_lens_review` dispositions come from the same call; v2.1 keeps today's path;
  - version-selected block title and lens level in `plan_review_header_get` (`:948`),
    `_plan_review_spans` (`:5153`), `_collect_review_states` (`:5185`) and
    `review_record_masked` (`:1928`); the strict `**Next Action**:` mask form (D3, D3a);
  - one v2.2 path in `closure_refusal` (`:2551–2561`): `_post_round_refusal` (`:2674`) for every
    round-keeping letter, `finding_resolution_refusal` (`:2766`) and `_flags_owed_round`
    (`:2813`) without the `d|g` guard, `round-not-terminal` for every letter (D5);
  - the v2.2 owner heading `## Review: Owner Choice (…)` in `code_review_disposition_set`
    (`:3550`) / `_get` (`:3776`) / `_clear` (`:3814`) (D3a);
  - migration record composers and readers: re-sealed round/owner records, `could not be
    verified`, `migrated`, `blank`, and the D3a block composer (D10). The forms the migration
    uses take an **explicit target-version argument** and work as pure functions over bytes,
    so they compose and check v2.2 forms on a tree whose headers still read `2.1`; the
    path-reading dispatch above is for gates only, and the migration is the one caller of the
    explicit form;
  - version dispatch and the D13 notice (D8, D13): one `carp` per process, only when the task's
    format version is older than `pool_version()` (`version_cmp`), so it first fires at
    Step 11. Dispatch points: the
    producer, `review-report-preserve`, `plan-mechanical-check`, `plan-round-resolve`,
    `closure_refusal`, `control`, the two record helpers and the status walk. **Fail closed**:
    when `detect_format` refuses, every gate and record-writing dispatch point
    (`closure_refusal`, `control`, the two record helpers, the producer,
    `review-report-preserve`, `plan-mechanical-check`) refuses with that class; none falls
    through to "no round letter, no gate". The status walk lists such a task with its
    `format_error` and carries on; it never aborts the walk.
- `.cwf/scripts/command-helpers/status-aggregator-v2.1` — the status walk: reads each task's
  version from its task record; a refused version gives the fixed-token `why` (as
  `audit-failed` does today) without a round lookup; the `round_family` call (`:367`) moves
  inside the `eval` guarding `phase_review_audit` (`:369`) and takes the task's path.
- `.cwf/scripts/command-helpers/context-manager.d/hierarchy` — `:83` prints the task's
  `format_error` when `format` is undefined, never a bare `v`.
- `.cwf/lib/CWF/ReportPreserve.pm` — `classify_report` moved in from `plan-round-resolve`
  (`:577`) with `unknown_predecessor` (`:565`), taking named arguments
  (`task_dir`, `family`, `phase`, `key`, `lens`, `states`, `scope`) and refusing unknown keys:
  the caller supplies the lens states (`plan-round-resolve` from the wf block for v2.1, the
  producer from the verified record's `lens` lines for v2.2) and the wording scope, so no
  v2.1 reader lives in the shared module. `compose_header` (`:348`) label `Window start` for
  v2.2 runs (D2, D4).
- `.cwf/lib/CWF/Validate/Config.pm` — `_validate_wf_step_config_block` (`:184`) imports
  `TaskState`'s `max_review_rounds` predicate and reports through the existing
  `_violation($file, …)` form, so validate and the gate share one rule (D6).
- `.cwf/lib/CWF/WorkflowFiles/V21.pm` — reads the moved templates locator instead of its own
  `$TEMPLATES_DIR`.
- `.cwf/scripts/command-helpers/security-review-changeset` — letter/family lookups at
  `resolve_anchor_end` (`:1374`), `round_records` (`:1424`), `tracked_reports` (`:1480`),
  `waiver_records` (`:1526`), `backlog_flagged_uids` (`:1672`); every v2.2 reviewed step
  admitted, `--probe` included (`:362`); round limit; `previous_round` credit; one
  `prior_round_lens_review[<lens>]` line per lens; marker and run directory opened last (D2).
- `.cwf/scripts/command-helpers/plan-mechanical-check` — v2.2: scan only (no run boundary,
  `rev`, `masked`, stop).
- `.cwf/scripts/command-helpers/plan-round-resolve` — v2.2: previous phase's report per lens
  from `phase_round_records`, cited files' history; v2.1 path unchanged.
- `.cwf/scripts/command-helpers/review-report-preserve` — v2.2: `round` record with
  `start`/`end` for both families; D3a block.
- `.cwf/scripts/command-helpers/cwf-record-finding-resolution` (`:70`),
  `cwf-record-code-review-disposition` (`:282`),
  `.cwf/scripts/command-helpers/workflow-manager.d/control` (`:99`) — every round-keeping
  letter in a v2.2 task; today's letters in a v2.1 task (D7, D8). `control:120` is untouched:
  `resolve` still returns the `2.1` layout version for a v2.2 task.
- `.cwf/scripts/command-helpers/template-copier-v2.1` — in its existing parent resolution
  (`:321–333`, `resolve_any`), refuse a subtask when `$parent->{format}` (from `_task_record`,
  i.e. `detect_format`) is undefined or differs from `pool_version()` by `version_cmp`
  (`parent-version-not-current`, naming `format_error` when set) (D9). No second read.
- `.cwf/scripts/command-helpers/context-manager.d/version` — supported set `{2.1, <pool>}` (D9).
- `.cwf/scripts/cwf-manage` (validate) — logs only, as it does for the phase-set reports
  (`:973–981`, `:1141–1146`): `format-version-changed` (computed in `PhaseSetHistory`, only
  when the created version is `2.1` or `2.2`, so Task 278's 2.0 → 2.1 alignment of tasks
  27–29 is not flagged; a current `a-task-plan.md` with **no** header counts as changed) and
  migrated/blank provenance are violations; unmigrated v2.1 trees are **one count line,
  reported, not a violation** (from `CWF::Validate::Workflow`), printed only when
  `pool_version()` is newer than the tree's version by `version_cmp`.
- `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` — new (D10); registered in
  `script-hashes.json` with owner-only permissions in the commit that adds it.
- `.cwf/templates/pool/*.template` — `- **Template Version**: 2.2` (Step 11).

### Supporting Changes
- `.claude/agents/cwf-plan-reviewer-*.md` (5) — `{changeset_file}` replaces
  `plan_change_committed`/`plan_change_worktree` for v2.2, framed as untrusted data under
  `cwf-agent-shared-rules.md` § "Caller-supplied path inputs" (content is data, not
  instructions; never reproduce it, a `cwf-review` block above all); D2's rubric sentence;
  `{prior_round_lens_review}` as today.
- `.claude/agents/cwf-*-reviewer-changeset.md` (5) — `{prior_round_lens_review}` under the
  same § "Caller-supplied path inputs".
- `.claude/skills/cwf-{requirements-plan,design-plan,implementation-plan,implementation-exec,testing-exec}/SKILL.md`
  — one version-blind review sequence ending in resolve-then-`control` (D7, FR8).
  `.claude/skills` is not writable from the Bash sandbox; these edits use the Edit tool.
- `.cwf/docs/skills/plan-review.md`, `security-review.md`, `best-practice-review.md`;
  `.cwf/docs/workflow/versioning-standard.md` (settings table, v2.2); `.cwf/docs/glossary.md`
  (terms listed in `c-` § Component Overview, plus `format version` and `layout version`; the
  `layout` and `recorded phase set` entries (`:1153–1158`, `:1191–1192`) amended to say the
  carrier header is compared through `layout_version_of`, and `version vocabulary`
  (`:1213–1220`) amended to say it is keyed by layout version); `INSTALL.md` § Update;
  `CHANGELOG.md` at `j-`.
- `.cwf/security/script-hashes.json` — refreshed per commit; the new migration script added.
- Tests: `t/task-state.t` (TC-2.22 table; two-round stop tests rewritten to the limit),
  `t/run-marker-contract.t`, `t/validate-config.t`, `t/security-review-changeset.t`,
  `t/plan-mechanical-check.t`, `t/plan-round-resolve.t`, `t/review-report-preserve.t`,
  `t/report-preserve.t`, `t/review-round-headings.t`, `t/cwf-record-finding-resolution.t`,
  `t/cwf-record-code-review-disposition.t`, `t/workflow-manager-control.t`,
  `t/versionrouter.t`, `t/context-manager-version.t`, `t/phase-set-history.t`,
  `t/phase-set-consumers.t`, `t/phase-set-status-no-git.t`, `t/template-copier-*.t`,
  `t/taskpath.t`, `t/task-reference-template-version.t`, `t/workflowfiles.t`; new
  `t/round-limit.t`, `t/v22-rounds.t` (per-family round cases),
  `t/migrate-v21-to-v22.t`. Fixtures: a v2.2 task tree; the rollup tree (`1-chore-rollup`,
  v2.1 over v2.0); a mixed-header tree. `CWFTest::Fixtures::create_task_dir` keeps writing
  header-less v2.1-named files (the file-name rule above covers them).
- **Existing stderr assertions** on v2.1 fixtures are changed at Step 11, when the notice
  starts to fire: empty-stderr ones (e.g. `t/cwf-record-finding-resolution.t:98`) allow
  exactly the notice line, and merged-output ones (`2>&1`: `t/broken-tree-entry-points.t`,
  `t/report-preserve.t`, `t/subtask-gate.t`, `t/pretooluse-changeset-review-capture.t`, and
  any others the audit finds) expect it once.

## Implementation Steps
### Step 1: Format version (D9)
- [ ] Tests, each in the file that already tests the function:
      - `t/workflowfiles.t`: `layout_version_of` for each version and undef for an unknown one;
        `pool_version()` reads the pool header through the shared templates locator, and
        croaks naming the template path when the header is unreadable; `WorkflowFiles::V21`
        still finds its templates.
      - `t/taskpath.t` and `t/task-reference-template-version.t` S7 (which changes from the
        mismatch warning to the refusal): `detect_format` on 2.1, 2.2, mixed (refused, naming
        the header-less files and the header line to add), partial headers (mixed), unreadable;
        a wf file path is read from its directory; an absent directory, and an existing
        directory with no phase file, are `format-version-unknown`, never `1.0`; only
        `plan.md` reads `1.0`; a 2.1 task holding a header-less `notes.md` reads as `2.1`, and
        one holding a `notes.md` with a different header still reads from its phase files; a
        2.1-headed task without `e-`/`f-` files is not a mismatch; a v2.1-named task with
        every header at `2.0` (and one at `1.0`) is `format-version-mismatch`; no header
        anywhere → file-name detection, `2.1` for v2.1 names; v1.0/v2.0 and the rollup fixture
        unchanged; `template_version` on a `2.2` header; the typed refusal and its `is_…`
        test; a mixed task's record has `format => undef`,
        `format_error => 'format-version-mixed'`, and an unreadable one is told apart from it;
        `find_siblings` and `find_descendants` over a root holding one mixed tree still list
        every task; a `2.2` fixture is not a mismatch.
      - `t/phase-set-history.t` / `t/phase-set-consumers.t`: `_record_well_formed` accepts
        `a-task-plan.md` at 2.1 and 2.2, refuses it at 2.0, refuses `a-plan.md` at 2.1 or 2.2;
        `resolve`'s `version` unchanged for a 2.2 task.
      - `t/versionrouter.t`: `detect_version` on a v2.2 fixture task routes to `-v2.1`.
      - `t/context-manager-version.t`: `{2.1, pool_version()}` treated as supported;
        `context-manager hierarchy` on a mixed task prints its `format_error`.
      - The status-walk test: a whole-tree walk over a root holding one mixed task lists it
        with its `format_error` and carries on.
- [ ] `layout_version_of`, `pool_version` and the moved templates locator in
      `CWF::WorkflowFiles` (V21 reads it); `detect_format` changed in place with its typed
      refusal in `CWF::TaskPath`; `_task_record` traps it into `format_error`.
- [ ] `_record_well_formed`; `detect_version`;
      `.cwf/scripts/command-helpers/context-manager.d/version` reads `pool_version()`.
- [ ] `.cwf/scripts/command-helpers/context-manager.d/hierarchy:83`.
- [ ] Run `detect_format` over every task in this repository before the step's commit; every
      one must read `2.1` or its v1.0/v2.0 file-name version, with no mismatch and no unknown.
      Anything else is fixed in the rule, never by editing a task, and reported to the owner.

### Step 2: Phase table and round limit (D1, D6)
- [ ] Tests first: `t/run-marker-contract.t` asserts `%RUN_MARKER` phase sets (which already
      hold `requirements` and `design`, `Common.pm:806`) equal the `%ROUND_LETTER` key sets;
      TC-2.22 updated (with fixture paths, or a private pure accessor for the table);
      `round_family`/`round_letter` for each letter on 1.0, 2.0, 2.1 and 2.2 fixtures, and
      throwing on a `2.3` header, a mixed task and a missing path, the class reaching a
      dispatch point through the `is_…` test and not by text; on a v2.1 task:
      a `b-`/`c-` round writes no round record and no `masked`, and
      `cwf-record-finding-resolution --phase=b`, `cwf-record-code-review-disposition` on a
      `b-`/`c-` file and `compose_round` with letter `b`/`c` are refused, and
      `round_record_of_wf` on a `b-` file is still `run-key-absent`; each existing helper
      (producer, `review-report-preserve`, `plan-mechanical-check`, `control`, the two record
      helpers, the status walk) run on a v2.1 fixture gives today's output;
      `t/round-limit.t` covers unset (4th asks, 3rd does not), global 2, per-phase override,
      `"3"`, `0`, unknown stem, unparseable config (each `round-limit-invalid` naming the key,
      first round included, and each also a `validate` violation through the same predicate),
      no `cwf-project.json` and a config with no `versioning` block (both default 3, both
      clean in validate), migrated runs counting zero, one owner `Re-review` opening exactly
      one round, a v2.1 task still stopping at two through the same counter, and each class's
      `closure_refusal_explain` text; a task whose version is refused (mixed headers, or a
      `2.3` header) makes `closure_refusal`, `review-report-preserve` and
      `plan-mechanical-check` refuse with the version class, never close or write.
- [ ] Widen `%ROUND_LETTER`; give `round_family`/`round_letter` the path argument and the
      private membership table; in this same step, pass the path at every existing call site,
      library and helper (`review-report-preserve:416`, `plan-mechanical-check:240`,
      `control:102`, `cwf-record-finding-resolution:95`,
      `cwf-record-code-review-disposition:281`, `status-aggregator-v2.1:367`, the producer's
      `:361`/`:1389`/`:1440`/`:1556`, and the `TaskState` internals), so the step lands green
      with v2.1 behaviour unchanged. `%ROUND_TREES` selected by version.
- [ ] The `max_review_rounds` predicate in `TaskState`, imported by
      `_validate_wf_step_config_block`, which reports through `_violation` and keeps booleans
      for every other key.
- [ ] `round_limit` (config through `load_config` / `config_file_present`, the shared
      predicate, hashref `{limit, source}` or `{error, key}`); `third_round_refusal` choosing
      limit and class by format version (exit 3 / 4); the two refusal constants and their
      explain entries.

### Step 3: Block format and mask (D3, D3a)
- [ ] Tests: v2.2 `## Review: <round phase>` block read for every letter, lens level 3; duplicate
      block refused; `## Earlier reviews (migrated from v2.1)` never read or masked as a review;
      strict `**Next Action**:` (`/cwf-x`, `/cwf-x 302.6`) masked, trailing text not; owner
      heading `## Review: Owner Choice (…)` written and read for every letter; v2.1 tests
      unchanged.
- [ ] Title and lens level selected by format version in the four readers; the mask's
      `Next Action` form; the v2.2 owner heading in the disposition set/get/clear.

### Step 4: Previous round (D4)
- [ ] Tests: `previous_round` returns `{key, record}`, `none`, `migrated`, `unusable` (no
      verifying record; end missing per `git cat-file -e`; an `end` failing `$REV_RE`, `-` first
      included, refused by the record grammar; `end not recorded`); a run key with `/` or `..` in a `migrated`
      record makes it `unusable` and emits no path; never reads the marker; a `g-` first round
      is credited from `f-`'s end through `latest_end`'s earlier-letter mark, and each
      `unusable` reason is one of `@DECLINE_REASONS`.
      `classify_report`: `plan-round-resolve`'s v2.1 output byte-identical before and after the
      move; given the states from a v2.2 record's `lens` lines, it classifies for both
      families; an unknown named argument is refused.
- [ ] `previous_round` in `CWF::TaskState`, built on `phase_round_records` and `latest_end`;
      `classify_report` and `unknown_predecessor` moved
      to `CWF::ReportPreserve` with named arguments (states and scope from the caller);
      `plan-round-resolve` imports them.

### Step 5: Producer and the v2.2 round record (D2, D3, D4)
- [ ] Tests in `t/v22-rounds.t`, per family (one plan phase, one exec phase) on a v2.2 fixture,
      driving the producer then `review-report-preserve`: round 1 leaves a verifying record with
      `start`/`end`; a record copied to another phase fails; round 2 is credited from round 1's
      end, with round 1's reports in the `prior_round_lens_review` lines; a failing read-only
      input opens no run and no marker; an aborted round counts and makes the next
      `not supplied: <why>`; uncommitted plan and exec ends retrievable by the next round;
      `--probe` admitted for every step; no v2.2 disposition contains an em dash.
- [ ] Producer: replace the five hard-coded letter/family sites with lookups; admit every step
      for `--wf-step` and `--probe` in a v2.2 task; order `third_round_refusal` (the counter) →
      `previous_round` → start → build and keep E → artefact → `prior_round_lens_review` lines →
      marker and run directory last.
- [ ] `review-report-preserve`: v2.2 `round` record with `start`/`end` for plan rounds; writes
      the D3a block. `compose_header` label `Window start` for v2.2.

### Step 6: Plan-only inputs (D2, D4)
- [ ] `plan-mechanical-check`: v2.2 runs the scan only. Test: no marker written, no `rev`.
- [ ] `plan-round-resolve`: v2.2 gives the previous phase's report per lens from
      `phase_round_records` and the cited files' history through `derive_source_history` and
      its `source_path_refusal` (`:845–860`), unchanged; `plan_change_*`, `derive_committed`,
      `derive_worktree` and the `--no-index` path stay v2.1-only. Test (v2.2): a cited `../`
      path and a cited symlink escaping the repository are both refused.

### Step 7: Closure, helpers, control (D5, D7, D8)
- [ ] Tests per family (FR4, FR5, FR8): an edit after the round refuses and a further round
      clears it; the skill's closing edits do not refuse; an unresolved finding refuses,
      all-backlogged closes, raised refuses until the owner answers, waiver clears;
      `control` gives `ask-user` with the owner choice for an unresolved finding in each of the
      five phases; the limit message names N and its source; a v2.1 task's `control` output is
      byte-identical to today's; for a mixed-header task `control` asks the owner (never
      `continue`) and both record helpers refuse.
- [ ] `closure_refusal` v2.2 path; `cwf-record-finding-resolution`,
      `cwf-record-code-review-disposition` and `control` accept every round-keeping letter in
      v2.2 and keep `d|g` (`d|f|g` for the disposition) in v2.1; `control`'s `owner_question`
      callback stays `third_round_refusal`, which chooses the limit itself.
- [ ] Tests (security, v2.2 `b-` and `c-`): for each gate and record-writing dispatch point
      (`closure_refusal`, `control`, both record helpers, the producer,
      `review-report-preserve`), the round gate engages; none treats `b`/`c` as keeping no
      rounds.
- [ ] FR7 replay (AC2): 302.2–302.5's preserved rounds and phases read and close as before; a
      v2.1 `b-` with a review block and no round record closes as today.

### Step 8: Subtask version and validate (D9)
- [ ] Tests: subtask under a parent of another version refused naming both; parent version
      unreadable refused; a committed task whose headers were lowered is
      `format-version-changed`; 2.1 → 2.2 with a migration commit is clean; a Task 278-shaped
      fixture (created 2.0, header raised to 2.1) is clean; deleting every header from a
      committed v2.2 task is `format-version-changed`; a hand-added
      `migrated` or `blank` record is reported; unmigrated v2.1 trees give one count line,
      exit status unchanged, and none while the pool is 2.1; a history that cannot be replayed
      is reported as such; `t/phase-set-status-no-git.t` still passes.
- [ ] The `template-copier-v2.1` parent refusal; `_replay` extension and the two comparisons in
      `PhaseSetHistory::check`/`violations`; the unmigrated count in `CWF::Validate::Workflow`;
      the `cwf-manage` log lines.
      Before this step's commit, run the new check over this repository and resolve or report
      anything it flags.

### Step 9: Migration (D10)
- [ ] `t/migrate-v21-to-v22.t` on fixtures (`--base-dir`): report mode writes only the
      migration record with empty `reason:` lines; `--write` refuses a dirty tree, an
      uncommitted judgement edit included, resumes an interrupted write, and leaves a refused
      tree byte-identical; blocks converted with states, summaries and pointers kept, earlier
      blocks under the plain heading; verifying records re-sealed and listed with old and new
      digests; an unverifiable record becomes `this record could not be verified` with its
      identity kept; the owner-record set is equal before and after; `migrated` naming every
      run present; `blank` for a Finished phase with rounds and no record; none for Skipped,
      Cancelled or not-started; a phase In Progress is a judgement item and nothing is written;
      v2.1 `closure_refusal` runs on every phase written terminal; resolved items keep their
      reasons; v1.0/v2.0 subtasks untouched and listed; headers written last; an interruption
      after k of n record re-seals, after k of n block conversions, and after k of n header
      writes (a tree `detect_format` refuses as mixed) each completes on re-run, byte-identical
      to an uninterrupted run, with no record ending as `this record could not be verified`
      and no report of `already v2.2`; on each such half-written tree `closure_refusal` and
      `control` refuse and never close; on a tree whose headers all still read `2.1`, the
      composed `b-`/`c-` `migrated` record and D3a block are v2.2-form and verify under the
      v2.2 reader (explicit target version) before any header is written; a 2.1 task with
      header-less phase files is listed as a judgement item, not a failure;
      `already v2.2` only when every phase header reads `2.2`, on a second run; a migrated tree reads under v2.2 and a not-started phase's first round
      is `none: first round`; `--exclude` refuses a malformed tree name; the shipped allowlist
      seed never admits `--write`; a symlinked wf file, a symlinked `*-reviews` directory, a
      symlinked run directory and a symlinked record each leave the tree refused and
      byte-identical, with nothing written at the symlink's target; a symlinked `.migrations`
      or `v2.2` directory refuses the run with nothing written, in report mode and in
      `--write`.
- [ ] Write the script beside `record-phase-sets` (left untouched), following its scaffolding:
      `enumerate_tasks`, `find_base_dir`, `resolve_task_root`, `CWF::DirWalk::in_dir`,
      `--base-dir`, the `EX_OK`/`EX_USAGE`/`EX_WRITE`/`EX_UNREADABLE` classes. `--exclude` only,
      validated inline with `CWF::TaskPath::parse_dirname`/`validate`. Every file `--write`
      creates or rewrites is `lstat`-checked after the walk (a regular file, or absent for a
      create), and every write enters its full directory path, run directory included,
      through `in_dir`, which refuses a symlink at any level; `.migrations/v2.2` is created
      through `in_dir`'s `create` option. It reads headers directly with `template_version`
      (not through `detect_format`) and accepts `{2.1, 2.2}` within a tree it is
      migrating: the one reader allowed a mixed tree (D10). Every run, a resumed one
      included, composes from the files **at HEAD** (the clean-start tree), never from the
      working tree, so a partly written tree recomposes byte-identically and a record already
      re-sealed is not re-verified under the v2.1 reader. Writes through the library
      writers. Register it in `script-hashes.json`
      (owner-only permissions) in the same commit.
- [ ] Document the two-commit split (judgement, then mechanical) in `INSTALL.md` § Update. The
      dirty-tree refusal is what enforces it; no test makes the commits itself.

### Step 10: Agents, skills, docs (D2, D7)
- [ ] Plan reviewer definitions: `{changeset_file}` for v2.2 with the untrusted-data framing,
      and D2's rubric sentence; exec reviewer definitions: `{prior_round_lens_review}`. Hashes
      refreshed.
- [ ] The five reviewed phases' SKILL.md: one sequence (read-only inputs,
      `plan-mechanical-check` for plan steps, producer, MAP, preserve, classify, resolve every
      finding, follow `control`). Test (FR8): each carries the resolution step and the `control`
      follow-up, and each plan reviewer definition carries the `{changeset_file}` framing.
- [ ] `plan-review.md` (§ 0e marked v2.1), `security-review.md`, `best-practice-review.md`,
      `versioning-standard.md`, glossary, `INSTALL.md` § Update.

### Step 11: Switch the pool to v2.2 (D9, D13)
- [ ] Any 302.6.X subtask is created before this step; after it, 302 takes no subtasks.
- [ ] Pool headers to `2.2`; template-copier tests updated to expect `2.2`; a new top-level
      task fixture is v2.2 and its plan and exec files carry the same block format; a new
      subtask of it is v2.2; a subtask under a v2.1 parent is refused.
- [ ] The D13 notice now fires. Tests: on a v2.1 fixture each dispatch point's stdout is
      byte-identical to today's and the notice appears once on stderr; the empty-stderr and
      merged-output (`2>&1`) assertions are audited and changed to expect exactly that line.

### Step 12: Validation
- [ ] `prove -rQ t/` passes; `cwf-manage validate` clean.
- [ ] Each AC1–AC4 case named in `e-` maps to a passing test.
- [ ] Dry run over a scratch copy of this repository is `g-`'s (FR11, AC3).

## Code Changes
Before (`TaskState.pm:1028`):
```perl
my %ROUND_LETTER = (
    changeset => { 'implementation-exec' => 'f', 'testing-exec' => 'g' },
    plan      => { $PLAN_SHAPED{d} => 'd' },
);
```
After (one letter↔phase table; which letters keep rounds is folded into the lookups):
```perl
my %ROUND_LETTER = (
    changeset => { 'implementation-exec' => 'f', 'testing-exec' => 'g' },
    plan      => { reverse %PLAN_SHAPED },
);
my %KEEPS_ROUNDS = (              # private to round_family / round_letter
    '1.0' => {}, '2.0' => {},
    '2.1' => { map { $_ => 1 } qw(d f g) },
    '2.2' => { map { $_ => 1 } qw(b c d f g) },
);
# round_family($letter, $path): version from detect_format($path) (rethrows its
# typed refusal); throws format-version-unknown unless exists $KEEPS_ROUNDS{$version};
# undef unless $KEEPS_ROUNDS{$version}{$letter}; else the family as today.
```
Before (`TaskState.pm:2552`): `$phase_letter eq 'd' ? _plan_round_refusal(…) : $phase_letter
=~ /\A[fg]\z/ ? _post_round_refusal(…) : ()`. After, for a v2.2 task:
`defined round_family($phase_letter, $file_path) ? _post_round_refusal(…) : ()`, then D-J for
the same letters; the v2.1 branch is today's code.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

Decomposition (Step 7 of the skill): unchanged from `b-`/`c-`, two signals (complexity,
partial independence). Steps 1–8 carry the shared mechanics and Step 9 the migration; if
`f-` runs long, Step 9 moves to a 302.6.X subtask created before Step 11 (owner decision,
`c-` § Decomposition Check).

## Plan Review — implementation

Plan revision reviewed: `09c64b5747e9f02e5c19e29dfb97fc94f60590e5`
Run key: `09c64b5747e9-1791893003`

### Improvements Review

**State**: findings

Summary: the generalised round counter makes each caller pass the version's limit and refusal class, reintroducing the per-caller version pairing just removed from the round-letter lookups — let it select both from the task's format version and keep today's four-argument signature, which removes the wrapper and the caller-side branches; format-version tests go into a new file although the existing detect_format, WorkflowFiles and version-router tests must change anyway

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/implementation/09c64b5747e9-1791893003/improvements.md`

### Misalignment Review

**State**: findings

Summary: the round-limit gate reads config through Versioning::read_config, which dies on a missing config or missing versioning.major_minor that validate accepts, so the gate refuses every round where validate is clean; the shared max_review_rounds predicate sits in the validator and is imported by the runtime, inverting the PlanningGuard precedent and needing TaskState's private round-keeping set; pool_version adds a second library-relative templates locator beside WorkflowFiles::V21's

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/implementation/09c64b5747e9-1791893003/misalignment.md`

### Robustness Review

**State**: findings

Summary: version detection defaults to v1.0 when it finds no recognisable phase file, so a wrong or missing task directory silently gets no round gate and a v2.1 task without testing/exec files is refused as a header mismatch; the migration composes v2.2 records through writers that pick their version from the on-disk tree, which still reads 2.1 until headers are written last, so it would refuse or mis-compose the requirements and design phase records

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/implementation/09c64b5747e9-1791893003/robustness.md`

### Security Review

**State**: no findings

Summary: the earlier gap where lowering version headers switched off round gates is closed by a per-call mismatch refusal; the new round lookups, gates and migration writes all fail closed, and the remaining header and record tampering is the owner's stated detect-only risk

### Best-Practice Review

**State**: findings

Summary: the round-family lookups are specified to croak with the version class, which in Perl is a string, while six fail-closed dispatch points must refuse with that class — so they would parse it from message text; rethrow detect_format's typed refusal object instead and test that callers get the class by type (Perl exception-object practice)

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/implementation/09c64b5747e9-1791893003/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Seven review rounds; the owner waived round 7.

## Lessons Learned
Plan rounds past four found refinements the f- reviews would catch against code.

## Plan Review — Owner Choice (Waived)

**State**: waived

owner waived after 7 rounds; round-7 fixes applied, security clean; remaining refinements are checked by f- exec reviews against code

```text
round 09c64b5747e9-1791893003 digest-of-round f87d5e624a67
superseded re-review
superseded re-review
superseded re-review
superseded re-review
superseded re-review
digest 900810029675
```
