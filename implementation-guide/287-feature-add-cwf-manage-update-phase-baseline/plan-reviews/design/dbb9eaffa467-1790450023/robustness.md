<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 287
     Plan revision: dbb9eaffa4672fe1154e53b4ea16479b48c2110e   Run key: dbb9eaffa467-1790450023
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 no trap or fallback: applied — D7 runs `report` in its own `require` eval after the history eval; on failure the covered set is empty, today's output prints unchanged, and one line reports it.
- 2 undetermined compare looks like a missing row: applied — D6 `off_set_scan()` marks such tasks unchecked, and D8 refuses unless nothing is unchecked.
- 3 spurious unreadable line on no-commit trees: applied — D7: `load` returns `none` when `ls-tree HEAD` fails and there is no worktree file.
- 4 which enumeration is known: applied — D6 resolves each kind against its own source.
- 5 dropping listing prints store text: applied — D8 step 4 (the same fix as security finding 1).
- 6 hidden-only rows and undef-task records: applied — D5 prints a line while names or `hidden` remain; D3 withheld names make no record.
- 7 duplicate-key wording and item on history kinds: applied — D4 canonical-key duplicates, plus a per-kind item rule.
- 8 unreadable worktree store: applied — D8 step 3 refuses unless the store is absent.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/287-feature-add-cwf-manage-update-phase-baseline/c-design-plan.md` (design).

I checked the plan against `.cwf/scripts/cwf-manage` (`cmd_validate`, `_phase_set_lines`, `_approve_phase_set`), `.cwf/lib/CWF/PhaseSetHistory.pm` (`check`, `_probe_repo`, `load_approvals`, `write_approval`), `.cwf/lib/CWF/Validate/Workflow.pm` (`validate`, `_collect_off_set`) and `.cwf/lib/CWF/TaskLayout.pm` (`clamp_name`, `resolve`, `compare`). The predecessor report's marker names the robustness lens. I read it only to avoid repeating points. Its findings 1, 2, 4, 5 and 7 are carried into this design: D5, D6, D3, D4 and the NFR5 path. Finding 3 was rejected by the owner, so I do not raise it again. I did not read the design.md history artefact, because nothing below depends on it. For `phase-baseline.json` no history was supplied, and none exists, since the file is new.

The layering, the allowlist, the fail-closed parse, and the refusal on an incomplete source are all sound. The gaps are in where the design contains faults, and in completeness signals that do not cover every way a source can come back empty.

1. **The design never says where `PhaseBaseline::report` is trapped, or what prints when it fails (D5, D8, Data Flow; NFR5, AC12).** After D8, the off-set lines and the `no-templates`/`root-commit` lines exist only as output of `report`. Today the off-set loop in `cmd_validate` runs outside any eval and does not depend on the history check. Three cases are unspecified:
   - If `report` dies, or `CWF::PhaseBaseline` fails to load, the off-set report disappears. That breaks NFR5 ("never costs another validate report").
   - If `report` runs inside the existing history eval, a history-check failure now also wipes out the off-set lines, which it does not do today.
   - If PhaseBaseline is loaded with `use` at compile time, a module that will not compile takes down all of `validate`, including SECURITY. The history module avoids this by using `require` inside an eval.

   Fix:
   - Call `report` in its own eval, loading the module with `require`, after the history eval. Pass `history => undef` when that eval failed, and treat undef as incomplete.
   - On failure, fall back to rendering the rows without the store. That means a render path that does not depend on `load`/`apply`, or keeping today's off-set loop and token loop as the fallback.
   - Name the fallback in D5 so AC12 has a target.

2. **Off-set completeness only covers one of the ways a row can go missing (D6, FR8, FR10).** `off_set_complete()` goes false only when Workflow's `opendir … or next` fails. But `_collect_off_set` also returns no row whenever `TaskLayout::compare` returns `determined => 0`. That happens when:
   - `_type_set` cannot determine the set (for example, the template pool is unreadable or a symlink is broken);
   - the task has an unsupported type;
   - compare's own `-d` or `opendir` check fails.

   If the template pool is unreadable, every task is undetermined. Every off-set entry is then reported stale, and `update-phase-baseline` drops all of them. That is the same failure the previous round raised, reached by a different route. The top-level `opendir $ig_dir or return ()` also needs to clear the flag, and the flag must be reset at the start of `validate()` next to `@OFF_SET`.

   Fix: define off-set completeness as "every task directory produced a determined compare". Set it false on any `determined => 0`, and on either opendir failure. Alternatively, apply it per task: never report an entry stale, and never drop one in `update`, when its task was enumerated but undetermined this run. Add a fixture with an unreadable template set to AC10.

3. **A fresh or non-git checkout gets a new "baseline could not be read" line on every run (D5, Data Flow step 2).** `report` loads the store unconditionally. `load_approvals`, which `CommittedStore::load` inherits, returns `unreadable` whenever `ls-tree HEAD` fails. That covers a repository with no commits yet (a new install before its first commit), a non-work-tree, and git being unavailable. The approvals store never shows this, because `_check` returns at the repo-wide probe before calling `load_approvals`. Moved into `report`, the same code turns an absent baseline into a reported store problem, which contradicts FR9 ("absent … prints nothing").

   Fix: have `report` skip the load (state `none`) when the history result carries a repo-wide token. Alternatively, have `load` treat a failed `ls-tree` with no worktree file as `none`. Either way, state it, and add a no-commits case to the tests.

4. **"Tasks enumerated this run" does not say which enumeration (D6).** Off-set entries are keyed on Workflow's top-level directory names. The known-task set for history rows is `$h->{tasks}`, which is empty whenever the history check is incomplete. If off-set stale entries are resolved against `$h->{tasks}`, then in a shallow clone every off-set stale entry is counted as "name no task (withheld)" instead of being named, even though the off-set source ran completely. Fix: resolve each kind's stale entries against that kind's own source: Workflow's directory list for off-set, and `$h->{tasks}` for history.

5. **D7 prints store text in the `dropping:` listing, which D6 and NFR4 forbid.** Dropped entries come from the worktree store. D7 prints their task-path and `item` clamped, but D6 says an entry's `item` is "never printed from the store", and NFR4 says store text is never printed. The approvals code names a store entry only when it resolved to an enumerated task. Fix: in the `dropping:` listing, name a dropped entry by kind and task-path only when the task-path is enumerated this run, never print its `item`, and count the rest. Or state the exception and justify it; it is a human-only terminal command.

6. **The off-set rendering leaves two cases undefined (D3, D5).**
   - A task whose printable files are all covered but which has `hidden > 0`: D5 says "listing only uncovered files (plus the unchanged withheld count)" but not whether the line still prints. It must, because withheld files are never baselinable.
   - D3 turns a withheld file into a record with `task` undef, which throws away the task it belongs to, so the per-task re-aggregation cannot get it from records. It has to come from the row's `hidden` count.

   State that the line prints when either uncovered names or `hidden` remain. State also that records with an undef task feed only the shown count, not re-aggregation.

7. **The D4 malformed rules have two small holes.**
   - "A duplicate key appears" can be read as a duplicate JSON object key, which `JSON::PP` silently collapses and cannot detect. State that it means two entries with the same canonical (kind, task, item) key, as FR9 says.
   - An entry of kind `no-templates`/`root-commit` that carries an `item` can never match: history records have no item. It becomes permanently stale rather than malformed. Either let the caller declare, per kind, whether an item is required or forbidden, and reject a mismatch in `parse`, or accept it as stale-until-update and say so.

8. **The refusal list in D7 step 4 misses an unreadable store.** It covers a worktree store that "does not parse", but not one that exists and cannot be read (EACCES, a symlink, over the size cap). `write_approval` refuses on both. Say "does not parse or cannot be read (other than absent)" so the update never overwrites a store it could not see.

```cwf-review
state: findings
summary: a failure in the new baseline rendering would drop the off-set and history warnings, since the design names no trap or fallback; undetermined task layouts (e.g. unreadable templates) make every off-set entry look stale and the update drops them all; a fresh or non-git checkout would print a spurious baseline-unreadable line; the update listing prints store text that the rest of the design forbids
```