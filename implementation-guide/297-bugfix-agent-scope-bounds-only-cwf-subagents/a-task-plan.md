# agent-scope bounds only cwf subagents - Plan
**Task**: 297 (bugfix)

## Task Reference
- **Tracker ID**: internal-297
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/297-agent-scope-bounds-only-cwf-subagents
- **Baseline Commit**: ab2ef8b593d1e567f4ab883aa0be37d59d4e5086
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Release-sized stopgap: the `agent-scope` tool-check plugin bounds only CwF's own subagents,
until per-agent scoping (BACKLOG "Per-agent scoping for agent-scope via a slug directory")
lands.

**Why (intent):** install arms `agent-scope` at `enforce`, and it bounds **every** subagent
with no exemption path (`.cwf/docs/tool-check-rules.md:66`). An adopter's first
`general-purpose`, `Explore` or `Plan` subagent gets Bash commands denied against an allowlist
shaped for CwF reviewers. This is the release headline friction. The full remedy (slug
directory) is a feature with its own threat model and is too big for the coming release.

**Explicit request:** "Release-sized stopgap: only bound `cwf-*` agent types until the slug
directory lands. That's one match condition, and it narrows what the control covers rather
than turning it off." (owner selected this option verbatim).

## Success Criteria
- [ ] A Bash call from a non-CwF subagent (`general-purpose`, `Explore`, `Plan`, or any
      other non-CwF type) is not denied by `agent-scope` under `enforce`.
- [ ] A Bash call from a CwF reviewer subagent is judged exactly as before: a command off the
      allowlist is still denied, and on-allowlist commands still pass.
- [ ] The main agent remains unbounded, as before.
- [ ] Shipped documentation states the narrowed scope and that per-agent scoping is still a
      follow-up. No shipped text still claims every subagent is bounded.
- [ ] `prove -r t/` green, and `cwf-manage validate` clean.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.2 h · b Requirements: 0.3 h · c Design: 0.3 h · d Implementation plan: 0.3 h
- e Testing plan: 0.2 h · f Implementation: 0.5 h · g Testing: 0.3 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.2 h · **Total**: 2.3 h
**Complexity**: Low
**Dependencies**: None external. Builds on Task 253/256 (agent-scope plugin and seeder).

## Major Milestones
1. **Scope narrowed**: agent-scope judges only CwF subagent calls; all others abstain.
2. **Pinned by tests**: in-scope and out-of-scope agent types each have a test.
3. **Docs and records aligned**: tool-check docs, hash manifest, CHANGELOG, and the slug-
   directory BACKLOG entry reflect the stopgap.

## Risk Assessment
### High Priority Risks
- **Risk 1: The bound protects less.** Any non-CwF subagent, a repo-defined
  `.claude/agents/*.md` one included, is no longer bounded. A repo can ship an agent and have
  it run unbounded Bash commands.
  - **Mitigation**: that subagent has the same Bash reach as the main agent, which is
    unbounded by design. The other tool-check plugins and the harness permission layer still
    apply. Record the narrowing as an explicit trade-off in the docs and the security lens, not
    as a silent change. The owner has accepted this direction.
- **Risk 2: Discriminator forgeability.** Agent types are repo-authored names.
  - **Mitigation**: forging a CwF name only puts an agent *into* the bound (safe direction).
    The unsafe direction is a CwF agent that escapes the bound by its name not matching. The
    discriminator must cover every shipped CwF agent, and a test must catch drift.

### Medium Priority Risks
- **Risk 3: Doc drift.** Several shipped surfaces state "every subagent is bounded"
  (tool-check-rules, rollout/limitations notes, `--check` output wording).
  - **Mitigation**: grep shipped surfaces for the old claim as a g- step.
- **Risk 4: Gate order regression.** The plugin's gate order is pinned (scope first). A new
  scope test placed elsewhere could let a check fire for an out-of-scope call.
  - **Mitigation**: the scope decision stays in gate position 1. Existing ordering tests must
    still pass.

## Dependencies
- Harness supplies `agent_type` on subagent PreToolUse payloads (measured in Task 241). Already
  relied on; no new dependency.

## Constraints
- Narrow only. The main agent stays unbounded, and CwF reviewers' bound is unchanged.
- No new configuration surface. The slug directory is the configurable successor, not this task.
- Core Perl only. Hash manifest updated for every recorded file touched.

## Open Decisions
- Which discriminator decides "CwF subagent": a `cwf-` name prefix, or the closed reviewer
  roster already owned by `CWF::Common` (`reviewer_and_family_from_agent_type`)?
- Where the decision lives: widen `is_subagent_call`, or add a separate scope predicate at gate
  position 1?
- Does `pretooluse-bash-tool-check --check` (or the drift report) need to state the narrowed
  scope, or are docs enough?
- What happens to the slug-directory BACKLOG entry: unchanged, or reworded to say the
  stopgap exists and what the successor must restore?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

No signals triggered: one predicate, its tests and its docs.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 297
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Delivered as scoped: agent-scope bounds only `cwf-*` subagents; 0.8 h active against 2.3 h estimated.

## Lessons Learned
A release-sized stopgap with an explicit BACKLOG obligation to restore the wider bound kept the task small.
