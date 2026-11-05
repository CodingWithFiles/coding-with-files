# Simplify croak/carp error handling - Implementation Execution
**Task**: 290 (chore)

## Task Reference
- **Tracker ID**: internal-290
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/290-simplify-croakcarp-error-handling
- **Template Version**: 2.2
- **Review Anchor**: 1cdc3001281934283bc6660180ce2573b3c41b4c
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Step Results

### Step 1: Pin today's behaviour
- **Actual**: `t/unreadable-error.t` TC-1 (uncaught `list_task_dirs`: exact stderr, exit 13)
  and TC-2 (`record-phase-sets`: exact stderr, `EX_USAGE`) written and green at baseline,
  before any source change. Afterwards only their subtest names changed (an em dash
  printed as mojibake); no asserted text changed.

### Step 2: The type
- **Actual**: `CWF::TaskPath::Unreadable` beside `BrokenTree`; `unreadable`,
  `is_unreadable`, `trap_unreadable` exported. TC-3, TC-4, TC-6 and TC-7 added to
  `t/unreadable-error.t`.

### Step 3: Raise sites
- **Actual**: 8 TaskPath raises; `WorkflowFiles::list` with `Carp::shortmess('')`;
  `Validate/Workflow` and `PhaseSetHistory` with `''`. Raise sites no longer call
  `diag_path`; the constructor does.

### Step 4: Trap sites
- **Actual**: 5 TaskPath traps; Backlog, Consistency, TaskContextInference,
  Validate/Workflow, cwf-checkpoint-commit, delete (×2) and record-phase-sets reduced to
  `trap_unreadable`; Core.pm and PhaseSetHistory use `is_unreadable` and keep
  `rethrow_if_broken` (Decision 3). `$UNREADABLE_PREFIX`, `unreadable_detail`, their
  export and the comment block are gone; contract comments, `cwf-manage:32` and
  `docs/conventions/perl.md` reworded.
- **Caught in passing**: in `_list_or_warn` the trap could not sit inside the
  `warn … unless $_warned_unreadable{$dir}++` expression, because a repeat for the same
  directory would then skip the rethrow. It runs first, unconditionally.

### Step 5: Carp clamp
- **Actual**: the clamp is kept. Its 9-line comment and the line-482 aside were cut to
  two lines. TC-6b passes unedited.

### Step 6: Tests, gates
- **Actual**: the `t/` references now use the literal text. The `unreadable_detail`
  parser case is dropped, and the locked-directory case asserts through
  `trap_unreadable` (TC-9). An extra `is_unreadable` assertion in `t/workflowfiles.t` was
  reverted because that subtest has a fixed plan; TC-3 covers it.
- `prove -r t/`: PASS (147 files, 2967 tests).
- AC1 grep: only the renderer (`TaskPath.pm:636`). The `t/` grep is empty.
- NFR3: 43,063 lines, down 36 from 43,099 (after the review fixes below).
- 12 registered files re-recorded (sha256 only, no permission changes);
  `cwf-manage validate` OK.

### Review fixes
- `diag_path` moved into `Unreadable::new`, so the type itself guarantees the cleaning
  (security). This now matches d-plan Decision 2's "in the constructor".
- `unreadable` / `is_unreadable` / `trap_unreadable` moved beside `is_broken_tree`, and
  `is_unreadable` documented (misalignment).
- The `unreadable` header now says that a raise site outside `CWF::TaskPath` passes its own
  `Carp::shortmess('')` or `''`, and that `$where` is never filesystem-derived
  (best-practice, robustness, security).
- `t/unreadable-error.t` now loads `Scalar::Util` explicitly.
- Re-gated: `prove -r t/` PASS, `cwf-manage validate` OK, AC1 grep clean.
- **For the owner**: an open BACKLOG entry, "One unreadable-directory handler in
  TaskPath, not one per caller", asks for what this task delivers. It still names the
  deleted symbols. The part still open is the `eval { …; 1 } or` form, which some traps
  here still read from `$@`. Trim it to that, or retire it at j-.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/290-chore-simplify-croakcarp-error-handling/changeset-reviews/implementation-exec/1cdc30012819-1790969739/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/290-chore-simplify-croakcarp-error-handling/changeset-reviews/implementation-exec/1cdc30012819-1790969739/best-practice.md`

### Improvements Review

**State**: no findings

### Robustness Review

**State**: findings

Report: `implementation-guide/290-chore-simplify-croakcarp-error-handling/changeset-reviews/implementation-exec/1cdc30012819-1790969739/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/290-chore-simplify-croakcarp-error-handling/changeset-reviews/implementation-exec/1cdc30012819-1790969739/misalignment.md`

## Blockers Encountered

None.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The unreadable-directory error is a `CWF::TaskPath::Unreadable` object. It has one raiser,
one predicate and one trap, and it is told apart from other errors by type everywhere.
The prefix variable and the suffix parser are gone. Operator-visible text and exit codes
are pinned unchanged by TC-1 and TC-2. The net reduction is 36 lines.

## Lessons Learned
- Folding a trap into a `warn … unless $seen{$k}++` expression hides it behind the
  dedup. Trap first.
- Review lens headings must be level 2. `###` under an umbrella heading made
  `cwf-set-status` refuse `Finished`.
- The owner retired the overlapping BACKLOG entry at j-. The residual `$@`-tested traps
  are not worth converting on Perl ≥ 5.14.
