# Objectives and tradeoffs assessment model - Maintenance
**Task**: 312 (feature)

## Task Reference
- **Tracker ID**: internal-312
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/312-objectives-and-tradeoffs-assessment-model
- **Template Version**: 2.2
- **Review Anchor**: 655f29bfbb23ee7d715fc49694902c42a0976a42

## Goal
Keep the objectives model defined in one place, and keep reviewers, finding resolution
and the size check reading from it.

## Monitoring
- At each retrospective: reviewer `Grade:` lines, `declined` flags and their
  Author Response reasons, g-'s `### Size against plan` and j-'s `### Overrides`.
- `prove -rQ t/`: `t/template-copier-standing-requirements.t` (the spliced block),
  `t/limit-decision-units.t` (one home for the weighing rule),
  `t/cwf-record-finding-resolution.t` and `t/exec-size.t`.

## Maintenance Tasks
- **Change the objectives or their weights** only in
  `.cwf/docs/conventions/standing-requirements.md`. The template copier splices the
  block into each new b-, so no other file restates it. Refresh its hash.
- **The weighing rule** lives only in `plan-review.md#weighing-a-finding`. The five
  skills link to it, and TC-16 fails if one copies it.
- **The 1.5 size factor**: see 312.4's i- and the BACKLOG item "Revisit the 1.5
  size-against-plan factor".
- **Old `dropped` records** are read as `declined`. Remove that read only once no
  task tree still holds one.

## Common Issues
| Symptom | Cause | Resolution |
|---------|-------|------------|
| `declined` refused on a finding | the finding is marked security, or a round-2+ report lacks its step-back line | raise it to the owner, or add `- step-back: yes/no — …` |
| reviewer gives no `Grade:` line | agent definition is cached by the session | start a fresh session |
| a b- lacks the new block | task created before 312 merged | expected; old tasks keep their copy |
| `cwf-exec-size` says `d- missing` | d- predates the `## Trade-offs` slot | expected for tasks created before 312.1 |

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Runbook covers the refusals and the expected `no comparison` tokens.

## Lessons Learned
None.
