# v2.2 migration fixes - Requirements
**Task**: 313.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.2-v22-migration-fixes
- **Template Version**: 2.2
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define functional and non-functional specifications for v2.2 migration fixes.

## Standing Requirements
<!-- These come first, in every task, and outrank this task's own requirements.
     Don't reword, reorder or delete them; your own go below, from FR1. A task
     may state different weighting factors, with a reason, in its own
     requirements; it does not edit this block.
     They belong to the project. To change them everywhere, edit
     .cwf/docs/conventions/standing-requirements.md, which also says how to
     apply them (existing code, goal ownership, security). Changing them here
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not steps to carry out. -->
Four objectives, in order. Each is roughly 3–30× less important than the one
before; the factors cannot be measured, so treat them as fudge factors and salt
to taste. A decision says which objectives it trades against which, and roughly
by how much.
**Useful** — Is it worth having at all? Ask it of what exists, not only of what is added.
**Correct** — Does it work and give the right result? Security is part of this.
**Simple** — Is it simple to understand, and simple to use?
**Efficient** — Least code, least maintenance, least run time.

## Trade-offs
Correct over Simple for FR4: carrying the round fields forward keeps an integrity check
that dropping them, the simpler conversion, loses. Useful over Simple for FR1: prompting
and reading through the controlling terminal adds a code path, against the alternative of
dropping only the stdout test and prompting on stderr, where a redirected stderr leaves the
owner typing blind. No task-specific weighting factors.

## Owner decisions (2026-11-27, question dialog)
- **Reseal**: carry the per-lens fields forward.
- **Report mode**: write nothing once a record is committed; write it when the planned
  items differ from the committed record (robustness-1).
- **Waiver confirmation**: prompt and read through the controlling terminal; stdin must
  still be a terminal; fix the message too.
- **Stopped-run message**: reword only; no new planner check.

## Functional Requirements
### Core Features
- **FR1 Waiver confirmation**: `--write` on a tree with waived closure refusals confirms
  the waiver when stdin is a terminal, whatever stdout is, so the run's output may be
  piped or logged. Both the prompt and the answer use the controlling terminal (owner
  decision), so the owner sees what to type and the expected answer is not in the log.
  The stdin test comes first: a run whose stdin is not a terminal neither opens nor writes
  to the controlling terminal, so an agent's run never prompts the owner. It refuses, and writes nothing, when stdin is not a terminal, when there is no
  controlling terminal, or when the terminal gives no answer (end of input). Each refusal
  names the condition that failed and how to run so that it passes (the owner's own
  terminal, not Claude Code's `!` prefix; output may be piped).
- **FR2 Stopped-run message**: when a `--write` stopped at another commit, the message
  states only the remedy that applies to that tree: restore the tree's files and its
  migration record to HEAD when HEAD holds the record, or remove the record when HEAD
  holds none; and remove the untracked records the stopped run created, named by path.
  It keeps the warning not to commit the stopped run's output. Following it literally
  keeps every committed `reason:` line and closure waiver, and the re-run it leads to is
  not refused because the tree differs from HEAD.
- **FR3 Committed records are not rewritten**: a run that does not write the tree (report
  mode, or `--write` stopping on open items) writes a tree's migration record only when
  the record's working copy does not already hold the planned judgement items (an item
  id added or gone, or a changed `found` text). It always prints the per-tree summary
  (changes, open items, settled by reason, waived), from the working copy as now.
  - When HEAD holds no record, it writes the record as now, so the owner has reasons to
    fill.
  - When HEAD's record cannot be read, it writes nothing and says why.
  - When the working copy holds the planned items, it writes nothing; after a judgement
    commit that leaves the record byte-identical to HEAD.
  - When the working copy is missing or its items differ from the plan, it writes the
    record. Reasons carry over by the migration's existing rule: kept, committed or not,
    for an item whose `found` text is unchanged, from the working copy or, where it has
    none, from HEAD's record; a closure waiver whose `found` changed is cleared and named
    as needing a new reason, so a waiver never counts against a refusal it was not given
    for.
  - Whenever the working copy then differs from HEAD's record, it says the record must be
    committed (owner decision on robustness-1, 2026-11-27). No message says to restore
    the record from HEAD, so no advice discards a reason the owner has typed.
- **FR4 Reseal keeps the round fields**: converting a v2.1 round record to v2.2 copies each
  `findings` lens's finding count, `security` list and report body hash (the length and
  hash of the preserved report's body) from the verified v2.1 record, whichever of them it
  holds. They are never recomputed from the report on disk. After `--write`, a preserved
  report whose body differs from that hash, whether edited before or after the migration,
  fails verification as it did before.

### User Stories
- **As an** owner migrating my install **I want** a refusal to tell me how to pass it **so
  that** one more run is enough.
- **As an** owner checking my reasons were counted **I want** report mode to leave my
  committed records alone **so that** `--write` then starts from HEAD.
- **As an** owner **I want** the migration not to drop the checks on my preserved reports
  **so that** an edit to them is still caught.

## Non-Functional Requirements
### Performance (NFR1)
- No measurable change; no requirement.

