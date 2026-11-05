# task tree rules, resolution, gate and delete - Plan
**Task**: 289.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.2-task-tree-rules-resolution-gate-and-delete
- **Baseline Commit**: c4c8dea592be86bc91a3fcaa528dadbba07329c9
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
task tree rules, resolution, gate and delete

**Why (intent):** 289.1 made this repository's tree valid. This subtask lands the
shared machinery the rest of Task 289 builds on: the one strict task-name rule, the
broken-tree check and its exit-65 die, the resolved task root, and the decision paths
that must not act on a guess. `delete` goes first, because today it can remove a task
that has work beneath it. The subtask gate goes next, because a symlinked child opens a
parent's gate today (fail-open).

**Explicit request:** the parent's 289.2 scope, as fixed in its plans (restated, not
widened):
- the parent `c-` decisions **D1–D7**: the strict name rule; the FR3 check; the
  exit-65 die with its trap; the walker's `links` field and public `read_task_level`;
  `find_base_dir` as the one root resolver; the decision paths (gate, `delete`,
  allocation); identity after FR3;
- the parent `d-` § "289.2" file list, **`delete` first**, and AC4 fail-first before
  anything else;
- the 289.2 column of the parent's AC ownership table: AC1 (gate, inference), AC2 (all),
  AC3 (resolution, gate, `delete` incl. step E, allocation, inference, `validate`,
  write guard, every hook), AC4 (all), AC5 (primitives, gate, history check,
  `record-phase-sets`), AC6 (gate, `delete`, banner), AC7 (`delete:461`), AC12
  (hooks-trap row);
- the NFR3 document amendments: `perl.md`, the numbering abstraction, and the glossary
  (`task-path` note; new entries for task level, task-shaped, broken task tree);
- AC10 at this subtask's merged tip.

This subtask **must not change a parent decision**. A needed change goes back to the
parent's `c-` first.

## Success Criteria
- [ ] `delete` never removes a task with anything beneath it (a task directory, a link,
      an unreadable entry), refuses a linked or unreadable target, and a swap between
      its check and its removal leaves the directory in place with a non-zero exit.
- [ ] Every walk reached through resolution, the gate, `delete`, allocation, inference
      and `validate` stops at once on each broken-tree shape, with exit 65 and the
      banner, and prints no partial result; `validate` prints its integrity section
      first.
- [ ] No hook, Claude Code or git, ever exits 65 or 255 on a broken tree, and the
      planning-write guard denies with a broken-tree reason.
- [ ] A symlinked, unreadable or unsearchable child never opens the subtask gate, and
      no Status value or name it prints carries a control byte.
- [ ] On this repository's valid tree nothing visible changes (AC10), and `prove -r t/`
      and `cwf-manage validate` are green at every checkpoint.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.2 h · b Requirements: 0.4 h · c Design: 0.5 h · d Implementation plan: 0.6 h
- e Testing plan: 0.4 h · f Implementation: 4.0 h · g Testing: 1.0 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.2 h · **Total**: 7.3 h
**Complexity**: High: it changes `CWF::TaskPath`, which every phase skill resolves
through, and every hook.
**Dependencies**: 289.1 merged (it is, `c4c8dea5`); `walk_task_tree` (Task 288);
`CWF::TaskLayout`'s clamps.

## Major Milestones
1. **`delete` safe** (AC4 fail-first, then green): the data-loss path is closed first.
2. **Rules and check in place, not yet wired**: `$TASK_NUM_RE`, strict
   `parse_dirname`, `check_task_level`, `broken_tree` and its trap, with the live-tree
   guard (TC-P4) passing.
3. **Check wired** into the walker and `list_task_dirs` in its own commit; resolution,
   allocation and the gate on the checked listings; hooks trap.
4. **Docs amended and AC10 recorded**; merge back into the 289 branch (ff-only).

