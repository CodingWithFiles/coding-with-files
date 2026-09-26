# The 223 residue and the two live defects - Plan
**Task**: 275.2 (bugfix)

## Task Reference
- **Task ID**: internal-275.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.2-one-section-extent-function-and-the-223-residue
- **Baseline Commit**: be71192510a14c3a1659469b39ced09ea70e1157
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

<!-- Two notes on this block, both deliberate:
     1. The Branch field as generated read `bugfix/275.2-One section-extent function and
        the 223 residue` — the raw description, not the slug. That is the TemplateCopier
        subtask-slug defect already filed in BACKLOG. Corrected here.
     2. The branch and directory slug still say "one-section-extent-function". After the
        scope split below that is half wrong — the section-extent convergence moved to
        275.3. The slug is NOT renamed: the branch is recorded as this task's identity in
        commits already made, and a rename would break that record for a cosmetic gain.
        The title above is corrected; the slug is knowingly stale and this comment is the
        record of why. -->

## Goal
Correct the two defects the withdrawn Task 223 doc review left behind — a preserved report
that misreports whether its changeset was reviewed, and a diagnostics path that fails
silently — and sweep every recorded argument that still rests on that withdrawn review.

**Why (intent):** Parent Task 275 closed the review-cap deferral loop but landed only part
of its plan. Two of the remaining items are **wrong output today**, not tidying:
`review-report-preserve` derives its `Over cap` header from an artefact Task 275.1 stopped
writing, so it stamps `Over cap: no` onto every preserved report, over-cap ones included —
including the fifteen this task's own plan reviews just produced. And
`subagentstop-changeset-review-capture` resolves its diagnostics log against the git root,
so in a git repository without `.cwf/` every diagnostic vanishes with no signal — a defect
in a fix Task 275.1 itself shipped. Alongside them sit skill instructions and code comments
arguing from a premise that no longer exists, two of which are not merely stale but
**inverted**.

**Explicit request:** the parent plan's remaining steps **S4** and **S5**, plus the
diagnostics defect recorded as `S2` in Task 275.1's testing round. **Scope narrowed by owner
decision** (see below): S4 — the section-extent convergence — moves to **275.3**. This task
carries S5, the diagnostics fix, and the `Over cap` correction.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## The scope split, and the three decisions behind it

All three were put to the owner at the end of the first planning pass and answered. They are
recorded here because the plans below were written before them and revised after.

- **OD-C — split, and this task takes the sweep.** The parser convergence (the section-extent
  function, its call sites and its records) becomes **275.3**; this task keeps the `Over cap`
  correction, the diagnostics fix and the doc-review sweep. Rationale: the two halves have
  different risk profiles — the parser half carries every integrity and silent-failure risk,
  while this half fixes defects that are wrong *today* — and a single exec phase covering both
  would be one review window of ~20 files, against a parent that breached at 1140 lines.
  **The argument that previously held the split shut was withdrawn as false**: it claimed
  splitting leaves a stale hash-manifest window, but `script-hashes.json` carries 128
  per-path entries and a partial refresh leaves every other entry correct. That claim had
  been carried unchecked through three plan files.
- **OD-B — the over-cap fact is recorded positively, not re-derived.** Adopted. See FR1.
- **OD-A — `section_extent` is not built.** Decided, and **the decision travels with the work
  to 275.3**: the codebase already has section handling (`CWF::MarkdownParser`'s
  `section_bounds`, `has_section`, `find_field_line`, `fence_map`), and a third entry point
  converges nothing. Recorded here so 275.3 inherits the decision rather than re-opening it.

## Success Criteria
- [ ] A preserved review report states the over-cap fact of the run that produced it, or
      states that the fact is unknown — never a measured negative it did not measure, and
      never inferred from the absence of a record.
- [ ] A diagnostic written by the changeset-review capture hook either reaches a destination
      or its loss is signalled; it is never silently discarded, and it never lands inside a
      repository other than the one the hook fired in.
- [ ] No committed instruction, comment or recorded argument still reaches its conclusion
      through the withdrawn doc-review premise, across all five artefact classes — verified
      against an enumerated candidate set, not a string search.
- [ ] Every record this task falsifies is corrected in the same commit as the behaviour, and
      the integrity manifest is refreshed there too.

## Original Estimate
**Effort**: 1 day
**Complexity**: Medium
**Dependencies**: Task 275.1 (landed, `be711925`). No dependency on 275.3 — the two halves
share no code.

## Major Milestones
1. **The over-cap fact is produced and consumed positively**: the producer records it
   unconditionally in the block it already assembles; the consumer reads it with one anchored
   match, and absence of the record never yields `no`.
