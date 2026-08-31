# only copy symlink templates warn on non-symlink - Retrospective
**Task**: 262 (bugfix)

## Task Reference
- **Task ID**: internal-262
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/262-only-copy-symlink-templates-warn-on-non-symlink
- **Template Version**: 2.1
- **Retrospective Date**: 2026-08-31
- **Review Anchor**: 9899db5cfe50d05203ffc30707e6cc79719ddead

## Executive Summary
- **Duration**: 2 calendar days, ~2.2h of phase-checkpoint wall time (estimated 0.5 days;
  the estimate was in the right band for the change and wrong about the review rounds).
- **Scope**: Delivered as requested, plus one widening the owner was told about rather than
  asked for permission on (AC2's containment, below). OD-1 and OD-3 stayed out and stayed
  open; the originating `BACKLOG.md` entry survives the task and must not be retired by it.
- **Outcome**: `template-copier-v2.1` now refuses any non-symlink entry in
  `.cwf/templates/<type>/`, names it on stderr, and exits 2 rather than creating a task
  silently missing a phase file. `Files=93, Tests=1604, PASS`; `cwf-manage validate` OK.
  Net production lines **negative** (`Templates.pm` +18, copier −23) — the new behaviour is
  paid for by deleted duplication, not added to it.

## Variance Analysis

### Time and Effort
- **Estimated**: 0.5 days total, complexity Low, "one function in one script".
- **Actual**, by checkpoint interval:
  - Planning (a): ~9 min
  - Requirements (b): ~9 min
  - Design (c): ~22 min
  - Implementation plan (d): ~12 min
  - Testing plan (e): ~28 min
  - Implementation exec (f): ~31 min
  - Testing exec (g): ~11 min
  - Retrospective (j): this phase
- **Variance**: Under the day estimate in absolute terms, but the *distribution* was not the
  predicted one. The plan expected the cost to sit in implementation; it sat in design and
  test planning (50 min combined vs 31 for exec), because the real question was never "how do
  I detect a non-symlink" — it was "which of the three disagreeing entry filters is the rule",
  and that is a design question. The estimate was for the change; the time went on deciding
  what the change was.

### Scope Changes
- **Additions**:
  - **AC2 containment (TC-4/TC-5) run rather than gated on OD-1.** Once `classify_entry`
    became the copier's validity rule, refusing a foreign or absolute symlink target required
    no additional code — *excluding* it would have cost extra. Recorded as a decision, and
    both test blocks carry a comment marking them **provisional on OD-1**: an incidental
    consequence pinned in a test becomes a requirement, and OD-1 has not been decided.
  - **TC-7b**, from the robustness reviewer: the empty-directory arm of the floor.
  - **TC-6 constructed after all**, reversing this task's own "not constructible" call.
- **Removals**: the planned `CWFTest::Fixtures::create_templates_tree` extension, dropped at
  planning once neither new test could reach it (NFR3 — no surface without a caller).
- **Impact**: no timeline effect; the additions were all reviewer-driven and each fell out of
  work already done. The provisional marking is the mechanism that keeps the widening
  reversible rather than permanent-by-default.

### Quality Metrics
- **Test coverage**: AC1–AC11 all covered; 44 new assertions across two files (42 + 2). Line
  coverage untracked — `Devel::Cover` is not core and this project is core-Perl only.
- **Defect rate**: two escaping holes found by changeset security review, in **two rounds** —
  the `g-` round found the `f-` round's fix incomplete. One dead expression
  (`$@ // 'unknown error'`; `$@` is the empty string when unset, never `undef`) found by
  three lenses independently. Zero defects escaped to the suite.
- **Performance**: no benchmark, deliberately — one extra `lstat`-class syscall over ~10
  entries once per task creation would measure scheduler noise. TC-14's exit-status and
  content parity is the evidence that nothing regressed.

## What Went Well
- **The negative line count.** A bug fix that adds a refusal path, a floor, and a new
  diagnostic while *shrinking* production code is the shape to aim for. It happened because
  design asked "which component already knows what a valid entry is" instead of "where do I
  put the check" — the answer was `CWF::Validate::Templates`, and the copier's two private
  predicates could then be deleted.
- **The red run was recorded before the green one.** 14 planned failures, evidenced, then
  fixed. The 15 hash-manifest failures that appeared mid-change were recorded as the
  integrity check working, not smoothed away.
- **Review lens overlap did real work, and independently.** Three lenses found the `//` bug
  from three different directions. That is convergence, not redundancy.
- **The provisional-test convention.** Marking TC-4/TC-5 as contingent on an undecided owner
  question, with an explicit "delete these two blocks if OD-1 lands the other way", is a
  cheap way to take a free consequence without silently converting it into a contract.

## What Could Be Improved
- **A verdict with nothing behind it crossed a phase boundary.** All five
  `implementation-exec` review sections carried `**State**: findings` and no summary line, so
  the next phase's reviewers received five blanks. The prose dispositions existed — in `f-`,
  where the next phase does not look. This is a **process gap in the exec skills**, not an
  authoring slip: the recorded section format has no place for the summary that
  `cwf-agent-shared-rules.md` asks for. Worked around by transcribing all five into `g-` by
  hand; the underlying gap is unfixed. → backlog.
- **A security fix was declared complete when it was half done.** Round 1 escaped `$type`
  into the reported path; `$type` stayed raw in all three `fix` strings, which
  `cwf-manage:690` prints unescaped. It was safe only by an unstated split between two
  callers — and "make `validate` honour the project's configured types" is an obvious next
  change that would have silently broken it. The lesson is not "escape more"; it is that a
  fix resting on an invariant **no file states** is not a fix.
- **"Not constructible" was reached too quickly.** TC-6 was foreclosed on the grounds that a
  real `readlink` failure needs root or a race. True — but TC-6's subject was the copier's
  *translation* of a module `die`, not the production of the trigger. Confusing the trigger
  with the property under test cost a coverage gap that a reviewer had to reopen. The dead
  `//` expression lived on exactly that uncovered path.
- **My own prose overclaimed twice** — "the containment hole is now closed" (it is closed at
  the type-directory hop only) and the round-1 escaping claim. Both were caught by review
  rather than by me.

## Key Learnings

### Technical Insights
- **The pool hop is still open, and the guard that covers it is in the wrong phase.**
  `-f $pool_file` follows symlinks, and nothing on the *creation* path checks that
  `pool/<name>` is itself a regular file. Today it is safe because
  `cwf-check-tree-symlinks` refuses absolute and `..`-escaping targets across the whole tree
  at install/update **laydown**. Any future path that populates the pool without that guard —
  a manual `cp`, a vendored tarball — reopens it. The belt-and-braces
  (`-f $pool_file && !-l $pool_file`) was raised, not taken: it is an owner decision.
- **A refusal is transient; the task it produces is permanent.** `template_phase_entries`
  still counts the refused phase, so a task created before the tree was fixed reports as
  incomplete forever. This wrong-target class is **new** — those entries used to be copied,
  so copier and derivation used to agree. Recorded as a third leak bullet in
  `central-template-pool.md`.
- **`use lib "$FindBin::Bin/../../lib"` outranks `PERL5LIB`.** A stub for TC-6 must be planted
  in the *copied* tree and the *copied* helper invoked. `make_repo` already builds a writable
  private copy, so this was a different invocation rather than a new fixture.

### Process Learnings
- Estimation was accurate on total but wrong on shape. For a change whose difficulty is
  "which existing rule applies", budget the design phase, not the exec phase.
- The exec-phase MAP's value here was in the *disagreements* it surfaced (the floor asserting
  a cause it had not established; the AC9/AC3 exit-status asymmetry) more than in the
  defects. Both were correct-but-unexplained code that a reader would have "fixed" wrongly.

