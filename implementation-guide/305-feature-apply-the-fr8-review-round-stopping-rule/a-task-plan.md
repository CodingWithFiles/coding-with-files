# Apply the FR8 review-round stopping rule - Plan
**Task**: 305 (feature)

## Task Reference
- **Tracker ID**: internal-305
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/305-apply-the-fr8-review-round-stopping-rule
- **Baseline Commit**: 14dc466e61c9742a4092cc55da290849d4812c5e
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Apply the FR8 review-round stopping rule

**Why (intent):** Task 304 found that today's round limit sends every phase that reaches
it to the owner, whatever is still open. All five reviewed phases of Task 304 ended that
way, each with a waiver of small, test-confirmed fixes. The owner's rule is that CwF must
earn its keep: important impediments are always recorded and fixed or backlogged, and
lesser items are the agent's call, because slowing development and creeping featurism
are costs too. Applying the stopping rule keeps the owner's attention for findings that
matter and stops the limit from turning into routine waivers.

**Explicit request:** "start a new task for the stopping rule". That is decision 1 of the
BACKLOG entry "Decide the Task 304 review-round recommendations", as written in Task 304's
`report.md` § Recommendations, item 1:
- keep the round limit a number (3, as now);
- at the limit, stop unless an open finding is important by the owner's rule:
  correctness, security or outsized performance;
- minor and maintainability items left open are the agent's to apply, backlog or drop,
  with no further round;
- an open security finding never ends the review silently: it goes to the owner, as
  Re-review or a backlog entry the owner approves;
- the four inversion conditions (round 3+ major rate below 0.20 on owner-checked grades;
  model important-vs-minor sorting below 80 % on a fresh owner sample; validated escapes
  showing waived phases escape no more than re-reviewed ones; later rounds turning mostly
  to old-code misses) are part of the rule.

Decisions 2–4 of that entry are not in this task; each becomes its own task.

**Owner clarification (2026-11-11, at the start of c-):** the point of the task is to keep
code quality and security up while reducing owner input. The agent assesses each
finding's cost and benefit and involves the owner only when it is important and either a
security issue that cannot easily be resolved, or truly ambivalent (genuinely ambiguous,
or a trade-off costly on both sides). `b-requirements-plan.md` carries the amended rule.

## Success Criteria
- [ ] A phase at its round limit whose findings the agent has resolved on its own
      judgement closes without an owner question, and the records show it stopped at the
      limit and why.
- [ ] A phase at its round limit goes to the owner only for an important finding that is
      a security issue the agent cannot easily resolve, or truly ambivalent, or when an
      integrity check fails.
- [ ] An unresolved security finding at the limit can never close without an owner act,
      by any route the agent can take alone.
- [ ] Every agent-closed limit stop is listed by the retrospective as code review that
      did not happen, exactly as a waiver is today.
- [ ] The four inversion conditions are written down with how each is measured and when
      it is next checked, so the rule can be revisited on evidence.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 1 h · c Design: 1.5 h · d Implementation plan: 1 h
- e Testing plan: 0.5 h · f Implementation: 4 h · g Testing: 1 h · h Rollout: 0.5 h
- i Maintenance: 0.5 h · j Retrospective: 0.5 h · **Total**: 11 h
**Complexity**: Medium-High: it changes the closure gate, which is security-relevant.
**Dependencies**: Task 304's report and data; the v2.2 round machinery (Tasks 302.4,
302.6).

## Major Milestones
1. **Rule specified**: what "important" means, who records it, and what closes a phase at
   the limit, agreed with the owner.
2. **Gate applies it**: the closure gate and `workflow-manager control` route a limit stop
   by the rule, with security always going to the owner.
3. **Docs and skills match**: every phase skill and doc describing the limit says the same
   thing; the retrospective reports agent-closed stops.
4. **Inversion conditions recorded**: measurable, with a revisit point.

## Risk Assessment
### High Priority Risks
- **Mislabelling closes a review**: an important finding recorded as minor lets the agent
  end review on its own. Task 304 showed model judgement failing owner validation on
  escapes (60 %/80 % disagreement), and inversion condition 2 names this exact risk.
  - **Mitigation**: keep security out of the agent's judgement entirely; make every
    agent-closed stop visible (record + retrospective listing); design decides whether
    importance is recorded by the reviewer, the author, or both.
- **Weakening a security gate silently**: the change lets a phase close at the limit with
  no owner act, which it cannot do today.
  - **Mitigation**: treat it as a security change: the owner approves the rule in b-/c-,
  the security reviewer sees it, and no route lets an open security finding close.

### Medium Priority Risks
- **Drift between the many places the limit is described** (phase skills, `plan-review.md`,
  `checkpoint-commit.md`, `security-review.md`, glossary, `control`'s lines).
  - **Mitigation**: change the one rule in code; docs point at it, not copy it.
- **v2.1 tasks and migrated rounds**: older tasks have different limits.
  - **Mitigation**: requirements state the format versions the rule applies to.

## Dependencies
- Task 304 `report.md`, `replay.tsv`, `rates.tsv` (evidence and inversion thresholds).
- `CWF::TaskState` closure and round-limit logic; `cwf-record-finding-resolution`;
  `cwf-record-code-review-disposition`; `workflow-manager control`.

## Constraints
- The round limit stays a number (3 by default); the config key is unchanged.
- The owner's waive and re-review routes stay as they are and stay owner-only.
- Integrity signals still stop; nothing here may silence one.
- Single-developer, forward-only tooling (no backward transitions).

## Open Decisions
- Who decides that an open finding is important: the reviewer (a severity in its verdict),
  the author (a flag when resolving), or both, and which wins when they differ?
- Is "security" decided by lens (any security-lens finding) or by class (a finding of any
  lens about security)?
- Is "drop" a new resolution beside applied, backlog and raised, and what must it record?
- What record closes a phase at the limit without the owner, and how is it made
  unforgeable enough for a gate the agent itself satisfies?
- Is an applied fix at the limit left unreviewed (as a waiver leaves it today), or does
  something still check it?
- Which phases and format versions does the rule cover: plan rounds (b, c, d) and exec
  rounds (f, g), v2.2 only, or v2.1 too?
- Is the rule on by default for adopters, and can a project turn it off?
- Where do the inversion conditions live (i-maintenance, a doc, a BACKLOG entry), and who
  checks them when?

## Decomposition Check
- [ ] **Time**: no; about 11 h.
- [ ] **People**: no; one developer.
- [ ] **Complexity**: no; there is one concern: what closes a phase at the limit. Its
      record, its routing and its docs follow from it and cannot be built apart.
- [x] **Risk**: yes; it changes a security-relevant gate. It is the task's core, so a
      subtask would not isolate it; the mitigations above handle it in place.
- [ ] **Independence**: no; the inversion conditions are i- phase work in this task.

One signal: no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Delivered as planned; 3.9 active hours against 11 h (j-).

## Lessons Learned
Active-hour estimates exclude reviewer time; review-heavy tasks read high.
