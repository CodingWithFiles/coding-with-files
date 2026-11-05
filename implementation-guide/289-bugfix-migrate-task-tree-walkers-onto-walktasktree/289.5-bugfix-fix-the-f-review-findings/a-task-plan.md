# fix the f- review findings - Plan
**Task**: 289.5 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.5-fix-the-f-review-findings
- **Baseline Commit**: f61c587bb2a21c9e112d1f3680a6029fb39de22e
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
fix the f- review findings

**Why (intent):** the parent 289 f- window was over cap, and the owner chose to review it by
hand (two chunks, five lenses each; reports under the parent's
`changeset-reviews/implementation-exec/`). The parent's d- Step 5 rule fixes a difference
forward through a new subtask, never by patching the parent. This is that subtask.

**Explicit request:** "1. is intended, `implementation-guide/` should only contain task
dirs. fix 2-9". The numbered items are the owner's consolidated list:

1. *(not in scope: owner decision)* A date-style directory in the task root counts as a
   broken tree. This is intended: the task root holds only task directories.
2. `task-workflow delete`'s two unreadable-directory handlers (`resolve_arg`, and the Check 5
   `find_children` handler) do not rethrow a broken tree before matching the prefix. One
   strips Carp's suffix with `\S+`, which leaks the suffix when the checkout path contains
   whitespace.
3. `PhaseSetHistory` builds its own label instead of `TaskLayout::report_label`, so two
   unprintable unreadable subtrees print identical rows.
4. `WorkflowFiles::list` treats an `lstat` permission failure as "absent", so an
   unsearchable task looks empty.
5. `enumerate_tasks` documents number order but returns name order.
6. `record-phase-sets` exits 3 ("partial") when the task root is unreadable and nothing ran.
7. The hook trap-line check counts a trap line inside POD or after `__END__` as present,
   and skips an unreadable hook instead of reporting it.
8. Compile `$TASK_NUM_RE` with `/aa`.
9. Consistency labels one unprintable directory two different ways in one violation.

The rest of the review is not in scope. It is in BACKLOG (`f61c587b`, and `3ed5a306` for
the unreadable idiom) or advisory.

## Owner decisions (2026-10-02)
- Item 1 is intended: `implementation-guide/` contains only task directories, so a
  date-style name there is a broken tree. No change.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] Each of items 2–9 has a test that fails before the fix and passes after it (item 5
      is a documentation fix and is checked by reading).
- [ ] A broken tree still exits 65 through `delete`, and an unreadable directory there
      gives one clean message whatever characters the checkout path contains.
- [ ] Every violation that names an unprintable directory identifies it the same way,
      and two different unprintable directories never print identical rows.
- [ ] An unreadable task directory, task root or hook is reported as unreadable, never as
      empty, absent, partial or passing.
- [ ] `prove -r t/` passes and `cwf-manage validate` is OK at the subtask tip.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.2 h · b Requirements: 0.3 h · c Design: 0.4 h · d Implementation plan: 0.3 h
- e Testing plan: 0.3 h · f Implementation: 2 h · g Testing: 0.7 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.3 h · **Total**: 4.5 h
**Complexity**: Low (eight small, independent fixes at known sites)
**Dependencies**: 289.1–289.4 merged into the parent branch (done)

## Major Milestones
1. **Contract fixes**: items 2, 4, 6 and 7 (unreadable reported as unreadable).
2. **Label and doc fixes**: items 3, 5, 8 and 9.
3. **Green line**: full suite and validate, then merge back into the parent.

## Risk Assessment
### High Priority Risks
- **Item 4 widens a contract.** `WorkflowFiles::list` has many callers. If it stops
  treating a permission failure as absent, a caller that never expected it to croak
  could exit on a tree that worked before.
  - **Mitigation**: list the callers at design time and decide what each one does with
    the new signal. Existing tests are the guard.

### Medium Priority Risks
- **Item 7 makes the hook check stricter**, so a hook that passes today could start
  failing `validate`.
  - **Mitigation**: run `validate` on the repo's own hooks before and after.
- **A fix grows the repeated unreadable idiom** that BACKLOG `3ed5a306` wants to shrink.
  - **Mitigation**: reuse `unreadable_detail` and `rethrow_if_broken`; add no new
    per-site parsing.

## Dependencies
- Parent 289 f- stays In Progress, with its `(Halted)` record, until this subtask merges back.

## Constraints
- Fix forward only; no change to the parent's decisions D1–D12.
- `.cwf/` edits refresh their sha256 entries in the same commit.
- Perl core modules only.

## Open Decisions
- Item 4: when a task directory cannot be searched, should `WorkflowFiles::list` croak
  with the unreadable prefix, or return a result its callers can tell apart from empty?
- Item 6: which exit code does `record-phase-sets` give when it could not read the task
  root at all?
- Item 7: how does the check find "real code" (skip POD and everything after
  `__END__`/`__DATA__`)? Is an unreadable hook a violation or a warning?
- Item 9: which of the two labels does Consistency keep?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No (about 4.5 h)
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? Eight concerns, but each is a
      local fix at a known site
- [ ] **Risk**: Are there high-risk components that need isolation? No (item 4 is
      mitigated at design)
- [ ] **Independence**: Can parts be worked on separately? Yes, but splitting them would
      cost more than the fixes

No decomposition. At most one signal is borderline.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met (g- walks AC1–AC9); goal unchanged; item 1 ruled intended by the owner.

## Lessons Learned
See j-retrospective.md § Key Learnings.
