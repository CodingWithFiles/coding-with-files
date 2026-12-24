# Block releases with known security issues - Maintenance
**Task**: 340 (feature)

## Task Reference
- **Tracker ID**: internal-340
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/340-block-releases-with-known-security-issues
- **Template Version**: 2.2

## Goal
Define ongoing maintenance, monitoring, and support requirements for Block releases with known security issues.

## Monitoring Requirements
Nothing runs between pushes, so there is nothing to alert on. Two things to watch by hand:

- **The first real release** is the first run of the check against this project's real remote. If it asks for the key's
  passphrase twice, that is expected: the check reads the remote's tags before git pushes
- **The list to confirm**, which held 38 low issues in the live test. A list that long gets a `yes` without being read. If it
  does not shrink, fix or close old ones

## Maintenance Tasks
None on a schedule. To see before tagging what a release would meet, run `cwf-release-check` by hand (`COMMANDS.md`).

## Incident Response
### Common Issues
- **Refused, naming issues**: fix each and retire it with `--fixed`. An entry that is no security issue is retired with
  `--not-fixed` and a note, and the next release lists it
- **Refused, the backlog cannot be read**: `backlog-manager validate --all` names the line
- **Refused, no controlling terminal**: push from an ordinary terminal, not from an agent's shell or the `!` prompt
- **A phase does not close, and `control` prints a command to rate an entry**: run it, with the level judged by the glossary's
  "security impact"
- **A task does not finish over a deferred finding**: its entry was deleted or has no impact. The refusal names it and shows the
  line to add
- **An issue that was fixed is still listed**: it is still in the backlog. Retire it

## Success Criteria
- [x] What to watch is named
- [x] Likely problems have an answer

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
What to watch and the answers are described above.

## Lessons Learned
None.