### Usability (NFR2)
- A command a changed message prints has no `\` continuation; a list of paths may take
  one line per path.
- Every path a changed message prints goes through the script's existing display
  sanitiser. A printed command shell-quotes each path; a path that cannot be shown safely
  is printed alone, with no command built on it.

### Maintainability (NFR3)
- Changes stay in the migration and its round converter. The other owner commands that
  use the inline stdin-and-stdout terminal test (`cwf-manage`, `cwf-apply-artefacts`) are
  not changed here; the migration's departure from it is accepted (owner decision), and
  the migration's comment saying the test is shared is corrected.
- The controlling-terminal prompt and read live in `CWF::IO`, and the answer is decoded as
  `read_stdin_line` decodes it.

### Security (NFR4)
- The stdin-is-a-terminal test stops an agent's plain shell from confirming a waiver. It
  is friction, not a barrier (a pty can be supplied); the control is the owner's merge,
  which shows the waived count and the reasons.
- A round record that does not verify under v2.1 is still converted to one that grants
  nothing, as now.

## Constraints
- Core Perl only; every changed recorded file has its sha256 refreshed in the same commit,
  within its recorded permission ceiling.
- Installs already migrated keep the dropped fields; this task does not repair them
  (accepted in a-, Risk 4).

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? Four small fixes in one
  script and its converter.
- [x] **Risk**: Are there high-risk components that need isolation? FR1 and FR4; covered
  by review and tests.
- [ ] **Independence**: Can parts be worked on separately? Yes, but each is small.

One signal: no decomposition.

## Acceptance Criteria
- [ ] AC1 (FR1): with stdin a terminal and stdout piped, the prompt appears on the
  terminal, not in the piped output, and a matching confirmation writes the tree. Each of
  stdin not a terminal, no controlling terminal (stdin still a terminal), and end of
  input at the prompt refuses, names its condition and the remedy, and writes nothing;
  with stdin not a terminal, nothing is written to the controlling terminal.
  The g- evidence shows these terminal cases ran, not skipped.
- [ ] AC2 (FR2): a `--write` stopped at another commit, then the message's steps
  followed literally, then report and `--write`, migrates the tree with every committed
  reason and waiver still counted; for both a record HEAD holds and one it does not.
- [ ] AC3 (FR3): after a judgement commit, report mode, and a `--write` stopping on
  open items, each leave the record byte-identical to HEAD and print the summary; a
  `--write` then writes the tree with no restore step. With no record at HEAD, report
  mode writes one; with HEAD's record unreadable, it writes nothing and says why; with
  the working copy missing, it writes the record back with HEAD's reasons. With an item
  added, one removed, or a waived closure item's `found` changed after the judgement
  commit, report mode writes the record and says to commit it; unchanged items keep
  their reasons. A reason then typed for the new item, and a second report run before
  committing, keeps that reason, writes nothing, never says to restore, and still says to
  commit. After that commit and a `--write`, the changed refusal does not count as
  waived.
- [ ] AC4 (FR4): a v2.1 round record with count, `security` list and body hash converts
  to a v2.2 record with the same fields, as do the partial forms (count only; count and
  body without `security`). A preserved report edited before `--write`, and one edited
  after it, are each refused by the readers that check a report against its round record
  (the Author Response readers behind `cwf-record-finding-resolution` and the closure
  gate).
- [ ] AC5 (NFR4): a v2.1 round record that fails verification converts to a v2.2 record
  that grants nothing.
- [ ] AC6 (NFR2): no changed message prints a command with a `\` continuation. A stopped
  run on a tree whose name holds a control byte and a shell metacharacter prints the
  path sanitised, and no command that would run anything but the named removal.
- [ ] AC7: `prove -rQ t/` and `cwf-manage validate` green.

## Review: requirements

Run key: `cad6e037c080-1795807752`

### Security Review

**State**: findings

Summary: the new stopped-run message prints task-directory paths, and possibly a removal command for the owner to paste, without requiring the script's existing display sanitiser or shell quoting, so a crafted directory name could hide or alter what the owner runs

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.2-bugfix-v22-migration-fixes/plan-reviews/requirements/cad6e037c080-1795807752/security.md`

### Best-Practice Review

**State**: findings

Summary: the migration-record rule gives opposite outcomes, restore versus rewrite, when the working copy already holds a changed plan; nothing tests the working-copy-differs refusal

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.2-bugfix-v22-migration-fixes/plan-reviews/requirements/cad6e037c080-1795807752/best-practice.md`

### Improvements Review

**State**: no findings

Summary: last round's duplicate non-functional requirements are removed; the new waiver-clearing and stdin-first clauses restate rules the migration already has or that the owner decided, and none is surplus

### Robustness Review

**State**: findings

Summary: after the migration rewrites a changed record and asks for a recommit, a second report run before that commit meets both the rewrite and the restore-from-HEAD rules, and restoring discards the reasons the owner just typed

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.2-bugfix-v22-migration-fixes/plan-reviews/requirements/cad6e037c080-1795807752/robustness.md`

### Misalignment Review

**State**: no findings

Summary: the migration's terminal confirmation moves to CWF::IO with an owner-approved departure from the shared stdin-and-stdout test, and its record checks and reason carry-over reuse the HEAD comparison and waiver-drop rule the script already has

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 313.2
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*

## Review: Owner Choice (Re-review)

**State**: re-review

```text
round 687cfb1755ff-1795791199 digest-of-round ffb074a32d70
digest 02210fe0c027
```
