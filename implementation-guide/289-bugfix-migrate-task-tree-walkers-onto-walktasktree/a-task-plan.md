# migrate task-tree walkers onto walk_task_tree - Plan
**Task**: 289 (bugfix)

## Task Reference
- **Tracker ID**: internal-289
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/289-migrate-task-tree-walkers-onto-walktasktree
- **Baseline Commit**: 70c0fefd8ad3aaa5e597a310556f5112de83dba7
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
migrate task-tree walkers onto walk_task_tree

**Why (intent):** CwF walks the task tree in several places, and each walker has its
own symlink, unreadable-directory and name-printing rules. Fixes land in one walker
and not its siblings. The Task 288 walker-parity audit found live gaps: a symlinked
child directory opens a parent's subtask gate (fail-open), `/cwf-status` recurses
through a `5.1-x -> .` link until ELOOP and dies on one unreadable directory, and
several sites print raw directory or file names to the terminal. Task 288 built
`CWF::TaskPath::walk_task_tree` to own these rules once; this task moves the other
walkers onto it.

**Explicit request:** the BACKLOG entry "Migrate task-tree walkers onto the Task 288
walker (3 subtasks)", as **one task with 3 subtasks**, so the task tree itself
dog-foods Task 288's subtask recursion, the subtask gate and the aggregator's tree
view (owner decision, Task 288). The three subtasks, as the entry names them:
1. task resolution and the subtask gate (`find_children`, `find_descendants`,
   `enumerate_tasks`, `SubtaskGate`, keyed on paths; `SubtaskGate::_clamp_status` onto
   the shared Status-value clamp);
2. status aggregators v2.0 and v2.1 (`build_tree`: symlinks, no trap, raw slug);
3. Consistency and the remaining `-d` pre-gates (`_build_node`'s file listing and raw
   `**Task**` violation; the `-d` gates `perl.md` forbids; one shared builder for the
   unreadable-directory violation).

**Scope widening (owner, 2026-09-30, after the first planning pass):**
- "we should have a strict hierarchy in numbering, so 5-.../6.1-... should **NEVER**
  happen, we should abort the walk if we find that. i want the walk to die in an EPIC
  fashion if we have a broken tree structure; i want it loud and immediate."
- Duplicate numbers are broken too: "always die".
- To make this repository's tree valid, "renumber the dup 1s as
  1-chore-rollup/1.{1,2,3}. this way we keep our order and our structure; it's a
  re-write of history (not a re-write of the task contents so to speak but a
  re-hierarchy)". Order is chronological (first commit of each): **1.1**
  `feature-cig-commands-implementation` (2025-08-23), **1.2**
  `bugfix-cig-command-permissions` (2025-08-24), **1.3**
  `chore-documentation-updates-project-status` (2025-09-02).
- The re-hierarchy is a fourth subtask and runs **first**, because until it lands the
  new check would kill every CwF command in this repository.

## Success Criteria
- [ ] A broken task tree stops every walk at once, loudly, naming what is broken and
      how to fix it: a task directory whose number does not extend its parent's, or
      two sibling task directories with the same number. No command carries on with a
      partial or guessed answer.
- [ ] This repository's tree is valid under that rule: the three task 1s sit under
      `1-chore-rollup/` as 1.1–1.3 in chronological order, with their contents
      otherwise unchanged.
- [ ] A symlink standing in for a subtask never lets a parent's gate open and is never
      followed.
- [ ] `/cwf-status` completes on a tree holding a self-referencing link or an
      unreadable directory, and reports the unreadable directory rather than dying.
- [ ] No task-tree walker prints a directory name, file name or Status value that
      fails the clamp; each is clamped or withheld.
- [ ] One `validate` run shows an unreadable directory once, in one shape.
- [ ] Every remaining `-d` pre-gate at the named sites is either removed or carries
      its stated reason, as `perl.md` requires.
- [ ] `prove -r t/` passes with fail-first tests for each gap above, and
      `cwf-manage validate` on this repository is unchanged apart from intended fixes.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks). Parent phases only; each subtask estimates its own.
- a Planning: 0.3 h · b Requirements: 0.5 h · c Design: 0.5 h · d Implementation plan: 0.3 h
- e Testing plan: 0.3 h · f Implementation: 0.2 h · g Testing: 0.3 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.2 h · **Total**: 2.6 h
**Complexity**: High, because it changes task resolution and the subtask gate, which
every phase skill depends on.
**Dependencies**: `CWF::TaskPath::walk_task_tree` (Task 288, contract in Task 288
`b-requirements-plan.md` FR5); `CWF::TaskLayout::clamp_status_value` and `clamp_name`.

## Major Milestones
1. **Shared contract settled** at parent level: what every migrated walker must do,
   and what each subtask owns.
2. **289.1 done**: the three task 1s re-hierarchied under `1-chore-rollup/`; the tree
   is valid under the strict rule; `validate` green.
3. **289.2 done**: resolution, the gate and `delete` go through the walker; the walker
   dies on a broken tree; the fail-open is closed.
