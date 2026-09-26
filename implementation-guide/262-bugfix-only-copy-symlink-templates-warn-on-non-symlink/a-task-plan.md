# only copy symlink templates warn on non-symlink - Plan
**Task**: 262 (bugfix)

## Task Reference
- **Task ID**: internal-262
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/262-only-copy-symlink-templates-warn-on-non-symlink
- **Baseline Commit**: 07f4d48c812cec9381250845879b851d63b148e1
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Make task creation refuse to treat a non-symlink entry in `.cwf/templates/<type>/` as a
template, and say so on stderr instead of skipping it in silence.

**Why (intent):** The pool at `.cwf/templates/pool/` is the single source of truth for
phase templates, and the per-type symlink is what selects from it. A regular file sitting
in a type directory is therefore never a template source — it is a defect in the tree.
Today `discover_templates` (`.cwf/scripts/command-helpers/template-copier-v2.1:258-260`)
does `next unless -l $symlink_path`: it drops that entry with no warning and no non-zero
exit, so a task is created missing a phase file and nothing on the creation path says why.
That state is not hypothetical — `CWF::Validate::Templates` exists because `cwf-manage
update` has produced regular files where symlinks were expected. Task 261 widened the
consequence: the enumerator now derives the phase set from those same entry **names**, so
the file the copier declined to write is a phase every downstream consumer expects.

**Explicit request:** "it's important that we **only ever** copy symlink templates, for
non symlink files we should generate a warning via stderr".

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

**Scope decision surfaced to the owner (not resolved here):** the backlog entry this task
came from carries a *second* fix — the copier is also **wider** than the enumerator, and
that direction produces the Task 260 shape (a file on disk that status, the subtask gate
and the changeset builder are blind to). The request quoted above names only the narrower
direction. Whether the second half is in scope is question OD-1 below; it is the owner's
call, not one this plan takes.

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] Creating a task from a type directory containing a non-symlink entry produces a
      diagnostic on stderr that names the task type and the offending entry, and the entry
      is not copied.
- [ ] Every file the run does copy originates from the pool by way of a symlink — no
      regular file in a type directory ever reaches a task directory.
- [ ] A tree with no non-symlink entries creates a task with byte-identical output and
      exit status to today's — the change is silent on a well-formed tree.
- [ ] The diagnostic is reachable from an automated test, so the silent-skip regression
      cannot return unobserved.

## Original Estimate
**Effort**: 0.5 days
**Complexity**: Low
**Dependencies**: None external. Touches the live task-creation path, so the repo's own
`/cwf-new-task` depends on the result.

## Major Milestones
1. **Requirements**: settle what "warn" means observably — stream, wording shape, exit
   status, and whether creation continues or stops.
2. **Design**: decide where the check lives and how many of the three disagreeing entry
   filters this task reconciles (see OD-1, OD-2).
3. **Implementation**: change the copier; register any hash/permission consequences.
4. **Testing**: prove both the malformed-tree diagnostic and the well-formed-tree
   no-change property.

## Risk Assessment
### High Priority Risks
- **Risk 1**: The copier is the live `/cwf-new-task` path for this repo. A regression
  breaks task creation for every subsequent task, including the one that would fix it.
  - **Mitigation**: keep the well-formed-tree path byte-identical (success criterion 3),
    and exercise creation end-to-end into a scratch destination before committing.
- **Risk 2**: Scope creep into the enumerator/copier reconciliation. The backlog entry
  bundles a second, larger fix and a third "consider also" (duplicate-letter check); taking
  all three silently would widen an owner-owned goal.
  - **Mitigation**: OD-1 and OD-3 are owner decisions, recorded as questions, resolved
    before design closes.

### Medium Priority Risks
- **Risk 3**: Warning to stderr on a path whose stdout is machine-read (`--format=json`)
  could be conflated with output by a caller that merges the streams.
  - **Mitigation**: requirements phase states the stream contract explicitly; the existing
    `copy_templates` overwrite warning already sets the precedent to match.
