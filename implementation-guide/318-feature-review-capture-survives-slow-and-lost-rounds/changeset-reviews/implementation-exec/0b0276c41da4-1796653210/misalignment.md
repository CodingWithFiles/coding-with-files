<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 318
     Window start: 0b0276c41da4a08685b0a9a7cbbb0d3912098958   Run key: 0b0276c41da4-1796653210
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — _phase_finished goes through review_wf_file (Correct)
- misalignment-2: applied — refresh_block uses the shared line grammar (Correct)
- misalignment-3: applied — refresh_main uses resolve_task_dir and run_marker_family_for_phase (Simple)
- misalignment-4: applied — ReportPreserve owns the held-file names; ReviewCapture uses them (Simple)
- misalignment-5: applied — the refresh takes summaries as the record step does (Correct)
- misalignment-6: declined — compaction keeps lines byte for byte; a malformed line is skipped by every reader and leaves at retention, so re-parsing on rewrite adds a second grammar check for no reader (Simple)

## Misalignment review: Task 318, implementation-exec

**Alignment set degradation.** The header shows `defects: 1`: the `central-template-pool` entry's `applies-when` is truncated. This change touches no workflow-file template and no phase set, so I judged that entry on its visible text. The set is still knowingly incomplete, so a clean result on that entry would not prove much.

**Entries whose condition the change meets:**
- `.cwf/docs/conventions/hash-updates.md`: every modified hash-recorded file has its sha256 refreshed in the same change, and no permissions changed. Aligned.
- `.cwf/docs/conventions/tmp-paths.md`: the new `review-runs/` directory and the lock files sit under the checked scratch parent, reached through `review_state_parent`/`in_dir`, with 0600 files in 0700 directories. The convention now documents the files that live at the parent. `write_bytes` creates directory levels as 0700. Aligned.
- `.cwf/docs/conventions/shell-hygiene.md`: the documented `--refresh` command is a single line and uses the repo-relative path. Aligned.
- `docs/conventions/perl.md`: aligned.
  - The new lock primitive went into `CWF::IO` as `with_flock`.
  - `TaskStack::with_lock` now uses it, and its `IO_BYTES_EXEMPT` row was dropped.
  - `cwf-manage`'s update lock is kept, with a stated reason.
  - Core modules only, `use utf8;`, and `opendir`/`readdir`.
- `docs/conventions/cross-doc-references.md`: new references use markdown links. Aligned.
- `.cwf/docs/glossary.md`: the four new terms (join limit, late report, held report, refresh) are defined and used consistently. Aligned.

The other entries' conditions are not met.

**Reuse that is good:**
- `review_report_path`, `capture_record_admits`, `_scratch_levels`/`_family_file`, `in_dir`/`_in_run_dir`, `_write_in_run` and `print_bytes` are all reused.
- `review_block_set`, `compose_round`, `round_record_read`/`parse`, `preserve_lens`, `stage` and `lens_detail` are reused in the refresh.
- `_announce_warning` folds a duplicated `__WARN__` handler into one.

**Outside this lens:** an empty, untracked `foo` at the repo root is in the changeset as a new file.

## Findings

1. **`_phase_finished` re-implements `review_wf_file`, with a weaker match**
   `CWF::ReportPreserve::_phase_finished` (changeset around line 1110) finds the phase file by its own regex, `/\A\Q$letter\E-[a-z-]+\.md\z/`, and takes the first `readdir` hit. `CWF::TaskState::review_wf_file($task_dir, family =>, phase =>)` (TaskState.pm:2933) already maps family and phase to the wf file. It goes through `list_md_files`/`phase_letter_of`, and it refuses `wf-ambiguous` and `wf-symlink`. `review-report-preserve` already uses it. The copy accepts a symlinked or duplicate phase file without saying so. Use `review_wf_file` and `status_get` on its result.
   Grade: Correct, minor