4. **289.3 done**: `/cwf-status` survives links and unreadable directories and prints
   clamped names.
5. **289.4 done**: Consistency is on the walker, one unreadable-violation shape, `-d`
   gates resolved.
6. **Parent closes**: full suite and `validate` green; the BACKLOG entry is retired.

## Risk Assessment
### High Priority Risks
- **Changing task resolution breaks the workflow mid-task.** This task's own phase
  skills resolve 289.x through the code being changed.
  - **Mitigation**: 289.1 is test-first against a fixture tree; the full suite runs
    before its checkpoint; the change is path-keyed but keeps the existing public
    return shapes unless requirements decide otherwise.
- **The walker's contract does not fit a second caller.** Task 288 shaped it for
  Workflow only.
  - **Mitigation**: requirements check each caller's needs against the contract
    first; a contract change is decided at parent level, once, not per subtask.

- **The die kills every command until the tree is fixed**, including the commands
  a user would reach for to fix it.
  - **Mitigation**: the message names each offending directory and the rename that
    fixes it (`git mv`); fixing is a manual rename, which needs no CwF command. That
    is the manual repair path. The re-hierarchy lands before the check, so this
    repository never sees it.
- **The re-hierarchy breaks records keyed on the old task paths**: the committed
  phase-warning baseline names `1-bugfix-cig-command-permissions` and siblings;
  `**Task**: 1` fields no longer match their directories; phase-set history is
  computed from git paths that move.
  - **Mitigation**: 289.1 enumerates every record keyed on those paths before moving
    anything. The baseline is refreshed by the owner (`update-phase-baseline` is
    human-only, TTY-guarded), inside 289.1, not after the merge.

### Medium Priority Risks
- **Behaviour change visible to users**: a symlinked subtask that used to count stops
  counting, and `validate` output shapes change.
  - **Mitigation**: state each visible change as a requirement; CHANGELOG records it.
- **Parallel subtasks conflict** on `TaskPath.pm` and the shared violation builder.
  - **Mitigation**: run the subtasks in order (1, 2, 3), each branched from the
    previous one's tip.

## Dependencies
- Task 288 merged (it is, at `70c0fefd`).
- The existing High BACKLOG entry on `resolve_num` accepting `[a-z]+` while
  `parse_dirname` accepts `\w+`, which 289.1's path keying overlaps.

## Constraints
- Core Perl only; POSIX; `use utf8;` on every file.
- Hash manifest refreshed in-diff for every tracked file changed.
- The walker stays read-only and never follows symlinks; there is no option for it.

## Open Decisions
- Are the walker callers the BACKLOG entry does not name in scope? `list_task_dirs`
  and friends are also used by `task-workflow.d/delete`, `template-copier-v2.1`,
  `PhaseSetHistory.pm` and `migrations/record-phase-sets`. **Owner decision
  (2026-09-30): audit, then decide.** Requirements checks each for the same gaps; a
  site with a live gap joins the subtask for its family, the rest are recorded as not
  needing it.
- What does the gate say about a symlinked child: ignore it silently, or report it?
- Do `find_children` / `find_descendants` / `enumerate_tasks` keep their current
  return shapes, or change to walker nodes (and their callers with them)?
- Where does the shared unreadable-directory violation builder live, and which label
  shape wins (per name, as Consistency does, or per task path, as Workflow does)?
- For each `-d` pre-gate: remove it, or keep it with a stated reason (the
  `next_task_num` allocation exception is the precedent)?
- Does the parent carry any code of its own, or only the shared contract with all
  code in the subtasks?
- What exactly counts as a broken tree beyond misnumbering and duplicates (a task
  directory at the top level carrying a dotted number; one nested too deep; a symlink
  named like a task; a task directory inside a non-task directory)?
- Where does the check run (the walker only, or also every one-level listing and the
  allocator), and what exit status and message shape does the die carry?
- What does `1-chore-rollup/` itself hold (which phase files, which Status), and do
  the moved tasks' `**Task**:` fields change to `1.1`–`1.3`?
- Which records keyed on the old task paths must move with them (the phase-warning
  baseline, phase-set history, CHANGELOG/BACKLOG mentions, branches, tags)?

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes: resolution/gate, the status view,
      validation.
- [x] **Risk**: high-risk parts to isolate? Yes: task resolution and the gate.
- [x] **Independence**: separable parts? Yes, each subtask is one family of walkers.

Three signals triggered. Decompose into subtasks. The owner decided three (walker
families); the owner's scope widening adds a fourth, the re-hierarchy, which runs
first: 289.1 re-hierarchy, 289.2 resolution/gate/`delete` and the broken-tree die,
289.3 status view, 289.4 validation and remaining sites. The parent's b–e hold the
shared contract; each subtask plans and executes its own part.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All eight success criteria met (g- AC1–AC12). Delivered as five subtasks: the four
planned plus 289.5 for the parent f- review findings.

## Lessons Learned
See j-retrospective.md § Key Learnings.
