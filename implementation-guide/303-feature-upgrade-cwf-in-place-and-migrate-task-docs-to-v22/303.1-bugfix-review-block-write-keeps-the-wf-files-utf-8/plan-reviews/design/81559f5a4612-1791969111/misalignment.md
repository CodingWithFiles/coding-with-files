<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 303.1
     Window start: 81559f5a4612f1c68aa04b3019a49a1664b03720   Run key: 81559f5a4612-1791969111
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Misalignment review of c-design-plan.md (design), Task 303.1, round 4.

**What I checked.** I read the current plan in full, the changeset (the plan diff plus review reports; no code), my round-3 report, and the alignment set. The set has one defect: the `applies-when` on central-template-pool is truncated, and this plan does not touch that entry. I also checked the plan against the dead-code plan-time heuristics. To test the two new D1/D11 claims (`run_quiet` moves into `CWF::IO`, and `no_shell_spawn` admits only block-form `system`/`exec` in `.cwf/lib` and `.cwf/scripts`), I grepped for spawn sites in shipped code.

**Round 3 is resolved.** D2 now limits `Common::printable` to output that must be all-ASCII on purpose. Every caller that shows a path, subject or title to a person moves to `display`, and d- lists each caller with its choice. The changes in this round (the `run_quiet` row, the `read_context_block` contract, the scalar `capture_cmd` die, the hook `eval`, and the scope of `no_shell_spawn`) all reuse existing helpers or shapes. None of them adds a parallel mechanism.

**Finding:**

1. **D1's table, which says it lists helpers, misses four local copies of `run_quiet`/`capture_git`. D11 will flag about 20 list-form spawns without saying what happens to them.** This is the "Parallel implementation" heuristic in `.cwf/docs/dead-code-audit.md`.
   - D1 maps `cwf-detect-merges`'s local `capture_git` to `CWF::Common::capture_git`. It does not cover these copies of the same pattern:
     - `git_check` in `.cwf/scripts/command-helpers/security-review-changeset:2308`: fork, stdout and stderr to `/dev/null`, `exec('git', @NO_HOOKS, @args)`. That is `run_quiet`.
     - `_git_line` in `status-aggregator-v2.0:129` and `status-aggregator-v2.1:240`, and `_current_branch` in `.cwf/lib/CWF/Validate/Consistency.pm:165`: each a fork via `open '-|'` followed by `exec('git', ...)`. That is `capture_git`.
   - These are named subs, not single-use sites, so the note "the table lists helpers only" makes the table read as complete when it is not.
   - D11's `no_shell_spawn` row rejects any `system`/`exec` that is not in block form, with no exemptions. Besides the four above, that catches the multi-argument list-form calls in `cwf-manage` (:440, :450, :467, :630, :638, :711), `cwf-checkpoint-commit` (:134, :162, :177, :188), `Versioning.pm:365`, `VersionRouter.pm:74`, `checkpoints-branch-manager` (:49, :59, :83), `cwf-apply-artefacts:407` and `task-workflow.d/create:20`. None of these can reach a shell today.
   - The plan says nothing about whether these sites move onto the existing `run_quiet`/`capture_cmd`/`capture_git` or are each rewritten in block form. Without that, D16 step 7 becomes about 20 local rewrites. Each would repeat the fork/exec code those helpers already contain.
   - Fix: add rows to D1 for `git_check` (to `run_quiet`) and for `_git_line` and `_current_branch` (to `capture_git`). State the rule for a direct `system`/`exec`: move it onto the existing helper where the output handling matches (silenced, or captured), and use block form only where it does not. Examples of the second case are `checkpoints-branch-manager`'s `git log`, which prints to the terminal, and the `exec` hand-offs in `VersionRouter` and `task-workflow.d/create`. d- then lists each site against that rule.

Nothing else in the plan is out of line with the alignment set. The paths of the files involved:
- /home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/security-review-changeset
- /home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/status-aggregator-v2.0
- /home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/status-aggregator-v2.1
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Consistency.pm
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/Common.pm (`run_quiet` at :288)

```cwf-review
state: findings
summary: four script-local copies of the quiet-run and git-capture helpers are missing from the move table, and the new block-form-only spawn rule will flag about twenty safe list-form calls with no stated choice between moving them onto the existing helpers and rewriting each one locally
```