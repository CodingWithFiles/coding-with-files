# status drops missing phase files, reports 100% - Requirements
**Task**: 285 (bugfix)

## Task Reference
- **Tracker ID**: internal-285
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/285-status-drops-missing-phase-files-reports-100
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Task status must count every phase the task was created to have, so a task with an
expected phase file missing never reads 100%, and must say which phase is missing.
Source: the two BACKLOG entries named in `a-task-plan.md` § Goal.

**Scope widened by the owner (2026-09-26), after the first plan round:** a task's
phase set is **recorded when the task is created**, and **every existing task is
backfilled** with the set it was created with. This replaces the round-1 task-number
cutover (old FR8) and the structural exemption that stood in for it. `a-task-plan.md`
predates this decision.

**Round 3 (owner, 2026-09-26):** CwF users need the backfill when they upgrade, so it
**ships as an installed migration** instead of being deleted (FR12), and `cwf-manage
validate` **tells a project with unrecorded tasks that it exists** (FR15).

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Terms
Glossary terms are used as defined in `.cwf/docs/glossary.md`: **phase set**, **layout**
and **off-set**. Two terms are added:

- **Recorded phase set**: the phase set written into a task's plan file when the task
  is created (or by the backfill, FR12). It is the task's own record of which phases
  it was created with.
- **Missing phase**: a phase in the task's phase set that is absent from the task
  directory, or on disk but not a regular file (symlink, directory, fifo).

The glossary's "phase set" currently follows from type and version alone; this task
makes the recorded set take precedence where it exists (FR11), with the type's
templates as the default when nothing is recorded (FR13).

Expected, present, missing and off-set already have one owner in the tree
(`CWF::TaskLayout::compare`); this task adds no second enumeration.

## Evidence that shapes the requirements
**Census at baseline** (scratch `task-285/census.pl`, `census-before.txt`): 289 tasks,
148 with a missing or off-set phase against today's type templates, every one scoring
100 today.

- 141 are tasks 27–259 missing only `b-requirements-plan.md`, which Task 260 added
  to every type. They are complete for the phase set they were created with.
- 4 are early tasks (1-bugfix, 1-chore, 1-feature, 2-feature) missing v2.0-era
  files; two also carry off-set files.
- 3 carry only off-set files (5-, 7-, 24-).

Scoring those tasks against today's templates would move 145 finished tasks from 100
to 25. The answer to "which phases should this task have" is the set it was created
with, not today's.

**Archaeology at baseline** (scratch `task-285/archaeology.pl`, `plan-files.pl`):

- Every task has a plan file with a `## Task Reference` section: 262
  `a-task-plan.md`, 27 `a-plan.md` (v2.0). So every task has somewhere to hold the
  record.
- 161 tasks record a `**Baseline Commit**` present in the repository; the type's
  template directory at that commit gives their creation-time set. For 160 of them
  that set equals the phase files on disk. The exception is Task 260, whose baseline
  predates its own addition of `b-`; its `b-` is on disk.
- 128 tasks have no usable baseline (101 without the field, the 27 v2.0 tasks). For
  them, what is on disk is the only evidence.

## Functional Requirements
### Core Features
- **FR1 — A missing phase counts, as not started.** Task completion is computed over
  every phase in the task's phase set; a missing phase contributes 0%. Such a task
  never reports 100%.
  - AC: every present phase Finished + one phase absent → **25** (the existing
    MIN-bottleneck floor), not 100. Fails against baseline code, which returns 100.
  - AC: same with the missing phase on disk as a symlink → 25.