## Risk Assessment
### High Priority Risks
- **The check misfires on this repository mid-task.** Every walking helper would exit
  65 and the write guard would deny wf edits, locking the subtask out; the banner's
  `git mv` fix is wrong for a false positive (parent `d-` robustness finding).
  - **Mitigation** (parent `d-` Step 2, restated): the live-tree guard test passes
    before the check is wired in, and the wiring is its own commit. If it misfires
    anyway, revert or stash that commit; `.cwf/lib` edits are not behind the write
    guard, so this is always reachable. A false positive is **never** fixed by renaming
    directories.
- **Changing resolution breaks this task's own phase skills**, which resolve 289.2
  through the code being changed.
  - **Mitigation**: test-first against fixtures; the full suite and `validate` run
    before each checkpoint.
- **A hook turns a broken tree into a fail-open or an errno exit.** An uncaught die
  exits 255, which is non-blocking.
  - **Mitigation**: every file under `.cwf/scripts/hooks/` and the git hook part set the
    trap; a test runs each one against a broken tree; a `PerlConventions` row requires
    the trap statement.

### Medium Priority Risks
- **A catch-all `eval` swallows the `BrokenTree` object**, so the write guard never sees
  it.
  - **Mitigation**: list every catch-all `eval` on a trapped path before changing it
    (parent `d-` Step 2); each rethrows.
- **The strict rule or the check rejects a caller's legitimate input** (e.g. a
  fixture, a non-default base).
  - **Mitigation**: re-check every caller of `validate`, `parse_dirname`,
    `parse_branch`, `list_task_dirs`, `find_children` and `find_base_dir` (parent `d-`
    Step 2); a test uses a non-default base.
- **Folding `_safe` onto `diag_path` changes `cwf-apply-artefacts` output** (`undef`
  renders differently).
  - **Mitigation**: check each call site for an `undef` input; its tests pass unchanged
    or each difference is listed.

## Dependencies
- The parent's `b-` (FR1–FR6, FR10; AC1–AC7, AC10, AC12), `c-` (D1–D7), `d-` § "289.2"
  and Step 2, and `e-` § "289.2" and TC-P4/TC-P5.
- 289.3 and 289.4 depend on this subtask's `read_task_level`, the check and the
  resolved root.

## Constraints
- Core Perl, POSIX, `use utf8;`; `sha256` refreshed in the same commit as each tracked
  file changed.
- The walker never follows symlinks and stays read-only.
- The parent branch takes no commits until this subtask merges back; findings raised
  meanwhile are recorded on this branch.
- Permission tests skip under root, per the fixture pattern.

## Open Decisions
- A hook that never loads `CWF::TaskPath` must not print "used only once": does it load
  the module, or is the variable declared where the hook can reach it? (Parent `d-`
  leaves this to this subtask's `d-`.)
- Which catch-all `eval`s sit on a trapped path, and does each rethrow or map the
  object? (Known: `TaskContextInference.pm:46`, `ReportPreserve.pm:115`.)
- Does any `_safe` call site in `cwf-apply-artefacts` receive `undef`, so its output
  changes on the fold?
- Where do `delete`'s AC4 tests live: the existing `t/task-workflow-delete-*.t` files,
  or a new `t/task-workflow-delete-containment.t`?
- What exactly does `PhaseSetHistory` record as a violation from `on_unreadable`, and
  in which wording?

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes: the rules and check, `delete`, the
      gate and resolution, the hooks.
- [x] **Risk**: high-risk parts to isolate? Yes: `delete` and the check's wiring.
- [ ] **Independence**: separable parts? No: every part builds on the same
      `TaskPath.pm` changes, in a fixed order.

Two signals triggered. **No further split is recommended**: the parent's `c-` assigned
D1–D7 to this one subtask because they share `TaskPath.pm` and must land in order. The
risky parts are isolated by commit instead: `delete` first, and the check's wiring in
its own revertible commit. This is surfaced to the owner at the end of planning.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met (see `g-testing-exec.md`). 1.6 active hours against 7.3 h.
The milestones landed in the planned order; the check's wiring was its own commit and
never misfired.

## Lessons Learned
With the parent's decisions fixed, a–e restate rather than design; estimate them as
such.
