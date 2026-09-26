# status drops missing phase files, reports 100% - Implementation Plan
**Task**: 285 (bugfix)

## Task Reference
- **Tracker ID**: internal-285
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/285-status-drops-missing-phase-files-reports-100
- **Template Version**: 2.1
- **Review Anchor**: 71216a3a22eee09a1a8492db4cad44350bc08a2d
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement `c-design-plan.md` D1–D8 and D2a: a phase set recorded at creation and backfilled
into every existing task; `resolve()` preferring a well-formed record; missing phases
counted as 0% and listed in the per-phase view.

Round 2: rewritten for the owner's scope widening (b- § Goal). The round-1 plan's
`compare()` exemption and its deviation note are superseded by c- D3 (the carve-out
lives in `resolve()`, for unrecorded tasks only).

Binding constraints restated from b-/c- (not re-derived here):
- A missing entry is **never opened** — no `status_get`, no
  `code_review_disposition_get`, no read in the unknown-status loop (FR4, c- D5).
- FR2's rows **win**: zeros are appended only after `state_done`'s early returns.
- The record is applied **only in `TaskLayout::resolve`**; no consumer reads it.
- The reader **never throws**, opens **no-follow**, and returns `malformed` —
  never `recorded` — for anything it could not read.
- The review window's too-new guard **does not follow the record** (c- D2a).
- The backfill **never overwrites** a record, **runs no git**, is **report-only by
  default**, **ships** as `.cwf/scripts/migrations/record-phase-sets`, and holds **no
  enumeration, parser, predicate or writer of its own** (c- D7).
- `record_candidate` **never throws**; validate passes it the `compare` result it
  already holds and counts **before** its off-set early return (c- D8).
- An **unexplained** candidate is written only when named in `--include` (c- D-C).
- The FR15 line is the **owner's wording, verbatim** (b- FR15).

Round 3: the backfill ships instead of being deleted, and validate reports
recordable tasks. Steps 11–12 are rewritten; Steps 3, 4, 6 and 10 gain the shared
pieces.
- **No warning this task adds** starts with `Warning: Unknown status`.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/WorkflowFiles.pm` — `task_reference_locate` (moved from TaskState),
  `our $PHASE_SET_KEY_RE` / `$PHASE_SET_LOOSE_RE` / `$TEMPLATE_VERSION_RE`,
  `recorded_phase_set` on `CWF::Common::read_regular` (c- D1).
- `.cwf/lib/CWF/TaskLayout.pm` — `resolve`: plan-file pick by entry, record
  validation, D3 discriminator and carve-out, malformed `carp`; `_carp_once` and
  header comments (c- D2, D3).
- `.cwf/lib/CWF/SubtaskGate.pm` — `%skip` removed; POD carve-out section and the
  lines 63–66 note corrected (c- D3).
- `.cwf/lib/CWF/TaskState.pm` — call the moved locator; `zeroes`; `state_done`
  (c- D1, D4).
- `.cwf/scripts/command-helpers/status-aggregator-v2.1` — `list_v21`,
  `get_workflow_status`, `calculate_progress($dir, $num)`, `build_tree` call site,
  both renderers (c- D5, D6).
- `.cwf/scripts/command-helpers/security-review-changeset` —
  `later_or_current_wf_files` only (c- D2a).
- `.cwf/scripts/command-helpers/template-copier-v2.1` — `phaseSet` variable (c- D1).
- `.cwf/templates/pool/a-task-plan.md.template` — `- **Phase Set**: {{phaseSet}}`
  after `**Template Version**` (not hash-recorded; checked).
- `.cwf/lib/CWF/Validate/Workflow.pm` — `record_candidate` in `_collect_off_set`,
  `unrecorded_count()` (c- D8).
- `.cwf/scripts/cwf-manage` — the FR15 line after the off-set lines (c- D8).
- `.cwf/scripts/migrations/record-phase-sets` — **new**, recorded `0500` like its
  sibling (c- D7).

### Supporting Changes
- `.cwf/security/script-hashes.json` — refresh the nine recorded paths among the
  above (WorkflowFiles, TaskLayout, SubtaskGate, TaskState, Validate/Workflow,
  status-aggregator-v2.1, security-review-changeset, template-copier-v2.1,
  cwf-manage) plus the two docs below; **add** the migration with `permissions`
  `0500`. The pool template and `docs/conventions/design-alignment.md` are not
  recorded (checked).
- `docs/conventions/design-alignment.md` §1 — a "Migration" row,
  `.cwf/scripts/migrations/<name>`, exempt from §2's `cwf-` prefix.
- `.cwf/docs/glossary.md` — `## phase set`, `## layout`, `## off-set` updated; new
  `## recorded phase set` and `## missing phase` (b- FR14).
