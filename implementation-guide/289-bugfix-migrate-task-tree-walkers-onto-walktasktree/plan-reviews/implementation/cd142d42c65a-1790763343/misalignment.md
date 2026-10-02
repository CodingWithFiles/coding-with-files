<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 289
     Plan revision: cd142d42c65a564163a922557ce3b840373ac01b   Run key: cd142d42c65a-1790763343
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 `/cwf-new-subtask` grammar: applied — `289 289.N bugfix "…"`.

Misalignment review of `/home/matt/repo/coding-with-files/implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/d-implementation-plan.md` (implementation). First round on this file.

**What I checked**
- The alignment-set entries whose `applies-when` conditions are met: `hash-updates.md`, `decimal-hierarchical-numbering.md`, `docs/conventions/perl.md`, `design-alignment.md` and the glossary. The set reports one defect: the `central-template-pool` `applies-when` is truncated. That entry does not bear on this plan.
- The plan-time heuristics in `dead-code-audit.md`.
- That every cited test file and helper exists.
- The `/cwf-new-subtask` argument grammar.
- The live references to `_clamp_status` and `clamp_status_value`.

23 of the 31 cited source paths were not supplied, because the path cap is 8. I checked the claims I relied on directly at HEAD, so no finding depends on the missing history.

**The design-phase review's findings, checked against this plan**
All three were applied and carried through:
- D11 is now scoped. `perl.md` gets a D11 note in 289.3.
- D4 resolves the root through `find_base_dir`. There is no `walk_root`.
- D3 removes `$saw_dirs_ref`, and D5 covers both `next_task_num` and `find_first_free`.

**What the plan reuses correctly**
- It reuses existing code rather than adding parallel versions: the walker, `parse_dirname`, `find_base_dir` and `clamp_status_value` (`TaskLayout.pm:116`, already used by `Validate/Workflow.pm:278`).
- The `_clamp_status` deletion lists its only live references, `SubtaskGate.pm` and `BACKLOG.md`.
- Hash refresh follows `hash-updates.md`, including the rule that lib `.pm` files carry no `permissions` key.
- Merges into the parent branch are ff-only.
- Every cited test file exists.

**Finding**

1. **Step 1's `/cwf-new-subtask` calls do not match the skill's argument grammar.**
   - The skill parses `<parent-num> <num> [<type>] "description"` (`.claude/skills/cwf-new-subtask/SKILL.md:28`; its example is `/cwf-new-subtask 1 1.1 chore "..."`).
   - The plan writes `/cwf-new-subtask 289.1 bugfix "…"`. That reads `289.1` as the parent and `bugfix` as the subtask number, so the parent lookup fails or the command is refused.
   - **Fix:** write all three calls as `/cwf-new-subtask 289 289.1 bugfix "…"`, and the same for 289.2 and 289.3.

```cwf-review
state: findings
summary: the three planned subtask-creation commands omit the parent task number the new-subtask skill requires as its first argument, so each would be parsed with the subtask number as the parent and fail
```