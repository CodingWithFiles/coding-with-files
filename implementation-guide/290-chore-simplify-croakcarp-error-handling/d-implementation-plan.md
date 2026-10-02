# Simplify croak/carp error handling - Implementation Plan
**Task**: 290 (chore)

## Task Reference
- **Tracker ID**: internal-290
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/290-simplify-croakcarp-error-handling
- **Template Version**: 2.1
- **Review Anchor**: c9e10afe2c03e5ea2e6716cc7091ee7565e421a5
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement Simplify croak/carp error handling following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Decisions
Resolving `a-task-plan.md` § Open Decisions, against `b-requirements-plan.md`:

1. **A type, not a return value.** Every trap already sits around a call whose normal
   return is data (lists, records); a return-value error would need a second channel at
   each of ~15 callers. A typed exception changes only the raise and trap lines.
   `CWF::TaskPath::Unreadable`, a sibling of `BrokenTree` in `.cwf/lib/CWF/TaskPath.pm`
   (NFR3).
2. **One raiser, two trap helpers.**
   - `unreadable($detail, $where)` — builds and dies. `$detail` is run through
     `diag_path` **in the constructor**, so every way out is control-byte-safe (FR1) and
     raise sites stop calling `diag_path` themselves. `$where` defaults to
     `Carp::shortmess('')`, computed inside `CWF::TaskPath` — what `croak` from there
     produces today (FR4 location bullet; under verbose Carp the longmess gains one
     `CWF::TaskPath::unreadable(…)` frame, so the verbose form is not pinned);
     a caller outside `TaskPath` that croaked today passes its own `Carp::shortmess('')`;
     one that died with `"…\n"` passes `''` (no location).
   - `is_unreadable($err)` — `blessed && isa`; false without dying for strings, unblessed
     refs, `undef`, `BrokenTree` (FR2).
   - `trap_unreadable($err)` — `die $err unless is_unreadable($err); return $err->detail`.
     This is the whole common trap shape. Because `BrokenTree` is not `Unreadable`, the
     `rethrow_if_broken` line that precedes each of these traps today becomes redundant
     and goes (the ordering hazard is gone, FR2).
   - Stringification: `"[CWF] TaskPath: unreadable directory: $detail" . ($where || "\n")`
     — the prefix text's one home (FR1, AC1).
3. **Sites that do more than the common shape keep their extra line**:
   `.cwf/lib/CWF/StatusAggregator/Core.pm` keeps `rethrow_if_broken` and its `($!, $?) = (0, 0)` before
   rethrowing a non-unreadable error (uncaught exit code), testing with `is_unreadable`;
   `.cwf/lib/CWF/PhaseSetHistory.pm` (lines 93-95) keeps `rethrow_if_broken` and picks its token with
   `is_unreadable`.
4. **The `$Carp::Verbose` clamp stays.** It is a `local` over the whole of
   `phase_set_from_dir`, so it covers that sub's own `carp $err` (line 490) and the
   carps inside `template_phase_entries` (356, 373, the duplicate-letter report), not
   only the two caller-misuse croaks: under verbose Carp each would print a longmess
   carrying the templates directory and type (reproduced by two reviewers). Removing it
   would fail TC-6b (FR5). The croaks at 318/320 stay `croak` (caller misuse, PBP 176).
   Only change: cut the comment at 462-470 and 482 to one line saying the clamp covers
   the croaks and the carps. The 312-317 "texts must stay literal" rule stays.
5. **Re-raise and never-interpolate sites keep their rule.** `resolve_num`'s trap at
   `.cwf/lib/CWF/TaskPath.pm` 682 calls `trap_unreadable($err)` for its rethrow only and
   **discards** the returned detail (a readdir-derived path); the 689 re-raise keeps its
   wording (`$ancestor_num`, `$base_dir`) and the 684-688 comment stays.
   `.cwf/lib/CWF/Validate/Workflow.pm` 138-140 likewise discards the detail; its 135-136
   never-interpolated rule stays.