- `.cwf/docs/abstractions/central-template-pool.md` — "What it is" / "Where it
  realised": selection is the default and what creation records; why the record is
  not a second encoding; § "Where it leaks": refusal leak closed for recorded tasks,
  and the "missing a phase file for the rest of its life" bullet corrected.
- `t/lib/CWFTest/Fixtures.pm` — `add_phase_set_record($dir, $version, @names)`:
  writes `- **Template Version**: $version` (through `_task_reference_set`) and the
  `Phase Set` line through the public `CWF::TaskState::phase_set_record_set` — the
  bytes the migration writes. (`create_task_dir` writes
  no Template Version, so without it every recorded fixture would be malformed.)
  The version argument makes the version-disagreement case one call; other
  malformed cases write the file directly. Four test files need it
  (`tasklayout.t`, `task-state.t`, `status-missing-phase.t`, `subtask-gate.t`), so
  it is shared rather than copied.
- `t/fence-converged-sites.t` — call the locator at its new home.
- `t/tasklayout.t`, `t/task-state.t`, `t/subtask-gate.t`,
  `t/security-review-changeset.t` — extended (e- names the cases).
- `t/status-missing-phase.t` — **new**; imports `run_cmd` / `create_task_dir` from
  `CWFTest::Fixtures`.
- `t/template-copier-symlink-refusal.t` — extended (Step 9).
- `t/record-phase-sets.t` — **new**, beside `t/migrate-v21-file-order.t` (Step 11).
- `t/validate-workflow.t` — the `unrecorded_count()` cases (Step 10).
- `t/cwf-manage-section-refs-guard.t`'s temp-repo `cwf-manage validate` harness —
  one subtest asserting the verbatim FR15 line and the unchanged exit (Step 10);
  the sibling off-set and CONFIG lines have no such test today, so this one is the
  first at that layer.
- Every existing task's plan file under `implementation-guide/` — one `Phase Set`
  line each, from the migration's first run (Step 12).
- `BACKLOG.md` — retire the two source entries at retrospective.

### Deliberately not changed
- `t/statusaggregator.t` and `.cwf/lib/CWF/StatusAggregator/Core.pm` — Core has no
  production caller and keeps the pre-fix answer; its removal is D-B below.
- `cwf-checkpoint-commit`, `status-aggregator-v2.0`.