### Risk Mitigation Strategies
- **Risk 1 (regression on the live creation path)** — mitigated as planned. The FR5
  differential was re-run after *every* round of changes, including after each escaping fix,
  which is what made "`_escape` is a no-op on the real type names" an observation rather than
  an assertion.
- **Risk 2 (scope creep into the enumerator reconciliation)** — held. OD-1 and OD-3 are still
  open, still owner-owned, still in the backlog entry.
- **Unexpected**: the hash-manifest drift firing twice. Not a risk, a working gate — but worth
  naming so a future task does not read 15 red assertions as a regression.

## Recommendations

### Process Improvements
- **Give the exec skills' recorded review sections a summary line.** A section carrying only
  `**State**: findings` is a verdict with nothing behind it, and it is what crosses to the
  next phase. Backlogged.
- **When declaring a test impossible, name the property separately from its trigger.** An
  untriggerable cause does not imply an unobservable effect; a stub often separates them.

### Tool and Technique Recommendations
- The **provisional test block** (a test comment naming the open decision it is contingent on,
  and what to delete if that decision lands the other way) is worth reusing wherever a design
  choice hands you a free consequence before the owner has ratified it.

### Future Work
- **OD-1** — filter the copier's a–j candidates through `CWF::WorkflowFiles::phase_entry_name`
  and fail on a mismatch. Open owner decision; would subsume the backlog entry's step 2.
  TC-4/TC-5 are provisional on it.
- **OD-3** — the duplicate-letter invariant `security-review-changeset:775` asserts and
  nothing enforces. Open.
- **The pool hop** — `-f $pool_file && !-l $pool_file` at creation time. Open.
- **`t/validate-templates-classify-entry.t` exists for a reason that has expired.** It was a
  separate file because importing `classify_entry` into `t/validate-templates.t` would have
  died at Exporter import against the unmodified module and bailed the AC5/FR5 control. The
  name is exported now. **Decision taken here: the file stays.** Merging it would edit the
  byte-identical control this task pinned, to save one file — the wrong trade. Recorded so it
  is an explicit choice rather than the silent permanence that a file created for a spent
  reason usually earns.
- **Share the subprocess test harness across the whole `t/` suite** — backlogged during this
  task, then widened from three files to seven on owner instruction.

## Status
**Status**: Finished
**Next Action**: Task complete — merge to main
**Blockers**: None. OD-1, OD-3 and the pool-hop guard remain open owner decisions, out of
this task's scope; the originating `BACKLOG.md` entry survives this task and must not be
retired by it.
**Completion Date**: 2026-08-31
**Sign-off**: The maintainer

## Archived Materials
- Planning: `a-task-plan.md` … `e-testing-plan.md`; plan reviews in `plan-reviews/`
- Execution: `f-implementation-exec.md`, `g-testing-exec.md`
- Changeset review reports: task scratch dir, `<reviewer>-review-output-<phase>.out`
- Commits: `cec6906a` (a) … `9899db5c` (g), `5e4adb30` (backlog widening); baseline
  `07f4d48c`. 31 files changed, +4287/−180.
