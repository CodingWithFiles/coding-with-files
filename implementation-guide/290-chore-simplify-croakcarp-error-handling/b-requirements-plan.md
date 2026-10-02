# Simplify croak/carp error handling - Requirements
**Task**: 290 (chore)

## Task Reference
- **Tracker ID**: internal-290
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/290-simplify-croakcarp-error-handling
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for Simplify croak/carp error handling.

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
Scope, from `a-task-plan.md` § Goal: the unreadable-tree error protocol in `CWF::TaskPath`
and every site that raises or traps it — including the three caller-raised sites
(`.cwf/lib/CWF/Validate/Workflow.pm` line 124, `.cwf/lib/CWF/PhaseSetHistory.pm` line 175,
`.cwf/lib/CWF/WorkflowFiles.pm` line 581)
— plus the Carp residue named in the BACKLOG entry: the `$Carp::Verbose` clamp in
`WorkflowFiles::phase_set_from_dir`. `CWF::TaskPath::BrokenTree` is already typed and is
**not** changed.

**Out of scope — the once-per-key warn dedups** (`WorkflowFiles`, `TaskLayout::_carp_once`,
`TaskContextInference` `%_warned_unreadable`, `WorkflowFiles/V20.pm`, `status-aggregator-v2.1`,
`TaskPath`). The BACKLOG entry proposed folding them into one shared helper; that cannot
reduce code (each site is one line; a cross-module helper adds a sub, export and imports)
and would move `carp`'s reported frame into the helper's package. They stay per-module and
unchanged, except where an edited trap line touches one.

### Core Features
- **FR1 — One raise.** Every site that signals "this part of the task tree cannot be
  read" (today: 8 in `.cwf/lib/CWF/TaskPath.pm`, plus the three caller-raised sites)
  raises it by one shared means, carrying the human detail (e.g. `cannot read /x/ig:
  Permission denied`) as data rather than only inside a rendered message.
  - AC: no site composes the unreadable message text itself; the prefix text exists in
    exactly one place in `.cwf/lib` + `.cwf/scripts`.
  - AC: the detail is control-byte-safe (`diag_path`) on **every** way out — the
    rendered/stringified error, and whatever a caller reads. A test raises with a path
    containing a control byte and asserts no raw control byte in either.
- **FR2 — One test.** Whether a caught error is an unreadable-tree error is answered by
  one predicate that inspects the error's kind, never its text.
  - AC: the predicate returns false, without dying, for a plain string, an unblessed
    ref, `undef`, and a `BrokenTree`.
  - AC: a `BrokenTree` whose name contains the old prefix text is never classified as
    unreadable, in either test order — `t/broken-tree-entry-points.t` line 77 already
    builds this case and must pass unedited.
- **FR3 — Detail without parsing.** A caller that re-words the detail into its own
  message (`cwf-checkpoint-commit`, `task-workflow delete`, `record-phase-sets`,
  `TaskContextInference`) obtains it directly from the error, not by stripping a prefix
  or Carp's `at FILE line N.` suffix.
- **FR4 — Unchanged behaviour.** For every entry point that can meet an unreadable
  tree, the stderr text, the exit code and any machine token (`tree-unreadable`,
  `PlanningGuard` decisions, validate violations) are unchanged from the baseline commit.
  Two clarifications, since a thrown object is not a `croak`ed string:
  - **Location suffix**: where a message carries Carp's `at FILE line N.` today it still
    does, naming the same caller frame; where it does not (the `die "…\n"` sites, every
    re-worded message), it still does not. Line numbers may move with the edit.
  - **Uncaught exit code**: an unreadable error no trap catches exits with the same
    errno-derived status as today (e.g. 13 for EACCES), not 255.
  - AC: the existing `t/` assertions on those outputs pass with the asserted text
    unedited; only assertions naming `$UNREADABLE_PREFIX` or `unreadable_detail` change.
  - AC: a test **added before the change, and unedited by it**, pins the literal rendered
    line (prefix + detail) for one uncaught raise — asserting its exit code too — and for
    one re-worded caller. (No test pins the literal text today.)
- **FR5 — No leak under verbose Carp.** With Carp in verbose mode, the phase-set stderr
  sink carries neither the templates directory nor the offending type.
  - AC: the existing TC-6b (`t/workflowfiles-v21.t` line 507) passes unedited with the
    `$Carp::Verbose` clamp removed or replaced.

### User Stories
- **As a** CwF maintainer **I want** one way to raise and recognise an unreadable tree
  **so that** a new trap cannot get the test subtly wrong (`>= 0` vs `== 0`) and a new
  raise cannot drift in wording.
- **As a** CwF user **I want** the same diagnostics as today **so that** nothing I rely
  on changes under a refactor.