## Implementation Steps
### Step 1: Baseline
- [ ] `prove -r t/` on the baseline; record the pass count in `f-`.
- [ ] Re-run `task-285/census.pl` (extended to print every task's `state_done`)
      into `census-before.txt`.

### Step 2: Red tests first
- [ ] Write e-'s red-first cases and run them before any source change; record each
      failure in `f-`. Expected red on baseline:
      - FR1: every present phase Finished + one absent → 25 (baseline 100).
      - FR3: `--workflow` lists the absent phase `Missing` (baseline omits it).
      - FR4: a symlinked phase is listed `Missing` / `not-a-regular-file` (baseline
        omits it); "target text never appears" passes on baseline — a guard.
      - FR7: a v2.1 directory with `f-` absent resolves v2.1 and names `f-` missing
        (baseline v2.0).
      - FR10 (if b- D2 accepted): one unparseable status → 25 (baseline 100).
      - FR11: a recorded `bugfix` set **including** `b-`, with `b-` deleted → 25 and
        blocks (baseline: the carve-out skips it — reads 100, passes the gate). The
        companion "recorded set omitting `b-`, all Finished → 100, `b-` not listed"
        already passes on baseline (the carve-out gives the same answer) — a guard.
      - D2a: a record narrowed after step X plus an anchor touching a later wf file
        → `anchor-too-new`. The baseline ignores records, so this passes there; it
        is red only against Step 4 alone, which is why Steps 4 and 8 land together.

### Step 3: `CWF::WorkflowFiles` (c- D1)
- [ ] Move `_task_reference_locate` verbatim to `task_reference_locate` (in
      `@EXPORT_OK`), importing `fence_map`, `section_bounds`, `headings` from
      `CWF::MarkdownParser`. TaskState's five call sites call it; the private name
      is deleted, not aliased. `t/fence-converged-sites.t` follows.
- [ ] `our $PHASE_SET_KEY_RE = qr/^- \*\*Phase Set\*\*:\s*([a-j]-[a-z-]+\.md(?:,\s*[a-j]-[a-z-]+\.md)*)\s*\z/aa`
      and `our $PHASE_SET_LOOSE_RE = qr/^- \*\*Phase Set\*\*:/aai` — the ASCII flags
      `$TASK_REFERENCE_RE` carries (Task 275.3). The split is `/,\s*/a`.
- [ ] `our $TEMPLATE_VERSION_RE`: the pattern `template_version` holds today, named
      once; `template_version` and the new reader both use it.
- [ ] The reader has a fourth state, `no-section` (read, but no `## Task Reference`),
      which `resolve` treats as `absent` (c- D1).
- [ ] `recorded_phase_set($path)`: bytes through `CWF::Common::read_regular($path,
      max => 1_048_576)` — `O_NOFOLLOW|O_NONBLOCK`, `-f` on the open handle, fstat
      length (a FIFO cannot hang it); `absent` → `absent`, `unreadable`/`oversize` →
      `malformed`. Decode inside `eval` (failure → `malformed`), split into lines,
      `task_reference_locate` with the loose regex: `cut` → `malformed`, an
      out-of-section hit is ignored (as `baseline_get` and `template_version` do);
      in-section strict match → `recorded`; no in-section loose hit → `absent`; a
      loose hit failing the strict shape, or more than one in-section line →
      `malformed`. `template_version` taken from the same lines with
      `$TEMPLATE_VERSION_RE`. Never dies.

### Step 4: `CWF::TaskLayout` (c- D2, D3) — lands with Step 8
Step 4 makes `files` follow a record; Step 8 keeps the too-new guard from following
it. They are one change, so the guard is never fail-open and the D2a test never red
between them.
- [ ] `resolve`: after the type, pick the plan file by `lstat` entry
      (`a-task-plan.md` wins if it has any entry). If `recorded_phase_set` says
      `recorded`, validate with a private `_record_well_formed($type, $carrier,
      $record)` against `V21`/`V20::phase_set($type)` for the carrying file's
      version: non-empty, each name in the set, unique, in set order, includes the
      carrying file, header version equal. Valid → return the record as `files`.
      Otherwise (`malformed`, or invalid) `_carp_once` the D2 text with the
      `parse_dirname` number when there is one, then fall through.
- [ ] `record_candidate($task_dir, $type, base => $b, cmp => $cmp)` (c- D7): the
      whole body inside `eval`, any failure → `skip`/`undeterminable`.
      - `base //= CWF::TaskPath::find_base_dir()`; the symlink walk is
        **unconditional**: `lstat` on the base itself and every component from it
        down to the task directory → `skip`/`task-dir-symlink`.
      - `$cmp //= compare($task_dir, $type)`; `$type //= $cmp->{layout}{type}`; an
        undetermined layout → `skip`/`undeterminable`.
      - Reader state: `recorded` **and** `_record_well_formed` holds → `recorded`;
        `recorded` but rejected, or `malformed` → `malformed`; `no-section` →
        `skip`/`no-task-reference`; unreadable/non-regular → `skip`/`plan-not-regular`.
      - `absent`: `names = $cmp->{present}`; `_record_well_formed` fails →
        `skip`/`not-well-formed`, else `candidate`; `lacks` against the full type
        set for the version (no carve-out).
- [ ] Fallthrough: discriminator `-f f-implementation-exec.md || -f
      a-task-plan.md`; for v2.1 `bugfix`/`chore`/`hotfix`, drop
      `b-requirements-plan.md` from `files` when `lstat` finds no entry. Carry the
      SubtaskGate comment's reasoning (narrowness; lstat, not `-e`; a dangling
      symlink disqualifies).
