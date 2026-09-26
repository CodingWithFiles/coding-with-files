# status drops missing phase files, reports 100% - Testing Plan
**Task**: 285 (bugfix)

## Task Reference
- **Tracker ID**: internal-285
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/285-status-drops-missing-phase-files-reports-100
- **Template Version**: 2.1
- **Review Anchor**: d792e34adf31a0fb1a9412dc1f6e09a068036409

## Goal
Prove that a missing phase can no longer leave a task at 100%, that each task is
judged against the phase set it was created with (recorded at creation or
backfilled), that a bad record can neither widen, empty nor silently replace a set,
and that nothing correct today moved — with the red tests shown red on the baseline
first (b- AC1, d- Step 2).

Round 2: rewritten for the owner's scope widening. Round-1 cases TC-1 to TC-18 are
kept where they still apply (TC-11 now tests the unrecorded default in `resolve`);
TC-19 onwards are new.

Round 3: the backfill ships as the `record-phase-sets` migration (TC-29, automated)
and validate reports recordable tasks (TC-30); TC-27 is this repository's first
run, and TC-28 checks the migration is installed rather than deleted.

## Test Strategy
### Test Levels
- **Unit** — `t/tasklayout.t` (`resolve`, `compare`, the record rule, the
  carve-out), `t/task-state.t` (`state_done`, `state_achievable`), a new
  `recorded_phase_set` block (in `t/tasklayout.t`, beside its only caller).
- **Integration** — new `t/status-missing-phase.t` (`status-aggregator-v2.1` as a
  process, both formats, stdout and stderr); `t/security-review-changeset.t` (the
  too-new guard); `t/template-copier-symlink-refusal.t` (creation writes the record);
  new `t/record-phase-sets.t` (the migration as a process); `t/validate-workflow.t`
  and a `cwf-manage validate` run (FR15).
- **Regression** — `t/subtask-gate.t`, `t/fence-converged-sites.t` (the moved
  locator), full `prove -r t/`, `cwf-manage validate`.
- **Acceptance** — this repository's first migration run with its report, the git
  cross-check, the before/after census of every task, a manual `workflow-manager
  status` on a scratch copy of a task with `j-` deleted, and the migration's hash
  entry.

### Coverage Targets
- Every FR in `b-requirements-plan.md` has at least one case below; FR12 has
  automated cases (TC-29) and this repository's run (TC-27).
- Every FR2 row runs on `feature` and `bugfix`.
- Every malformed-record class in b- FR11 and c- D1 has its own case.
- Red-first: TC-1, TC-2, TC-4, TC-5a, TC-9, TC-10 (if b- D2 accepted), TC-22 are run
  on the baseline and their failures recorded in `f-` before any source change.
  TC-3, TC-5b, TC-20a are guards that pass on baseline, recorded as such.

### Fixtures
- Temp trees via `CWFTest::Fixtures` (`create_task_dir`, `create_git_repo`,
  `run_cmd`) and the new `add_phase_set_record($dir, $version, @names)`, which
  writes the Template Version and Phase Set lines through the production writer.
- Unless a case says otherwise: a `bugfix` task `1-bugfix-thing`, **unrecorded**,
  every phase of its set present and `Finished`, then the case's one change applied.
  "Recorded" below means `add_phase_set_record($dir, '2.1', <set>)`.

## Test Cases
### Functional Test Cases
- **TC-1 — FR1: an absent phase holds the score at 25** *(red: 100)*
  - Given the default fixture with `j-retrospective.md` deleted; when `state_done`;
    then `25`. Repeated recorded: `25`.

- **TC-2 — FR1/FR4: a symlinked phase counts as missing** *(red: 100)*
  - Given `j-retrospective.md` replaced by a symlink to a file containing
    `**Status**: Finished`; then `state_done` is `25`.

- **TC-3 — FR2: the rows that win, on `feature` and `bugfix`** *(guard)*
  - a. no files at all → `0`.
  - b. directory name with no parseable type → `undef`.
  - c. every phase-set name on disk as a symlink → `undef`.
  - d. every present file's status unparseable, plus one phase absent → `undef`.
  - e. every phase present and terminal (mixed Finished/Skipped/Cancelled) → `100`.

- **TC-4 — FR3: the per-phase view lists the missing phase** *(red: omitted)*
  - Given TC-1's fixture; when `status-aggregator-v2.1 1 --workflow` and with
    `--format=json`; then text lists `j-retrospective.md` `Missing` `(0%, absent)`
    last; JSON has `{name: "j-retrospective.md", status: "Missing", percent: 0,
    missing: "absent", code_review: null}`; present entries have `missing: null`;
    order equals the phase set's; exit 0.