## Non-Functional Requirements
### Performance (NFR1)
- Not a driver. No added filesystem calls or process spawns on the walk path.

### Usability (NFR2)
- See FR4.

### Maintainability (NFR3)
- Net reduction in lines, counted as `git ls-files -z .cwf/lib .cwf/scripts | xargs -0
  cat | wc -l` at baseline `65b4f341` (**43,099**) versus the task tip (comments count:
  the comments explaining removed hazards go with them).
- If the error is a type: a sibling of `BrokenTree` in `CWF::TaskPath`, its predicate
  beside `is_broken_tree`, documented as `BrokenTree` is. Type versus return value is the
  implementation plan's choice, made on line count.

### Security (NFR4)
- Every edited registered file has its hash re-recorded and its permissions restored to
  the recorded ceiling, per `.cwf/docs/conventions/hash-updates.md`; no blanket recompute.

### Reliability (NFR5)
- A trap still rethrows anything that is neither a broken tree nor an unreadable tree (a
  bug is not a filesystem state).
  - AC: a plain `die "x\n"` through a converted trap is rethrown unchanged.
- A missed trap must not silently misclassify. Removing `$UNREADABLE_PREFIX` is **not**
  that guard — a fully qualified name passes `strict`, and `index($err, undef)` is 0, so
  a stale `>= 0` trap would match everything. The AC1 grep is the guard.

## Constraints
- Core Perl modules only (macOS system Perl).
- `#!/usr/bin/env perl` + `use utf8;` conventions (`docs/conventions/perl.md`).
- No change to `CWF::TaskPath::BrokenTree`, `TRAP_BROKEN_TREE`, or the hook trap line
  `CWF::Validate::PerlConventions` enforces.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — one error protocol and
      its Carp residue.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? Not usefully.

0 of 5 triggered.

## Acceptance Criteria
The per-requirement ACs above are the criteria; these are the whole-task gates.
- [ ] AC1: `git grep -nE 'UNREADABLE_PREFIX|unreadable_detail|TaskPath: unreadable directory|index\(\$(err|e|@)' -- .cwf/lib .cwf/scripts`
      finds only the single renderer.
- [ ] AC2: `prove -r t/` green.
- [ ] AC3: NFR3 line count below baseline; `cwf-manage validate` OK.

## Plan Review — requirements

Plan revision reviewed: `80707cf9b0a5ca8fe3cafd5f8e91f4285d81adca`
Run key: `80707cf9b0a5-1790932348`

### Security Review

**State**: findings

Summary: storing the unreadable-tree detail as data moves control-byte cleaning off the raise sites, and only the re-wording callers are required to keep it — the error's own message and uncaught string form are not

Report: `implementation-guide/290-chore-simplify-croakcarp-error-handling/plan-reviews/requirements/80707cf9b0a5-1790932348/security.md`

### Best-Practice Review

**State**: findings

Summary: moving from croak strings to a thrown object drops Carp's automatic caller location, and the byte-identical-output requirement is ambiguous about whether suffixes survive; the kind-predicate must not die on string or unblessed errors; the new error type's fields are not required to be documented

Report: `implementation-guide/290-chore-simplify-croakcarp-error-handling/plan-reviews/requirements/80707cf9b0a5-1790932348/best-practice.md`

### Improvements Review

**State**: findings

Summary: shared warned-set helper cannot shrink one-line idiom at ~7 sites and risks Carp location drift (owner decision); verbose-Carp and banner-ordering tests already exist; NFR pre-picks typed class over open return-value option

Report: `implementation-guide/290-chore-simplify-croakcarp-error-handling/plan-reviews/requirements/80707cf9b0a5-1790932348/improvements.md`

### Robustness Review

**State**: findings

Summary: the uncaught unreadable error's errno-derived exit code, the rendered prefix's only test coverage, and the shared warn-once helper's key namespacing and carp location are all unprotected by acceptance criteria; the greps behind AC1 and AC4 are undefined

Report: `implementation-guide/290-chore-simplify-croakcarp-error-handling/plan-reviews/requirements/80707cf9b0a5-1790932348/robustness.md`

### Misalignment Review

**State**: findings

Summary: the "mirror the existing typed-error precedent" requirement is ambiguous between BrokenTree and TaskState::Refusal; a third warn-once dedup in TaskContextInference on the trapped path is outside the stated scope

Report: `implementation-guide/290-chore-simplify-croakcarp-error-handling/plan-reviews/requirements/80707cf9b0a5-1790932348/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All FRs and NFRs are met (g-testing-exec.md TC-1 to TC-9 and the non-functional results).

## Lessons Learned
Pinning the exact stderr and exit code as a requirement (FR4) made the refactor safe to do
mechanically.
