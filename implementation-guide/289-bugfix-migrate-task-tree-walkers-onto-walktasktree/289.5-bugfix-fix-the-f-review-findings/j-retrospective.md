# fix the f- review findings - Retrospective
**Task**: 289.5 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.5-fix-the-f-review-findings
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-02
- **Review Anchor**: 991ac31c9c5b8d0e0a4588d410186e2d192497df

## Executive Summary
- **Duration**: 0.7 active hours against a 4.5 h estimate (advisory measure)
- **Scope**: parent review items 2–9, as the owner asked. Item 1 was ruled intended.
  Two requirements were amended at c- (FR3, FR5) to simpler routes. Every item is fixed.
- **Outcome**: AC1–AC9 hold. The fixes went beyond the eight findings:
  - Design review found `record-phase-sets` crashing with errno 13 on an unreadable
    task root itself, not only under an unreadable ancestor.
  - Exec review found a crafted-name output injection and a symlinked hook root
    reading as "no hooks".

  All three are fixed.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 289.5` on 2026-10-02 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.2 | 0.0 | −0.2 |
| b Requirements | 0.3 | 0.1 | −0.2 |
| c Design | 0.4 | 0.1 | −0.3 |
| d Implementation plan | 0.3 | 0.1 | −0.2 |
| e Testing plan | 0.3 | 0.0 | −0.3 |
| f Implementation | 2.0 | 0.3 | −1.7 |
| g Testing | 0.7 | 0.0 | −0.7 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.3 | 0.0 | −0.3 |
| Unattributed | – | 0.0 | – |
| Total | 4.5 | 0.7 | −3.8 |

- **Variance**: the active-hours measure counts only interaction time. Most wall-clock
  time went to 25 reviewer agents (five per planning phase and at f-, two at g-) and
  two full suite runs, none of which it counts. The estimate was for whole phases. The
  two are not comparable, and the measure is advisory.

### Scope Changes
- **Additions**:
  - **Root unreadable at exit 1, including the root itself.** The design review
    measured exit 13 on a mode-0000 root, so the root's own walk is now trapped.
  - **The hook walk fails closed in more cases.** It now covers a hook root behind an
    unreadable parent, a symlinked root, and opendir failures the mode check misses.
- **Removals and amendments**:
  - **FR3:** per-task recovery in the deprecated v2.0 status view was dropped.
    `list` fails closed and the run stops, which the design review showed is simpler
    for a near-unreachable case.
  - **FR5:** the unreadable root maps to the existing exit 1, not a new code.
- **Impact**: none on the owner's list. The SLOC target was missed (below).

### Quality Metrics
- **Test coverage**: one fail-first case per AC, seen red before its fix. Regression
  cases are named, and every new branch has a case.
- **Defect rate**: no failure at g-. f- had two test-only corrections (an undecoded em
  dash, and a POD wording match) and one fixture move.
- **NFR3 net SLOC**: +56 against a ≤ +40 target, **missed**. PerlConventions accounts
  for +41: the fail-closed hook walk grew with three review-driven additions.

## What Went Well
- **Fail-first held for every item.** The red list at f- Step 1 matched e- exactly, so
  no fix landed untested.
- **The plan reviews kept the design honest about its reused helpers.**
  - `report_label`'s distinctness rests on the tree invariant.
  - The shared stripper would have loosened the source rules.
  - The "race" in record-phase-sets was the common case (errno 13, measured).
- **Probes settled the questions instead of argument.** The probes showed:
  - File::Find warns on a 0300 directory;
  - it gives no warning on a 0400 directory, whose files then fail `-f` silently;
  - the source walk, not the hook walk, emitted the stray warning.

  The rejection of the `read_task_level` suggestion rests on that probe and on Row 8.

## What Could Be Improved
- **The SLOC target was missed.**
  - Each review round on the hook walk added a fail-closed case, which is right for
    correctness but grows the code.
  - A shared fail-closed walker (the new BACKLOG entry) would let the hook and
    source-rule walks share one implementation and recover the lines.
- **Plan review needed three rounds to converge on D3.** The requirements wrote "report
  per task, keep going" before anyone checked what reaches `list`. The walker already
  catches the common case. Checking the reachable cases before writing an FR would
  have saved a round.

## Key Learnings
### Technical Insights
- **A substring prefix match can be steered.** A filesystem name inside an unrelated
  error can carry the prefix text. Start-anchoring is the rule, and it is recorded in
  BACKLOG `3ed5a306` for the remaining ~10 sites.
- **`stat` and `-d` lie by omission.** They follow symlinks and conflate ENOENT with
  EACCES on an ancestor. `lstat` plus an errno branch is the fail-closed gate.
- **Parsing another module's warning text is fragile.**
  - The parse must match the whole message, because a crafted name can move the split.
  - Its output must be clamped regardless.
  - Pair it with an independent check (mode bits), so either one alone catches the
    failure.

### Process Learnings
- **The fix-forward subtask route works for a review halt.** The parent's over-cap f-
  review produced a defect list, the owner ruled on each item, and the fixes went
  through their own a–j with review at every phase. The parent was never patched
  directly.

### Risk Mitigation Strategies
- **Item 4 widened a contract with one caller.** Listing its callers at design (only
  the deprecated v2.0 view) kept the change small and safe.

## Recommendations
### Process Improvements
- **In requirements, list the reachable inputs before writing an FR's failure
  behaviour.** For example: what can reach this function in an unreadable state, given
  the walker upstream.

### Tool and Technique Recommendations
- **Use small probe scripts in scratch to answer "what does library X do here".** Use
  them before a design claim or a review rejection rests on that behaviour.

### Future Work
Already in BACKLOG; nothing new from this retrospective:
- the source-rule walk failing open (new this task);
- `3ed5a306` (one unreadable handler, start-anchored, eval style);
- the loose task-number patterns;
- `diag_path` C1 controls.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-02
**Sign-off**: CwF maintainer session (owner reviews at parent g-)

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Plans and reviews: `plan-reviews/{requirements,design,implementation}/` and
  `changeset-reviews/implementation-exec/a1199de38e50-1790929083/` in this task
  directory.
- Commits: the checkpoints branch `bugfix/289.5-fix-the-f-review-findings-checkpoints`.