- **TC-5 — FR4: a missing entry is never read**
  - Given TC-2's fixture with a unique marker in the link target; TC-4's commands.
  - a. *(red: omitted)* listed `Missing` / `not-a-regular-file` in both formats.
  - b. *(guard)* the marker appears nowhere in stdout or stderr.

- **TC-6 — FR5: one warning per affected task**
  - Given `1-bugfix-a` missing `j-`, `2-feature-b` missing `b-` and `j-`,
    `3-bugfix-c` complete; sweep (`--depth=-1 --workflow`) and single task (`1`).
  - Then the sweep has exactly one line matching
    `^Warning: task 1: phase file\(s\) counted as 0%: j-retrospective\.md \(absent\)$`,
    one for task 2 naming both in phase order, none for task 3; the single-task run
    has exactly the task-1 line; no new line begins `Warning: Unknown status`; exit 0.

- **TC-7 — FR5: no warning when no zeros were counted**
  - a. fresh task → no `Warning: task` line.
  - b. TC-3d's task → only the existing unknown-status line.

- **TC-8 — FR6: off-set files stay out**
  - Default fixture plus `h-rollout.md`: `100`, not listed, not named; the same with
    a record.

- **TC-9 — FR7: losing `f-` does not switch to the v2.0 set** *(red: 2.0)*
  - a. unrecorded, `f-implementation-exec.md` deleted: `resolve` version `2.1`;
    `missing` exactly `f-` (absent); `off_set` empty; score `25`.
  - b. the same, recorded: same answers.

- **TC-10 — FR10: an unparseable present phase counts** *(red: 100; if b- D2)*
  - `c-design-plan.md`'s `**Status**:` line removed: `25`; one warning naming
    `c-design-plan.md (no parseable status)`.

- **TC-11 — FR13: the unrecorded default and its Task-260 carve-out**
  - a. unrecorded `bugfix`, `chore`, `hotfix`, all Finished, no `b-` entry → `b-`
    not in `files`; `100`; not listed; no warning; gate does not block on `b-`.
  - b. unrecorded `feature` with no `b-` → `b-` missing; `25`.
  - c. unrecorded `bugfix` with a dangling `b-` symlink → `b-` missing
    `not-a-regular-file`; `25`; gate blocks.
  - d. unrecorded `bugfix` with a Backlog `b-` → present, counted; `25`.

- **TC-12 — the gate's unrecorded verdicts do not move**
  - `t/subtask-gate.t` TC-26, TC-27, TC-27b pass **unmodified**. TC-10, TC-11,
    TC-11b pass with the values d- Step 6 names, each change listed in `f-`.

- **TC-13 — FR9: plan-review 0d classifies a missing entry as unwritten**
  - TC-4's JSON: the entry's `status` is outside `Finished`/`In Progress`/`Testing`/
    `Blocked`; its `name` matches `\A[a-j]-[a-z-]+\.md\z`; no `Warning: Unknown
    status`. Repeated with a malformed record (TC-20): the enumeration is well-formed
    JSON and still carries no `Warning: Unknown status`.

- **TC-14 — `state_achievable` follows the new score**
  - TC-1's fixture: the dormant value for 25 (`int(25 * 0.3)` = 7), not `0`.

- **TC-19 — D1: `recorded_phase_set` states**
  - a. no `Phase Set` line → `absent`.
  - b. a well-formed line → `recorded`, names in order, `template_version` read.
  - c. loose match failing the strict shape (e.g. `- **Phase Set**: none`, or
    `- **phase set**: a-task-plan.md`) → `malformed`.
  - d. two in-section lines → `malformed`.
  - e. cut-short section (a heading inside it, or an unclosed fence) → `malformed`.
  - f. an unfenced quote of the line **outside** the section, with a good record
    inside → `recorded` (ignored, as the sibling readers do).
  - g. mode-000 plan file → `malformed`; no die.
  - h. a FIFO at the plan path → `malformed` within 2 s (the test forks a timer);
    no die, no hang.
  - i. a symlink at the plan path to a file with a good record → `malformed`.
  - j. a file over the size bound → `malformed`.
  - k. non-ASCII whitespace (NBSP) between names → `malformed`.

