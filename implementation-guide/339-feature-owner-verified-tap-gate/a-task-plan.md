# Owner verified tap gate - Plan
**Task**: 339 (feature)

## Task Reference
- **Tracker ID**: internal-339
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/339-owner-verified-tap-gate
- **Baseline Commit**: c1509ff96f9fd6672a5eb52b13a5a94ae8c6ea71
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
The owner approves an owner-only command by tapping an answer, and the answer itself runs the
command that was shown.

**Why (intent):** Owner-only commands reach the owner as a line to paste, holding a 40-hex
commit. On a phone, over remote control, that is very painful. Nothing checks that the owner
ran it either: a hook only stops the agent from calling the command by name.
**Explicit request:**
- "rather than having to "cut and paste" which is **very** painful on mobile (for example `/rc`), can we "bake in" a "verified ask-user gate"?"
- "do the "owner verified 'tap gate'" task first"
- "why is it so hard to have a generic "agent: i want to run this command, here's why, here's the costs and benefits, here's what it will do. please answer yes or no" => run or don't run script that was shown to the user"

The last item is the owner's cut (2026-12-24). It replaces the shape in the backlog entry "Verifiable
owner answers to fixed questions (tap-to-waive)" (UID `tyXOlMZdJZIPdhuupewBjQ`), which checked the
answer afterwards from the session transcript.

**Useful?** Yes. It costs one small hook that relies on what the harness passes to it. The
alternative is today's paste line, which needs a computer.
- "verified ask-user gate": the answer comes from the harness and not from the agent, so nothing
  has to prove it later.
- "first": costs a delay to Task 340 (reopen a finished phase), whose command then joins the list.
- "run or don't run script that was shown to the user": this is the task.

**Existing code touched:** the guard on owner-only commands
(`.cwf/lib/CWF/ToolCheck/Plugin/TrustFiles.pm`), the waiver's record (`.cwf/lib/CWF/Seal.pm`),
the hooks and their registration, and the owner-choice procedure in
`.cwf/docs/skills/security-review.md`.

## Success Criteria
- [x] The owner waives a review range from a phone by tapping one answer, with nothing pasted or typed
- [x] The command that runs is the one shown in the question; any answer but Yes runs nothing
- [x] Only the CwF scripts on a short list can be run this way, and the agent still cannot run them directly
- [x] The question is brief and says why, the costs and benefits, and what will happen
- [x] A waiver given by tap says so in the repository's history, and the owner can still type the command themselves

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.3 h · c Design: 0.4 h · d Implementation plan: 0.3 h
- e Testing plan: 0.1 h · f Implementation: 0.6 h · g Testing: 0.3 h · h Rollout: 0.1 h
- i Maintenance: 0.1 h · j Retrospective: 0.1 h · **Total**: 2.4 h

Tasks 334 to 338 took 0.9 to 2.1 h. This one is security-relevant and needs a live test by the owner.
**Complexity**: Medium
**Dependencies**: The harness's question tool, and the hook that runs after it

## Major Milestones
1. **Probe**: an answer runs a harmless command (done, 2026-12-24)
2. **The waiver runs from a tap**, and every other answer runs nothing

## Risk Assessment
### High Priority Risks
- **The mechanism grows again**: Tasks 319 and 323 each grew extra machinery, and so did this task's first two review rounds
  - **Mitigation**: one hook, no record of answers, no check after the fact. A finding that asks for more is weighed against the owner's cut

### Medium Priority Risks
- **The harness changes what it passes to the hook**: a tap then runs nothing
  - **Mitigation**: anything not recognised runs nothing, and the typed command still works

## Dependencies
- The owner, for one waiver from a phone in testing

## Constraints
- A tap is good evidence, not proof; signing stays the stronger option
- An unanswered question never counts as approval (`.claude/rules/cwf-owner-questions.md`)
- Core Perl modules only
- No change to what the owner-only commands do

## Open Decisions
- How is the command marked in the question, so that the hook finds exactly one?
- What length still fits a phone?
- Does the list of commands also give the agent's denies, or are they kept apart?
- How does the waiver learn that it was tapped?

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No: the probe has run
- [ ] **Independence**: Can parts be worked on separately? No

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All five criteria are met.

## Lessons Learned
Ask what the smallest thing is before designing. The owner's one sentence replaced most of the first draft.