- **Risk 4**: Fixing only `template-copier-v2.1` leaves the byte-identical defect in
  `template-copier-v2.0`, which is unreachable today but reads as maintained code.
  - **Mitigation**: OD-2 names the choice; whichever way it goes, the outcome is recorded
    rather than left implicit.

## Dependencies
- **External**: none.
- **Technical**: `CWF::WorkflowFiles::phase_entry_name` (Task 261) is the existing
  single definition of a phase entry name and is the natural reference point for OD-1.
- **Depends on this**: nothing blocking; the two open status-aggregation backlog items are
  independent.

## Constraints
- Perl, core modules only; POSIX-portable (macOS system perl).
- `template-copier-v2.1` is a hash-registered, permission-recorded script — any edit must
  keep `.cwf/security/script-hashes.json` in step and restore the **recorded** mode, not a
  bumped one.
- The well-formed-tree behaviour is a compatibility surface: `/cwf-new-task` and its tests
  consume the copier's stdout in both markdown and JSON form.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- **OD-1 (owner)**: does this task also close the *wider-than-enumerator* direction —
  filtering the copier's a–j candidates through `CWF::WorkflowFiles::phase_entry_name` and
  failing on a mismatch — or is that left as a separate backlog item?
- **OD-2**: is `template-copier-v2.0` changed alongside, left as-is, or removed? It carries
  the identical `-l` skip and has no reachable caller.
- **OD-3 (owner)**: is the duplicate-letter check ("consider also" in the backlog entry) in
  scope, given `security-review-changeset:775` asserts an invariant nothing enforces?
- **OD-4**: does a non-symlink entry make creation *fail* (non-zero exit) or *succeed with
  a warning*? The request says "warning", which reads as continue — but the resulting task
  is then knowingly missing a phase file.
- **OD-5**: is the diagnostic a bare `Warning:` line matching the existing house style in
  `copy_templates`, or does it use the `[CWF] WARNING:` prefix used elsewhere in the
  helper suite?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? — No. One function in one script.
- [ ] **People**: Does this need >2 people working on different parts? — No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? — No, as scoped. Would become
      yes if OD-1 and OD-3 both resolve "in scope" (symlink rule + name reconciliation +
      duplicate-letter invariant are three concerns over the same directory).
- [ ] **Risk**: Are there high-risk components that need isolation? — The live creation path
      is high-consequence but not high-uncertainty; isolation buys nothing.
- [ ] **Independence**: Can parts be worked on separately? — Yes in principle (OD-1/OD-3 are
      separable), which is exactly why they are owner decisions rather than assumed scope.

**Verdict**: 0 signals triggered as scoped — no decomposition. Re-check if OD-1 and OD-3
both resolve "in scope", which would trip Complexity and Independence together.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All four success criteria met. The diagnostic names task type and offending entry on stderr
and the entry is not copied; every copied file reaches the task by way of a symlink into the
pool; the well-formed-tree path is byte-identical in content and exit status (TC-14
differential, re-run after every change); the diagnostic is asserted by
`t/template-copier-symlink-refusal.t` (42 assertions).

Of the five open decisions: **OD-2** resolved (v2.0 left as-is, no reachable caller),
**OD-4** resolved (refusal is fatal — exit 2, no partial task on disk), **OD-5** resolved
(`[CWF] WARNING:` prefix). **OD-1** and **OD-3** deliberately remain open owner decisions and
are still held by the originating `BACKLOG.md` entry.

Estimate 0.5 days; actual ~2.2h of checkpoint wall time across 2 calendar days. Suite
`Files=93, Tests=1604, PASS`; `cwf-manage validate` OK; net production lines −5.

## Lessons Learned
The decomposition verdict was right for the wrong reason. It scored 0 signals on the premise
that this was "one function in one script" — but the work was never the function, it was
choosing which of three disagreeing entry filters is *the* rule. That is a design question,
and design plus test planning took 50 minutes against implementation's 31. When a bug's
difficulty is "which existing rule applies", the planning estimate should sit in design, not
in exec.

Naming OD-1/OD-3 as owner questions rather than assumed scope is what kept the task at 0
signals; had both been folded in, Complexity and Independence would both have tripped exactly
as this plan predicted.
