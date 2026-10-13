# Review window starts at the last disposition - Requirements
**Task**: 302.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-302.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: bugfix/302.3-review-window-starts-at-the-last-disposition
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define functional and non-functional specifications for Review window starts at the last disposition.

**Two homes.** The window work is the parent's: its requirements are the parent `b-`'s, listed
under § Inherited with a gist each, and not restated as new ones here. This file's own
requirements (FR1–FR5) cover what the parent never specified: the disposition message, the
waiver reason, and task-record completeness (`a-` § Goal, owner decisions 2026-10-11).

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

## Functional Requirements
### Inherited (parent `b-`; owned there, tested by parent `e-` § 302.3)
- **Parent FR5** — a review measures from the end of the last disposition at or before the
  current phase, not from the phase anchor.
- **Parent FR6** — only a terminal round (≥1 lens, every launched lens `findings` or
  `no findings`) or a waiver with an end moves the start. A halt, a halt discharge, a
  deferral and a round with any non-terminal lens do **not**.
- **Parent FR2** — content the changeset rules withheld is never credited; it re-enters a
  later window.
- **Parent FR3** — window membership does not depend on commit state; a rename is never
  credited by its old path's review.
- **Parent NFR5** — **fail wide, never narrow**: every missing, unreadable, malformed,
  tampered or unattributable record widens the window, and each degraded state is named
  in-band from the closed token set.
- **Parent NFR1/NFR2/NFR3** — bounded record reads; a narrowed window says what was credited
  and on which kind of disposition; one owner of the window computation, testable as a pure
  function.

### Core Features
- **FR1 — A recorded disposition reads as a success.** Recording any disposition route
  succeeds with exit 0 and a plain message on stdout, including after the phase's first
  checkpoint. The message says what **this record** does to where the next review of that
  phase starts — "the next review can start after `<end12>`" for a waiver with an end, "this
  does not change where the next review starts" for halt, defer and clear. It does not promise
  coverage, because the next review may still start earlier if a record turns out unusable
  (parent NFR5). It uses no internal term ("narrowing", "anchor", "window"). A record that is
  refused or cannot be written still exits non-zero.
  *Acceptance*: each route, recorded before and after a checkpoint, exits 0 with that route's
  expected sentence; no internal term appears; a refused write exits non-zero.
- **FR2 — A waiver records the degraded state it followed, from the record, not from the
  owner.** When the changeset a waiver is checked against records that the review start was
  not credited, naming why, the waiver records that reason. When the changeset records no such
  reason, the waiver records none. The owner never types the reason, so it cannot disagree
  with what the producer recorded. The reason is informational: it has no effect on whether or
  where the waiver moves the next review's start.
  *Acceptance*: a changeset naming a decline reason ⇒ the waiver records it and it reads back;
  a changeset naming none ⇒ no reason recorded; there is no way to supply a reason by hand; an
  existing waiver with no reason still parses; the next review's start is the same with or
  without the reason.
- **FR3 — A task cannot be archived with files left out of git.** While any file under a task's
  directory, its subtasks' directories included, is untracked, the guard that runs before the
  retrospective's squash refuses, and the archive verification fails. Each such file is named.
  A branch that names no task has no task directory to check and passes, as today. Ignored
  files under the task directory are reported but do not refuse: an ignore pattern can hide
  a file from git (including per-user and self-ignoring ones), so the report makes that
  visible without trapping the owner. Entries that are not files or symlinks (the sandbox's
  device placeholders) are not counted.
  *Acceptance*: an untracked file under the task directory ⇒ refusal naming it; under a
  subtask's directory ⇒ refusal; the same file committed ⇒ success; an ignored file ⇒ reported,
  no refusal, including one hidden by a `.gitignore` inside the task directory; a file under a
  sibling task's directory ⇒ nothing for this task; a device entry ⇒ nothing; git's state
  cannot be read ⇒ refusal naming why.
- **FR4 — Every preserved review run is accounted for by its phase file.** Each preserved
  review run directory of a task, changeset and plan families alike (owner, 2026-10-11), is
  either named by the phase file it belongs to or is an earlier round of that phase than the
  latest one the file names. Any other is reported, naming the directory and the phase file.
  - **Named** (owner, 2026-10-11): the run key appears on the file's `Run key:` line, in a
    `Report:` pointer, or in backticks anywhere in the file.
  - **Earlier** is by the run key's epoch. A run whose key carries no readable epoch cannot be
    ordered and is reported unless it is named.
  - A phase file that names no run at all (written before phase files recorded their run key)
    is skipped, and the skip is reported, so forward-only does not read as clean.
  - A run with no round record is not, by itself, a fault.
  - Run directories are found on disk under the task's own review tree. A name taken from the
    phase file is only compared against them, never opened as a path. A symlinked run
    directory is reported, not followed.
  *Acceptance*: named by `Run key:`, by `Report:`, or in backticks ⇒ silent; earlier than the
  latest named ⇒ silent; later and not named ⇒ reported with both paths; no readable epoch and
  not named ⇒ reported; a phase file naming no run ⇒ skip reported; a symlinked run directory
  ⇒ reported; an unreadable run directory ⇒ reported as unreadable; 302.1's and 302.2's
  committed trees ⇒ no unaccounted run (302.1's plan-review runs come out as a reported skip:
  measured 2026-10-11, its `d-` names none of its eight).
