# Resolve tasks under repo paths with whitespace - Plan
**Task**: 271 (bugfix)

## Task Reference
- **Task ID**: internal-271
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/271-resolve-tasks-under-repo-paths-with-whitespace
- **Baseline Commit**: bacf715e7c764b15de065e48e3d5b29ef14e5b98
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Make CwF function in a checkout whose absolute path contains whitespace: task
resolution and enumeration must succeed, and the whitespace class must stay
reachable by the test suite so a fix cannot regress silently.

**Why (intent):** A checkout under `~/My Documents/`, `/Volumes/Macintosh HD/…` or
any user directory containing a space is enough to break CwF at the *resolution*
layer — early enough that every downstream helper is unreachable rather than merely
degraded. Task 254 measured `cwf-checkpoint-commit: cannot enumerate tasks (not in a
CWF repo?)` for a repo at `<tmp>/my dir/repo` with a space-free task dir. The class
has never been seen in-repo because every fixture builds under `File::Temp::tempdir`,
which yields a space-free path — so the suite cannot currently reach the condition.

**Explicit request:** Backlog entry "CWF fails to resolve tasks under a repo path
containing whitespace" (Very High, bugfix, identified in Task 254 testing-exec).
Its stated scope, verbatim: *"audit the resolution path (`CWF::TaskPath::resolve_arg`/
`resolve_any`, task enumeration, `find_git_root`) for whitespace handling, then sweep
remaining `glob()` calls across `.cwf/scripts` and `.cwf/lib`. Add a whitespace-path
fixture to the suite so the class stays reachable; without one, any fix regresses
silently."*

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A CwF repo whose absolute path contains a space resolves and enumerates its
      tasks with the same results as an otherwise-identical space-free repo
- [ ] A task directory whose slug contains a space is either resolved correctly or
      rejected with a diagnostic that names the real cause — never a misleading
      "not in a CWF repo" or "invalid identifier"
- [ ] Every directory/file enumeration under `.cwf/lib` and `.cwf/scripts` returns
      the same set for a whitespace-bearing path as for a space-free one
- [ ] The test suite exercises the whitespace-path class end-to-end, and reverting
      any single fix makes a test fail (the class is reachable, not merely fixed)
- [ ] `prove -r t/` and `cwf-manage validate` both pass

## Original Estimate
**Effort**: 1-2 days
**Complexity**: Medium
**Dependencies**: None external; touches shared library code every helper loads

## Major Milestones
1. **Reproduce and map**: a failing whitespace fixture that demonstrates the
   resolution failure, plus an inventory of every enumeration site at risk
2. **Fix the resolution layer**: task resolution/enumeration succeeds under a
   whitespace-bearing root, unblocking the downstream helpers
3. **Sweep the remainder**: the other enumeration sites across `.cwf/lib` and
   `.cwf/scripts` behave identically under whitespace
4. **Keep it reachable**: whitespace fixture support in the suite, so the class
   stays covered after this task closes

## Risk Assessment
### High Priority Risks
- **Risk 1**: The resolution path is shared by every helper and hook; a change to
  enumeration semantics can silently alter which tasks are found in the ordinary
  space-free case, breaking the live repo.
  - **Mitigation**: Require behavioural equivalence against the existing suite
    before considering whitespace behaviour; treat any change in the space-free
    result set as a defect, not a side effect.
- **Risk 2**: A partial fix looks green. The Task 254 hardening in
  `cwf-checkpoint-commit` is already correct but unreachable end-to-end because
  resolution fails first; the same shadowing can hide a second layer of breakage
  after the resolution fix lands.
  - **Mitigation**: Drive the fixture end-to-end rather than unit-testing each site,
    and verify each fix is individually load-bearing (revert-one-fails).

