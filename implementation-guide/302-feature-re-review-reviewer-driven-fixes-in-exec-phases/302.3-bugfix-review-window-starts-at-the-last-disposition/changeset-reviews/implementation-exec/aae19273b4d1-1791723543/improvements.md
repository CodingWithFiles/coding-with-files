<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 302.3
     Review anchor: aae19273b4d1684e4d6752331cda546fc58fe5b6   Run key: aae19273b4d1-1791723543
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Improvements review: implementation-exec, round 3 fix diff

**What I checked.** I read the changeset and the code around it: `round_record_of_wf`, `wf_run_key`, `_wf_named_keys`, `decline_reason_of` and `%DECLINE_OF` in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm`, and `round_records`, `tracked_reports`, `capture_git_soft` and `argv_batches` in `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/security-review-changeset`. I also searched `.cwf/` for code this diff could have reused instead of adding new code:
- An existing "staged and unchanged" or blob-comparison helper: none. `TaskState::_tracked_set` (line 3823) only answers whether a path is in the index, not which blob is staged, so `tracked_reports` cannot reuse it. The only other `hash-object` use is the single-file call in `plan-mechanical-check`, which makes two uses, below the Rule of Three. A new `staged_as_on_disk` is justified.
- The unreadable-phase guard in `round_records` tests two raw reason tokens rather than `decline_reason_of(...) eq 'record-unreadable'`. That is correct: the mapped form would also catch `enumeration-failed` and `<unreadable>` from the named round's own record, which would decline the whole phase instead of one run.
- `count_production_lines` (three lines to one), the baseline memo storing a scalar, and dropping the second read of the phase file are all reductions. The diff mostly removes code: one read of the phase file in place of two, and one `ls-files` call in place of two.

**Findings** (advisory, all small):

1. **`wf_run_key` is now exported with no outside caller (R3).** This diff removed its only import from outside `TaskState.pm` (from `security-review-changeset`). A search of `.cwf/` and `t/` finds it called only inside `TaskState.pm`, by `_wf_named_keys` (line 1350) and `round_record_of_wf` (line 1409). It is still in the export list (`TaskState.pm:57`) and still documented as a public API (`=head2 wf_run_key`, lines 1361–1368). Removing it from the export list and turning the POD into a plain comment would shrink the module's public surface. Leaving it invites a new caller to bring back the second read of the phase file that this round just removed.

2. **`_round_agrees` makes a needless copy (R3/R4).** It takes `$lines` by reference and then copies it with `my @lines = @$lines;` (diff hunk at `TaskState.pm:1424`). Either use `$lines` directly in the two calls that need it (`wf_lens_set`, `_collect_review_states`), or pass `@lines` from the caller. Splitting the sub out is otherwise the smallest way to add `$key` as a third return value, since it avoids touching every `return` in the body.

3. **The new tests overlap the existing ones (R3).** The new subtest `a Run key line that cannot be read declines the phase` sits next to the existing `a Run key line that holds no run key declines the phase` (`t/security-review-changeset.t`, about line 4185). Both append to the f- file and assert `none record-unreadable`, so the three cases could be one subtest. Also, `name_round` gets the run key back out of `$dir` with a regex, after `put_round` (line 3989) already computed it. Having `reviewed_once` return the round's directory, or `put_round` return the key alongside it, would remove both the regex and the `glob(...)` that each new subtest uses to find the directory again.

```cwf-review
state: findings
summary: wf_run_key stays exported though nothing outside TaskState.pm calls it now; _round_agrees copies its line array for no reason; the new Run-key test overlaps the adjacent one and re-derives a key put_round already has
```