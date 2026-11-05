<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 303
     Window start: 9ec9cf63b536a977a442fa436486d2ad4dfe31d3   Run key: 9ec9cf63b536-1792933104
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied. Step 1.9 is one Bash call, still the literal command the owner approves: `--write` output to a file, then `mech-gate.pl --write-exit=$? --write-out=…`.
- robustness-2: applied. The census is the held-back set's one source; Step 1.3 cross-checks the `## Untouched` records against it.
- robustness-3: applied. Compose every header with `template_version_lines` before the first `git mv`; refuse the directory if any composition dies; a part-way failure stops with the restore line.
- robustness-4: applied. Step 2.7: anything not at v2.2 stops under FR10; a directory left behind on purpose needs the owner's decision and a matching change to a-'s success criteria.

## Robustness review: d-implementation-plan.md, Task 303 (re-scoped)

**Inputs.** Both prior reports are marked for the robustness lens. The prior implementation round reviewed the old scope. Its finding 1 (keep `--exclude` on every per-class run) is now handled in Step 2.4. Its finding 2 (the D4 waiver subtask) no longer applies because D4 is dropped. The design-round findings (re-run report mode before the judgement commit; give the open-phase round check as a concrete test) are carried into Steps 1.4, 1.6 and 1.11. The changeset holds only `BACKLOG.md` and this task's phase files, so there is no code to apply the rubric to. The mechanical check's two path advisories are both new files this task creates.

**What I checked.** I compared the plan with `.cwf/scripts/migrations/migrate-v2.1-to-v2.2`: the main loop (lines 122–209), `plan_tree` (232–266), `record_state` and `write_record` (399–437). I also checked `CWF::TaskState::template_version_lines` (TaskState.pm:4610) and the v2.0 phase files in the repository.

**Findings**

1. **`mech-gate.pl` has no way to learn `--write`'s exit status (Steps 1.9, 1.10, 1.12, 2.4).**
   - The gate passes only if "`--write` exited 0". But `--write` runs as its own step behind an owner prompt (Step 1.9), and the gate is a separate script that runs afterwards. The plan does not say how the gate gets that status.
   - The exit status is load-bearing. In two cases a tree is skipped and nothing shows it except a non-zero exit:
     - a tree with no open items that differs from HEAD (script lines 160–165);
     - a tree with an unreadable task (lines 138–141).

     In both cases `next` runs before any record is written. The gate's checks on the records cannot see this, so the tree is silently left unmigrated and is caught only by Step 2.7's census, after the fact.
   - As written, the check either gets done by hand or not at all, which contradicts the reason given for `mech-gate.pl` in Files to Modify.
   - Fix: run `--write`, `mech-gate.pl` and `git add` from one scratch script. That script passes `--write`'s exit code to the gate as an argument (for example `--write-exit=<n>`). The gate then refuses on a non-zero value and names the cause lines from `--write`'s output.

2. **The held-back set is derived from records that the excluded runs never refresh (Steps 1.6, 2.4).**
   - Step 2.4 re-derives the held-back set "from the records before each run", but every report and `--write` already passes `--exclude` for that set (script line 123). So `1-chore-rollup`'s record stays as Step 1.3 wrote it, `## Untouched` included, however many of its subtasks are renamed. Derived from that record, the tree never leaves the set.
   - The same step's other rule, that a tree leaves the set once every task directory in it reads v2.1, contradicts this. The plan does not say which rule wins.
   - Fix: derive the set from `format-census.pl`, meaning a v2.1 top-level task tree with any non-v2.1 task directory, or from a report run without `--exclude`. State that this source is authoritative. A tree that leaves the set then gets a fresh record from the next report run.

3. **`v20-rename.pl` does not say how it writes the header, and the v2.0 files contain decoy lines (Step 2.3).**
   - Each v2.0 file already has a `- **Template Version**: 2.0` line. Some also mention "Template Version" in prose: `7-bugfix-fix-task-3-workflow-docs/a-plan.md` lines 50 and 82, and `4-feature-migration-tools-to-migrate-v1.0-to-v2.0/a-plan.md` line 18. A hand-rolled substitution can rewrite prose (an FR9 breach) or add a second header line.
   - Fix: write the header with `CWF::TaskState::template_version_lines(\@lines, '2.1')`, which finds the line within `## Task Reference`. Compose every file in the directory before the first `git mv`, and refuse the directory if any composition dies (for example, no `## Task Reference` section). That keeps refusals all-or-nothing, as the negative runs expect.
   - Also say what happens if a `git mv` fails part way through a directory: stop, name the failure, and give the restore line. Today only refusals made before any rename are covered.

4. **There is no path for when AC2 cannot hold (Steps 2.3, 2.7).**
   - Renaming is conditional ("if the owner picks renaming"), and an abandoned or refused tree can be left unwritten. In either case Step 2.7's census cannot report every task directory as v2.2, and the plan does not say what happens next.
   - Fix: say that a census showing anything other than v2.2 stops the task under FR10. Any directory that is legitimately left behind needs the owner's decision recorded in `open-task-dirs.md`, together with the matching change to the success criteria. Otherwise this is a silent de-scope.

The rest of the plan is sound for robustness:
- The same exclude set is used in Step 1.6 and Step 1.9, and the records are normalised before the judgement commit, so the records `--write` rewrites match what was committed byte for byte.
- The remedies for a `writing` record match the undo-and-redo code at lines 143–154.
- The rule that hand edits are committed first matches composition from HEAD.
- Staging in the same call as the gate keeps the no-edit window closed.

```cwf-review
state: findings
summary: the pre-commit gate is required to check the write run's exit status but has no way to receive it, and that status is the only signal for a tree skipped as dirty or unreadable; the held-back set is derived from records that the excluded runs never refresh; the v2.0 rename script does not say how it writes headers in files with prose decoys; and there is no path for when the final all-v2.2 census fails
```