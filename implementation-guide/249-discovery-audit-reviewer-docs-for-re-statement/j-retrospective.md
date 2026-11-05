# Audit reviewer docs for re-statement - Retrospective
**Task**: 249 (discovery)

## Task Reference
- **Task ID**: internal-249
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/249-audit-reviewer-docs-for-re-statement
- **Template Version**: 2.2
- **Retrospective Date**: 2026-08-22

## Executive Summary
- **Duration**: ~1.6 hours wall-clock across ten checkpoint commits (15:52 → 17:26,
  2026-08-22). No day-scale estimate was recorded, so the variance below is stated
  against *phase count*, not against a duration.
- **Scope**: Planned as an audit of restatement across the reviewer corpus, with the
  withheld-Bash paragraph as the worked de-duplication case. Delivered that, and
  delivered a conclusion the plan did not anticipate: **de-duplication is not the
  lever**. The tree change shrank to five deletions plus one clause; the findings
  became the deliverable.
- **Outcome**: Success, with one criterion explicitly unmet and recorded as unmet
  (FR6's "one statement"), and one test case recorded UNRUN rather than passed.

## Variance Analysis

### Time and Effort
No per-phase estimates were recorded in `a-task-plan.md`, so there is no estimate to
vary against. What the commit timeline does show is a **re-planning loop**:

| Phase | Commits | Note |
|---|---|---|
| a-task-plan | 1 (15:52) | |
| b-requirements-plan | 1 (15:57) | |
| c-design-plan | 2 (16:05, 16:32) | re-run to add the elective-tier lever |
| d-implementation-plan | 2 (16:11, 16:38) | re-run to carry D7's levers into exec |
| e-testing-plan | 2 (16:12, 16:39) | re-run to add the elective-lever probe |
| f-implementation-exec | 1 (17:14) | |
| g-testing-exec | 1 (17:26) | |

The c/d/e triple was executed twice. That is the single largest time cost in the task,
and it is **not** waste: the first pass planned a de-duplication exercise, and the
measurement taken during it showed de-duplication could not pay. The re-plan is what
turned a doomed edit into a useful audit. The lesson is about *when* the measurement
happened, not that it happened — see Process Learnings.

### Scope Changes
- **Additions**
  - **Elective-tier lever analysis (E1/E2/E3)** — added at the c- re-run. Not in the
    original plan; became the task's main finding.
  - **Test repair (Step 5a of `f-`)** — unplanned. `prove -r t/` went red because
    `t/exec-changeset-reviewers.t` asserted the *presence* of the paragraph being
    deleted. The plan's file list came from `script-hashes.json` plus a grep of
    `.claude/` and `.cwf/`, and never swept `t/`.
  - **All-17 four-part-test table (Step 4a of `f-`)** — the per-source E2 feasibility
    assessment, needed to bound the lever rather than assert it.
- **Removals**
  - **The byte justification for the residual edit** — priced in full and *withdrawn*.
    Net delta across one reviewer MAP is ≈ +15 tokens, net zero within estimate error.
    The edit stands on single-sourcing (FR4), not on token cost.
  - **FR6's "one statement"** — not achieved, and recorded as not achieved rather than
    quietly redefined. Agent-body copies went 5 → 0, but four statements of the rule
    survive across two audiences (two elective, two maintainer-facing).
- **Impact**: Scope moved from "edit the tree" to "measure, then edit the little that
  is justified". The tree diff shrank; the record grew.

### Quality Metrics
- **Tests**: `prove -r t/` PASS — 89 files, 1,424 tests. TC-1..TC-14: 12 PASS,
  1 PASS-with-deviation (TC-7), **1 UNRUN (TC-8)**, 0 FAIL.
- **Integrity**: `cwf-manage validate` OK. Six hash entries refreshed in-diff;
  `cwf-agent-shared-rules.md` refreshed twice (once after the wording correction),
  final sha256 `734e32de`. All six edited files back at recorded `0444`, none raised.
- **Review coverage**: ten reviewers across two MAPs (5 implementation-exec, 2
  testing-exec, plus the plan-review MAPs). Every MAP reconciled with `--expect`;
  no `missing:`, no `capture-absent`. **Every finding was acted on; none rejected.**
- **Defects found after the change was believed complete**: three (the red suite, the
  assertion that could not fail, the broken citation). All three were found by a gate
  or a reviewer, none by chance.

## What Went Well

- **The measurement was allowed to overturn the plan.** The task was seeded to
  de-duplicate, measured that de-duplication recovers under 1k tokens against a
  ~49,000-token reviewer, and re-planned rather than proceeding to a change that
  would have looked productive and paid nothing.
- **Verification by mutation, not by inspection.** After fixing TC-C1a's
  can-never-fail assertion, deleting the substitute from the real file showed the fix
  was *still* too loose — the capture ran into tier 4's "never as substitutes for
  Read/Grep/Glob". Only bounding at the next numbered tier made all three assertions
  fail as they must. Reading the fixed regex would have concluded it was correct.
- **Findings were kept with their corrections rather than dropped.** Where a
  reviewer's charge was partly wrong (the "resident" classification), the record
  states both the charge and the correction, on the ground that the reviewer was right
  that the resulting bias favours the option the audit rejected — so the conclusion
  survives its own error.
- **Three planning claims were falsified against the tree and recorded as falsified**:
  hop-3 closure does not hold; the five copies were reworded, not byte-identical; and
  the "Supersedes" ground 3 was false (`cwf-agent-shared-rules.md:54` already carried
  the caveat — resident, but not co-located).
- **`cwf-markdown-reader` was used by the test itself** rather than a hand-rolled
  regex, in the very file that tells agents to use it. `^## ` inside a fenced block is
  not a heading, and this file carries fenced blocks.

## What Could Be Improved

- **The plan's file list was built from the wrong index.** `script-hashes.json` plus a
  grep of the instruction tree does not include `t/`. Deleting text that a test asserts
  the presence of is a foreseeable failure, and the sweep that would have caught it is
  one `grep -rn` over the whole repo, not over the two directories being edited.
- **Narrowing a test's scope was mistaken for closing its hole.** TC-C1a's
  substitute-naming assertion was scoped to the section and satisfied by tier 1's own
  "Built-in tools — Read …, Grep, Glob". This is the **same defect class the task had
  already recorded catching once** in its first test attempt. Narrowing from file to
  section reduced the surface without anchoring to the clause.
- **A skip was nearly left where a failure belongs.** TC-C1a was guarded by
  `skip_all` on the reader's exec bit. A clamped bit — a live operational condition in
  this repo, since recorded permissions are a ceiling and `fix-security` clamps to it —
  would have retired the sole positive gate into a skip that reads like a pass.
- **A five-reviewer MAP did not catch a broken citation.** `CLAUDE.md § "Quality
  Gates"` does not exist in the project file; that rule lives in the user's global one.
  TC-10 caught it. `SectionRefs` does not scan `implementation-guide/**`, so nothing
  else would have.
- **The elective-tier measurement arrived late.** Had it been taken in the b- or first
  c- pass, the c/d/e triple would have been planned once, not twice.

## Key Learnings

### Technical Insights
- **Resident surface is not where reviewer cost lives.** Per reviewer: 10.5–13.5 kB
  resident, against **113,857 B of elective tier behind a ~6.2 kB index**. Perfect
  de-duplication of the resident tier recovers < 1k tokens ≈ **2%** of the ~49,000
  measured at Task 248. Any future "reviewers carry too much" task should start at the
  elective tier.
- **The three levers, priced:**
  - **E2 (fetch a named section)** — confirmed but bounded. Only 8 of 17 sources carry
    a nameable `## Convention` heading. `glossary.md` (18,351 B, 16% of the tier) fails
    criterion 1 and caps the ceiling. `hash-updates.md` needs **six** sections (worse
    than the design's estimated four) and `commit-messages.md` five, both failing
    criterion 4. Convertible remainder ≈ 70 kB; ceiling ≈ 13k tokens.
  - **E3 (inline the body)** — rejected with figures. Moves ~6.4 kB *from* elective
    *into* resident, roughly doubling an index whose whole purpose is to be small, and
    it is the worst of the three on the trust boundary.
  - **E1 (fetch fewer files)** — unmeasurable from static evidence; recorded as such,
    with its failure mode named (an applicable source that silently did not load).
- **A test that cannot fail is testing nothing, and reading it will not tell you.**
  Mutation is the check. Delete the thing the assertion claims to gate and re-run.
- **Byte arithmetic can invalidate its own conclusion.** The single-sourcing case for
  the edit was independently sound; the token case was not, and pricing it in full is
  what revealed that.

### Process Learnings
- **Measure before planning the edit, not during it.** The re-planning loop is the
  cost of taking the decisive measurement in the c- phase rather than the b- phase.
  For any task whose premise is "X is expensive", the first phase after the goal should
  establish X's size.
- **A gate that only checks part of what it claims is worse than no gate.** The
  withheld-Bash guard first landed in `t/exec-changeset-reviewers.t`, whose `@LENSES`
  is a hardcoded three — it gated three of the five edited definitions while reading as
  though it gated all of them. Moving it to `t/reviewer-report-contract.t`, which
  derives all ten definitions from `CWF::Common::changeset_reviewers()`, is the pattern:
  **gates belong where the roster has one owner.**
- **Session-cached definitions bound what a task can verify about itself.** The five
  reviewers of this task's own MAP ran from pre-edit definitions. TC-8 is therefore
  recorded **UNRUN**, not passed — the honest state — and carried to `BACKLOG.md` with
  a method. It will ride along free on the next exec MAP in any later session. This is
  the second consecutive task (Task 248's "Still open") to end with a fresh-session
  check outstanding.

### Risk Mitigation Strategies
- **Effective**: the "editing hash-tracked files" mitigation (reconcile in-diff, never
  as cleanup) held — hashes were refreshed twice, in-diff both times, and `validate`
  never went red. The "session-cached definitions" mitigation held, in that the result
  was declared unrunnable rather than reported as a cached pass.
- **Effective, and load-bearing**: "repetition that is load-bearing" forced a stated
  reason for every keep. Three of nine sites were kept on that ground.
- **Unanticipated**: the test-suite dependency on the deleted text. No risk named the
  test tree. Add "what asserts the *presence* of what I am deleting?" to the deletion
  checklist.
- **Partly missed**: "before/after is confounded" was mitigated for changeset size but
  not for the possibility that the measured quantity would turn out to be the wrong
  quantity. It was.

## Recommendations

### Process Improvements
- Before deleting any text from the tree, `grep -rn` the **whole repo**, `t/` included,
  for the string being removed. A source-tree grep is not a sweep.
- When a test is narrowed to close a hole, verify by mutation before believing it.
- Prefer a reddening assertion to `skip_all` for any check that is the *only* gate on
  its property. A skip on an environmental precondition that this repo actively creates
  (clamped permissions) is a pass in disguise.
- For any task premised on a cost, take the cost measurement in the requirements phase.

### Tool and Technique Recommendations
- `cwf-markdown-reader` inside tests, for any assertion over a Markdown structure that
  contains fenced blocks — already convention for agents, worth stating for `t/`.
- The four-part partial-read test (`subagent-tool-selection.md` § "Reading part of a
  file, not the whole of it") worked well as a **per-source screening table**, not just
  as a per-instruction rule. Criterion 4 (clears the turn cost) is what disqualified the
  multi-section sources, and it would not have surfaced from prose reasoning.

### Future Work
Seven items were recorded in `BACKLOG.md` during the exec phases (recorded immediately,
per the async-backlog rule, not deferred to here):

| Item | Priority |
|---|---|
| Elective-tier fetch levers (E1/E2/E3) | High |
| Unrun — behavioural check that a narrow-grant reviewer neither requests Bash nor errors | Medium |
| The four-tier reviewer-context vocabulary is in circulation but unglossed | Low |
| Hop-3 closure fails | Low |
| Design-alignment row (cross-referenced to Task 239) | Low |
| `SectionRefs` boundary (cross-referenced to Task 248's High item) | Low |

No new item was needed at this retrospective. The one candidate — that `SectionRefs`
does not reach `implementation-guide/**` — was already filed during `f-`, and filed
better: as a **boundary, not a gap**, with the reason the exclusions are intent (a
wider scope would fail an adopter's `validate` on text the convention never bound).
The retrospective added the missing half instead: **evidence the boundary's cost is
real**, since TC-10's hand-run pass caught a broken citation that a five-reviewer MAP
had already let through.

## Status
**Status**: Finished
**Next Action**: Task complete — merge to main (see below)
**Blockers**: None identified
**Completion Date**: 2026-08-22
**Sign-off**: Completed under the CwF workflow by the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md`, `b-requirements-plan.md`, `c-design-plan.md`,
  `d-implementation-plan.md`, `e-testing-plan.md` (c/d/e each re-executed once)
- Execution: `f-implementation-exec.md` (commit `5dd0fd0`),
  `g-testing-exec.md` (commit `5a30e39`)
- Checkpoints: preserved on the task's checkpoints branch, one commit per phase
- Backlog dispositions: both source items retired to `CHANGELOG.md` §
  "Retired Backlog Items" with their original bodies
