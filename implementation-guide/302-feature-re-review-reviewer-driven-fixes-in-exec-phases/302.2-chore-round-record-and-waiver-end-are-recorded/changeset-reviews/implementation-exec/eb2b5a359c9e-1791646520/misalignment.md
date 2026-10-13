<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 302.2
     Review anchor: eb2b5a359c9e605c308b684b014b2c11096a98cd   Run key: eb2b5a359c9e-1791646520
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Misalignment review: Task 302.2, implementation-exec (round 3)

**Degraded alignment set.** The header reports `defects: 1`: the `central-template-pool` entry has `applies-when-truncated`. The change touches no templates and no phase sets, so I judge that entry not to apply. Even so, the set is knowingly incomplete.

**Entries checked where their condition holds**
- `.cwf/docs/conventions/hash-updates.md`: every changed file listed in `script-hashes.json` has a refreshed sha256. That covers security-review.md, ArtefactHelpers, Common, ReportPreserve, SecurityReview, TaskState, plan-mechanical-check, cwf-record-code-review-disposition, review-report-preserve and security-review-changeset. Neither SKILL.md file is recorded there. No finding.
- `docs/conventions/perl.md`: the change follows it. It uses `split /^/`, `opendir`/`readdir`, `capture_git` with the status checked, core `Errno`, and adds `use utf8` to Fixtures.
- `.cwf/docs/glossary.md`: the waiver suffix `end <tree> kind waived` matches the glossary's *review end* ("tree … together with its kind"). Updating the glossary for the round record and the exec `Run key:` is assigned to 302.5 (FR12), so I have not counted it here.
- `.cwf/docs/abstractions/wf-phase.md`: the two SKILL edits are parallel and match the surrounding parallel text.
- `docs/conventions/design-alignment.md`: nothing is renamed or removed. The new exports have one home each.
- The four round-2 misalignment items are fixed:
  - plan-mechanical-check now calls `round_letter`.
  - `@REVIEW_STATES` lives in Common, and SecurityReview builds `%VALID` from it.
  - `record_identity` uses `$CWF::TaskPath::TASK_NUM_RE`.
  - `$REPORT_TAIL_RE` sits beside `preserved_rel`.
- Round-2 item 5, the stale `window_record_of` name in `e-testing-plan.md`, is still there. The `f-` file records it as noted for `g-`, so I have not raised it again.

Reuse is good overall. The digest and identity were lifted rather than copied. `context_records_of` replaces the helper's private breach reader. `_write_once`, `_write_in_run` and `stage()` are shared. `_plan_review_spans` now serves both `_last_plan_review_range` and the mask. Tests use one `changeset_artefact` fixture.

**Findings**

1. **`_line_text` duplicates an existing helper in the same module.** The new `_line_text` in `.cwf/lib/CWF/TaskState.pm` (diff around line 1106; file line 1353) is byte-identical to the existing `_disposition_text` at TaskState.pm:2610 (`s/\x0D?\n\z//`, return). The mask and the disposition reader now strip line terminators through two subs that must stay identical. Use one of them, renamed if the disposition-specific name no longer fits. Grounds: R3 in `.cwf/docs/conventions/standing-requirements.md`.

2. **`round_record_read` parses the task number from the directory name itself.** At diff line ~800 it calls `CWF::TaskPath::parse_dirname(basename($task_dir))` directly. `_task_num_of_path` (TaskState.pm:2616–2630) describes itself as "the one checked reader" of a directory's task number, which callers use "rather than parsing the directory name themselves". `_disposition_identity` in this same change routes through it. There is no correctness gap today, because `record_identity` then checks the number against `$TASK_NUM_RE`. The cost is a second reader of the same fact in the same module. Applies via `.cwf/docs/abstractions/decimal-hierarchical-numbering.md`, since the change touches task identity.

3. **(low) The verdict reader's grammar was half-moved.** In `security-review-changeset` `read_verdicts` (diff lines 2148–2151), only the `Summary:` pattern now uses the shared `$SUMMARY_LINE_RE`. The `**State**:` and backticked `Report:` patterns on the neighbouring lines are still inline. They are identical to the `$STATE_LINE_RE` and `$REPORT_LINE_RE` this change names in TaskState (diff line ~664), but those are private there. The `$SUMMARY_LINE_RE` comment justifies the move as "as its readers take it", and the same argument covers the other two lines of that block. Either export all three from one place, or explain why only Summary moved. Grounds: R2 in `.cwf/docs/conventions/standing-requirements.md`.

4. **(low) Test TC-2.8 in `t/closure-gate.t` picks out wf files by filename regex.** At diff line ~2903 it uses `/\A[a-j]-.*\.md\z/` over `readdir`, yet `make_repo` already returns the fixture's workflow-file list from `get_workflow_files`, and the test discards it. Using the returned `$files` (or `phase_letter_of`) would reuse the project's own source for which files are wf files.

```cwf-review
state: findings
summary: the new _line_text in TaskState duplicates the existing _disposition_text; round_record_read parses the task number itself instead of going through _task_num_of_path; security-review-changeset's verdict reader moved only its Summary pattern to the shared regex and still inlines the State and Report patterns
```