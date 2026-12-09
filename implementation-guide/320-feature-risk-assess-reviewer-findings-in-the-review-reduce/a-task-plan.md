# Risk-assess reviewer findings in the review reduce - Plan
**Task**: 320 (feature)

## Task Reference
- **Tracker ID**: internal-320
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/320-risk-assess-reviewer-findings-in-the-review-reduce
- **Baseline Commit**: 0933243614943e89013b4be769a0415a4deccfc9
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Risk-assess reviewer findings in the review reduce

**Why (intent):** The reduce step of every review (plan and changeset) decides each
finding's fate without weighing what the proposed fix costs against what it buys. It
ignores the weight the reviewer reports (`Grade: <Objective>, important|minor`), it has
no term for the chance the finding is wrong, and a blanket rule forbids declining any
`Correct` concern on `Simple` or `Efficient` grounds. In Task 318's exec rounds 51 of 59
findings were graded minor and 53 were applied; every applied finding opens another
round, so minor fixes drove the phase to the round limit. Separately (Task 219 S4, 5
projects), reviewer subagents never see the conversation, so the reduce either follows
their doc-cited consensus over a decision made in the live session, or the reverse,
with no weighing between them.

**Explicit request:** (owner, this session, verbatim)
- "risk assess suggested fixes from reviewers; is the juice worth the squeeze"
- "if the solution is more complex than the problem then you're probably doing it wrong"
- "i wouldn't go that far, we should weigh the relative merits, \"nobody's perfect\""
  (live-session corrections against reviewer consensus: weighed, neither wins by rule)
- "in the reduce stage we're currently not assess the \"importance\" ... that's reported back"
- "risk assessment of the proposed fix against each of the four solution 'pillars';
  useful, correct, simple, and secure"
- "create a new task to implement this in the reduce phase of the review step"
- "we need to check for both false positives and false negatives"

**Useful?** Yes. Without it, review rounds are spent on fixes that cost more than the
defects they cure, and the reduce has no stated basis for siding with a reviewer or with
the live session. The cost is more judgement per finding at every reduce, which this
task must itself keep smaller than the rounds it saves. The cheaper alternative, using
the reported weight alone, drops the fix-cost and validity terms the owner asked for.
- "risk assess suggested fixes from reviewers; is the juice worth the squeeze": the core
  deliverable; cost is one weighed comparison per finding.
- "if the solution is more complex than the problem ...": becomes the fix-cost side of
  that comparison, with doing nothing as an option; no separate cost.
- "weigh the relative merits, \"nobody's perfect\"": a validity term, not a precedence
  rule; cost is stating the evidence on each side.
- "... not assess the \"importance\" ... that's reported back": the reviewer's `weight`
  becomes an input to the weighing; near-zero cost, the field already exists.
- "risk assessment ... against each of the four solution 'pillars'; useful, correct,
  simple, and secure": the four standing objectives are Useful, Correct (security is
  part of Correct), Simple, Efficient (`standing-requirements.md`). Recorded here as
  assessing against those four, security inside Correct and keeping its own
  owner-settled rule; the owner was told this in session and did not object.
- "create a new task to implement this in the reduce phase of the review step": this task.
- "we need to check for both false positives and false negatives": the validity term
  runs both ways — a finding that is wrong, and a real issue dismissed, under-graded or
  missed because reviewers lack the live context.

**Existing code touched:** the weighing rule and `declined` limits in
`.cwf/docs/skills/plan-review.md` ("Weighing a finding", the one home for plan and
changeset reduces); the reviewer `Grade:` line in
`.cwf/docs/skills/cwf-agent-shared-rules.md`; the glossary entries for important
finding and grade; the phase skills that cite the weighing (`cwf-requirements-plan`,
`cwf-design-plan`, `cwf-implementation-plan`, `cwf-implementation-exec`,
`cwf-testing-exec`); possibly the Author Response validation in
`cwf-record-finding-resolution` and the parsers that read it; their tests and
`script-hashes.json`.

## Success Criteria
- [ ] Every finding a reduce resolves, applied or declined, carries a recorded weighed
  comparison: the reviewer's weight, the proposed fix's gain and cost on each standing
  objective, and doing nothing as an option.
- [ ] A minor finding whose fix costs more than the defect it cures can be declined on
  that ground, including a minor `Correct` one; a security finding still cannot be
  declined, and a privacy finding stays the owner's judgement.
