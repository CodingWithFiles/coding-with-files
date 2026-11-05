# Staging leak, validate containment, num collisions - Plan
**Task**: 295 (bugfix)

## Task Reference
- **Tracker ID**: internal-295
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/295-staging-leak-validate-containment-num-collisions
- **Baseline Commit**: 1890e2a9138ed5f723ac02a92c6fbc5b9b954709
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Clear three adopter-visible defects before the next release, chosen from a pre-release
backlog sweep for brown-paper-bag and user-friction items:

1. **Staging leak** — BACKLOG "security-review-changeset leaves intent-to-add entries
   staged when its restore hits index.lock". The transient `git add -N` is undone in an
   END block that only warns and exits 0 when the undo fails
   (`security-review-changeset:291`). `cwf-checkpoint-commit` commits the whole index, so
   unrelated files can land in a phase commit.
2. **Validate containment** — BACKLOG "A die in any validator silences the whole
   cwf-manage report". `cwf-manage:977-989` builds every validator's output in one list
   with no containment; one die abandons the whole report, integrity results included.
3. **Task-identifier collisions** — BACKLOG "Task creation does not detect
   task-identifier collisions (task-num or slug)". `/cwf-new-task` accepts an explicit
   `<num>` and no duplicate check exists on that path; since Task 289.2 a tree with two
   tasks sharing a number makes every later enumeration stop with exit 65.

**Why (intent):** each defect hits an adopter without warning: a phase commit silently
carries another task's files; an integrity gate reports nothing at all; a task tree is
created that every helper then refuses. A release should not ship any of them.

**Explicit request:** "create a task to fix 1, 2, and 4" — items 1 (intent-to-add staging
leak), 2 (validator die silences the `cwf-manage` report) and 4 (task-identifier
collisions) from the sweep; then "park 3 for the moment; we'll fix the rest in this task".

**Out of scope (owner decision):** item 3 — `fix-security` and a sha256-mismatched file.
The owner wants a mismatched file quarantined (`chmod 000`), which conflicts with
CwF-on-CwF editing and with `hash-updates.md`; parked for a separate task. This task does
not change `fix-security` behaviour.

## Success Criteria
- [ ] A run of `security-review-changeset` never changes the live index, on any exit.
  (Reworded by owner decision after requirements review; was worded around an
  intent-to-add undo that the design removed.)
- [ ] A validator that dies during `cwf-manage validate` no longer suppresses any other
  validator's results; the failure is reported, naming the validator, and the run exits
  non-zero.
- [ ] Task creation refuses an identifier already in use, naming both the requested and
  the existing identifier, and writes nothing (no directory, no branch).
- [ ] A re-run of task creation for the same task is not refused as a collision.
- [ ] Each fix is covered by a test that fails before the fix; `prove -r t/` is green and
  `cwf-manage validate` is clean.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.3 h · b Requirements: 0.5 h · c Design: 0.5 h · d Implementation plan: 0.4 h
- e Testing plan: 0.3 h · f Implementation: 1.5 h · g Testing: 0.7 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.3 h · **Total**: 4.5 h
**Complexity**: Medium
**Dependencies**: Task 289.2 task-tree invariant (enumeration refuses shared numbers);
`CWF::TaskPath` resolution; `cwf-manage validate` validator set.

## Major Milestones
1. **Requirements settled**: collision identifier scope and the failure posture for each fix decided.
2. **Fixes landed**: three fixes, each with a failing-first test, hashes refreshed in the same commit.
3. **Gates green**: full suite and `cwf-manage validate` clean; the three BACKLOG entries retired.

## Risk Assessment
### High Priority Risks
- **Tests touch the live index or tree**: lock-contention and collision tests run against
  the working repo could stage or create real files.
  - **Mitigation**: every test builds its own temporary repo; none writes to the live
    tree or the live scratch dir.
- **Collision check refuses a legitimate case**: an idempotent re-run of `create`, or a
  subtask whose number shares a leaf digit with an unrelated task.
  - **Mitigation**: a success criterion for the re-run; requirements define collision per
    level of the hierarchy.

### Medium Priority Risks
- **Containment hides a die as a routine violation**: a contained die must not read as a
  normal finding or as clean.
  - **Mitigation**: the die is reported as its own failure category and keeps the exit
    code non-zero.
- **Retry masks a persistent problem**: retrying on lock contention could wait
  indefinitely or swallow a non-lock failure.
  - **Mitigation**: bounded retries, lock contention only; any other failure fails at once.
- **Hashed-file churn**: all three fixes touch hash-recorded scripts.
  - **Mitigation**: refresh each entry in the same commit as its edit (`hash-updates.md`).

## Dependencies
- None external. Single developer.

## Constraints
- Core Perl modules only; POSIX tools only.
- Never relax an existing test to pass.
- No new surface that silences a `cwf-manage validate` signal.

## Open Decisions
- **Collision scope**: which identifiers count — task-num at each level only, or also the
  slug (globally, or within a parent), and the derived branch name `<type>/<num>-<slug>`
  (including branches of deleted tasks)?
- **Freed numbers**: may an explicit `<num>` reuse a number freed by `/cwf-delete-task`,
  given `next-num` never reuses one? How would it be detected once the directory is gone?
- **Existing collisions**: should `cwf-manage validate` also report collisions already in
  the tree, or is the Task 289.2 enumeration refusal (exit 65) enough?
- **Staging-leak retry**: how many retries, at what interval, and which failures count as
  lock contention?
- **Staging-leak backstop**: should `cwf-checkpoint-commit` also refuse to commit stray
  intent-to-add entries, or is fixing the source enough?
- **Validate failure report**: what category and exit code does a contained die produce,
  and does containment also cover the validators run before the list at `cwf-manage:977`
  (`@workflow`, `@consistency`, `@phase_set`, `@security`)?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — ~4.5 h.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes — three unrelated defects.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [x] **Independence**: Can parts be worked on separately? Yes.

Two signals triggered. **Recommendation: do not decompose.** Each fix is about an hour of
work. Three subtasks would triple the phase overhead (24 wf files, three review rounds
per phase) for no isolation benefit. Tasks 292–294 bundled release fixes the same way.
This is put to the owner as a decision.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Items 1, 2 and 4 fixed; item 3 parked by the owner. 2.0 active hours against 4.5 estimated. All success criteria met; see j-retrospective.md.

## Lessons Learned
Plan-phase estimates assume human-paced drafting that active hours do not count; the plan phases took 0.3 h against 2.0 h estimated.
