# Re-check trusted tool-check layers when used - Maintenance
**Task**: 342 (feature)

## Task Reference
- **Tracker ID**: internal-342
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/342-re-check-trusted-tool-check-layers-when-used
- **Template Version**: 2.2

## Goal
Define ongoing maintenance, monitoring, and support requirements for Re-check trusted tool-check layers when used.

## Monitoring Requirements
Nothing runs by itself. `pretooluse-bash-tool-check --check` is the diagnostic, and it exits non-zero
when a layer cannot be used.

## Maintenance Tasks
No scheduled task. When one of these changes, look at the other:
- **A new plugin that reads layers**: it gets them from the hook, already judged. If it is
  fail-closed it must treat an unusable trusted layer as a reason to deny, as `agent-scope` does; its
  `inert` must be false then, or the hook drops the denial.
- **A new reader of a layer file**: read it with `CWF::ToolCheck::Layer::read_layer`, never directly.
- **A new plugin, or a larger time budget**: each plugin has its own share of two seconds, and the
  whole hook must stay well below the five seconds after which the call is allowed.
- **A new use of `call_in_child`**: it limits time and nothing else. The code runs with the user's
  rights, so do not pass it code from a source that is not trusted.

## Incident Response
### Common Issues
- **CwF's reviewers report that they cannot run Bash.** The report names the layer and its state.
  Repair it by "When a layer cannot be used" in `tool-check-rules.md`. If only this project is
  affected, the project-local layer is the likely one.
- **Every bounded call is denied, and `--check` shows no unusable layer.** Look for rules that failed
  the pattern lint. If the reason speaks of the plugin itself, the host may be unable to start a
  child process.
- **A `bash-rules` rule has stopped working.** Its layer may be unusable, or a trusted rule may now
  match before it. `--check` shows both.

## Known Limits
Stated in `tool-check-rules.md`: someone who can write to the folder that holds the file, and write
access given by an access-control list.

## Success Criteria
- [x] The diagnostic is named
- [x] What to look at when related code changes is stated
- [x] Common issues have a way to a cause

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Nothing further to maintain. No follow-up entry comes from this phase.

## Lessons Learned
What a new plugin must do is a rule for later work, and belongs beside the limits.
