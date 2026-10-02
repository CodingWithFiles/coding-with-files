# status view onto the walker - Plan
**Task**: 289.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.3-status-view-onto-the-walker
- **Baseline Commit**: 027edc58ac18b583c2e353cbc2d0c77c53d9ec30
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
status view onto the walker

**Why (intent):** `/cwf-status` is the view an operator and a model read to decide
what to do next. The Task 288 audit found it:
- recursing through a `5.1-x -> .` link until ELOOP;
- dying on one unreadable directory;
- printing raw directory names and Status values.

289.2 put the strict name rule, the broken-tree check (exit 65) and symlink
exclusion into the shared listing primitives that the view already calls. Three
things remain:
- the view still has its own recursion rather than the walker;
- an unreadable directory now stops it outright, where the requirement is to report
  it and carry on;
- names and Status values still reach its output unclamped.

**Explicit request:** the parent's step 3, `/cwf-new-subtask 289 289.3 bugfix "status
view onto the walker"`. The parent's scope for 289.3 is fixed in its own plans:
- **Sites** (parent `b-` subtask mapping):
  - `status-aggregator-v2.1` and `-v2.0`: `build_tree` and `get_task_timestamps`;
  - `WorkflowFiles::list`.
- **FRs**: FR1–FR3, FR5, FR6, FR10.
- **Design**: parent `c-` D8. Both aggregators build their tree from
  `walk_task_tree`, re-sorted with their own `natural_cmp`. An unreadable directory
  becomes a row plus a non-zero exit. Output is clamped. v2.0 is migrated, not
  retired (owner decision).
- **Its column of the parent's AC ownership table**: AC1 (status view,
  `WorkflowFiles::list`), AC3 (status view, self-link), AC5 (status view row plus
  non-zero exit) and AC6 (status view text and JSON).

## Success Criteria
- [ ] On a tree holding an unreadable or unsearchable subtask, `/cwf-status` (text
      and JSON) lists every other task, names the unreadable one, and exits non-zero.
- [ ] On a broken tree, the self-link included, `/cwf-status` stops promptly with the
      broken-tree exit and message and prints no partial result.
- [ ] A symlinked phase file is never read by the status view, under either format
      version.
- [ ] No directory name, slug or Status value reaches status output (text or JSON)
      with a control byte intact.
- [ ] On a valid tree, status output is byte-identical to the 289.1 tip's, order
      included (`2` before `10`). `prove -r t/` and `cwf-manage validate` are green.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.2 h · c Design: 0.2 h · d Implementation plan: 0.2 h
- e Testing plan: 0.2 h · f Implementation: 1.0 h · g Testing: 0.3 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.1 h · **Total**: 2.3 h

The estimate is sized for restating, not designing: the parent's D8 has already
decided the approach. It is smaller than 289.2's 7.3 h, which ran at 1.6 h.

**Complexity**: Medium. Two near-duplicate scripts, and FR10 requires byte-identical
output.
**Dependencies**:
- the 289.2 tip (`027edc58`): `walk_task_tree`, `read_task_level`, `check_task_level`
  and exit 65;
- the `CWF::TaskLayout` clamps (`clamp_name`, `clamp_task_path`,
  `clamp_status_value`).

## Major Milestones
1. **Residual gaps measured**: each 289.3 AC part is probed at the 289.2 tip. Each
   one is then either a fail-first case or, if 289.2 already closed it, a guard.
2. **v2.1 aggregator on the walker**: unreadable row, clamps, natural order kept.
3. **v2.0 aggregator and `WorkflowFiles::list` on the walker**: same behaviour;
   linked phase files are no longer read.
4. **Valid tree unchanged**: AC10 byte-identical in a scratch clone, with AC11 timings
   recorded.

## Risk Assessment
### High Priority Risks
- **Byte-identical output breaks quietly.** The walker sorts each level its own way
  and yields in pre-order. The view's order and its depth, `--limit` and task-filter
  semantics must survive the change.
  - **Mitigation**: the AC10 scratch-clone comparison, which checks exit codes and
    non-empty output before comparing (the 289.2 lesson). Add a unit case for `2`
    before `10`, and for the task-filter boundary (`1` against `10`).
- **The unreadable row changes the JSON shape that machine consumers read.**
  - **Mitigation**: the row appears only when something is unreadable, so valid trees
    are unchanged (FR10). Its JSON shape is decided in design and pinned by a test.

### Medium Priority Risks
- **Some ACs may already hold after 289.2.** The self-link already trips the
  task-shaped-link breach inside `list_task_dirs`. A fail-first case written for one
  of these would pass on its first run.
  - **Mitigation**: milestone 1 probes each case first. A case already closed is
    recorded as a guard in `f-`, not counted as fail-first.
- **Clamping changes a legitimate non-ASCII slug.**
  - **Mitigation**: reuse the existing clamps unchanged. Their policy is already
    decided and tested; FR10's valid tree has no unsafe names.

## Dependencies
- 289.2 merged into the parent branch (it is, at `027edc58`).
- `.cwf/lib/CWF/VersionRouter.pm` selects v2.0 or v2.1 by format. Routing is
  unchanged.

## Constraints
- Core Perl only; POSIX; `use utf8;`.
- The walker stays read-only, never follows symlinks, and gains no option for this
  task. Any contract change would be a parent-level decision (parent `b-`
  Constraints).
- The clamps are reused, not re-implemented. No third output policy is added
  (parent FR6).
- Hash-tracked files get their `sha256` refreshed in the same commit.
- No commits to the parent branch while this subtask is open; it merges back
  ff-only.

## Open Decisions
- What does the unreadable row look like in text, and in JSON: a task record with a
  marker field, or a separate top-level array?
- Which non-zero exit does an unreadable directory produce? It must not collide with
  65 (broken tree) or with 2 (unresolved task-id).
- How does a task-id filter or `--depth` combine with the walker? The walker always
  walks the whole subtree, while `build_tree` prunes as it recurses.
- Is `get_task_timestamps` in scope beyond inheriting `list_md_files`' symlink
  exclusion? Its list now comes from the walker node's `files`.
- What does the v2.0 aggregator's `WorkflowFiles::list` do on a symlinked phase file:
  skip it, or report it as missing the way v2.1's `compare` does?
- Which fields are clamped with which clamp? The candidates are `task`, `slug`,
  `status`, the workflow file `name`, and the code-review `why`/`window`.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No. It is one view
      with two format versions.
- [ ] **Risk**: Are there high-risk components that need isolation? No. The view is
      read-only.
- [ ] **Independence**: Can parts be worked on separately? Partly (v2.0 against
      v2.1), but they share the design and the tests.

No signal triggered, so there is no further decomposition. 289.3 is already a leaf
of the parent's decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every success criterion met: both status views walk through `enumerate_tasks`, valid
trees are byte-identical to the pre-change literals, and parent AC10 (identical output)
and AC11 (+0–3.4%) hold. 1.4 h active against 2.3 h estimated.

## Lessons Learned
Sizing for "restating, not designing" held: the parent's D8 left only wiring to decide.