- **TC-20 — FR11: `resolve` and the well-formed rule**
  - a. *(guard)* recorded `bugfix` set omitting `b-`, all Finished → `files` is the
    record; `100`; `b-` not listed.
  - b. each malformed class → `files` is the unrecorded default, one `carp` per
    directory, and no `100` by vacuity: empty value, duplicate name, out of order, a
    name outside the type's set (`h-rollout.md` in a `bugfix`), carrying file
    omitted, version disagreement (`add_phase_set_record($dir, '2.0', …)` in
    `a-task-plan.md`).
  - c. a recorded set naming a phase the directory lacks → counted missing, `25`.
  - d. recorded `a-plan.md` (v2.0) set in a v2.0 directory → `files` is the record,
    `version` `2.0`.

- **TC-21 — D2: plan-file choice by directory entry**
  - A symlinked `a-task-plan.md` plus a regular `a-plan.md` carrying a well-formed
    v2.0 record → the `a-plan.md` record is **not** used; `files` is the default.

- **TC-22 — FR11/FR13: a recorded task gets no carve-out** *(red: 100, not blocked)*
  - Recorded `bugfix` set including `b-`, `b-` deleted, rest Finished → `25`; `b-`
    listed `Missing`; gate blocks on `b-`.

- **TC-23 — D2: the malformed-record warning**
  - a. record text contains a unique marker; the warning contains
    `task 1: recorded phase set is malformed` and not the marker.
  - b. `resolve` called with an explicit type on a directory name `parse_dirname`
    rejects → the warning has no `task … :` part and no part of the name.
  - c. emitted once per directory across repeated `resolve` calls; prefix is not
    `Warning: Unknown status`.

