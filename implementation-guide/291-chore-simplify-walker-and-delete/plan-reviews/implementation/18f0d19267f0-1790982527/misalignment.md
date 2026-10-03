<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 291
     Plan revision: 18f0d19267f087d564d6f9f1aae3b90e44385a69   Run key: 18f0d19267f0-1790982527
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 t/common.t merge croak case: applied. It is added to Supporting Changes, and the croak text is updated (D4).
- 2 delete skill stale: applied. SKILL.md is added to Supporting Changes.
- 3 reuse git_failed: applied (D2 and the snippet).
- 4 parse_dirname header comment: applied (D1).

I reviewed the Task 291 implementation plan as it stands now against the alignment set (18 entries; one defect, a truncated `applies-when` on central-template-pool, which doesn't apply here) and the dead-code plan-time heuristics. I checked its claims against the current code.

**Last round's findings:**
- **Applied:** #1 (separate row, now D5, recorded as a refinement), #6 (`exclude` dropped, with a comment for later) and #7 (the stop threshold now follows b-NFR3).
- **No longer apply:** #2–#5, because the owner removed the net-SLOC gate and its CLI.

**What already lines up:**
- **D1:** it removes `_list_dir`'s only other caller, `delete_blockers`. The walker callers keep their current behaviour:
  - Workflow's `\A\d.*\z/s` matches today's `/^\d/`.
  - Consistency and `_task_walk` both use `parse_dirname` as their selector today, so hoisting its regex keeps their semantics. `is_task_shaped` keeps two other callers (TaskPath.pm lines 284 and 486).
- **D2:** it reuses `CWF::TaskLayout::resolve`, whose `{determined, files}` contract is at TaskLayout.pm line 199. It also reuses `capture_git`, `diag_path` and `die_partial`, and runs `-z` on both git calls as `git-path-output.md` requires. Replacing the HEAD backtick (delete, line 487) follows `perl.md`.
- **D5:** it follows the existing row-table shape.

**Findings:**

1. **D4 breaks an existing test the plan doesn't list.** `t/common.t` lines 584–585 check that `capture_git({ stderr => 'merge' })` croaks as "an unimplemented stderr disposition". D4 adds exactly that value, so step 1 will turn `prove -r t/` red. Add `t/common.t` to Supporting Changes: switch that negative case to another unimplemented value, and add a positive `merge` case. The croak text at Common.pm line 396 ("must be 'inherit' or 'discard'") also needs updating in D4.

2. **The delete skill's description goes stale and isn't in the plan.** `.claude/skills/cwf-delete-task/SKILL.md` explains exit 2 as "after a failed `remove_tree`" (line 63), which D3 deletes. Its "Refusal cases" list also lacks D2's new refusals: content other than untracked phase files, and the undeterminable-layout case. `docs/conventions/design-alignment.md` (rename/remove audit) applies. Add the skill to Supporting Changes.

3. **D2 ignores delete's existing helper for git failures.** `git_failed($what, $code, $detail)` (delete, lines 245–252) already turns `capture_git`'s three return values into a message that tells exit codes −1 and −2 apart. The After snippet keeps only `($out, $rc)` and drops `$detail`. State that D2's "non-zero exit" refusal (for both the status and `ls-files` calls) goes through `git_failed`.

4. **Minor:** `parse_dirname`'s header (TaskPath.pm lines 1197–1199) says "every other test of a task name delegates here". Once `$TASK_DIRNAME_RE` becomes an `our` used directly by two walker callers, that comment should name the regex as the rule. Fold this into D1's TaskPath edits.

**Inputs:** findings 1 and 2 rest on `t/common.t` and `.claude/skills/cwf-delete-task/SKILL.md`. Neither is among the plan's cited paths, so neither was in the supplied source histories. I read both directly. The cited sources were also read directly, so I didn't need the history artefacts.

```cwf-review
state: findings
summary: adding capture_git's stderr 'merge' option breaks a t/common.t case that asserts it croaks; the delete skill still describes the removed remove_tree step and lacks the new refusals; the git-failure refusal should reuse delete's existing git_failed helper
```