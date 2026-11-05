# Discover best gotchas for skills via sibling project E memory analysis - Plan
**Task**: 107 (discovery)

## Task Reference
- **Task ID**: internal-107
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/107-discover-best-gotchas-for-skills-via-sibling-project-E-mem
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Query sibling project E conversation memory to identify the most common and impactful failure modes per CWF skill, then produce ranked backlog items for adding gotchas sections to skill definitions.

## Success Criteria
- [ ] All 19 CWF skills queried via sibling project E semantic search for failure patterns
- [ ] Failure modes ranked by frequency and impact per skill
- [ ] Backlog items created for skills with actionable gotchas (target: top 3-5 skills)
- [ ] Each backlog item includes specific gotchas text ready to add to SKILL.md

## Original Estimate
**Effort**: 1 session
**Complexity**: Medium
**Dependencies**: sibling project E memory MCP server with ingested CWF conversation history

## Major Milestones
1. **Query sibling project E**: Search for corrections, rework, and user frustration per skill
2. **Analyse patterns**: Rank failure modes by frequency and impact
3. **Produce backlog items**: Draft gotchas sections and create backlog entries

## Risk Assessment
### Medium Priority Risks
- **Insufficient sibling project E data**: Some skills may have too few conversation records to identify patterns
  - **Mitigation**: Supplement with MEMORY.md error patterns and implementation-guide retrospectives
- **False positives**: One-off issues mistaken for recurring patterns
  - **Mitigation**: Require 2+ occurrences before classifying as a gotcha

## Dependencies
- sibling project E memory MCP server operational with CWF project data ingested

## Constraints
- Discovery output only — no code changes to SKILL.md files in this task
- Gotchas must be specific and verified, not speculative

## Decomposition Check
- [x] **Time**: No — 1 session
- [x] **People**: No — single person
- [x] **Complexity**: No — single concern (research + analysis)
- [x] **Risk**: No — discovery only, no code changes
- [x] **Independence**: No — sequential query → analyse → output

No decomposition needed.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 107
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