- **TC-24 — D2a: the too-new guard ignores the record**
  - a. a task whose record ends at `d-`; an anchor commit touching
    `f-implementation-exec.md`; review for step `e` → `anchor-too-new` (the red
    case d- Step 2 names, red against Step 4 alone).
  - b. an unknown step name → no guard list (today's answer), not every union name.
  - c. the existing `anchor-too-new` cases in `t/security-review-changeset.t` pass
    unmodified.

- **TC-25 — FR8: creation records the set**
  - a. `t/template-copier-symlink-refusal.t` TC-1 (`feature`, `c-` refused): the
    `Phase Set` line omits `c-design-plan.md` and equals the directory's phase
    files.
  - b. for each supported type, a created task's record equals its phase files and
    `resolve` returns it as `files`.

- **TC-26 — the moved locator**
  - `t/fence-converged-sites.t` and `t/fence-convergence.t` pass against
    `CWF::WorkflowFiles::task_reference_locate`; `anchor_get`, `baseline_get` and the
    roster/marker readers' existing tests pass unmodified.

### Non-Functional Test Cases
- **Security (NFR4)** — **TC-15**: a task directory named with a double quote and a
  backslash in its slug, missing `j-`: JSON decodes with `JSON::PP`; stderr has
  exactly one `Warning: task 1:` line containing no part of the slug. Plus TC-5b,
  TC-19h/i, TC-20b (off-set promotion refused), TC-21, TC-23, TC-24.
- **Reliability (NFR5)** — exit `0` asserted in TC-4, TC-6, TC-10 and with a
  malformed record (TC-20b via the aggregator); TC-19g/h: no die, no hang.
- **Usability (NFR2)** — TC-6's exact line format; TC-23a's.
- **Performance (NFR1)** — `t/tasklayout.t`'s "exactly one directory listing per
  call" subtest passes unchanged; the status path runs no git (TC-27d).

### Acceptance
- **TC-29 — FR12: the migration, automated** (`t/record-phase-sets.t`, temp trees
  via `--base-dir` unless stated)
  - a. Report-only run over unrecorded tasks: every file byte-identical; each task
    listed; last line `run: .cwf/scripts/migrations/record-phase-sets --write`.
  - b. `--write`: explained candidates recorded (reader `recorded`, `resolve` returns
    the names); an unexplained one (a `bugfix` missing `b-` **and** `j-`) listed first
    as unexplained, lacking `j-retrospective.md`, and **not** written; with
    `--include=<its num>` it is written. A `bugfix` missing only `b-` is explained.
  - c. Existing records, well-formed and malformed (out of order; wrong version),
    stay byte-identical and are reported by state token only.
  - d. Skipped and reported, never written: symlinked plan file; symlinked task
    directory; a **real subtask under a symlinked parent**; a symlinked base; plan
    file with no `## Task Reference`; undeterminable directory.
  - e. **Default run** (no `--base-dir`; git root at a temp repo): a real subtask
    under a symlinked parent is skipped as `task-dir-symlink` — the production path.
  - f. An unwritable task directory: exit non-zero naming the task; other tasks'
    files intact; a re-run after fixing the mode finishes, writing only the rest.
  - g. A second `--write` writes nothing.
  - h. A task directory named with a quote, a backslash and a newline-free control
    byte in its slug: no output line contains any part of the slug.
  - i. v2.1 task with `f-` deleted: listed unexplained lacking
    `f-implementation-exec.md`; with `--include` records the v2.1 set minus `f-`.
  - j. `--wr` (abbreviation) is rejected, nothing written; `--help` prints the POD
    usage.
- **TC-30 — FR15: the validate line**
  - a. `t/validate-workflow.t`, `unrecorded_count()`: 2 unrecorded + 1 recorded → 2;
    all recorded → 0; only a symlinked-plan task → 0; only a task through a
    symlinked directory → 0; unrecorded tasks with **no off-set files** → counted;
    an unparseable directory name and an unreadable plan file → validate returns.
  - b. `cwf-manage validate` in a temp repo (the section-refs-guard harness): stdout
    carries exactly
    `[CWF] validate: WORKFLOW - 2 task(s) have no recorded phase set (reported, not a violation); run .cwf/scripts/migrations/record-phase-sets if you wish to backfill each task's recorded phase set`,
    then `validate: OK`, exit status unchanged; all recorded → no such line.
- **TC-27 — FR12: this repository's first run** (outputs recorded in `g-`)
  - a. Report-only run: every task listed; the ~148 differing tasks all explained
    (Task 260's `b-`), **no unexplained candidate** — any stops the run for the
    owner.
  - b. Cross-check (scratch `task-285/crosscheck.pl`): the git-derived set for every
    baselined task equals the report's record, except Task 260. **Any other
    disagreement stops the run for the owner.**
  - c. `--write`; the diff touches only `Phase Set` lines in plan files; a second
    `--write` writes nothing; `cwf-manage validate` prints no FR15 line; a second
    report-only run lists every task `recorded` (covers subtasks, which validate's
    count does not).
  - d. NFR1 "the status path runs no git": the f- changeset adds no git call to
    `WorkflowFiles`, `TaskLayout`, `TaskState` or `status-aggregator-v2.1`
    (`git diff <baseline> -- <those> | grep -n git` shows none added) — the path
    already calls git to find the repo root, so a runtime PATH check would not
    isolate the new code.
- **TC-16 — census (b- AC3)**: `task-285/census.pl` prints every task's
  `state_done`; before (baseline) and after (recorded) diffed. **Expected**: no
  change except tasks affected by FR10, each explained. The four early tasks and the
  141 pre-260 tasks keep 100.
- **TC-17 — manual retrospective gate check**: copy Task 284's directory into a
  scratch tree, delete `j-retrospective.md`, run `workflow-manager status 284
  --workflow` there: 25%, `j-retrospective.md` listed `Missing`.
- **TC-28 — b- AC5**: `.cwf/scripts/migrations/record-phase-sets` is tracked, its
  `script-hashes.json` entry records `0500` and its sha256; `cwf-manage validate`
  clean.
- **TC-18 — suite**: `prove -r t/` green; `cwf-manage validate` clean.

## Test Environment
### Setup Requirements
- Core Perl; `prove -r t/` bare (PERL5OPT from settings).
- Temp directories under the test's own `tempdir(CLEANUP => 1)`; never the live
  `implementation-guide/`, except TC-16 and TC-27, which read it (and TC-27c, which
  writes this repository's records).
- TC-19g and TC-29f are skipped when running as root (modes do not bind root).
- TC-29e needs a temp git repo as the migration's git root (`create_git_repo`).

### Automation
- All TCs except TC-16, TC-17, TC-27 and TC-28 are in `t/`; those four are scratch
  scripts or commands whose output is recorded in `g-testing-exec.md`.

## Validation Criteria
- [ ] Red-first cases shown failing on baseline, recorded in `f-`
- [ ] All TCs passing
- [ ] TC-12: gate tests unmodified except the listed value changes
- [ ] TC-27a/b: no unexplained candidate, no cross-check disagreement beyond Task 260
- [ ] TC-16: only FR10-explained changes
- [ ] TC-28: migration tracked and hash-recorded
- [ ] `prove -r t/` green, `cwf-manage validate` clean

## Decomposition Check
1 signal (complexity, borderline) — same scope as d-; no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every TC passes; TC-24b verified by reading only. Results in g-testing-exec.md.

## Lessons Learned
Three tests and one fixture had depended on the defect; each was rewritten with its reason. See j-retrospective.md.