2. **Diagnostics are bounded, and their loss is bounded too**: a two-tier destination that
   never writes outside the repository the hook fired in, walked at append rather than
   resolved at load, advancing on a failed write and not only on a pre-flight test — and with
   exhaustion of both tiers an **accepted, recorded** loss rather than a signal nobody can see.
3. **The residue is swept against a closed denominator**, with the two inverted arguments
   corrected and the generated output checked, not just the source.
4. **Records and gates**: falsified single-home records corrected in-commit, manifest
   refreshed, suite green, `validate` clean.

## Risk Assessment
### High Priority Risks
- **R1 — Re-sourcing the `Over cap` field reinstates a fail-open one source along.** The
  obvious substring match would flip the field on the artefact's own legend line, on a diff
  hunk touching the docs that describe the record (this task edits several), or on a
  preserved report quoting it.
  - **Mitigation**: OD-B removes the inference entirely — the producer records the fact
    positively, so the consumer matches one anchored, whole-line record rather than reasoning
    from absence. What remains is a grammar, not a deduction.
- **R2 — The diagnostics fix writes across a repository boundary.** The obvious reading of
  the defect ("treat a root without `.cwf/` as no root") selects exactly the throwaway-repo
  case that `t/` exercises and routes it into this checkout — which the hook's own comment
  records as the reason the fallback was demoted in the first place.
  - **Mitigation**: two tiers only, neither of which leaves the firing repository or this
    checkout; the script-relative fallback is removed; asserted by a test running the real
    hook against a genuine temp repo.

### Medium Priority Risks
- **R3 — The sweep has no pass condition.** Its scope is semantic ("every argument resting
  on the doc review"), and the convention it would naturally borrow is a rename checklist
  whose method is a string grep — the method this sweep declares insufficient.
  - **Mitigation**: an enumerated candidate set recorded as the acceptance's denominator;
    only the convention's generated-output step is borrowed.
- **R4 — The exhaustion signal may be invisible.** "A hook's stderr reaches the session
  transcript" is an assumption, not a recorded fact.
  - **Closed by decision, not by measurement** (was OD-D; see [c-](c-design-plan.md) D5). The
    only method of measuring it reads the session transcript, a dependency this subsystem has
    already rejected, so a result would have been true of one Claude Code build. **No signal
    ships**: exhaustion loses the line, the loss is recorded, and the trigger is bounded —
    it needs the scratch base itself unusable, in which state no report was captured and the
    phase already reads `capture-absent`.

## Dependencies
- Task 275.1 (`be711925`) — landed; this task branches from it.
- **Not** dependent on 275.3. The parser convergence and this sweep share no code; `TaskState.pm`
  is touched by 275.3 only.

## Constraints
- Perl core modules only; POSIX-only; `use utf8;` in every Perl file under `.cwf/`.
- Every hash-registered file touched is re-hashed in the same commit — standing project
  policy (`.cwf/docs/conventions/hash-updates.md`), restated once here because Task 147
  recorded the cost of leaving it implicit.
- `append_diagnostic`'s recorded "never dies, never warns" contract is **not** changed: it is
  shared by four hooks, three of which are outside this task.
- Forward-only; single-developer tooling on linear git.

## Open Decisions
**None open** — OD-A, OD-B and OD-C were the task's open decisions and all three are answered
above. Two questions are deliberately deferred with their answers recorded rather than left
implicit: whether `max-lines: 2000` stands as standing policy (an owner question inherited
from 275.1, not blocking this task), and whether the `RealBin`/`Bin` divergence should be
swept across ~40 sibling helpers (a follow-up, and it belongs to 275.3's half).

## Decomposition Check
- [ ] **Time**: >1 week? No — 1 day.
- [ ] **People**: >2? No.
- [ ] **Complexity**: 3+ distinct concerns? No — two, and they are small: two defect fixes
      plus a documentation sweep. The split removed the third.
- [ ] **Risk**: high-risk components needing isolation? No. R1 and R2 are bounded and both
      are closed by a stated mechanism rather than by care.
- [ ] **Independence**: separable? The sweep is separable from the two fixes, but at this
      size separating them would cost more in workflow overhead than it saves.

**Assessment**: no signals fire after the split. This is now a right-sized task, which is
itself evidence the split was the correct call.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 275.2
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All four success criteria were met in one day, within the estimate. See
[j-](j-retrospective.md).

## Lessons Learned
The false "stale manifest window" claim was carried through three plan files unchecked. A
claim that blocks a decision is checked against its source at the first pass.