2. **`refresh_block` parses the `## Review:` block with its own regexes, not the shared line grammar**
   `review-report-preserve` `refresh_block` (changeset around lines 2405–2432) reads `**State**`, `Summary:` and `Report:` with the ad-hoc patterns `^\*\*State\*\*: (.+)$`, `^Summary: (.+)$` and ``^Report: `([^`]+)`$``.
   - CWF::Common.pm:851–856 defines `$STATE_LINE_RE`, `$SUMMARY_LINE_RE` and `$REPORT_LINE_RE` as "a lens section's record lines as their readers take them". The SKILL text this change edits warns that `_collect_review_states` parses those shapes and that a cosmetic variation voids the record.
   - The copy is stricter about whitespace (it needs exactly one space and keeps trailing blanks) and does not skip fenced lines.
   - Because the block is then rewritten for every lens, a lens the gate reads fine can come out with an undef or altered state.

   Use the Common regexes, or `review_states_of_lines`.
   Grade: Correct, minor

3. **`--refresh` hand-rolls task resolution beside the script's one shared derivation**
   `refresh_main` (changeset around lines 2246–2279) resolves the task itself: `find_git_root`, then `CWF::ReportPreserve::_task_tree_name`, then `resolve_num`, then `reroot`.
   - `_task_tree_name` is a private sub, called across the module boundary.
   - The sequence skips the `rethrow_if_broken` and `refuse_if_unsupported` (Task 308) steps that `preserved_run_dir` applies. `held_reports`/`_classify_held` then read the task directory before `refresh_run` calls `preserved_run_dir` anyway.
   - The script's own comment calls `preserved_run_dir` "ONE derivation, shared".
   - The family/phase check reads `%CWF::Common::RUN_MARKER{...}{phases}` directly instead of the exported `run_marker_family_for_phase`.
   - It repeats the `--family`/`--task-num` validation that the main path does a few lines below.
   Grade: Correct, minor

4. **The held-file layout is not owned by one module**
   The `ReportPreserve` run-directory header says "This module owns the layout", but:
   - `ReviewCapture::_held_target` rebuilds the held name with `review_report_path('.', …) =~ s{\A\./}{}r`. That duplicates `ReportPreserve::_held_name` and has no undef guard.
   - The `.untrusted-<epoch>-<pid>` aside name is built in two places (`ReviewCapture::_slot_target`'s `aside` and `ReportPreserve::held_move_aside`). `_remove_run` recognises it with a third, unanchored pattern (`/\.untrusted-/`).

   The implementation-plan misalignment round raised the aside-naming reuse; the change has a second copy instead of one shared one. Export one name builder and one aside builder from `ReportPreserve`.
   Grade: Simple, minor

5. **The refresh takes a lens's summary from a different source than the record step does**
   This change makes the record step take a lens's summary only from the octets the classify judged (FR6, `$res->{copy}`). The refresh instead runs `summary_of` on the *preserved* report path. A held `no findings` report has no preserved report, so after it is taken in its block entry has no `Summary:`, even though its octets are in hand (`$h->{octets}`). Derive the summary from the held octets, privacy-fixed, as the record step does.
   Grade: Correct, minor

6. **Compaction no longer rewrites lines through the files' own grammar**
   `ArtefactHelpers::_compact_lines` replaces the ledger rewrite, which went through `read_ledger` and `ledger_entry_text`. The removed comment said that grammar was "asserted rather than assumed because this rewrites the file". It is replaced by a generic `(?:\A|\s)run=(\S+)` scan that keeps any line whose run id is valid, byte for byte, in both the ledger and the capture record. A line that is malformed apart from its run id now survives every boundary until retention. The `<epoch>-` extraction from a run id is also repeated inline in `_compact_lines` and in `sweep_runs`, next to the new `is_run_id`.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 6
summary: the refresh and held-report code re-implement existing helpers (phase-file lookup, review-block line regexes, task resolution, held and aside naming) with weaker checks, and take a summary from a different source than the record step
```