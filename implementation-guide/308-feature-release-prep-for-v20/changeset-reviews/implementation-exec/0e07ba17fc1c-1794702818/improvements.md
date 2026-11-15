<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 308
     Window start: 0e07ba17fc1c18acdda7b2bd26ac4d96d394c839   Run key: 0e07ba17fc1c-1794702818
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — the reasons come from the correlation; `infer_task_context` resolves no signal again.
- improvements-2: applied — the v2.0 check sits after the one de-duplication and returns `candidates => [sort @unique]`; `_split_v20_votes` resolves each task once in a plain loop.
- improvements-3: applied — `$CWF::TaskPath::V20_UNREAD`; the message, `cwf-manage` and migrate use it. `unsupported_text` stays as the one home of migrate's `unsupported: it uses …` prefix, which two callers share.
- The uncounted point: `_dead_script` now holds the three repeated lines.

Improvements review of the Task 308 implementation-exec changeset (`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-308/security-review-changeset-implementation-exec.out`). This window is mostly the fix round for the last review.

## What I checked

I read the previous improvements report (its marker names this lens) and every hunk in the diff. Then I checked the touched code against the current source: `TaskContextInference.pm` (`infer_task_context` and `correlate_signals` in full), `TaskPath.pm` (`resolve_num`, `trap_format_version`), `TaskLayout::clamp_name`, and a grep across `.cwf/` for the v2.0 wording.

All five findings from the last round are applied, and each fix reuses existing code:
- `is_v20_record` sits beside `dir_is_v20`, and `refuse_if_unsupported` uses it.
- `$V20_NAMES` and `$V20_REMEDY` hold the wording; the next point is about the part they do not hold.
- `task_row` now builds one record.
- `create_v20_task` sits beside `create_task_chain`.
- The settings prune now uses `clamp_name`.

Other changes also reuse what exists:
- `_classify_format` uses the existing `trap_format_version` and adds no new matcher.
- `record-phase-sets` now names v2.0 tasks by number, like its other report lines.
- The dry-run verb replaces a substitution on the real-run text.

Three small items remain. All three are in the new code.

## Findings

1. **`infer_task_context` re-resolves every signal's task, which undoes the one-resolve-per-task fix.** In `.cwf/lib/CWF/TaskContextInference.pm:94-95`, the reasons filter calls `resolve_num($_->{top})` once per signal to drop v2.0 votes. `correlate_signals` has already worked this out once per distinct task (`%v20`, lines 180-181), and every `uncorrelated` result carries the non-v2.0 tasks in `candidates`. The uncorrelated branch already resolves each candidate at line 88. A lookup such as `my %c = map { $_ => 1 } @candidates; grep { !$_->{null} && $c{ $_->{top} // '' } } @signals` gives the same reasons with no extra `resolve_num` (and so no extra `detect_format`) calls (R4). Returning the filtered signals from `correlate_signals` would also work.

2. **The new early return in `correlate_signals` repeats the de-duplication done a few lines below.** The `$deliberate_v20` block (lines 190-198) builds its own `%u` to de-duplicate the tasks and returns an `uncorrelated` record. Lines 201-206 then compute the same set as `@unique`, and the existing `uncorrelated` returns (lines 228-245) already use `candidates => \@unique`. Moving the `$deliberate_v20` check below line 206 and returning the same shape as those returns removes the second de-duplication and keeps one record shape (R3). There is also a third de-duplication, the `do { my %u … keys %u }` in the `%v20` map (line 181). It could be written once if the tasks are collected first.

3. **The "no longer reads" clause is still written out in three places.** `$V20_NAMES` covers what such a task uses, but ", which this version of CwF no longer reads" is still typed out in `CWF::TaskPath::UnsupportedLayout::message` (`TaskPath.pm:699-700`), `cwf-manage:1224-1225` and `migrate-v2.1-to-v2.2::unsupported_text` (lines 352-353). Last round's finding asked for one source of this wording. A third variable beside `$V20_REMEDY`, or an `unsupported_layout_text` helper as that finding suggested, would finish the job, and `unsupported_text` could then go (R2, R3). This is low priority.

A smaller point, not counted as a finding: in `cwf-claude-settings-merge`, the same two lines (`return 0 unless defined $path && _printable_script($path); return -e $path ? 0 : 1`) now appear three times (lines ~430-447). One `_dead_script($path)` helper would cover all three.

```cwf-review
state: findings
findings: 3
summary: the earlier review's fixes reuse existing helpers, but task inference again checks each signal's task for v2.0 although that was already worked out once per task, the new uncorrelated return repeats the task de-duplication done just below it, and the wording that CwF no longer reads v2.0 tasks is still typed out in three places
```