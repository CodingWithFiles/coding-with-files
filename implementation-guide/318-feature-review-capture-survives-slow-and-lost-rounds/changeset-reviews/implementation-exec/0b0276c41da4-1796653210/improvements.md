<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 318
     Window start: 0b0276c41da4a08685b0a9a7cbbb0d3912098958   Run key: 0b0276c41da4-1796653210
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — refresh_block uses review_states_of_lines and SUMMARY_LINE_RE (Simple)
- improvements-2: applied — _phase_finished goes through review_wf_file (Simple)
- improvements-3: applied — refresh_main uses resolve_task_dir, which preserved_run_dir also uses (Simple)
- improvements-4: declined — the second run resolution is a marker read; sharing it would thread state through the capture path for no measurable gain (Simple)
- improvements-5: applied — held_summary takes a summary the way the record step does (Simple)
- improvements-6: applied — ReviewCapture builds held and aside names through ReportPreserve (Simple)
- improvements-7: declined — `foo` is an untracked file of the maintainer's, outside the task, and is not committed (Correct)

## Improvements review: implementation-exec changeset, Task 318

I read the production diff in full: the skills, docs, ArtefactHelpers, Common, IO, ReportPreserve, ReviewCapture, SecurityReview, TaskStack, TaskState, cwf-checkpoint-commit, review-report-preserve, security-review-classify, cwf-manage and the two hooks. I also read the test-library additions and grepped the codebase for existing helpers in each area.

**What already reuses well:**
- `with_flock` takes over TaskStack's hand-rolled lock, which also deletes its `IO_BYTES_EXEMPT` row.
- `_cutover($key)` generalises the preserve cutover instead of copying it.
- `_compact_lines` serves both the ledger and the capture record.
- `_announce_warning` replaces an inline handler.
- `held_by_child` is one fixture shared by seven tests.

The findings below are the places where the changeset re-derives something that already exists.

## Findings

1. **The refresh writes back a `## Review:` block that it parsed with its own regexes**
   `refresh_block` in `.cwf/scripts/command-helpers/review-report-preserve` splits the block on `^(?=### )` and reads it with private patterns:
   - `^\*\*State\*\*: (.+)$`, `^Summary: (.+)$` and `` ^Report: `…`$ ``;
   - `lc` plus `s/ /-/` to turn a heading into a lens name;
   - its own `^Run key:` check.

   That makes a third reader of the block. Two already exist:
   - `CWF::TaskState::review_states_of_lines` (`_collect_review_states`): state and report per lens, fence-aware, with the any-heading terminator from Task 275.3, and since this diff the block's `run_key`.
   - `read_verdicts` in `security-review-changeset` (~line 2368): lens, state, summary and report.

   The shared line patterns `$STATE_LINE_RE`, `$SUMMARY_LINE_RE` and `$REPORT_LINE_RE` (`CWF::Common`) and TaskState's `%lens_of` cover everything `refresh_block` hand-rolls. Because this reader feeds a full rewrite through `review_block_set`, any drift from the canonical parse ends up in the wf file. Reuse `review_states_of_lines` for state, report and run key, and the Common patterns for the summary.
   Grade: Simple, important

2. **`_phase_finished` hand-rolls the lookup of a phase file by its letter**
   `CWF::ReportPreserve::_phase_finished` globs `/\A\Q$letter\E-[a-z-]+\.md\z/` with its own `opendir`. `CWF::TaskState::review_wf_file($task_dir, family =>, phase =>)` (`TaskState.pm:2933`) already finds that file. It goes through `list_md_files` and `phase_letter_of`, and refuses a symlink or an ambiguous match. The refresh path in the same changeset already calls it. Use `review_wf_file` followed by `status_get`, and drop the glob.
   Grade: Simple, minor

3. **`refresh_main` copies `preserved_run_dir`'s task-directory resolution**
   `refresh_main` repeats lines 367–386 of `ReportPreserve.pm`: `_task_tree_name`, `resolve_num` and `reroot`. It reaches the private `CWF::ReportPreserve::_task_tree_name` from outside the module to do it. The copy leaves out `rethrow_if_broken` and `refuse_if_unsupported`, which the original applies. Factor the resolution into one small exported helper that both callers use.
   Grade: Simple, minor

4. **A `findings` capture resolves the run twice**
   - `ReviewCapture::_round_recorded` calls `preserved_run_dir(create => 0)`, which looks up the git root, resolves the task, runs `detect_format` and reads the over-cap value from the artefact.
   - `_preserve_at_capture` then calls `preserved_run_dir` again for the same marker.

   The new `%ANNOUNCED` de-duplication in `_announce_warning` exists only to hide the second config warning that this double call causes. Since `$run->{create}` still lets the later write create the levels, returning the first `$run` from `_round_recorded` and passing it to `_preserve_at_capture` would remove the second resolution and the de-duplication.
   Grade: Efficient, minor

5. **The refresh has its own way of getting summaries**
   - The record step takes each lens's summary from the octets the classify judged (`$res->{copy}`, FR6), for every lens that is not `capture-absent`.
   - The refresh's `summary_of` re-reads the preserved report from the repository and cuts its body out with `body_bound`.

   So a lens taken in as `no findings` gets no summary, because it has no preserved report. The record step gives such a lens one. The refresh already holds `$h->{octets}`. Sharing one summary routine with the record step, with the privacy fix factored out of its file-scope closure, would be less code and would make the two paths agree.
   Grade: Simple, minor

6. **ReviewCapture rebuilds names that ReportPreserve owns**
   - `_held_target` builds the held report's name with `review_report_path('.', …) =~ s{\A\./}{}r`, which repeats `ReportPreserve::_held_name`.
   - The `.untrusted-<epoch>-<pid>` move-aside suffix is now written out separately in `ReviewCapture::_slot_target` and `ReportPreserve::held_move_aside`, and `_remove_run` matches it with a third pattern.

   Have `held_path` take `(lens, phase)` and give the suffix one helper, so the module that "owns the layout" actually does.
   Grade: Simple, minor

7. **An empty `foo` file at the repository root is in the changeset**
   It is a new, zero-length file that nothing reads. If it is a stray, remove it before the checkpoint; this loses nothing.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 7
summary: the refresh re-parses the review block with private regexes though a shared state, report and run-key reader exists; its phase-finished, task-dir and summary logic copies existing helpers; a findings capture resolves its run twice
```