### Medium Priority Risks
- **Risk 3**: Whitespace is one member of a wider metacharacter class (`*`, `?`,
  `[`, `$`, backtick, `~`, `{}`). Fixing only the space leaves near neighbours
  broken and invites a repeat task.
  - **Mitigation**: Decide the covered character class explicitly in requirements
    rather than inheriting it from whichever fixture happens to be written.
- **Risk 4**: Fixture paths containing whitespace may interact badly with the
  scratch-dir derivation, hook context injection, and git plumbing in ways
  unrelated to enumeration, producing noisy unrelated failures.
  - **Mitigation**: Scope each observed failure to its layer before fixing; record
    out-of-scope layers as backlog entries rather than absorbing them.

## Dependencies
- No external or team dependencies
- Related backlog entry: "Sweep for `glob()` directory enumeration (csh
  word-splitting class)" — same resolver family; whichever task runs first owns
  the scan, the other reuses it rather than re-deriving it
- Prior art in-repo: the `opendir`/`readdir` fix in `CWF::Validate::Hooks`, the
  max-task-num note at `.cwf/lib/CWF/TaskPath.pm:824`, the Task 254 hardening in
  `cwf-checkpoint-commit`, and the `quote_glob` escaper in `alignment-resolve`

## Constraints
- Perl core modules only; POSIX targets, macOS system Perl must work
- `.cwf` scripts are hash-recorded — changes require a hash update and recorded
  permissions are a ceiling
- Fixture paths must stay inside the sandbox-writable scratch tree
- Existing space-free behaviour is the reference; no regression is acceptable

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Which character class must be handled — space and tab only, or the whole csh
  metacharacter set that `glob()` interprets?
- Is the fix "stop enumerating with `glob()`" (directory reads), "escape the path
  before globbing", or a mix decided per call site?
- Should the fix be centralised in a shared helper that every site calls, or applied
  in place at each site?
- Do whitespace-bearing *task slugs* fall in scope, or only whitespace-bearing
  *repo paths*? (The backlog measured both; only the second is described as "the
  serious one".)
- How does the suite obtain a whitespace-bearing fixture root, given
  `File::Temp::tempdir` never produces one — and does that support belong in the
  shared test helper or per-test?
- Which non-enumeration helpers (status aggregation, artefact application, hooks)
  are in scope for this task versus recorded as follow-ups?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — estimated 1-2 days
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — one concern
      (path handling in enumeration) across several call sites
- [ ] **Risk**: Are there high-risk components that need isolation? No — the risk
      is regression in shared code, addressed by the existing suite
- [ ] **Independence**: Can parts be worked on separately? Partly, but the sweep
      depends on the resolution fix to be testable end-to-end

**Result**: 0 signals triggered — no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met. `glob`-family call sites in `.cwf/lib` and
`.cwf/scripts` now number **zero** (the thirteenth site was deleted rather than
converted). `prove -r t/`: 104 files, 1936 tests, all pass. `cwf-manage validate`: OK.
Delivered within the 1–2 day estimate, but roughly half the work was unplanned:
a live shell-injection path in both status aggregators that this fix made reachable,
and `migrate-v2.1-file-order`, which was dead for every user because it shelled out to
a helper that no longer exists.

All four milestones landed. Milestone 4 ("keep it reachable") is the one that nearly
failed silently — see Lessons Learned.

## Lessons Learned
- **Risk 2 was correct and load-bearing.** "A partial fix looks green" is exactly what
  happened: the red-before-green demonstration passed against *fixed* code twice, once
  because a shared fixture's `use lib` outranked `PERL5LIB`, once because the `*`/`?`
  decoy directories were empty. Its mitigation — verify each fix is individually
  load-bearing — is what exposed both. Keep that wording in future bugfix plans.
- **No risk covered "the fix changes what is reachable".** Both unplanned findings
  answer to that single question, and bugfix planning does not currently ask it. A
  reachability delta is a distinct risk class from a behaviour delta.
- The estimate held, but for the wrong reason: the planned work was smaller than
  budgeted and the unplanned work consumed the slack.
