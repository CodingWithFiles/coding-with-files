# Stop and wait when an owner question times out - Plan
**Task**: 303.2 (chore)

## Task Reference
- **Tracker ID**: internal-303.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.2-stop-and-wait-when-an-owner-question-times-out
- **Baseline Commit**: 7fc579a754a6da7d6643aec7223fc1ac62970098
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Every instruction that has the agent put a question to the owner also tells it what to do
when the question goes unanswered: stop and wait for the owner, and do not carry on.

**Why (intent):** an owner question exists because the decision is the owner's. When the
question times out, an agent that carries on makes that decision itself, usually by
taking the recommended option, which is the outcome the question was asked to prevent.

**Explicit request** (owner, 2026-10-14): "we need to adjust the instructions in the skills
where we ask the agent to use `AskUserQuestion` to include the following, \"if the user
doesn't respond and the question times out then stop and wait for the user to come back,
*do not carry on*\"". 303's plan records the scope as "every skill and doc that tells the
agent to ask the owner".

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] Every skill and shipped doc that has the agent ask the owner states that an
      unanswered (timed-out) question means stop and wait, never carry on
- [ ] An agent following any of those instructions, whose question times out, ends its
      turn without acting on the decision the question asked for
- [ ] A new ask-the-owner instruction added later without the rule is caught, not missed
      silently
- [ ] `cwf-manage validate` and `prove -rQ t/` pass

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.3 h · b Requirements: 0.5 h · c Design: n/a · d Implementation plan: 0.5 h
- e Testing plan: 0.3 h · f Implementation: 1.5 h · g Testing: 0.5 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.3 h · **Total**: 3.9 h
**Complexity**: Low
**Dependencies**: 303.1 (merged into 303's branch at `7fc579a7`)

## Major Milestones
1. **Sites listed**: every place an instruction has the agent ask the owner
2. **Rule in place**: each site carries the stop-and-wait rule
3. **Kept in place**: a missing rule at a new site is detected

## Risk Assessment
### High Priority Risks
- **A site is missed**: owner questions are phrased many ways ("ask the owner",
  `ask-user`, "put the routes to the owner", "surface as a decision"), so a search for one
  phrasing finds only some.
  - **Mitigation**: list sites by every phrasing in b-; the detection criterion covers
    later drift.

### Medium Priority Risks
- **Hashed files**: skills, agents and rules are in `script-hashes.json`; each edit needs
  its sha256 refreshed in the same commit.
  - **Mitigation**: refresh per edit; never a blanket recompute.
- **Sandbox**: `.claude/skills` is read-only to the Bash tool.
  - **Mitigation**: edit with the Edit tool; owner-run steps as short `!` lines if needed.
- **Prose bloat**: the same sentence at 30+ sites.
  - **Mitigation**: decided in b-/d- (see Open Decisions).

## Dependencies
- None outside this repository.

## Constraints
- Never merge, tag or release; the owner merges.
- No content-hash drift absorbed: refresh only the hashes of files this task edits.
- British spelling; "CwF" in prose.

## Open Decisions
- Which sites are in scope: only instructions naming the question tool, every instruction
  to ask the owner, and do helper outputs that tell the agent to ask (`ask-user` lines)
  count?
- Is the rule restated at each site, or stated once and cited from each site with a gist?
- How is a site missing the rule detected: a validate check, a test, or review only?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No: about 4 h
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one rule, its sites, its check
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

No signals triggered; no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All four success criteria met; 1.6 active hours against 3.9 h estimated (see j-).

## Lessons Learned
The open decisions resolved as: every ask site in scope; the rule stated once and cited by a short form; detection by a test.
