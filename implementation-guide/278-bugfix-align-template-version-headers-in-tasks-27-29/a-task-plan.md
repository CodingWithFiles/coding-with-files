# Align template-version headers in tasks 27-29 - Plan
**Task**: 278 (bugfix)

## Task Reference
- **Task ID**: internal-278
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/278-align-template-version-headers-in-tasks-27-29
- **Baseline Commit**: 3baff3047892893758aa151ec495407325ce45a6
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Stop the three historical task directories 27, 28 and 29 from emitting a
`WARNING: Version mismatch` block on every helper invocation that enumerates
tasks, by making each directory's recorded template version internally
consistent.

**Why (intent):** `detect_format` (`.cwf/lib/CWF/TaskPath.pm:613`) derives the
version twice — from the first `**Template Version**:` header in sorted filename
order (always `a-task-plan.md`) and from which files are present — and warns when
they disagree. Tasks 27–29 were created under v2.0 and finished after the 2.0→2.1
template change, so their `f-` and `g-` files carry `2.1` headers while `a-`
through `e-` still carry `2.0`, while the file-presence test reads the directory
as 2.1. Every task-enumerating helper therefore prints fifteen lines of warning
before its real output.

The cost is not the noise itself. The check exists to catch a genuinely
half-migrated task; a warning that has fired on every invocation for months is a
warning nobody reads, so the next real one arrives pre-ignored. This is the
"surface signals, never smooth them" position applied in the other direction —
the fix is to remove the *false* firing, not the check.

**Explicit request:** "set `**Template Version**: 2.1` in the a-…e- files of
those three directories (13 lines)", as a "quick bugfix task". The owner chose
this over the two alternatives put to them (suppressing or downgrading the
warning; writing a general 2.0→2.1 migrator), both of which were rejected in the
same exchange.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A helper that enumerates every task (e.g. `task-context-inference`) completes
      with no version-mismatch warning on a clean tree
- [ ] Each of tasks 27, 28 and 29 resolves to a single format version, and that
      version is the one its file layout already implies
- [ ] A directory whose records genuinely disagree still produces the warning —
      demonstrated, not assumed
- [ ] The three tasks' recorded content is otherwise unchanged: the edit touches
      the version header and nothing else

## Original Estimate
**Effort**: <1 day
**Complexity**: Low
**Dependencies**: None

## Major Milestones
1. **Confirm the inventory**: establish exactly which files in 27–29 carry which
   version header, so the changeset is known before it is written
2. **Align the headers**: bring each directory to one version
3. **Prove both directions**: the warning is gone for a clean tree, and still
   fires for a mismatched one

## Risk Assessment
### High Priority Risks
- **Rewriting finished task records**: tasks 27–29 are complete and their files
  are part of the archaeological record. An edit that reaches past the version
  header falsifies history.
  - **Mitigation**: the changeset is reviewable in full at this size — the diff
    must show only `**Template Version**:` lines. Anything else is a defect.

### Medium Priority Risks
- **Behavioural change in version-dependent code paths**: the header is
  authoritative in `detect_format`, so raising it from 2.0 to 2.1 changes what
  version-dispatching callers (status aggregation, format converters) believe
  these directories are.
  - **Mitigation**: establish what actually dispatches on the returned version
    before editing, and confirm the 2.1 answer is the correct one for a directory
    whose layout is already 2.1 — the warning says the header is currently
    *disagreeing with reality*, not that it is right.
- **Fixing the symptom at one site while the class survives**: three directories
  are being corrected by hand; nothing stops a future straddling task, and
  no adopter repository is affected today only because none has tasks that
  predate the change.
  - **Mitigation**: decide explicitly whether a durable guard is in scope here or
    is a backlog entry (see Open Decisions); do not leave it unnamed.

## Dependencies
- None. No adopter repository is affected, so there is no coordination need and
  no rollout beyond this repo.

## Constraints
- **Content-preserving**: only the version header may change in tasks 27–29.
- **Header-only, not a migration**: the owner rejected a general 2.0→2.1
  migrator for three directories that will never grow.
- **The mismatch check stays armed**: suppressing, gating or downgrading the
  warning was rejected and is out of scope.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Which files carry the corrected header — the `a-`–`e-` files only (making all
  files in each directory read 2.1), or is there a directory where a different
  set produces consistency? The inventory decides this, and it must be read
  rather than assumed: task 28 also has `h-` and `i-` files, which the owner's
  "a-…e-" phrasing predates seeing.
- Is 2.1 the correct target for all three, or does any directory's layout imply
  2.0 — in which case consistency runs the other way for that one?
- Does anything dispatch on `detect_format`'s answer in a way that makes the
  change observable beyond the warning, and if so is that change wanted?
- Is a durable guard against the next straddling task in scope for this bugfix,
  or a backlog entry? (The owner asked for a quick fix, so the default is the
  entry — but it is a decision, not an omission.)

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — no, hours
- [ ] **People**: Does this need >2 people working on different parts? — no
- [ ] **Complexity**: Does this involve 3+ distinct concerns? — no, one concern
      (one field, three directories)
- [ ] **Risk**: Are there high-risk components that need isolation? — no
- [ ] **Independence**: Can parts be worked on separately? — the three directories
      are separable but there is no reason to separate them

**Result**: 0 of 5 signals triggered. No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All four success criteria met. `task-context-inference` completes with no
version-mismatch warning; each of tasks 27, 28 and 29 resolves to `2.1`, which is the
version their file layout already implied; a directory whose records genuinely disagree
still warns, demonstrated by S7's per-case warning counts and by TC-6's observed
failure; and the tree-wide diff holds exactly 19 entries — the 18 header lines plus
`t/task-reference-template-version.t`. Estimate `<1 day`, actual 3h06 across one
session. The count was 18 header lines, not the 13 the request named: the inventory
found task 28 also carries `h-` and `i-` files, which is the widening this file's Open
Decisions predicted.

## Lessons Learned
The open decision that mattered was the first one — which files carry the header. It
was right to insist the inventory settle it rather than the request's phrasing; the
answer differed. The decision on a durable guard resolved as "backlog entry", and the
entry is now written; had it been left unnamed, the class would have survived with no
record at all.

The estimate was sound for the edit and wrong for the task. Eighteen identical one-line
changes cost minutes; the review rounds cost hours, one of them twice over. For work of
this shape, estimate the number of review rounds, not the size of the diff.
