# Fix regressions from recent CwF updates - Maintenance
**Task**: 327 (feature)

## Task Reference
- **Tracker ID**: internal-327
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/327-fix-regressions-from-recent-cwf-updates
- **Template Version**: 2.2

## Goal
Define ongoing maintenance, monitoring, and support requirements for Fix regressions from recent CwF updates.

## Monitoring
- **Closure refusals after an agent close.** A `post-round-change` refusal on the phase
  after one closed at the round limit means the carried fixes were not taken as that
  phase's work; read its seal chain before waiving.
- **`control` after a Finished g-.** It should print `continue` with the next phase; an
  `ask-user` with no open finding is the regression this task fixed.
- **Checkpoint subject warnings** from `cwf-checkpoint-commit`: a hook rewrote the subject.
  Squash detection and active hours both match that subject.

## Maintenance Tasks
- **If the checkpoint subject form changes**, change `CWF::TaskLayout::checkpoint_subject`
  and `checkpoint_stem` together; `cwf-checkpoint-commit`, `_closed_by_squash` and
  `CWF::ActiveHours` all go through them.
- **If a reviewed phase is added after g-**, the g- agent-close text in the glossary and
  `checkpoint-commit.md` (fixes go to the owner's waiver) no longer holds; revisit both.
- **Hash refresh**: every edited `.cwf/lib`, `.cwf/scripts`, skill and rule file is hashed;
  refresh `script-hashes.json` in the same commit.

## Common Issues
| Symptom | Cause | Fix |
|---|---|---|
| `cwf-checkpoint-commit` warns the subject differs and exits 1 | a commit-msg hook rewrote the subject | stop the hook rewriting it, then amend the subject to the one printed |
| g- "Size against plan": "no comparison: d- not an integer" | d-'s size estimate is not a plain integer | record the diff numstat by hand, as Task 327 g- did |
| a refusal at the round limit after an agent close | fixes were committed in the closing commit, not as the next phase's work | commit them under the next phase with `cwf-seal work` and review them there |

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Monitoring signals, maintenance triggers and common issues with their fixes are recorded
above. Nothing needs scheduled work.

## Lessons Learned
None.
