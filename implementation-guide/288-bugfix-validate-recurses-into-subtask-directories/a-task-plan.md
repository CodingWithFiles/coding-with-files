# validate recurses into subtask directories - Plan
**Task**: 288 (bugfix)

## Task Reference
- **Tracker ID**: internal-288
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/288-validate-recurses-into-subtask-directories
- **Baseline Commit**: 3a5dc9be9cc8c55cad8410393dc68b1ed98a08f5
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
validate recurses into subtask directories, and builds the shared task-tree walker that
the other walkers will move onto.

**Why (intent):** An external user reported, against a release older than v1.1.251, that
`cwf-manage validate` never checks phase files in subtask directories. The report had
two halves:
- Every `.md` file was treated as a phase file. Task 251 fixed this with
  `_is_workflow_file`.
- Subtask directories are never read. This half still holds on this baseline:
  `CWF::Validate::Workflow::validate()` lists only the top-level `^\d` directories under
  `implementation-guide/` and reads only the files directly inside each one. A subtask's
  missing or invalid Status therefore passes `validate` green. A validator that silently
  skips part of the tree is a gate that reports coverage it does not have.

**Scope widened by the owner (2026-09-27), after a walker-parity audit.** The audit
found five live bugs, each a fix that reached one task-tree walker but not its siblings:
- the subtask gate follows a symlinked child directory;
- the status aggregator follows symlinks, dies on one unreadable directory, and prints
  the slug raw;
- Consistency reads symlinked `.md` files;
- the task-inference recency signal breaks ties hash-randomly.

The rules are copied piecemeal across four or more walkers. So this task also builds
one shared walker, with this fix as its first caller. The other walkers move onto it in
a follow-up task with three subtasks (BACKLOG: "Migrate task-tree walkers onto the Task
288 walker (3 subtasks)"). That follow-up is **not** part of this task.

**Explicit request:**
- "validate recurses into subtask directories", the fix named in the report: "recurse
  into subtask directories";
- **Status check only** (owner, requirements phase): the off-set report and the
  unrecorded / malformed-header counts stay top-level;
- the shared walker (owner, design phase): "Task 288 builds that walker, with
  Workflow's subtask check as its first user";
- two backlog items folded in (owner, after planning): "keep this one [walker
  migration] in the backlog, but fix the other three in this task". These are the
  unclamped `WORKFLOW` Status violation and the task-inference recency tie. The third,
  the top-level hole, was already in scope.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A subtask phase file, at any nesting depth, with a missing or invalid Status is
      reported by `cwf-manage validate` as a violation naming that file.
- [ ] A subtask directory that cannot be read is reported, not silently skipped.
- [ ] Non-phase files in a subtask directory (sidecars, supporting docs) are not
      reported, matching the top-level behaviour.
- [ ] Task-tree traversal is available as one reusable facility that never leaves the
      tree through a symlink and reports an unreadable directory without aborting the
      walk. The follow-up task's migrations can use it unchanged.
- [ ] A Status violation never echoes a filesystem-derived path or Status value that
      could carry control or escape sequences.
- [ ] Task inference never picks a "most recent" task by chance when every task scores
      zero for recency.
- [ ] `cwf-manage validate` on this repository stays green, and `prove -r t/` passes,
      with new tests covering the above.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 0.5 h · c Design: 1 h · d Implementation plan: 0.5 h
- e Testing plan: 0.5 h · f Implementation: 1.5 h · g Testing: 1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.25 h · **Total**: 5.75 h
**Complexity**: Medium, because it adds a new shared public function in a core module.
**Dependencies**: `CWF::TaskPath` (`_list_dir`); `CWF::Validate::Workflow` and its
consumers `cwf-manage validate` and `CWF::PhaseBaseline`, whose top-level reports must
not change.

## Major Milestones
1. **Scope settled**: Status check only, plus the shared walker (both owner decisions).
2. **Walker built**: its contract is covered by tests, with the failing tests written
   first.
3. **Validator recurses** through the walker. Subtask phase files are Status-checked, and
   the failing tests were written first.
4. **Consumers unaffected**: the off-set report, the counts and the phase baseline are
   unchanged.
5. **Folded-in fixes**: Status violations are clamped, and the recency tie is gone.
   Their BACKLOG entries are retired with this task.

## Risk Assessment
### High Priority Risks
- **The walker's contract fits only its first caller.** A contract shaped around
  Workflow alone could force the follow-up to change it for every later caller.
  - **Mitigation**: design it against the audit's known needs of the other callers:
    - Consistency needs `.md` files by `lstat`;
    - `find_children` needs path keys and nums;
    - the aggregators need trap-and-continue;
    - every caller needs no-follow.

    Keep the argument surface minimal, and add options only for a caller that exists.

### Medium Priority Risks
- **Traversal containment**: the recursion adds a symlink-escape surface and an
  unreadable-subtree surface that the flat scan did not have.
  - **Mitigation**: no-follow is the walker's only behaviour. Every entry is `lstat`ed,
    so an unreadable or unsearchable directory is reported rather than skipped.
- **Validator regression on malformed directories**: the module deliberately keeps its
  own classifier (`Workflow.pm:108-117`).
  - **Mitigation**: the name rule stays the caller's, and a subtask whose name does not
    parse is still Status-checked.

## Dependencies
- No external dependencies; Perl core only.
- The follow-up task depends on this one, not the other way round.

## Constraints
- `.cwf/` files are hash-tracked: edits need `script-hashes.json` updates per
  `hash-updates.md`.
- Perl core modules only; `use utf8;`.
- **Not in this task**: migrating Consistency, the aggregators, `SubtaskGate` /
  `find_children` or the `-d` pre-gates. Those are the follow-up's three subtasks, and
  its BACKLOG entry stays open.

## Open Decisions
None open. Recursion scope, the walker and the handling of unreadable directories were
all decided by the owner or in design; the walker's exact contract is a design output.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes, narrowly: the walker
      and its first caller, the Status-violation clamp (same module) and the recency
      tie (one line in another module). The migrations are the follow-up task.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? No. The walker is designed
      against its first caller.

1 signal triggered (below the 2-signal threshold), so no decomposition. The two
folded-in fixes are small and independently testable.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All success criteria met. 1.7 active hours against 5.75 h estimated.

## Lessons Learned
- A Medium estimate for a settled bugfix was about 3× too high; owner decisions, not
  code, took the time.
