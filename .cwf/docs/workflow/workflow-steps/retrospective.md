# Retrospective

> Part of the [Workflow Steps](../workflow-steps.md) reference.

**Purpose**: Capture learnings, analyze variances, and provide recommendations to improve future work.

**Focus on**:
- Executive summary (duration, scope, outcome)
- Variance analysis (time/effort, scope changes, quality metrics)
  - Time/effort: run `.cwf/scripts/command-helpers/cwf-active-hours <num>` and copy its
    per-phase figures into the Time and Effort table beside the a-plan's hours estimate,
    filling in the `Measured by:` line. The figures are active hours — see
    [active hours](../../glossary.md#active-hours) for what that counts and what it
    cannot see.
  - If it exits non-zero, put its diagnostic in `Measured by:`, leave Actual as `–`,
    and do not substitute estimated figures. A `-` in its output is copied as `–`.
- What went well (successes, effective processes, collaboration highlights)
- What could be improved (challenges, inefficiencies, gaps)
- Key learnings (technical insights, process learnings, risk mitigation strategies)
- Recommendations (process improvements, tool recommendations, future work)
- Actual results in all workflow files
- Task marked complete with retrospective date

**Avoid**:
- Future work planning (capture as recommendations only)
- Blame or finger-pointing (focus on process and learnings)
- Generic platitudes (be specific and actionable)

**Key Questions**:
- What were estimated vs actual active hours, per phase (`cwf-active-hours <num>`)?
- What scope changes occurred during execution?
- What went well and why?
- What could be improved and how?
- What did we learn? (technical, process, risk mitigation)
- What recommendations do we have for future similar work?
- Are all Actual Results sections filled in?
- Is task marked as complete?

**Structure**: Defined in workflow file template (`.cwf/templates/pool/`).

**Transition Triggers**:
- **Primary → Complete**: Retrospective done, archive materials
- **Alternative → Follow-up Tasks**: Recommendations create new tasks
- **Alternative → Knowledge Sharing**: Share learnings with team