6. **Warn-once dedups**: untouched (b-plan § Functional Requirements, out of scope).

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/TaskPath.pm` — add `Unreadable` class, `unreadable`, `is_unreadable`,
  `trap_unreadable` (exported); convert 8 raise sites (lines 195, 198, 234, 356, 358, 385,
  689, 1379) and 5 traps (408, 475, 488, 682, 723); delete `$UNREADABLE_PREFIX`,
  `unreadable_detail` (and its `@EXPORT_OK` entry, line 25) and their comment block
  (152-182). Stale contract comments: 267, 343, 372, 1368 become "dies with a
  `CWF::TaskPath::Unreadable`"; the ordering-hazard comment at 675-680 shrinks to the
  rethrow rule.
- `.cwf/lib/CWF/WorkflowFiles.pm` — raise at 581 via `unreadable(…, Carp::shortmess(''))`;
  569-570 contract comment reworded; clamp comment trimmed (Decision 4).
- `.cwf/lib/CWF/Validate/Workflow.pm` — raise at 124 with `''`; trap 138-139 →
  `trap_unreadable` (Decision 5); 137's ordering-hazard line goes.
- `.cwf/lib/CWF/PhaseSetHistory.pm` — raise at 175 with `''`; token at 94 → `is_unreadable`.
- `.cwf/lib/CWF/StatusAggregator/Core.pm` (180, per Decision 3), `.cwf/lib/CWF/Backlog.pm` (862-863),
  `.cwf/lib/CWF/Validate/Consistency.pm` (100-101), `.cwf/lib/CWF/TaskContextInference.pm`
  (525-527) — traps.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` (305-308),
  `.cwf/scripts/command-helpers/task-workflow.d/delete` (100-102, 220-221),
  `.cwf/scripts/migrations/record-phase-sets` (85-88) — traps; drop the "only an error
  that STARTS with the prefix" comments.
- `.cwf/scripts/cwf-manage` line 32 — comment names `$UNREADABLE_PREFIX`; reword.

### Supporting Changes
- `t/` edits — the only ones FR4 allows. A deleted fully qualified variable still
  compiles and interpolates empty, so every use must go, not be left to "fail":
  - fixtures building a BrokenTree whose name holds the prefix text
    (`t/taskpath.t` 1204-1205, `t/lib/CWFTestShim/BrokenTreeAt.pm` line 28) and the
    `qr/\Q$…UNREADABLE_PREFIX\E/` patterns (`t/taskpath.t` 771, 1035, 1263, 1295, 1331;
    `t/workflowfiles.t` 136; `t/task-workflow-delete-containment.t` 252) → the literal
    text `[CWF] TaskPath: unreadable directory`;
  - the `unreadable_detail` suffix-parsing subtest (`t/taskpath.t` 1307-1324) →
    rewritten against `trap_unreadable` / `->detail`.
- New tests per `e-testing-plan.md` (pinned literal line written **first**).
- `docs/conventions/perl.md` lines 63-67 — shorten to one clause: the listers raise
  `CWF::TaskPath::Unreadable`; trap it with `trap_unreadable`. The "never by parsing"
  warning goes with the hazard.
