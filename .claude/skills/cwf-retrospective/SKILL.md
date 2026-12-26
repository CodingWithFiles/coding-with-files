---
name: cwf-retrospective
description: Guide user through retrospective phase
effort: low
user-invocable: true
allowed-tools:
  - Read
  - Write
  - Edit
  - Bash
---

## Gotchas

1. **Stale status fields**: Before writing j-retrospective.md, run `workflow-manager status {task_num} --workflow` and fix any non-terminal statuses. The stop-stale-status-detector hook catches Backlog only; this manual sweep catches In Progress too. This is the most recurring workflow error.
2. **Never execute merge to main**: Step 12 suggests the merge — output the command for the user to run, never execute it yourself. Merges are a human decision.
3. **Don't skip the retrospective**: After testing-exec (g), complete all remaining workflow phases before starting new work. Jumping to new tasks or backfilling phases after the fact leaves the current task incomplete and workflow docs inaccurate.
4. **Do not absorb hash drift at retrospective time**: if `cwf-manage validate` reports `sha256` drift, the fix belongs in the task that originally modified the file, in-diff (see `.cwf/docs/conventions/hash-updates.md`). Recomputing a hash during retrospective to clear validate output silently signs whatever shape the file has now. Surface the drift instead; either re-open the originating task or schedule a dedicated follow-up task (the Task 149 pattern).

## Scope & Boundaries

**This step**: Complete j-retrospective.md with learnings, metrics analysis, and process improvements.
**Not this step**: Implementation, testing, or deployment (those are complete). This is reflection only.
**If blocked or finished**: Call `.cwf/scripts/command-helpers/workflow-manager control --current-phase=j-retrospective --task-num=<task-num>` to determine next action.

## Context

**Task arguments**: {arguments}
**Current task/workflow**: Run `.cwf/scripts/command-helpers/task-context-inference` using the Bash tool.

**First**: Run `.cwf/scripts/command-helpers/context-manager location` using the Bash tool to confirm git root.

## Workflow

**Pre-Step**: Verify git branch. Read `.cwf/docs/skills/retrospective-extras.md#verify-git-branch-before-step-1` — must be on task branch before proceeding.

**Pre-Step**: Subtask gate. Run `.cwf/scripts/command-helpers/workflow-manager gate --task-num=<task-num> --phase=j`. Non-zero exit: STOP and report its message verbatim.

**Steps 1-4 (Preamble)**: Read `.cwf/docs/skills/workflow-preamble.md` and follow Steps 1-4. Also read all task workflow files for retrospective context.

**Step 5**: Read `.cwf/docs/workflow/phases/retrospective.md` for detailed retrospective guidance.

**Step 6**: Verify task status. Read `.cwf/docs/skills/retrospective-extras.md#verify-task-status-step-6`. All phases must be "Finished" (100%) before retrospective.

**Step 6a**: Report any code review that did not happen. Read `.cwf/docs/skills/retrospective-extras.md#code-review-that-did-not-happen-step-6a`. Waiver seals (`git log --grep='^CwF-Seal: waiver'`), review seals that do not pass, and each `AGENT-CLOSED` agent close are reported, never summarised away.

**Step 7 (Execute)**:
- Open j-retrospective.md
- **Focus on**: Variance analysis, what went well, what could be improved, key learnings, recommendations
- Extract the hours estimate from a-task-plan.md. Run `.cwf/scripts/command-helpers/cwf-active-hours <num>`, copy its per-phase figures into the Time and Effort table, fill in `Measured by:`, and calculate variances. The figures are active hours: see the glossary's "active hours" (`.cwf/docs/glossary.md#active-hours`). If it exits non-zero, put its diagnostic in `Measured by:`, leave Actual as `–`, and do not substitute estimated figures. A `-` in its output is copied as `–`.
- Update Actual Results and Lessons Learned sections in ALL workflow files
- A claim about what exists on disk or in git comes from a command run that turn: [the rule](../../../.cwf/docs/conventions/session-hygiene.md#claims-about-disk-or-git-come-from-a-command-run-that-turn)

**Step 8**: Update CHANGELOG.md and BACKLOG.md. Read `.cwf/docs/skills/retrospective-extras.md#changelogmd-and-backlogmd-update-step-8` for the full workflow.

**Step 9**: Bump version. Run `.cwf/scripts/command-helpers/cwf-version-bump --task-num={current_task_num}`. Honours `phase_config.retrospective.bump_version` in `cwf-project.json` (default: true). On `bumped: v{X}`, the resulting `cwf-project.json` change is committed by the privacy round (Step 9a). For a subtask (decimal `current_task_num`) the helper is a deterministic no-op reporting `skipped: ...` — version actions apply to top-level tasks only. See `.cwf/docs/workflow/versioning-standard.md`.

**Step 9a**: Privacy round. Read `.cwf/docs/skills/retrospective-extras.md#privacy-round-step-9a` and follow it: one privacy reviewer signs off j-'s work, and every j finding goes to the owner. Then the retrospective checkpoint commit (`.cwf/docs/skills/retrospective-extras.md#retrospective-checkpoint-commit`).

**Step 10**: Create checkpoints branch and squash. Read `.cwf/docs/skills/retrospective-extras.md#checkpoints-branch-and-squash-step-10` for the full workflow.

**Step 11**: Tag version. Run `.cwf/scripts/command-helpers/cwf-version-tag --task-num={current_task_num} --message="Task {current_task_num}"` after the squash so any tag points at the final commit. Honours `phase_config.retrospective.tag_version` (default: false — CwF itself never tags from the script; tagging is human-only per `CLAUDE.md`). External adopters with `tag_version: true` get the annotated tag. For a subtask (decimal `current_task_num`) this is a deterministic no-op (`skipped: ...`) — only top-level tasks are tagged.

**Step 12 (Next Steps)**:
- **Primary**: Suggest merge to user (do not execute). Read `.cwf/docs/skills/retrospective-extras.md#suggest-merge-step-12` for the derivation rule (covers top-level and subtask cases). Then run `workflow-manager control` as in Scope & Boundaries and report its line: for a subtask it says what the parent does next once this is merged.
- **Alt**: Create follow-up tasks, share learnings

## Success Criteria
- [ ] Retrospective file written with variance analysis, learnings, recommendations
- [ ] Actual Results and Lessons Learned updated in all workflow files
- [ ] All workflow file statuses "Finished"
- [ ] Task verified at 100% via `/cwf-status`
- [ ] CHANGELOG.md and BACKLOG.md updated
- [ ] `cwf-version-bump` invoked (Step 9); outcome reported
- [ ] Privacy round sealed, or the owner's waiver recorded; each j finding put to the owner (Step 9a)
- [ ] Checkpoints branch created, commits squashed
- [ ] `cwf-version-tag` invoked (Step 11); outcome reported