- [ ] Comments: `_carp_once` rule amended; the `detect_format` header note (both
      now accept a second v2.1 name, not the same one); the "Same detection
      `TaskState::phase_set` carried" line; the phase-set-contract pointer notes the
      record precedes the per-type set.
- [ ] `t/subtask-gate.t` TC-11b: its premise ("stripped of its v2.1 marker blocks as
      v2.0") is what D3 changes. Its gate half is rewritten here: a child holding
      only `a-task-plan.md` resolves v2.1 and blocks on the v2.1 set minus the
      carved-out `b-`. Its `state_done` assertion moves to Step 6, so the suite is
      not red in between.

### Step 5: `CWF::SubtaskGate`
- [ ] Delete `%skip` and both `next if $skip{…}` guards.
- [ ] POD: the carve-out section states the rule is in `TaskLayout::resolve`, for
      unrecorded tasks only; lines 63–66 corrected (absent files now count).
- [ ] TC-26/27/27b pass **unmodified** — the proof the unrecorded verdicts did not
      move.

### Step 6: `CWF::TaskState` (c- D1 writer, D4)
- [ ] `phase_set_record_set($plan_path, \@names)` beside `reviewers_launched_set`:
      join with `', '`, assert the joined value matches `$PHASE_SET_KEY_RE`'s value
      shape, then `_task_reference_set($plan_path, 'Phase Set', $PHASE_SET_KEY_RE,
      $PHASE_SET_LOOSE_RE, $value)`. Returns its 1/0; dies on invalid names or a
      cut-short section.
- [ ] `_get_all_statuses`: `$unparsed++` where it drops `Unknown`; return
      `zeroes => scalar(@{ $cmp->{missing} }) + $unparsed` (`0` on both early-return
      shapes).
- [ ] `state_done`: after `return undef unless @percentages;` add
      `push @percentages, (0) x $agg->{zeroes};` with its why-comment. Nothing above
      it moves.
- [ ] `t/subtask-gate.t`, same commit:
      - TC-11 (line 208) asserts 100 for a chore child holding only `a-` and `f-` —
        the defect. It becomes 25, asserting score and gate agree (25, blocked);
        comment at 196–197 corrected.
      - TC-10's comment at 180–181 corrected for FR10.
      - TC-11b's `state_done`: 25.
      - Each is listed in `f-` with its reason — a changed expectation, not a number
        edited to go green.

### Step 7: `status-aggregator-v2.1` (c- D5, D6)
- [ ] `list_v21`: walk `$cmp->{layout}{files}`; present name → today's entry;
      missing name → entry with `missing => $reason`. No sort.
- [ ] `calculate_progress($dir, $num)`; `build_tree` passes `$num`. Unknown-status
      loop: `next if $file->{missing};` first. Collect `<name> (<reason>)` for
      missing and `<name> (no parseable status)` for present `Unknown` (same loop, no
      extra read). Print once, keyed `"\0zeroed\0$dir"`, when `defined $progress`,
      one or more present, list non-empty:
      `Warning: task $num: phase file(s) counted as 0%: …\n`.
- [ ] `get_workflow_status`: a missing entry → `{ name, path, status => 'Missing',
      percent => 0, code_review => undef, missing => $reason }`, `next` before any
      read; present entries `missing => undef`.
- [ ] Renderers: JSON adds `missing`; text suffix `(0%, <reason>)`.

### Step 8: `security-review-changeset` (c- D2a) — same change as Step 4
- [ ] `later_or_current_wf_files`: return `()` unless `$name` is in
      `phase_names_union()` (today's "not in the set" answer, kept explicit); else
      its letter, and `map { "$dir/$_" } grep { substr($_, 0, 1) ge $letter }
      @{ CWF::TaskLayout::phase_names_union() }`. Comment: why not the resolved set
      (a record can narrow it; extra names only widen the guard, the fail-wide
      direction). `earlier_wf_files` unchanged.

### Step 9: Creation (c- D1 writer)
- [ ] `template-copier-v2.1`: `compute_variables` takes the template list;
      `$vars{phaseSet} = join ', ', map { $_->{wf_file} } @$templates`. `main` passes
      `\@templates`.
- [ ] Pool `a-task-plan.md.template`: the line after `**Template Version**`.
- [ ] Extend `t/template-copier-symlink-refusal.t` (it already has `make_repo`,
      `create_task` and `plant_entry`, and TC-1 refuses `c-` for a `feature` task):
      TC-1 asserts the `Phase Set` line omits `c-design-plan.md` and equals the
      directory's phase files; a new subtest loops the supported types, asserting
      the record equals the directory's phase files and `resolve` returns it. Header
      comment: the file now covers what creation records, too.

### Step 10: Validate's FR15 line (c- D8)
- [ ] `validate`'s one call site (`Workflow.pm:64`) passes `$ig_dir` as the new third
      argument.
- [ ] `Validate::Workflow::_collect_off_set($task_path, $task_dir, $ig_dir)`: after
      `compare`, **before** the `return unless … @{ $cmp->{off_set} }` line, call
      `record_candidate($task_path, undef, cmp => $cmp, base => $ig_dir)` and
      increment `$UNRECORDED` on `candidate`. Reset in `validate` beside `@OFF_SET`;
      `sub unrecorded_count { return $UNRECORDED }`, in `@EXPORT_OK`.
- [ ] `cwf-manage`, after the off-set loop:
      `log_msg("validate: WORKFLOW - $n task(s) have no recorded phase set (reported, not a violation); run .cwf/scripts/migrations/record-phase-sets if you wish to backfill each task's recorded phase set")`
      when `$n > 0`. Not a violation; exit code untouched.
- [ ] `t/validate-workflow.t` (`unrecorded_count()`): 2 unrecorded + 1 recorded →
      `2`; all recorded → `0`; only an unrecorded task with a symlinked plan file →
      `0`; only an unrecorded task reached through a symlinked task directory → `0`;
      a tree with **no off-set files** and unrecorded tasks → counted (the
      early-return trap); an unparseable directory name and an unreadable plan file
      → validate completes.
- [ ] `cwf-manage` level (the section-refs-guard harness): the line printed verbatim
      with `2`, `validate: OK`, exit status as before; none when all recorded.
- [ ] Limit, carried from c- D8: the count is top-level only; Step 12 therefore
      checks subtasks through the migration's report, not through validate.

### Step 10b: Docs, hashes, validation
- [ ] Glossary and `central-template-pool.md` per Supporting Changes;
      `design-alignment.md` Migration row.
- [ ] `hash-updates.md` § "Pre-refresh verification": `git log --oneline
      <last-hash-set-commit>..HEAD -- <path>` for each recorded path; results in `f-`.
- [ ] `sha256sum` each; edit `.cwf/security/script-hashes.json`; restore each edited
      hashed script's working mode to its recorded ceiling.
- [ ] `cwf-manage validate` clean; `prove -r t/` green.

### Step 11: The migration (c- D7) — after Steps 3–10 are green
- [ ] `.cwf/scripts/migrations/record-phase-sets` (`#!/usr/bin/env perl`, `use utf8;`,
      core only). `Getopt::Long` exactly as `cwf-record-code-review-disposition`:
      `Configure('no_ignore_case', 'no_auto_abbrev')`, and `--help`/`--usage` from
      POD via `pod2usage`, so the disk-writing `--write` answers to no abbreviation.
      Options: `--write`, `--include=<num>[,<num>…]` (each checked with
      `CWF::TaskPath::validate`, as the sibling migration does),
      `--base-dir=<dir>`.
- [ ] Base resolved **once**: `$base = $opt{'base-dir'} // find_base_dir()`, passed to
      both `enumerate_tasks` and every `record_candidate`, so the default run walks
      symlinks exactly as a test run does.
- [ ] Body, and nothing else: `enumerate_tasks($base)` → per task
      `record_candidate($dir, $type, base => $base)` → collect by state → report →
      under `--write`, for each explained candidate and each unexplained one named in
      `--include`, **inside `CWF::DirWalk::in_dir($anchor, $rel, sub { … })`**:
      `phase_set_record_set($plan_name, $names)` relative to the walked cwd, then
      `record_candidate('.', $type, …)` must say `recorded` with the same names, else
      exit non-zero naming the task. The anchor is the git root with `$rel`
      `implementation-guide/<task path>` on a default run, and `--base-dir` itself on
      a test run — so the write is made in a directory reached through real
      directories only, closing the check-then-write-by-path gap `in_dir` exists for
      (`record_candidate`'s `lstat` walk stays as the classifier for the report and
      for validate). A walk refusal is reported as `task-dir-symlink` and skipped. A
      die from the writer is caught, reported with the task number, exit non-zero.
- [ ] Report lines carry only the task number, a state/reason token and phase-set
      names: unexplained candidates first (with what each lacks), then explained,
      then skipped (reason), malformed (count and task numbers), recorded (count).
      Report-only runs end with `run: .cwf/scripts/migrations/record-phase-sets --write`
      (plus `--include=…` guidance when unexplained candidates exist).
- [ ] `t/record-phase-sets.t` (`--base-dir` on temp trees): report-only leaves every
      file byte-identical and prints the command; `--write` records explained
      candidates and leaves unexplained ones unless included; an existing record,
      well-formed or malformed, stays byte-identical; skipped and reported: symlinked
      plan file, symlinked task directory, **real subtask under a symlinked parent**,
      plan file with no Task Reference, undeterminable directory; an unwritable task
      directory exits non-zero naming the task, other tasks' files intact, and a
      re-run finishes the job; a second `--write` writes nothing; a crafted task
      directory name reaches no output line; a v2.1 task with `f-` deleted is listed
      first as unexplained, lacking `f-implementation-exec.md`, is not written by a
      plain `--write`, and with `--include=<num>` records the v2.1 set minus `f-`
      (FR7 applies through `resolve`); an abbreviated `--wr` is rejected and nothing
      is written; a default run (no `--base-dir`, cwd/git root at a temp tree) with a
      real subtask under a symlinked parent skips it; a symlinked base skips all.
- [ ] Hash entry added (`permissions` `0500`); working mode set to `0500`.

### Step 12: This repository's first run
- [ ] Report-only run; save to scratch.
- [ ] Scratch `task-285/crosscheck.pl` (c- D7): baselines via `baseline_get`,
      `git cat-file -e`, `capture_git` `ls-tree -z --name-only`; diff against the
      report. **Stop and ask the owner** on any disagreement beyond Task 260, and on
      any unexplained candidate (none expected: every difference in the census is
      Task 260's `b-`).
- [ ] `--write`; a second `--write` writes nothing; `cwf-manage validate` shows no
      FR15 line; `prove -r t/`.
- [ ] Commit the migration's plan-file edits in the f- checkpoint, with the code.
- [ ] Census after → `census-after.txt`; diff; every change explained (FR10 only
      expected).

## Code Changes
Before/after for the one expression with precedence consequences:

Before:
```perl
    return undef unless @percentages;

    # MIN bottleneck formula
```
After:
```perl
    return undef unless @percentages;

    # A phase the set expects but the directory does not hold, or holds with no
    # parseable status, is not started — not absent from the calculation. Added
    # AFTER the rows above, which is what makes them win (Task 285).
    push @percentages, (0) x $agg->{zeroes};

    # MIN bottleneck formula
```
The rest are described in Steps 3–11; no further illustration adds information.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ concerns? Borderline (record, resolve, count, backfill).
- [ ] **Risk**: isolation needed? No — the backfill is dry-run first and cross-checked.
- [ ] **Independence**: separable? No — Step 11 needs Steps 3–4; the census needs 11.

1 signal; no subtasks.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Decisions for the owner
- **D-B — `CWF::StatusAggregator::Core`** (carried from round 1). No production
  caller; duplicates the score and per-phase view and keeps the pre-fix answer.
  **Recommendation:** a BACKLOG entry to delete it with `t/statusaggregator.t`.
- b- D1–D4 and c- D-C / D-D remain open; this plan implements their
  recommendations.
- **Deviation from c- D7, recorded here:** the migration's write goes through
  `CWF::DirWalk::in_dir` (review finding), not only `record_candidate`'s `lstat`
  classification — c- said the write was safe because the check preceded it; the
  review showed a check followed by a write by path is the gap `in_dir` closes.

## Plan Review — implementation

Plan revision reviewed: `ad713705512edf869f039faf648acef0c35e346b`
Run key: `ad713705512e-1790421209`

### Security Review

**State**: findings

Summary: the backfill migration's symlink walk runs only when a base directory is passed, but a default run passes none, so a real subtask under a symlinked parent task still gets its plan file written outside the project; the tests all pass a base and miss it

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/plan-reviews/implementation/ad713705512e-1790421209/security.md`

### Best-Practice Review

**State**: findings

Summary: the shipped record-phase-sets migration lists only its three options, leaving implicit the sibling's no_auto_abbrev/no_ignore_case Getopt configuration and POD-driven --help, so the destructive --write flag could accept abbreviations

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/plan-reviews/implementation/ad713705512e-1790421209/best-practice.md`

### Improvements Review

**State**: findings

Summary: the plan still lists the validate module as deliberately unchanged while modifying it, and its goal names one fewer design decision than it implements; the validate-count test is left to be found at exec time, and the file that search finds tests only the library count, not the printed line or the unchanged exit status

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/plan-reviews/implementation/ad713705512e-1790421209/improvements.md`

### Robustness Review

**State**: findings

Summary: the backfill's post-write check would accept a phase-set record the resolver rejects, so it cannot catch a writer/reader disagreement; validate's recordable-task count passes no task type and no enumeration base, so it can read zero silently or count a task reached through a symlinked directory; one migration test expects a write that the explained/unexplained rule forbids

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/plan-reviews/implementation/ad713705512e-1790421209/robustness.md`

### Misalignment Review

**State**: findings

Summary: the migration's symlink check re-implements the existing lstat directory-walk primitive and then writes the plan file by path, the check-then-write gap that primitive exists to close; validate's recordable-task count sees only top-level tasks while the migration covers subtasks; minor: task-number validator not reused, stale not-changed entry

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/plan-reviews/implementation/ad713705512e-1790421209/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1-12 executed; deviations in f-implementation-exec.md (baseline run contaminated; red-first taken via stash; --include accepts task directory names).

## Lessons Learned
Stop points in the plan (Step 12) worked as intended. See j-retrospective.md.
