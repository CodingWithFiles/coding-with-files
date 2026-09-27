# Add cwf-manage update-phase-baseline - Requirements
**Task**: 287 (feature)

## Task Reference
- **Tracker ID**: internal-287
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/287-add-cwf-manage-update-phase-baseline
- **Template Version**: 2.1
- **Reviewers launched**: security,improvements,misalignment,robustness,best-practice

## Goal
Define functional and non-functional specifications for Add cwf-manage update-phase-baseline.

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

## Owner Decisions (settled)
- **O1 — Narrow scope**: this task baselines only the phase-set warnings that `validate`
  prints (the off-set, `no-templates` and `root-commit` lines). The command keeps its name,
  `cwf-manage update-phase-baseline`.
- **O2 — Reusable seam**: the code is built so it can later be moved into a generic
  warning, reporting and logging system without rework (NFR3). The generic system itself
  is out of scope. It is recorded in `BACKLOG.md` ("Give CwF one reporting path for
  errors and warnings").
- **O3 — Validate only**: other commands' warnings (config problems, warnings about the
  operation being run, review and security plumbing) are not baselinable. The fix for
  each of those is at its source.

## Owner Decisions (confirmed at requirements review)
The owner confirmed P1, P2, P5 and P6 as proposed. P3 is settled with **no
confirmation prompt**: the command lists what it adds and drops, then writes, and the
change is reviewed at commit.

- **P1 — What can be baselined**: only per-task report lines about a task's historical
  shape:
  - the off-set phase-file line;
  - the phase-set history `no-templates` and `root-commit` lines.

  **Never baselinable**:
  - every SECURITY line;
  - every approvals-store line (stale, unreadable, uncommitted, or naming no task);
  - the owner-approved-difference line (the Task 260 line), because the approvals
    control is that "every applied approval is listed on every validate run"
    (`cwf-manage`, above `cmd_approve_phase_set`);
  - the repo-wide "history not checked" lines;
  - the `not-committed` line (transient);
  - SECTION_REFS coverage lines;
  - retired CONFIG keys;
  - the unrecorded and malformed type-header counts, which name no task;
  - any off-set row whose task directory or file names were withheld as unprintable
    (there is nothing exact to record).