- Remaining references to the deleted symbols are historical records (`BACKLOG.md`,
  `CHANGELOG.md`, earlier tasks' `implementation-guide/` files) and are left as written.
- `.cwf/security/script-hashes.json` — re-record each edited registered file per
  `.cwf/docs/conventions/hash-updates.md`; restore recorded permissions.

- **Deletes**: $UNREADABLE_PREFIX, unreadable_detail

## Implementation Steps
### Step 1: Pin today's behaviour (before any source change)
- [ ] Add the FR4 pinned-literal test (uncaught raise: text + exit code; one re-worded
      caller) and confirm it passes at baseline.

### Step 2: The type
- [ ] Add `Unreadable` + `unreadable` / `is_unreadable` / `trap_unreadable` beside
      `BrokenTree`; unit tests for the predicate and control-byte cleaning.

### Step 3: Raise sites
- [ ] Convert the 8 `TaskPath` raises and the 3 caller-raised sites.

### Step 4: Trap sites
- [ ] Convert the 5 `TaskPath` traps and the external traps listed above.
- [ ] Delete `$UNREADABLE_PREFIX`, `unreadable_detail` and the comments describing
      the string protocol's hazards.

### Step 5: Carp clamp
- [ ] Trim the clamp comment (Decision 4); TC-6b green unedited.

### Step 6: Tests, gates
- [ ] Update `t/` references; `prove -r t/` green.
- [ ] AC1 grep, plus `git grep -nE 'UNREADABLE_PREFIX|unreadable_detail' -- t/` empty;
      NFR3 line count below 43,099.
- [ ] Hash/permission updates; `cwf-manage validate` OK.

## Code Changes
### Before (`.cwf/lib/CWF/TaskPath.pm` `_descend`)
```perl
my $ok = eval { $level = read_task_level($full); 1 };
unless ($ok) {
    my $err = $@;
    rethrow_if_broken($err);
    die $err unless index($err, $UNREADABLE_PREFIX) >= 0;
    $opt->{on_unreadable}->($child_rel);
    next;
}
```

### After
```perl
eval { $level = read_task_level($full); 1 } or do {
    trap_unreadable($@);
    $opt->{on_unreadable}->($child_rel);
    next;
};
```

### Before / after (a caller that re-words)
```perl
CWF::TaskPath::rethrow_if_broken($err);
die $err unless index($err, $CWF::TaskPath::UNREADABLE_PREFIX) >= 0;
return (undef, "cannot read task directory (" . CWF::TaskPath::unreadable_detail($err) . ")");
# becomes
return (undef, 'cannot read task directory (' . CWF::TaskPath::trap_unreadable($err) . ')');
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Plan Review — implementation

Plan revision reviewed: `ee14d9fac4809c154acddf4cb0ee3a935c2bbbd8`
Run key: `ee14d9fac480-1790932786`

### Security Review

**State**: findings

Summary: removing the Carp-verbose clamp also unclamps three carps inside template_phase_entries, not just the two croaks; and the resolve_num re-raise must not echo the trapped path detail

Report: `implementation-guide/290-chore-simplify-croakcarp-error-handling/plan-reviews/implementation/ee14d9fac480-1790932786/security.md`

### Best-Practice Review

**State**: findings

Summary: turning template_phase_entries' caller-misuse croaks into die-with-newline goes against croak-for-caller-misuse (PBP 176); plan misses the direct V21.pm caller and the sub's croak-contract header comment

Report: `implementation-guide/290-chore-simplify-croakcarp-error-handling/plan-reviews/implementation/ee14d9fac480-1790932786/best-practice.md`

### Improvements Review

**State**: findings

Summary: removing the verbose-Carp clamp re-leaks the templates dir and type through carp's own stack dump (TC-6b would fail) — keep the one-line clamp and leave the croaks alone; also list the stale prefix comments so AC1 and the line saving hold

Report: `implementation-guide/290-chore-simplify-croakcarp-error-handling/plan-reviews/implementation/ee14d9fac480-1790932786/improvements.md`

### Robustness Review

**State**: findings

Summary: dropping the verbose-Carp clamp re-exposes the templates directory and offending type through the carp of the caught error, so the existing verbose test would fail; once the prefix variable is deleted, tests that still use it compile to empty-pattern matches and pass vacuously

Report: `implementation-guide/290-chore-simplify-croakcarp-error-handling/plan-reviews/implementation/ee14d9fac480-1790932786/robustness.md`

### Misalignment Review

**State**: findings

Summary: reuses the BrokenTree typed-exception pattern correctly, but leaves several doc comments naming the deleted unreadable-prefix protocol and under-specifies three test rewrites; removing the Carp verbose clamp may also unclamp the carp itself

Report: `implementation-guide/290-chore-simplify-croakcarp-error-handling/plan-reviews/implementation/ee14d9fac480-1790932786/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–6 were executed as planned. The deviations were review-driven: `diag_path` moved
into the constructor, and the helpers moved beside `is_broken_tree` (f-implementation-exec.md).

## Lessons Learned
"Beside `BrokenTree`" needed to name the subs as well as the package. Only the package
landed there until the misalignment review caught it.
