# Finding resolution weighed by objectives - Maintenance
**Task**: 312.3 (feature)

## Task Reference
- **Tracker ID**: internal-312.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.3-finding-resolution-weighed-by-objectives
- **Template Version**: 2.2
- **Review Anchor**: 3d652c8d72d693315f79c92132d690622c679361

## Goal
Keep the decline honest and the two gates in step.

## Monitoring
- **Decline rate**: the status walk prints `declined <n>` per round and on
  `AGENT-CLOSED`. A run of phases with many declines and few applies is the signal to
  read the reasons (`retrospective-extras.md` L69 asks j- to).
- **Keyword-only reasons**: the objective check is a word match. The owner audits
  the reason itself, in the kept report's Author Response block.
- **Step-back answers**: a run of `no` answers on chained findings means the question
  is being answered by rote. Review it when the owner reviews the review records.

## Maintenance Tasks
- **Adding an owner condition** to either gate: add it to `_flag_owner_cause`, the one
  helper both gates call (`CWF::TaskState`), never inline in one gate.
- **A new resolution value**: `%RESOLUTION`, `$RESOLUTION_LINE_RE`, the recorder's
  value list, the audit roll-up, the aggregator, the glossary `flag` entry and the
  weighing section, in one task.
- **Retiring the `dropped` alias**: only when no kept record holds it. It is
  digest-bound evidence, so the alias stays as long as records exist; it lives
  in `_is_declined_resolution` only.

## Common Issues
- **"round … is this phase's second or later round …"**: write one
  `- step-back: yes|no — <text>` line in any findings report's Author Response block.
  The refusal lists each report's cause.
- **"names no objective"**: the reason must contain `Useful`, `Correct`, `Simple` or
  `Efficient`, capitalised, as a whole word.
- **"lens X reported 'no findings' …"**: that lens has nothing to resolve; flag only
  `findings` lenses.
- **A backlog flag settles a security finding below the limit**: known, owned by the
  backlog entry "Agent backlog flag settles a security finding below the round limit".

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 312.3
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
No standing maintenance beyond the walk's counts and the owner's reading of reasons.

## Lessons Learned
*To be captured during retrospective*
