# Reviewer grading by objective and weight - Plan
**Task**: 312.2 (feature)

## Task Reference
- **Tracker ID**: internal-312.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.2-reviewer-grading-by-objective-and-weight
- **Baseline Commit**: e688543bfc847388c21b5e7135836bc15fd78841
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
312 a- § Goal item 4: "each lens grades a finding by the objective it serves and its
rough weight; the improvements lens stops being the only voice for simplicity and
efficiency; a conflict between lenses is settled by the model, not by applying both in
turn" — plus item 7's reviewer half ("reviewers may raise 'remove this' against touched
code") and the lens-internal priorities 312 b- FR3 carved out.

Inherits 312 c- DD1–DD5 and b- FR1.2/FR1.7.

Inherited decisions, each with its gist:
- 312 c- DD1–DD2: the model lives in `.cwf/docs/conventions/standing-requirements.md`,
  and its identifiers are the objectives' names (`Useful`, `Correct`, `Simple`,
  `Efficient`), never `R1`–`R4`.
- 312 b- FR1.2: the weights are fudge factors, guidance for judgement and never a
  calculation.
- 312 b- FR1.6, restated because it is a prohibition: **grading never softens a security
  finding.** Removing or weakening a security control, or declining a security fix, is a
  security change, settled by the owner as a security finding is.
- 312 b- FR1.7: a task's own factors are prose for reviewers, never parsed. They change
  the factors, not the order.
- 312 b- FR3: the lens-internal priorities (e.g. the robustness agents' "correct >
  maintainable > performant") were left out of 312's rename. They belong here.
- From 312.3, landed: the author weighs each finding, and `declined` may name a
  conflicting finding from another lens. That is the author side of a lens conflict
  ([Weighing a finding](../../../.cwf/docs/skills/plan-review.md#weighing-a-finding)).
  This task owns the reviewer side.

**Why (intent):** reviewers grade nothing today. Each lens reports findings in its own
terms. Only the improvements lens speaks for Simple and Efficient. Nothing tells the
author which objective a finding appeals to or how much it weighs. Two lenses can pull
opposite ways with no shared scale: in Task 303.3 d-, a name check was removed in one
round and restored in a later one. A finding graded by objective and weight gives the
author the scale that 312.3's weighing needs.

**Explicit request:** 312 a- § Goal item 4 and item 7's reviewer half, quoted above;
backlog entry "Give the exec-phase improvements reviewer the trade-off and ongoing-cost
prior", whose weighting half moved here (its A/B replay stays in that entry).

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] Every finding from every lens, plan and changeset, names the objective it serves
      and a rough weight. The author can read both without interpreting the prose.
- [ ] Lenses other than improvements raise Simple and Efficient findings within their
      own domain. No lens's guidance ranks the objectives differently from the model.
- [ ] A reviewer can propose removing touched existing code, stating the trade-off.
      "It has always been done this way" is never given as a reason to keep it.
- [ ] When two lenses' findings conflict, the author sees the conflict and settles it
      once by the model. Neither finding is applied and then undone in a later round.
- [ ] A replay on recorded review evidence, against a rubric declared beforehand,
      compares reports from the changed reviewers with a baseline. A null result is
      recorded as a finding.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.3 h · b Requirements: 1 h · c Design: 1.5 h · d Implementation plan: 1 h
- e Testing plan: 1 h · f Implementation: 3 h · g Testing: 2 h · h Rollout: 0.2 h
- i Maintenance: 0.2 h · j Retrospective: 0.3 h · **Total**: 10.5 h
**Complexity**: Medium
**Dependencies**: the ten agent definitions under `.claude/agents/`;
`cwf-agent-shared-rules.md` § "Report contract" and § "Standing requirements"; the
review-record parsers (`security-review-classify`, `CWF::TaskState`), if the grade
reaches the verdict block; the recorded 303.3 d- rounds as replay evidence.

## Major Milestones
1. **Grade defined**: one place says how a finding states its objective and weight, and
   every lens follows it.
2. **Voices widened**: each lens carries Simple, Efficient and "remove this" within its
   domain, and the lens-internal rankings defer to the model.
3. **Conflicts surfaced**: the author is shown which findings in a round oppose each
   other.
4. **Measured**: a baseline and a changed arm on recorded evidence, scored by the
   pre-declared rubric.

## Risk Assessment
### High Priority Risks
- **Changed wording may not change what reviewers report.** Task 242 measured a 0/5
  baseline on its premise wording.
  - **Mitigation**: replay with a baseline arm and a rubric declared in e-. A null result
    is recorded, and the wording is not tuned until the result fits.
- **Agent definitions are session-cached.** Edited agents are not live in the session
  that edits them.
  - **Mitigation**: e- chooses a replay route that runs the edited text, such as a fresh
    session or a general agent given the agent body. f- confirms which text actually
    ran.
- **A grade becomes a lever against security findings**: a lens grading a security
  finding "minor" or "Simple".
  - **Mitigation**: FR1.6 restated above. The security lens and FR4(a–e) are unchanged,
    and `security:` designation stays raise-only.

### Medium Priority Risks
- **Every lens raises simplicity findings, and the round count grows.** That is the
  opposite of 312's intent.
  - **Mitigation**: the replay counts findings per lens against the baseline. Raising
    one stays under each lens's existing inclusion bar.
- **A verdict-block field breaks existing records.** If the grade goes in the parsed
  block, old reports lack it.
  - **Mitigation**: b-/c- decide whether it is parsed at all. If it is, old reports must
    still classify.

## Dependencies
- 312.3 finished (weighing and `declined`), now on the parent branch.
- 312.1 (plan-phase prompts) is independent. It asks the author about touched code,
  and this task asks the reviewer.

## Constraints
- Security: the security lens's FR4(a–e) scope and owner settlement are unchanged.
- Hash-tracked: every edited agent and instruction doc is re-hashed in the same commit.
- Perl core modules only.
- Goal ownership: a lens may doubt a deliverable's usefulness. It reports the doubt as a
  finding for the owner and never cuts the deliverable itself.

## Open Decisions
- How does a finding carry its objective and weight: prose in the numbered finding, a
  fixed token in its title line, or a key in the `cwf-review` block?
- Is the weight a coarse scale (e.g. important/minor, reusing the glossary's terms), or
  an order of magnitude, given that the factors are fudge factors?
- Where does the grading rule live: `cwf-agent-shared-rules.md` (all ten roles, which
  passes its inclusion bar), each agent file, or both with one citing the other?
- Do the lens-internal priorities (robustness's "correct > maintainable > performant")
  go, or are they re-pointed at the model?
- How is a cross-lens conflict surfaced to the author: by the reduce step (the author
  reading all reports), by each lens seeing the other lenses' prior-round reports, or
  by a helper?
- Which lenses may raise "remove this", and against what "touched" means at plan time
  (no diff) as against exec time (a diff)?
- Which replay route runs the edited agent text, and which recorded rounds are the
  fixtures?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — ~10 active hours.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? Grade, voices, conflicts
      and "remove this" are all one concern, what a reviewer's finding says.
- [x] **Risk**: Are there high-risk components that need isolation? The behaviour change
      is unverified until replayed. It is isolated by the replay arm, not by a subtask.
- [ ] **Independence**: Can parts be worked on separately? No: the grade is shared by all
      ten agents and lands once.

1 of 5 — no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
