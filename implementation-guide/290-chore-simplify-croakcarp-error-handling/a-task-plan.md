# Simplify croak/carp error handling - Plan
**Task**: 290 (chore)

## Task Reference
- **Tracker ID**: internal-290
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/290-simplify-croakcarp-error-handling
- **Baseline Commit**: 65b4f341002aae9371bb2211997843cd58fffb79
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Simplify croak/carp error handling, and reduce code size.

**Why (intent):** the unreadable-tree error is a string protocol (a message prefix
raised by `die`/`croak` and recognised by substring match), and the code that keeps it
working has outgrown the logic it carries: prefix tests that disagree (`>= 0` vs `== 0`),
a regex that parses Carp's `at FILE line N.` suffix back off, a `$Carp::Verbose` clamp
against a stack-dump leak, a check-broken-tree-first ordering rule because the text test
can be fooled, and long comments explaining each hazard. A typed error removes the
hazards and the comments that guard them.

**Explicit request:**
1. Create the task for the BACKLOG entry *"Simplify croak/carp error handling: structured
   unreadable-tree errors, less code"* (simplify the carp handling and reduce our code size).
2. Roll in the caller/callee changes: the sites where the **caller** raises the prefixed
   error rather than the `TaskPath` callee —
   - `CWF/Validate/Workflow.pm:124` — `resolve_task_root(...) // die "$UNREADABLE_PREFIX: not a directory\n"`
   - `CWF/PhaseSetHistory.pm:175` — `die "$UNREADABLE_PREFIX: cannot read …\n"` after its own `stat`
   - `CWF/WorkflowFiles.pm:581` — `croak "$UNREADABLE_PREFIX: cannot search …"` after its own `lstat`
   — and the `rethrow_if_broken` / prefix-test ordering hazard (`CWF/Validate/Workflow.pm:137`).

**Correction to the request's premise (recorded, not a scope change):** the request
described `rethrow_if_broken`'s error as text-discriminated. It is not: it tests type
(`CWF::TaskPath::BrokenTree`, `TaskPath.pm:563-574`). The ordering hazard is real but
lives on the *unreadable* side — the substring test can match a BrokenTree banner that
names a directory containing the prefix. Making the unreadable error typed removes the
hazard; BrokenTree itself needs no change, and is the in-repo precedent to mirror.

## Success Criteria
- [ ] Whether an error is "unreadable tree" is decided in exactly one place, by the
      error's kind, never by its text; no site outside that place inspects message text.
- [ ] Every site that raises an unreadable-tree error (in `TaskPath` and the three
      caller-side sites above) raises it the same way, and the detail a caller re-words is
      obtained without parsing a rendered message.
- [ ] An unreadable-tree error and a broken tree are distinguishable regardless of the
      order a trap tests them in.
- [ ] Diagnostics on stderr and exit codes are unchanged for every entry point, including
      under `PERL5OPT=-MCarp=verbose`, which must not leak frame arguments.
- [ ] Net reduction in lines across `.cwf/lib` + `.cwf/scripts` against the baseline
      commit (40,955 at baseline), with `prove -r t/` and `cwf-manage validate` green.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 0.5 h · c Design: n/a · d Implementation plan: 1 h
- e Testing plan: 0.5 h · f Implementation: 3 h · g Testing: 1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 7 h
**Complexity**: Medium
**Dependencies**: Task 289 (`walk_task_tree`, `unreadable_detail`, `resolve_task_root`) on main.

## Major Milestones
1. **Typed unreadable error**: one constructor and one predicate, raising sites migrated.
2. **Traps migrated**: ~15 trap sites across lib, scripts and migrations use the predicate;
   prefix string and suffix parser removed.
3. **Carp residue folded**: `$Carp::Verbose` clamp and the duplicated once-per-key carp
   dedup (`WorkflowFiles`, `TaskLayout`) simplified.
4. **Green and smaller**: tests, validate, line-count delta measured.

## Risk Assessment
### High Priority Risks
- **Diagnostic drift**: callers re-word the detail into their own messages; a change in
  stringification changes user-visible text and test expectations.
  - **Mitigation**: the typed error stringifies to today's message; tests asserting text
    stay green, only tests asserting on the prefix variable change.
- **Leak regression under `-MCarp=verbose`**: the clamp exists because a longmess carries
  the templates directory and type to a sink that must not carry them.
  - **Mitigation**: keep a test that runs the path under `Carp=verbose` and asserts the
    sink content; remove the clamp only if that test stays green without it.

### Medium Priority Risks
- **Missed trap**: a trap left on the substring test silently rethrows (fatal enumeration)
  once the prefix variable changes or disappears.
  - **Mitigation**: remove `$UNREADABLE_PREFIX` outright so a missed site fails to
    compile/run under strict, and grep for `index($err` across lib/scripts.
- **Hashed-script churn**: many registered scripts change; hashes and recorded
  permissions must be updated per `hash-updates.md`.
  - **Mitigation**: update hashes through the sanctioned path per edited file; never
    blanket-recompute.

## Dependencies
- Task 289 on main (baseline `65b4f341`).

## Constraints
- Core Perl modules only (macOS system Perl).
- No behaviour change visible to users or to hook decisions (write guard, validate).
- CwF registered-script hash/permission rules apply to every edited file.

## Open Decisions
- Raise mechanism: a blessed error class (as `BrokenTree`), or a return value in place
  of throwing where every caller traps anyway?
- One combined helper for the common trap shape ("pass broken trees on, rethrow anything
  not unreadable, else return the detail"), or keep the two calls separate at each site?
- Where the class lives: alongside `BrokenTree` in `TaskPath.pm`, or a separate module?
- Is the `$Carp::Verbose` clamp removed by this change (the clamped croaks are
  `template_phase_entries`' caller-misuse croaks, not unreadable ones), or does it need
  its own fix (e.g. `die` with a fixed message, or validating the type before the call)?
- Does the once-per-key carp dedup become a shared helper, or stay per-module (two
  copies — below the Rule of Three)?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — ~7 h.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — one error protocol plus
      its Carp residue.
- [ ] **Risk**: Are there high-risk components that need isolation? No — mechanical
      migration guarded by the existing suite.
- [ ] **Independence**: Can parts be worked on separately? Partially (the dedup helper),
      but too small to warrant a subtask.

0 of 5 signals triggered — no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria are met, measured as in g-testing-exec.md. Net −36 lines (NFR3
count, 43,099 → 43,063). Milestone 3 was narrowed by owner decision: the clamp and both
dedups stay. The open decisions resolved to a blessed class in `TaskPath.pm` and one
combined trap helper. 0.7 active hours against 7 h estimated.

## Lessons Learned
The premise correction (BrokenTree was already typed) was the key planning move: it put
the hazard on the unreadable side and gave the precedent to copy.