- **FR2 — Rows that are correct today stay correct, and win over FR1.** FR1 applies
  only when none of these holds:
  - every phase-set name absent (a fresh task) → 0, as now;
  - phase set undeterminable → unknown, as now;
  - phase-set names on disk but none a regular file, or every present file's status
    unparseable → unknown, as now (a missing phase alongside does not turn "nothing
    measurable" into a number);
  - every phase present and terminal → 100.
  - AC: each row has a test; the existing tests for them pass unchanged.
- **FR3 — The per-phase view lists missing phases.** The per-phase view (text and
  machine-readable) lists every phase in the phase set, in phase order. A missing phase
  is its own entry, marked missing, with the reason (`absent` | `not-a-regular-file`)
  distinguishable, scored 0%.
  - AC: `workflow-manager status <n> --workflow` for a task with `j-` deleted lists
    `j-retrospective.md` as missing, in both formats. Fails against baseline code,
    which omits it.
- **FR4 — A missing entry's status is a constant, never read from disk.** The status
  and score of a missing entry are fixed values set by the code. The file is never
  opened, and no text from it or from its link target reaches any output.
  - AC: a symlinked expected name whose target contains `**Status**: Finished` is
    listed missing at 0%, and the target's text appears nowhere in the output.
- **FR5 — A missing phase is warned about once per task.** A status run emits a
  warning naming the task and each missing phase. Exit status is unchanged. Within one
  run a task's warning appears at most once however many code paths evaluate it.
  - AC: one warning line per affected task on a single-task run and on a whole-tree
    `--workflow` sweep.
  - The task is identified by its task number (a constrained string), never by its
    directory name; phase names come from the phase set. The reason is a fixed token.
  - **Every warning this task adds** (this one and FR11's) does not start with, or
    share a prefix with, `Warning: Unknown status`, and deduplication never
    suppresses or merges that existing warning — `plan-review.md` step 0d relies on
    it.
- **FR6 — Off-set files stay out of the score and the scored view.** Already true
  (`compare()` keeps them out of `present`); pinned by a regression test. Reporting
  them stays with `cwf-manage validate` (`CWF::Validate::Workflow`), which already
  does it with `clamp_name`. See D1.
  - AC: a task scores the same with and without an extra `h-rollout.md`.
- **FR7 — Losing the version-discriminator file does not rescore against the wrong
  set.** A v2.1 task whose `f-implementation-exec.md` is missing must not be measured
  against the v2.0 phase set (today `TaskLayout::resolve` picks v2.1 only when that
  file passes `-f`). The result names the correct missing phase — never a v2.0 set's
  names as missing or v2.1 files as off-set. This holds with and without a recorded
  set.
  - AC: a v2.1 task with `f-` deleted reports `f-implementation-exec.md` missing,
    tested with a recorded set and without one.
- **FR8 — A new task records its phase set.** Task creation writes, into the new
  task's plan file, the exact list of phase files it created — after any template
  refusal — in phase order. It is written by code, never by a model, and it is the
  same for a subtask. It follows the path `**Baseline Commit**` already takes: a
  template variable filled at creation, read back by one reader beside
  `CWF::TaskState::baseline_get`.
  - A refused template is therefore not in the record, so its phase is no longer
    counted missing for the task's life. This closes the leak
    `.cwf/docs/abstractions/central-template-pool.md` § "Where it leaks" records.
  - AC: a task created by `task-workflow create` carries a recorded set equal to the
    phase files in its directory, for each supported type, including a type with one
    template refused.
- **FR9 — Consumers of the phase set stay safe.** Every reader of the per-phase view,
  and every consumer of the resolved phase set, keeps working and does not treat a
  missing entry as written work. In particular `plan-review.md` step 0d classifies a
  missing entry as unwritten: its status is outside the written allowlist, its name
  passes 0d's filename-shape check, and it raises no `Warning: Unknown status`.
  - A malformed record (FR11) only causes a fallback; it does not degrade 0d's
    enumeration.
  - AC: the design enumerates each reader and consumer with its behaviour on a
    missing entry and on a recorded set that differs from the type's templates.
- **FR10 — (D2, pending owner) An unparseable present phase counts as 0%**, subject to
  FR2's unknown row.
  - AC: a task with all phases Finished but one whose status line is unparseable →
    25.
- **FR11 — A recorded phase set takes precedence.** Where a task's plan file carries a
  well-formed recorded set, that set is the task's phase set — for the score, the
  per-phase view and every other consumer of the phase set (FR9). It is applied where
  the phase set is already resolved (`CWF::TaskLayout`), so every consumer inherits
  it; no consumer reads the record itself.
  - **Well-formed** means all of: non-empty; no duplicates; in phase order; every
    name is in the type's template set for the record's version; and it includes the
    plan file that carries it.
  - **Version** is the record's: a record in `a-task-plan.md` is v2.1, in
    `a-plan.md` v2.0. A record whose version disagrees with the directory's detected
    format is malformed.
  - A malformed record is not used: the task falls back to FR13 and a warning says
    so, once per task, naming the task by number and never echoing the record's
    text.
  - AC: a `bugfix` task whose recorded set omits `b-requirements-plan.md` and has
    every recorded phase Finished scores 100 and does not list `b-`.
  - AC: each malformed case above (empty, duplicate, out of order, a name outside
    the type's set, plan file omitted, version disagreement) scores as FR13 and warns
    once; none scores 100 vacuously.
  - AC: a recorded set that names a phase the task does not have on disk counts it
    missing (FR1).
  - Accepted consequence: if a later CwF drops a phase from a type, older records
    naming it become malformed and fall back to FR13. No such change is planned.
- **FR12 — Existing tasks can be backfilled, in any CwF project.** A migration
  shipped with CwF gives each existing task the recorded set it was created with: the
  phases of the type's current set, for its version, that are present on disk as
  regular files. An upgraded project runs it when it chooses (FR15 tells it how);
  this repository is its first run.
  - **One rule, verified against git rather than branching on it.** For the 161
    tasks in this repository with a baseline, the creation-time template set read
    from git equals that rule's answer in every case (Task 260's `b-` is on disk).
    The git read is therefore evidence, not a branch in the migration: it is run once,
    here, as a cross-check before this repository's backfill is committed, and **any
    disagreement beyond Task 260 stops the backfill and goes to the owner**. It is not
    shipped.
  - The rule is also right for a project upgrading later: at creation every phase
    file of the set is written, so what is on disk is what the task was created with
    unless someone deleted one — and a later template addition is not on disk, so it
    is correctly left out.
  - It writes nothing unless asked; by default it reports what it would write and
    ends by printing the exact command that writes, so a user who follows FR15's
    line is one copy-paste from a recorded tree.
  - It adds no enumeration, parser or writer of its own: the version and the present
    set come from `CWF::TaskLayout` (so FR7's `f-`-deleted fix applies to it), an
    existing record is detected with FR11's reader, each candidate is checked with
    the same well-formed predicate `resolve` applies, and the line is written through
    `CWF::TaskState`'s Task Reference field writer — the same format FR8 writes.
  - Its report separates tasks whose record differs from the type's current set
    **only by a known later addition** (FR13's carve-out: `b-` in a pre-Task-260
    `bugfix`/`chore`/`hotfix`) from tasks with an **unexplained** difference, so a
    genuinely lost phase is not buried among expected ones before the user writes.
  - The backfill is one reviewable diff that changes only the record line. A second
    run changes nothing.
  - A task that already carries a record is never overwritten: it is skipped, and
    reported if its record differs from the rule's answer.
  - It writes only to a plan file that is a regular file in a task directory that is
    not itself a symlink (nor reached through one); anything else is skipped and
    reported. Every recorded name passes FR11's well-formed rule before it is written.
  - Each plan file is replaced all-or-nothing, so an interrupted run leaves every file
    either unchanged or fully written and a re-run resumes it; a write failure exits
    non-zero naming the task by number.
  - Its report lists every task whose record differs from the type's current set
    (the ~148 of the census), so the owner sees exactly what is being accepted as
    complete.
  - It is installed surface: shipped, hash-recorded, tested in `t/`, and runs against
    the project it is invoked in.
  - AC (automated): a default run over unrecorded tasks leaves every file
    byte-identical, lists what it would write and prints the write command; the write
    run records them; an existing record, well-formed or not, is left byte-identical;
    a symlinked plan file, a symlinked task directory and a plan file with no Task
    Reference are skipped and reported; a record the well-formed rule would reject is
    reported in the default run and never written; an unrecorded `bugfix` missing
    `b-` and `j-` is listed as unexplained, one missing only `b-` is not; a read-only
    plan file makes the write run exit non-zero naming the task, other files intact;
    a second run writes nothing; a crafted task directory name reaches no output.
  - AC (this repository): the cross-check lists its disagreements (Task 260 only,
    expected); the report lists the differing tasks; the after-census (AC3) shows no
    task's score changed except where FR10 applies, each change explained.
- **FR13 — A task with no recorded set keeps a correct default.** With no record (an
  upgraded project's older tasks, until it runs FR12's migration), the phase set is the
  type's templates for the task's version, less the phases known to have been added
  after such a task could have been created: today, `b-requirements-plan.md` for
  `bugfix`, `chore` and `hotfix` when it is absent (the Task-260 carve-out
  `CWF::SubtaskGate` already applies). The rule has **one** home, in the phase-set
  resolution both the score and the gate read; the gate's own copy is removed, not
  duplicated, and its premise ("keyed by task type alone") is corrected.
  - AC: an unrecorded `bugfix` task with no `b-` and every other phase Finished scores
    100 and the gate does not block on `b-`; an unrecorded `feature` task with no `b-`
    scores 25.
  - AC: a recorded task gets no carve-out: a recorded `bugfix` set that includes `b-`,
    with `b-` deleted, scores 25 and blocks.

- **FR14 — The definitions say what the code now does.** The glossary's **phase
  set**, **layout** and **off-set** entries, and
  `.cwf/docs/abstractions/central-template-pool.md`, are updated: the recorded set
  takes precedence, the type's templates are the default. The abstraction doc says
  why a per-task record of a historical fact is not the second encoding of the
  per-type selection that Task 261 removed (`%WORKFLOW_FILES`), and records the
  refusal leak FR8 closes.
  - AC: a reviewer reading only those two files predicts FR11 and FR13.
- **FR15 — `cwf-manage validate` says when tasks have no recorded set.** When one or
  more tasks carry no record **and FR12's migration could record them**, validate
  prints one line — reported, not a violation, and not an exit-status change,
  following the off-set line's pattern (Task 265) — in the owner's wording:
  `[CWF] validate: WORKFLOW - <N> task(s) have no recorded phase set (reported, not a violation); run .cwf/scripts/migrations/record-phase-sets if you wish to backfill each task's recorded phase set`
  - One line per run, not one per task: a project with hundreds of old tasks must
    not learn to ignore the output.
  - It counts exactly the tasks the migration's write run would record, by the same
    predicate. A task whose record is malformed (FR11 warns) or that the migration
    skips (symlinked plan file or task directory, no Task Reference) is not counted —
    the migration's report names those — so one run clears the line for good, and it
    does not return, because new tasks record at creation (FR8).
  - The count comes from validate's existing per-task `compare()` pass in
    `CWF::Validate::Workflow`, not a second walk of the tree.
  - AC: a tree with 2 unrecorded tasks and 1 recorded prints the line with `2`;
    validate still prints `OK` and exits as before; an all-recorded tree prints no
    such line; a tree whose only unrecorded task has a symlinked plan file prints no
    such line.

### Out of scope, and why
- **`cwf-checkpoint-commit`**: named by the Task 279 entry, but it evaluates one
  phase file and does not compute task completion. It reads the phase set only
  through `next_phase`, which FR11 covers. No change of its own.
- **`security-review-changeset`**: over-supplies on an empty phase set by design (the
  261 entry's correction). It reads the set through `phases_before`, covered by FR11.
- **The retrospective closure check** (`retrospective-extras.md` Step 6) reads
  `workflow-manager status <n> --workflow`; FR1/FR3 fix it.
- **`status-aggregator-v2.0`'s per-phase view**: every v2.0 task in the tree is
  backfilled with exactly its on-disk set, so FR3–FR5 have nothing to act on there.
  It shares `state_done`, so FR1 applies to its score unchanged.
- **Changing a task's type or recorded set after creation**: no tool does either;
  none is added.
- **Running the migration automatically on `cwf-manage update`**: not done. It would
  leave a large uncommitted diff in the user's task files that they did not ask for.
  The user runs it; FR15 is the prompt, and FR13 keeps them correct until then.

### User Stories
- **As the** maintainer running the retrospective sweep **I want** a deleted phase
  file to hold the task below 100% and be named **so that** the gate cannot read
  green with a phase missing.
- **As the** maintainer **I want** each task judged against the phases it was created
  with **so that** a later template change neither marks finished work incomplete nor
  hides a phase a new task should have.
- **As a** CwF user upgrading an existing project **I want** to be told my older tasks
  have no recorded phase set, and to be able to record them myself, **so that** a
  future template change does not mark my finished tasks incomplete.
- **As a** machine reader of `cwf-status` **I want** a missing phase present in the
  data, not only on stderr, **so that** I see it without scraping warnings.

## Decisions for the owner
- **D1 — Off-set warnings in status (narrowed from the 261 BACKLOG entry).** That
  entry asks status to warn on extras. `cwf-manage validate` already reports them,
  clamped, and they already do not count. **Recommendation: leave reporting in
  validate** (FR6 as written).
- **D2 — Unparseable present phase (widened, same defect by another route).**
  `_get_all_statuses` drops a present phase whose status is `Unknown` from the MIN,
  so a task with one broken status line and the rest Finished also reads 100.
  **Recommendation: fold in** as FR10; cut it if you disagree.
- **D3 — The recorded set can be edited.** It lives in a model-editable plan file, so
  an edit can narrow it (drop `j-`). That is the same trust level as the `**Status**:`
  lines the score already reads — a model can mark `j-` Finished just as easily — and
  any edit shows in the phase's checkpoint diff. **Recommendation: accept; add no
  write guard.**
- **D4 — Backfill evidence: disk, checked against git (changed from the proposal).**
  The proposal read each baselined task's set from git. Per the archaeology that
  gives the same answer as the on-disk rule for all 161, so FR12 uses the one rule
  and keeps git as a pre-commit cross-check that stops on any unexpected
  disagreement. The committed tool then runs no git and reads no model-edited
  baseline. **Recommendation: accept.** Reverse it by making the git set the source
  for baselined tasks.
- **Settled by the owner:** record at creation (FR8); backfill (FR12); in round 3,
  the backfill ships as a migration rather than being deleted (reversing round 2's
  "delete by task end"), and FR15's validate line, in the owner's wording. The
  round-1 D3 (task-number cutover) and
  the four early tasks' drop to 25 (round-1 c- D-A) are superseded: those tasks keep
  100 under FR12.

## Non-Functional Requirements
### Performance (NFR1)
- No additional directory traversal per task: `compare()`'s single listing is reused.
- Reading the recorded set costs at most one read of one plan file per phase-set
  resolution; the status path runs no git command.
- Validate adds no traversal for FR15; the migration walks the tree once.

### Usability (NFR2)
- A warning names the task number, the phase and the reason, in terms an operator can
  act on.
- On the live tree after the backfill, a sweep emits a missing-phase warning only for
  tasks that genuinely have one (none expected).

### Maintainability (NFR3)
- The score, the per-phase view and the gate read the same missing set, so they
  cannot disagree about a task.
- Warning dedup reuses the aggregator's existing keyed warned-set pattern
  (`%_warned_types` in `status-aggregator-v2.1`), not a third mechanism.
- The recorded-set field has one reader and one line format, beside
  `CWF::TaskState::baseline_get` and the other Task Reference field readers; the
  plan file's name is not hard-coded at each consumer.
- The recorded set and the no-record default each have one owner, in
  `CWF::TaskLayout`; the score, the view, the gate and FR15's count read its result.
  Nothing outside `CWF::TaskState`, `CWF::TaskLayout` and `CWF::WorkflowFiles` parses
  or writes the record line — not the migration, not validate.

### Security (NFR4)
- Only phase-set names, fixed reason tokens and the task number reach a warning or
  the JSON from this change; no directory slug, no file content, and no text from a
  malformed record (FR4, FR5, FR11).
- A recorded set can only name phases of the task's own type set; anything else
  makes the record malformed (FR11). So a record cannot promote an off-set file into
  the scored set or into plan-review's written input, and an empty record cannot
  pass the score or the gate.
- The FR12 cross-check (this repository only, not shipped) takes each baseline only
  through the existing validated reader (40 hex, confirmed a commit object) and runs
  git with a list of arguments, never a shell.
- The shipped migration runs no git and no shell, writes only record lines, and is
  hash-recorded with an owner-only permission ceiling like every installed script.
- It never writes through a symlinked task directory or plan file (FR12), and every
  line it prints carries only a task number, phase-set names and fixed reason
  tokens — never a directory name and never the text of an existing or rejected
  record.
- The recorded set is read only from a plan file that is a regular file (the lstat
  rule of Task 265); a symlinked plan file is not followed for its record.
- A symlinked phase name stays missing, never counted or read.
  - AC: FR4's symlink test; a symlinked plan file's target record is ignored; a
    crafted task directory name produces no forged warning line and no malformed
    JSON.

### Reliability (NFR5)
- Exit status of the status helpers is unchanged by missing phases or a malformed
  record.
- A second backfill run changes nothing, and an existing record is never
  overwritten (FR12).
- Every plan-file write is all-or-nothing; a failed write exits non-zero, names the
  task, and leaves the file unchanged (FR12).

## Constraints
- Core Perl only; `#!/usr/bin/env perl`, `use utf8;`.
- Edited hashed files get their manifest entries refreshed in the same commit.
- The per-phase view's output shape is installed surface; changes are additive.
- The new plan-file field is installed surface (every new task carries it); its
  format is additive to the Task Reference block.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: 3+ distinct concerns? Borderline — record, read, backfill and
      count are four steps over one field and one comparison.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? Partly — the backfill
      depends on the field format and reader, and the count depends on the reader.

1 signal; below the 2-signal threshold. No subtasks: the parts share one field
format and must land together for the census to hold.

## Acceptance Criteria
- [ ] AC1: every FR's AC has an automated test; FR12's this-repository AC is verified
      by the migration's report, the cross-check and the census; the FR1, FR3, FR4 and
      FR7 tests (and FR10's, if D2 is accepted) are shown to fail against baseline
      code before the fix and pass after it.
- [ ] AC2: FR2's rows pass unchanged.
- [ ] AC3: a before/after census of every task's score is recorded; each change is
      explained.
- [ ] AC4: `prove -r t/` passes and `cwf-manage validate` is clean.
- [ ] AC5: the migration is installed at `.cwf/scripts/migrations/record-phase-sets`,
      recorded in `script-hashes.json`, and `cwf-manage validate` on this repository
      after its run prints no FR15 line.

## Plan Review — requirements

Plan revision reviewed: `b3d35f6896940417c1874c514a1540798a0d341b`
Run key: `b3d35f689694-1790420102`

### Security Review

**State**: findings

Summary: the shipped backfill migration checks only that the plan file is not a symlink, so a symlinked task directory redirects its writes outside the project, and its printed report is not bound by the rule that keeps directory names and record text out of output

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/plan-reviews/requirements/b3d35f689694-1790420102/security.md`

### Best-Practice Review

**State**: findings

Summary: the shipped backfill migration rewrites users' plan files in place with no all-or-nothing write requirement (PBP 188 temp-then-rename), and its report-only default has no test proving it writes nothing

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/plan-reviews/requirements/b3d35f689694-1790420102/best-practice.md`

### Improvements Review

**State**: findings

Summary: the installed backfill migration is allowed to parse and write the record line itself instead of going through TaskState's existing hardened Task Reference field writer and the single record reader; validate's unrecorded-task count should reuse its existing per-task compare pass rather than walk the tree again

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/plan-reviews/requirements/b3d35f689694-1790420102/improvements.md`

### Robustness Review

**State**: findings

Summary: the shipped backfill's default run writes nothing so following validate's new prompt never clears it; tasks the migration skips keep that prompt on forever; in upgraded projects a deleted phase is silently recorded as never existing, buried among expected Task-260 differences; per-file atomic write and failure exit are unspecified

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/plan-reviews/requirements/b3d35f689694-1790420102/robustness.md`

### Misalignment Review

**State**: findings

Summary: the validate count of unrecorded tasks and the shipped backfill migration are not required to reuse TaskLayout's per-task comparison (the off-set report already runs it per task), so each could grow a second task-tree enumeration and the migration could bypass the fix for f-deleted v2.1 tasks being resolved as v2.0

Report: `implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/plan-reviews/requirements/b3d35f689694-1790420102/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1-FR15 implemented; D1-D4 accepted by the owner as recommended. FR11's current-template membership clause is to be replaced by the next task (BACKLOG, Very High).

## Lessons Learned
A requirement's refusal direction matters: FR11's membership clause refused only the fail-closed edit. See j-retrospective.md.