- **P2 — Human-only**: writing the baseline is human-only, as with
  `approve-phase-set`: a terminal guard, and only the committed copy at HEAD is applied.
  The store is `implementation-guide/phase-baseline.json`. As a follow-up (the owner's
  file, not this task's), the owner adds D-G-style deny rules for the command and that
  store.
- **P3 — Command shape**: `update-phase-baseline` takes no task argument. It makes the
  baseline match what is reported now, by adding current baselinable warnings and
  dropping entries that no longer match. It lists the adds and drops, then writes. There
  is no confirmation prompt (owner decision). A stale-entry cleanup that also takes in a
  new warning shows it in the listing and in the committed diff.
- **P4 — Granularity**: an entry is the task-path, the warning kind and, for off-set,
  the exact file names. A new off-set file in a baselined task still prints.
- **P5 — What a plain run prints for covered warnings**: one fixed-text count line,
  `N warning(s) baselined (reported, not a violation); --verbose lists them`. The
  warnings themselves are not printed. This keeps the second half of the approvals
  control, so every waiver still leaves a trace on each run (security review finding 1,
  misalignment review finding 1). The alternative is complete silence. That was the
  first draft, and the owner decides.
- **P6 — Scope of the history kinds** (improvements review, finding 1): `no-templates`
  and `root-commit` describe history that is already fixed, and a new task can't
  produce either. The alternative is to print those two lines only under `--verbose`
  (roughly a one-line move), so the baseline covers off-set files only. That removes
  the per-task handling inside an aggregated line. **Recommendation**: keep all three
  kinds (O1). The generic record makes an extra kind cheap, and the baseline stays the
  one place a waiver is recorded.

## Functional Requirements
### Core Features
- **FR1 — Squelch**: a plain `cwf-manage validate` does not print a warning that the
  applied baseline covers (P5 settles what it prints instead). A baselinable warning the
  baseline does not cover prints as it does today.
- **FR2 — Verbose shows all**: `cwf-manage validate --verbose` prints every warning,
  covered or not, and marks each covered one as baselined.
- **FR3 — Violations untouched**: the baseline never adds, removes or alters a
  violation, and never changes the exit status.
- **FR4 — Keyed by full task-path**: an entry names its task by its full task-path
  under `implementation-guide/` (for example `1-bugfix-cig-command-permissions`, or a
  subtask's `<parent-dir>/<subtask-dir>`), never by number. Tasks that share a number
  are covered independently. Off-set rows are top-level only, and their task-path is the
  top-level directory name.
- **FR5 — Exact, per-row coverage (P4)**:
  - Coverage is decided on validate's per-task rows before any line is aggregated.
  - An entry covers only the kind and detail it records.
  - For the aggregated history lines (`N task(s) cannot be checked against history
    (<token>): <nums>`), a plain run prints the line with the count and list recomputed
    over the uncovered rows only. It omits the line when none remain.
  - `--verbose` prints the full line and names each baselined task-path.
- **FR6 — Only baselinable kinds (P1)**: a store holding an entry of any kind that isn't
  baselinable is malformed (FR9). It is never partly applied (improvements review,
  finding 2).
- **FR7 — Committed copy only (P2)**: validate applies only the baseline as committed at
  HEAD. When the worktree copy differs from HEAD, including a file that exists only in
  the worktree, validate says so on a plain run and applies the HEAD copy, or nothing
  when HEAD has none.
- **FR8 — Stale entries**:
  - An entry that matches no current warning is reported as stale on a plain run, with
    `update-phase-baseline` named as the remedy.
  - It is named by task-path only when that task-path belongs to an existing task.
    Otherwise it is counted, not named.
  - The detail (file names) comes only from what validate computed on this run, never
    from the store.
  - Entries of a kind whose source did not run completely on this run are never
    reported stale. For example, the history check reported a repo-wide token or
    failed, or a task directory could not be read.
- **FR9 — Absent or unreadable baseline**:
  - Absent (no file at HEAD and none in the worktree) is the same as empty and prints
    nothing.
  - Present at HEAD but unreadable or malformed (bad JSON, unknown key, duplicate entry,
    a non-baselinable kind) applies no entries, so everything prints. It is reported on a
    plain run.
- **FR10 — The command (P3)**: `cwf-manage update-phase-baseline`:
  - computes the baselinable warnings, and lists each entry it would add or drop in the
    terms validate uses;
  - then writes, with no confirmation prompt (P3);
  - writes nothing and says so when nothing changes;
  - refuses, writing nothing, when any source it relies on did not run completely (a
    repo-wide history token, a history-check failure, an unreadable task directory), as
    `approve-phase-set` refuses on a repo-wide token;
  - after writing, says the result applies only once committed.
- **FR11 — Human-only (P2)**: the command refuses without a terminal on stdin and
  stdout, with a message saying an agent never runs it.
- **FR12 — Help and glossary**: `cwf-manage help` lists the command. `validate`'s help
  line mentions baselined warnings. `.cwf/docs/glossary.md` gains an entry for the
  waiver ("phase baseline"). The entry defines it, cross-references "phase-set approval"
  and the off-set report, and says it is unrelated to the **Baseline Commit** (misalignment
  review, finding 2).

### User Stories
- **As the** owner **I want** a plain `validate` to stop repeating warnings I have
  already accepted **so that** any warning it does print is new and worth reading.
- **As the** owner **I want** `--verbose` to show everything, with baselined lines
  marked, **so that** I can always see what I have waived.
- **As a** reviewer **I want** every waiver in a committed file **so that** a waiver
  shows up in a changeset like any other change.

## Non-Functional Requirements
### Performance (NFR1)
- The baseline is compared with what validate already computes: no second history walk,
  and no extra `git` process beyond reading the committed store.
- Measured in the same session and on the same tree (slowest of 3 each), `validate` with
  the baseline applied is within 0.2 s of `validate` with no baseline. The Task 286
  figure (5.54 s) is a reference only.

### Usability (NFR2)
- Every line naming a baseline problem (stale, unreadable, malformed, uncommitted) also
  names the remedy.
- The command's listing uses validate's terms and task-paths.

### Maintainability (NFR3)
- The baselinable-kind allowlist is defined once, in validate's caller code, and both the
  filter and the command read it.
- **Reusable seam (O2)**: the matching code works on generic warning records (a kind,
  an optional task-path, a detail) and knows nothing about `validate`, phase sets or any
  particular kind. The caller declares which kinds can be baselined. A test drives it
  with a kind `validate` doesn't use.
- **One committed-store implementation** (improvements review finding 3, misalignment
  review finding 3): the HEAD-only read (mode and blob check, uncommitted detection,
  size cap, fail-closed parse) and the atomic write that `CWF::PhaseSetHistory` has for
  the approvals store move into the generic seam, parameterised by file and parser. The
  approvals store then uses that code. The dependency runs from the phase-set code to the
  generic seam, never the other way, and the approvals behaviour is unchanged (its
  existing tests pass untouched).

### Security (NFR4)
- A never-baselinable line (P1) cannot be squelched, whatever the store contains. Tests
  show this for at least a SECURITY line and the approved-difference line.
- The seam's contract states the invariant that a caller never declares an integrity or
  security kind baselinable, because the seam is meant for reuse (security review,
  finding 3).
- Text from the store is never printed. Stale entries follow FR8. Unprintable text is
  counted, not shown, as it is for approvals.
- Human-only (FR11) is friction, not a control. The controls are FR7 (only a committed,
  reviewable copy counts) and P5 (every run leaves a trace of what is waived). The code
  says so, as it does for `approve-phase-set`.
- **Compliance with `.cwf/docs/conventions/hash-updates.md` § "What NOT to build"**,
  which forbids silencing `validate` output "without first surfacing it to a human" and
  names `validate --baseline=HEAD`:
  - this baseline covers only never-blocking report lines about fixed history, never a
    tampering or integrity signal (P1, NFR4);
  - every waiver is shown to the person running the command as it is written (P3, FR11),
    and again in the diff they commit;
  - it counts only once committed (FR7);
  - it stays visible on every run (P5) and in full under `--verbose` (FR2).

  This task amends that section to state the distinction, so the new command is not read
  as the anti-pattern it names (misalignment review, finding 1).

### Reliability (NFR5)
- A failure while reading or applying the baseline never costs another validate report,
  and never changes the exit status. It degrades to "no entries applied" (everything
  prints) and is reported. It is never fatal, and it never degrades to "everything
  hidden".
- The command's write is atomic (temp file, then rename). A failed write leaves the
  previous store untouched, is reported, and exits non-zero (best-practice review,
  finding 1).

## Constraints
- Perl, core modules only, macOS system Perl.
- `cwf-manage validate`'s exit status and violation list are unchanged by this task.
- Hash-tracked files that are edited get their `script-hashes.json` entry refreshed in
  the same commit.
- An agent never writes the baseline store, never runs the command, and never edits
  `.claude/settings.json`. The deny rules are the owner's.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one store, a reader
      (the filter) and a writer (the command). The store extraction is part of the
      store.
- [ ] **Risk**: Are there high-risk components that need isolation? No. The allowlist
      (FR6, NFR4) contains the risk.
- [ ] **Independence**: Can parts be worked on separately? No: they share the store.

## Acceptance Criteria
Fixture-based automated tests cover every behaviour. AC1 and AC2 are also run by hand on
this repository, where the warnings change over time.

- [ ] AC1 (FR1, P5): with a committed baseline covering this repository's current
      warnings, a plain `validate` prints none of them, prints the one count line, and
      ends `validate: OK`.
- [ ] AC2 (FR2): `--verbose` prints all of them, each marked baselined.
- [ ] AC3 (FR3): in a fixture where a baselined task also carries a violation, the
      violation prints and the exit status is 1.
- [ ] AC4 (FR5): adding a second off-set file to a baselined task makes that file print
      on a plain run.
- [ ] AC5 (FR5): with an aggregated history line only partly covered, the plain line
      lists only the uncovered tasks, with the count recomputed.
- [ ] AC6 (FR4): two tasks sharing a number are baselined independently, and a subtask
      path works as a key.
- [ ] AC7 (FR6, FR9, NFR4): a store holding an approved-difference entry or a SECURITY
      entry is malformed and squelches nothing. A SECURITY line and the approved line
      print however the store is written.
- [ ] AC8 (FR7): an uncommitted edit, and a file that exists only in the worktree, are
      not applied, and the plain run says so.
- [ ] AC9 (FR8): a stale entry for an existing task is named. One whose task-path
      matches no task, including one shaped like an instruction, is counted and not
      shown.
- [ ] AC10 (FR8, FR10): with the history check not run (a shallow fixture), no entry is
      reported stale, and the command refuses and writes nothing.
- [ ] AC11 (FR10, FR11): without a terminal the command refuses. With one, it lists its
      adds and drops and writes the store. A second run writes nothing.
- [ ] AC12 (NFR5): a fault injected into the apply path leaves everything printed and
      the exit status unchanged. A failed write leaves the previous store intact and
      exits non-zero.
- [ ] AC13 (NFR3): the seam test with a kind `validate` doesn't use passes, and the
      approvals tests pass unchanged after the store extraction.
- [ ] AC14 (FR12, NFR2): the help lists the command, the glossary entry exists, and
      every baseline-problem line names its remedy.
- [ ] AC15 (NFR1): the same-session difference with and without a baseline is at most
      0.2 s.
- [ ] AC16: `prove -r t/` passes, and `cwf-manage validate` is OK.

## Plan Review — requirements

Plan revision reviewed: `488d34cad544f38fd41062232439bdb253f41bb4`
Run key: `488d34cad544-1790449500`

### Security Review

**State**: findings

Summary: plain-run silence drops the approvals control's "every waiver listed each run" leg, stale entries can print attacker-shaped task-paths, and the reusable seam leaves never-baselinable enforcement to each caller

Report: `implementation-guide/287-feature-add-cwf-manage-update-phase-baseline/plan-reviews/requirements/488d34cad544-1790449500/security.md`

### Best-Practice Review

**State**: findings

Summary: baseline store write lacks an atomic/failure requirement; perf AC compares against another task's timing instead of a same-session baseline; help and remedy-text requirements have no acceptance check

Report: `implementation-guide/287-feature-add-cwf-manage-update-phase-baseline/plan-reviews/requirements/488d34cad544-1790449500/best-practice.md`

### Improvements Review

**State**: findings

Summary: no-templates/root-commit warnings can never recur, so moving them under --verbose would leave the baseline covering off-set files only; also: per-entry reject path, reuse of the approvals loader, a speculative seam test and a noisy timing gate

Report: `implementation-guide/287-feature-add-cwf-manage-update-phase-baseline/plan-reviews/requirements/488d34cad544-1790449500/improvements.md`

### Robustness Review

**State**: findings

Summary: baseline requirements leave partial coverage of the aggregated no-templates/root-commit lines undefined; the update command and stale reports would drop or flag every entry when the history check did not run; stale cleanup also accepts every new warning without confirmation; the timing test compares against a figure from an old session; several requirements have no acceptance test

Report: `implementation-guide/287-feature-add-cwf-manage-update-phase-baseline/plan-reviews/requirements/488d34cad544-1790449500/robustness.md`

### Misalignment Review

**State**: findings

Summary: a validate-squelching baseline must reconcile with the hash-updates rule against silencing validate output (it names validate --baseline=HEAD), needs a glossary entry distinct from Baseline Commit, and must say whether the approvals store code is extracted into the generic seam or duplicated

Report: `implementation-guide/287-feature-add-cwf-manage-update-phase-baseline/plan-reviews/requirements/488d34cad544-1790449500/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FRs met. AC1 and AC2 were run on this repository inside the task: the owner committed the baseline (`4ef119c2`), and g- Pass 4 verified it. AC15 met (Δ −0.05 s).

## Lessons Learned
Writing the allowlist's never-add list as a restated prohibition carried it unchanged through every later phase.
