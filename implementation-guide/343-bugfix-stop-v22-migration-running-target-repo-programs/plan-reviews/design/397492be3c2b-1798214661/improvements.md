<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 343
     Window start: 397492be3c2b983e1d3bb3c66c734c9d3860bd22   Run key: 397492be3c2b-1798214661
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; the note, the new state and the catches go, and the run ends at an unreadable object, as it does today when a listing fails (Simple)

**Inputs**
- Read in full: `c-design-plan.md`, `a-task-plan.md`, `b-requirements-plan.md`, and the changeset.
- Prior round for this lens: not supplied (no findings recorded last round).
- Not read: the `phases.md` history. The plan cites that file only in its status footer.
- Code checked: `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` (lines 1-480 and 520-789), `status_records`, `paths_differing_from_head` and `pinned_git` in `.cwf/lib/CWF/Common.pm`, and the child environment set-up in `.cwf/lib/CWF/IO.pm`.
- I ran no git probe. Nothing below depends on one.

**Weighed and kept**
- **D1, private git directory:** it replaces an open-ended list of per-key overrides with one mechanism, and the plan records three failures of that list. The extra set-up is worth it. Linking `info/exclude` is needed for FR4's ignored-file row.
- **D2, unstaged change judged by bytes:** I considered setting `core.fileMode=false` in the private config instead. That covers the executable bit only. The byte rule also covers a file whose bytes equal HEAD's but which status lists because of a conversion, so the plan's version should stay.
- **D2, submodule parameter on `status_records`:** the helper hard-codes `--ignore-submodules=none`, so one optional argument is the smallest change that keeps its other callers as they are.
- **D4, trust statement for the scrub:** smaller than extending D1 to `DEST`, and FR3 allows it.

## Findings

1. **D3 builds per-tree recovery that no requirement asks for; ending the run at the unreadable object is simpler**

   Where: D3, "Where the note is read" and the `changed_paths` bullet; also "The unreadable note" in the Component Overview.

   What is wrong: D3 adds these parts:
   - a variable that outlives the call and is cleared for each tree;
   - two places that must remember to read it;
   - a new `unreadable` plan state;
   - new catches around `changed_paths` in the loop and in the undo.

   Their extra benefit is that "one bad tree no longer ends the run". FR5 and AC6 ask only that the tree is refused with its cause and a failure status, that nothing in it changes, and that the object is never taken as absent. Today `head_paths` and `changed_paths` already end the run when git fails. The note is also easy to break: a later `at_head` call placed after the last check would again read an unreadable object as absent, which is the fault FR5 forbids.

   Alternative (mine; not in the plan): when `at_head` or `head_paths` finds an object unreadable, it calls one small sub that prints the tree's refusal through `tree_line` and does `exit EX_WRITE`.
   - `exit` is not caught by the `eval` around `plan_task`. That answers the plan's stated reason for a note over a thrown error.
   - `record_state` still loses its own `ls-tree` call and its `git-failed` state.
   - By the script's own comment, `plan_tree` reads every input before a tree's first write. The undo also plans before it touches a file. So the exit leaves that tree unchanged.
   - `changed_paths` can keep dying as it does today. If its message must name the tree, it can use the same sub.

   Trade-off: trees sorted after the bad one are not reported or migrated in that run. The cost is limited:
   - `--exclude` is tested before any object is read, so the operator can skip the bad tree and re-run;
   - trees already written read as `already v2.2` on the re-run;
   - the main cause, a partial clone, has the same remedy for every tree: use a full clone.

   One case needs care. `stopped_elsewhere` wraps `changed_paths` in an `eval` so that a git failure there costs only a hint. An exit from `head_paths` would cut that remedy text short, so that call must keep a plain `die`, or the design must accept the shorter text.

   What to do: replace the note with the exit. If continuing to later trees is wanted, say so in D3 as a deliberate addition and give its reason, because the present rationale covers only why a note is better than a thrown error.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: handling an unreadable git object with a per-tree note, a new plan state and extra catches exceeds what is required; printing the refusal and exiting at the failed read is simpler, at the cost of not reaching later trees in that run
```