- **FR5 — Claims about the disk and git come from a command.** The rule is stated once: a
  statement in a phase file about what exists on disk or in git comes from a command run in
  that turn, not from recollection. It extends `.cwf/docs/conventions/session-hygiene.md`'s
  existing "the on-disk state is authoritative" rule. The exec and retrospective skills link
  to it rather than restating it. It is advisory; FR3 and FR4 are its mechanical half (files
  in git; runs named).
  *Acceptance*: the convention states it; each of the three skills links to it.

### User Stories
- **As the** owner **I want** a re-review to read only what changed since the last one **so
  that** each round costs what the fix costs, not what the whole phase costs.
- **As the** owner **I want** a recorded waiver to report success plainly **so that** I am not
  told a successful action failed.
- **As a** maintainer reading a task later **I want** every report the task produced to be in
  git and named by its phase file **so that** the archive is complete and true.

## Non-Functional Requirements
### Performance (NFR1)
- FR3 and FR4 each read the task's own directory only, never the whole repository's history.

### Usability (NFR2)
- Every refusal or report names the file or directory concerned and the action that clears it.

### Maintainability (NFR3)
- The decline reason set has one definition, used by the producer and the waiver alike (FR2).
- FR3's enumeration of untracked files reuses or extracts one of the existing enumerators
  (e.g. `task-workflow delete`'s task-scoped scan, `cwf-manage`'s `dirty_records`) rather than
  adding another parse. FR3 and FR4 are each one check, reused wherever applied, and testable
  without a live review.

### Security (NFR4)
- FR3 fails closed: if it cannot tell whether a file is tracked, it refuses, naming why.
- FR1's message is built only from values the helper derived or validated (phase, end sha,
  closed-set tokens), never from the owner's free-text `--reason` or from file content.
- Every path or name FR3 and FR4 print has control characters escaped: these lines reach an
  agent's context.

### Reliability (NFR5)
- FR4 is a report, not a refusal; nothing it cannot read is skipped silently.

## Constraints
- Perl core only; `git … -z` for paths.
- Forward-only: existing waivers without a reason, and existing run directories without a
  `round` file, stay valid.
- Hash-recorded files refresh in the commit that changes them.
- The `# breach` grammar and its cross-check are **unchanged** (owner, 302.1 `d-`).
- **No route writes a waiver automatically** (parent FR7a); FR2 adds a derived field to the
  owner's waiver, not a route.
- No new always-run route; the allowlist seed is unchanged.
- 302.4's gate and 302.5's audit are out of scope (`a-` § Not in this subtask).

## Decomposition Check
- [ ] **Time**: no.
- [ ] **People**: no.
- [x] **Complexity**: borderline — see `a-`; FR1–FR2 share the producer's token set, FR3–FR5
      are one concern (a complete, true record).
- [ ] **Risk**: no.
- [ ] **Independence**: partly; kept together by owner decision (`a-`).

## Acceptance Criteria
- [ ] AC1: Parent `e-` TC-3.1–3.12 pass.
- [ ] AC2: FR1–FR5 acceptance tests pass; `prove -rQ t/` green; `cwf-manage validate` OK.
- [ ] AC3: Live: this subtask's own `g-` changeset is narrowed to the end of its `f-` round and
      says what was credited; at its retrospective, FR3 and FR4 run clean over its own
      directory.

## Plan Review — requirements

Plan revision reviewed: `2936f15b0eeca471aafd2a6760036fae1170ab05`
Run key: `2936f15b0eec-1791717593`

### Security Review

**State**: findings

Summary: archive-completeness check can be bypassed via per-host or self-ignoring gitignore; run-dir names from model-written phase files need containment; waiver reason token is operator-asserted, not checked against the changeset's recorded degraded state; new success message must not echo operator free text

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/plan-reviews/requirements/2936f15b0eec-1791717593/security.md`

### Best-Practice Review

**State**: findings

Summary: the fail-closed refusal on unknown tracked-state and the unreadable-run-directory report have no acceptance test, and the "claims come from commands" rule is accepted on wording alone with no check of its effect

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/plan-reviews/requirements/2936f15b0eec-1791717593/best-practice.md`

### Improvements Review

**State**: findings

Summary: waiver-reason requirement promises a check its tests never make; the untracked-file refusal fits the existing pre-squash guard with no new code path; the skill instruction is duplicated across 3-4 files; some non-functional requirements repeat functional ones

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/plan-reviews/requirements/2936f15b0eec-1791717593/improvements.md`

### Robustness Review

**State**: findings

Summary: run-directory check contradicts itself on 302.2's committed tree and has no rule for exempting old runs or ordering them; untracked-file refusal names no enforceable pre-squash point and leaves nested subtask directories undefined; disposition message can promise narrowing the producer later declines; waiver-reason acceptance misses mismatch and no-degraded-state cases

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/plan-reviews/requirements/2936f15b0eec-1791717593/robustness.md`

### Misalignment Review

**State**: findings

Summary: the untracked-file check ignores five existing detectors (one already drops sandbox device files); "named by the phase file" is not tied to the existing Run key parsers; the claims-from-a-command rule duplicates session-hygiene's on-disk rule

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.3-bugfix-review-window-starts-at-the-last-disposition/plan-reviews/requirements/2936f15b0eec-1791717593/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR7 and NFR1–NFR5 delivered; tests trace to each in `g-`.

## Lessons Learned
FR3's "excluded content declines" needed a staging check the requirement did not name; f- reviews added it.
