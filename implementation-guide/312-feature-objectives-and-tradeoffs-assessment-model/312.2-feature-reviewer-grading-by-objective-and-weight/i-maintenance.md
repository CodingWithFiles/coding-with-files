# Reviewer grading by objective and weight - Maintenance
**Task**: 312.2 (feature)

## Task Reference
- **Tracker ID**: internal-312.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.2-reviewer-grading-by-objective-and-weight
- **Template Version**: 2.2
- **Review Anchor**: 7034a10eccfb835d5ef7db90882b4148934a8f64

## Goal
Define ongoing maintenance, monitoring, and support requirements for Reviewer grading by objective and weight.

## Monitoring Requirements
### System Health
- `cwf-manage validate` at every checkpoint commit covers the sha256 records of the edited
  files: the shared rules, glossary, plan-review.md, both robustness agents and
  `cwf-record-finding-resolution`.
- `prove -rQ t/` keeps the TC-16 pins in `t/limit-decision-units.t` (the `raised`
  security exception and "only for an important" wording) and the step-back prefix
  pinned by `t/limit-decision-agreement.t`.

### Application Metrics
- Grade coverage: the share of numbered findings that carry exactly one valid
  `Grade: <Objective>, <weight>` line in preserved reports. The 312.2 baseline is 47 of 47
  (fresh session).
- Security grading: `security:`-keyed findings and security-lens findings graded other
  than `important`. The 312.2 baseline is 1 of 19.

### Alerting Rules
- None automated. The second metric becomes a warning when "Check that security-keyed
  findings are graded important" ships.

## Maintenance Tasks
### Regular Maintenance Schedule
- No schedule. Re-measure grade coverage only when the shared rules or a lens agent body
  changes.

### Preventive Maintenance
- When adding a lens agent, give it a Simple/Efficient example in the shared rules
  § "Standing requirements", as each existing non-security lens has.
- When editing the `raised` wording, change the glossary `flag` entry, the five
  `SKILL.md` lines and `plan-review.md` together, and keep the TC-16 pins green.

## Incident Response
### Common Issues
- **Reviewers return no grade lines.** In 312.2's first changed arm, only 4 of 20 read the
  shared rules, and those 4 were the only ones that graded. Check the transcript for a
  Read of `cwf-agent-shared-rules.md`. A fresh session restored 20 of 20.
- **Agent body edits have no effect.** Agent definitions are session-cached, so test in a
  new session.
- **A security finding is graded `minor`.** The grade is advisory. The `security:` key and
  the security lens still route the finding, so treat the key, not the grade, as
  authoritative.

### Troubleshooting Guide
- Count grades with a `grade-count`-style scan: numbered `<n>. **` findings up to the
  `cwf-review` fence, each with one `Grade:` line.

### Escalation Procedures
- A grade used to decline a security finding goes to the owner. It is a raised case.

## Performance Optimisation
### Optimisation Areas
- One line per finding. No parser reads it (TC-4), so it adds no runtime cost.

### Scaling Strategy
- Not applicable.

## Documentation
### Runbooks
- Re-running the replay: the e- § "Replay Declaration", f- Step 0 (fixture hashes) and
  `replay/rerun.md`'s shape (a fresh session, a worktree at the commit, 20 parallel lenses).

### Knowledge Base
- Follow-ups: "Make the security exception in the raised flag rule unambiguous" and
  "Check that security-keyed findings are graded important".

## Success Criteria
- [x] Monitoring defined: validate, prove pins, two grading metrics
- [x] Maintenance triggers defined
- [x] Common issues documented with resolutions
- [x] Follow-ups recorded in BACKLOG.md

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during retrospective*