- [ ] Each resolution records the finding's validity in both directions: whether it is
  real (false positive), whether its weight is right, and whether live-session context
  shows an issue the reviewers missed or under-graded (false negative), with the
  evidence on each side and neither side winning by rule.
- [ ] A false negative found at the reduce is recorded and resolved like any other
  finding rather than lost.
- [ ] A resolution that omits the weighing is detected, not silently accepted; records
  written before this task still validate.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 1 h · c Design: 1.5 h · d Implementation plan: 1 h
- e Testing plan: 0.5 h · f Implementation: 3 h · g Testing: 1 h · h Rollout: 0.25 h
- i Maintenance: 0.25 h · j Retrospective: 0.5 h · **Total**: 9.5 h
**Complexity**: Medium
**Dependencies**: Task 312.3 weighing rule; Task 319 owner-decision verification (a
possible evidence source for live-session corrections).

## Major Milestones
1. **Rule settled**: the weighing, the validity term (both directions) and the security
   and privacy carve-outs are specified and owner-approved.
2. **Reduce and reviewers aligned**: reviewers report what the weighing needs; the reduce
   instructions and every phase skill that cites them say the same thing.
3. **Detection in place**: an incomplete weighing is caught, with tests, and older
   records still pass.

## Risk Assessment
### High Priority Risks
- **The cure outgrows the disease**: a per-finding risk table could cost more in every
  reduce than the rounds it saves, the failure this task exists to stop.
  - **Mitigation**: apply the task's own rule to its design; coarse bands, one line per
    finding; measure against Task 318's round data at g-.
- **Real defects declined**: removing the blanket `Correct` rule and adding a validity
  term gives the author (who wrote the plan) new grounds to dismiss inconvenient
  findings — a false negative of the reduce itself.
  - **Mitigation**: security rule unchanged; evidence stated on both sides; unknown
    frequency and silent failure round up; every declined line is visible to the owner.

### Medium Priority Risks
- **Parsed formats break**: Author Response lines are parsed by helpers; a new grammar
  could refuse records already committed.
  - **Mitigation**: additive change; tests over existing task records.
- **Rule changes mid-task**: this task's own review rounds run under the current rule,
  and skills and agents load at session start.
  - **Mitigation**: new rule applies from the next session; live-test in a fresh session.

## Dependencies
- The current weighing rule and flag helper (Task 312.3) and finding-resolution
  recording (Tasks 318, 319).
- Backlog "Weigh a finding's severity in the fix cost/benefit" holds a draft design
  (factors, frequency bands, `Risk:` label) to evaluate, not adopt wholesale.

## Constraints
- Security findings keep their current rule (never declined; fix or raise). Privacy
  findings stay the owner's judgement.
- Perl core modules only; every hashed file edited has its hash refreshed in the same
  commit.
- Guide, don't hamstring: detection starts lenient; integrity signals still stop.

## Open Decisions
- Who sizes the risk assessment — the reviewer proposes and the author judges, or the
  author alone — and where is it recorded (reviewer report, Author Response line, both)?
- Is the weighing enforced by the flag helper (format check on the Author Response) or
  left as prose the reduce follows?
- Does the weighed comparison replace the blanket "a `Correct` concern is not declined
  for `Simple` or `Efficient`" rule outright?
- How does the reduce surface a false negative — a new author-raised finding, a weight
  upgrade on an existing one, or both — and how is it recorded so it is reviewed?
- What counts as live-session evidence (an owner decision verified from the transcript,
  a correction written into the plan) and must it be written into the plan so later
  rounds see it?
- Which review formats does it apply to — v2.2 only, or v2.1 tasks still in flight too?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No, ~9.5 h.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one rule (weighing)
  and its two inputs (reviewer report, validity), in one home.
- [ ] **Risk**: Are there high-risk components that need isolation? No; the security
  rule is held unchanged.
- [ ] **Independence**: Can parts be worked on separately? Only weakly; the parts share
  one rule and one record.

No signals triggered; no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All five success criteria met (g- TC-1..TC-8). Every open decision was settled in b-/c-:
the author weighs, on the Author Response line; the helper warns on a missing weight and
never refuses; the blanket `Correct` rule gave way to the weighed comparison; a false
negative is an author finding, routed like any other.

## Lessons Learned
The "cure outgrows the disease" risk was the right one to lead with: holding the rule to
one line per finding kept the change to a rewrite of one section plus a warning.
