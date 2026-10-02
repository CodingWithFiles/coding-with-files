<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 289.5
     Plan revision: 7bf1e385669bc05d359659270bdb5612f4fa323d   Run key: 7bf1e385669b-1790927760
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 dropped task never named: applied by removal — the status-aggregator recovery is dropped; the run fails closed instead.
- 2 root itself unreadable exits 13: applied — trap around `enumerate_tasks` is part of D5 (exit 1); 0000 and 0300 roots added to the tests.
- 3 hook root behind an unreadable parent: applied — roots are `stat`-ed; non-ENOENT is `hook_unreadable`.
- 4 stripper order and end-of-file POD loosening the source rules: applied — `_check_file` keeps today's stripper; `_hook_code` strips POD before truncating.
- 5 withheld label inside a command: applied — the command is offered only for a clamped path.

I reviewed the design against the robustness lens. I checked it against `delete` (lines 96–100, 212–223, 550–553), `TaskPath` (the unreadable croaks, `rethrow_if_broken`, `walk_task_tree`), `WorkflowFiles::list`, `status-aggregator-v2.0`, `StatusAggregator::Core::view_scope` and `unreadable_text`, `record-phase-sets`, `PerlConventions::validate`, `_check_hook_trap` and `_strip_pod_and_comments`, and `PhaseSetHistory::violations`. I confirmed the predecessor marker is for the robustness lens. Every item in it was applied in b-, and this design follows them: ENOENT is the only "absent", one task's failure is reported for that task alone, and an all-unreadable top level stays partial.

What holds up:
- D1's finding against AC1(c) is correct. The trap is set only around Call 2 (`delete:552`). `_verify_target` calls neither `resolve_arg` nor `find_children`.
- Every unreadable croak in `TaskPath.pm` starts with the prefix, so the `index == 0` test loses no real case.
- D7 and D8 have no robustness issues.

Findings:

1. **D3 never names the dropped task: it leaves the report path silent.**
   - The design adds the task to `$scope->{skipped}` and relies on the existing report. But `view_scope` computes `unreadable` once, when it returns (`StatusAggregator/Core.pm:211-212`). Both the text (`unreadable_text`, `Core.pm:226-227`) and JSON outputs read `unreadable`; `skipped` only gates them.
   - Result: the row is dropped and the run exits 3, but the task is named nowhere. That is the fail-open outcome NFR5 forbids.
   - **Fix:** add the entry to both lists (`clamp_task_path` for `unreadable`) through one small helper, or derive `unreadable` from `skipped` at report time. AC3 should check that the task is named in both text and JSON.

2. **D5 treats the common case as a race to "check at implementation".** I ran it: `record-phase-sets --base-dir <dir>` on a mode-0000 directory exits **13** (the errno), printing `… Permission denied at .cwf/scripts/migrations/record-phase-sets line 107.`
   - `resolve_task_root` succeeds on the root itself, because `lstat`, `abs_path` and `stat` only need search permission on its parent. The croak comes from the uncaught `enumerate_tasks` at line 107.
   - The existing TC-14 covers only an unreadable *ancestor*.
   - **Fix:**
     - Make the trap around `enumerate_tasks` part of the design, not something to decide later. It should map to 4 in D1's three-line order: `rethrow_if_broken`, pass on anything that does not start with the prefix, then exit 4.
     - Add mode-0000 and mode-0300 roots (the root itself, not an ancestor) to AC5.

3. **D6 leaves a hook root behind an unreadable ancestor reading as "no hooks".** `validate` checks `next unless -d $abs` (`PerlConventions.pm:515`). `-d` is false on ENOENT and on an EACCES on an ancestor alike, which is the same absent-versus-unreadable mix-up FR3 fixes. The design's directory check runs only inside the walk, after `-d` has passed.
   - **Fix:** `stat` the root. ENOENT means skip; any other errno is `hook_unreadable`. Add an AC6 case with an unsearchable parent of a hook root.

4. **D6's two stripper rules change `_check_file`'s results in ways `validate` on this repo cannot show.**
   - **(a) Order is unstated.** If the stripper truncates at `__END__` before removing POD, an `__END__` line inside a POD example also hides the live code after that POD from the source rules. That loosens a check, which NFR4 forbids. Remove POD first, then truncate, and say so.
   - **(b) POD ending at end of file widens what is removed.** Today a column-0 `=word` line with no `=cut` after it (in a heredoc, say) removes nothing. Under the new rule it removes everything to end of file from what the source rules see.
   - "No current result changes" proves only today's files. **Fix:** add a `_check_file` test showing that a forbidden pattern after a closed POD block and after a heredoc is still flagged. Alternatively, record the end-of-file loosening as accepted residue, as FR6 did for the trap check.

5. **D2 (minor): the withheld label lands inside a command the reader is told to run.** The per-task fix text interpolates the label into `` `cwf-manage approve-phase-set $task` `` (`PhaseSetHistory.pm:553-554`). With `report_label`, a withheld path becomes `(unprintable task path) [1/2]`, and the parentheses are a shell syntax error if pasted. **Fix:** when the path is withheld, use fix text that says to identify the task by its numbers, rather than offering a command to paste.

```cwf-review
state: findings
summary: a status-view task dropped as unreadable exits 3 but is never named because the report list is precomputed; an unreadable task root itself already crashes record-phase-sets with errno 13 rather than being a hypothetical race; a hook root behind an unreadable parent still reads as no hooks; the stripper's new rules can hide live code from the other source rules
```