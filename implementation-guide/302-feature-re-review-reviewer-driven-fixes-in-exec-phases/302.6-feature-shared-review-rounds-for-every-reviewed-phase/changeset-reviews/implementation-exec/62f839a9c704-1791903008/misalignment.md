<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 302.6
     Review anchor: 62f839a9c7048aaf5fce8ab68033dd4d7c97b262   Run key: 62f839a9c704-1791903008
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Misalignment review: Task 302.6, implementation-exec

**Inputs.** I read the changeset (79 files) and the alignment set in full. No `{prior_round_lens_review}` was supplied, which is expected because this task's files are at v2.1.

**Degradation.** The set's header shows `defects: 1`: the `applies-when` for `central-template-pool` was truncated. Its condition is met here (pool templates and phase-set/vocabulary readers change), so I read the full condition from `.cwf/docs/abstractions/central-template-pool.md` itself. The degradation is mitigated, not ignored.

**What conforms.**
- **`docs/conventions/perl.md`:** the new migration script and its tests use `#!/usr/bin/env perl` and `use utf8`, load core modules only, and split on `^`.
- **`docs/conventions/git-path-output.md`:** `ls-tree`, `status` and `ls-files` all use `-z`.
- **`.cwf/docs/conventions/hash-updates.md`:** every recorded file in the window has a refreshed hash, and the new script is registered at owner-only `0500`.
- **`docs/conventions/design-alignment.md`:** the migration is named and placed per the "Migration" row.
- **Reuse elsewhere is good:**
  - `TaskPath` now takes layout evidence from `version_vocabulary`.
  - `shared_rounds`/`records_windows` replace scattered `ne '2.1'` tests.
  - `previous_round_disposition` replaces two copies of the same logic.
  - `trap_format_version` replaces six copies of the format-version error handling.
  - `classify_text`/`verdict_summary` now share one walk.

### Findings (advisory)

1. **The migration hard-codes the layout vocabulary, against `.cwf/docs/abstractions/central-template-pool.md`.**
   - `tree_version` (`.cwf/scripts/migrations/migrate-v2.1-to-v2.2:229-230`) lists the v2.0 and v2.1 file names as regexes.
   - The same changeset deletes `TaskPath`'s `%LAYOUT_NAMES` and calls `CWF::TaskLayout::version_vocabulary` "the one owner of that list".
   - Its v2.1 pattern is also narrower than the vocabulary: it omits `e-testing-plan.md` and `h-`/`i-`/`j-`. So this reader would disagree with `detect_format`.

2. **The migration copies TaskState's tables instead of calling them.**
   - `%REVIEWED` (line 47) repeats `%KEEPS_ROUNDS{'2.2'}`. `keeps_rounds('2.2', $letter)` already exists, documented as "the explicit-version form, for a writer composing for a target version (the migration)".
   - `plan_records` works out the family with its own `[bcd]` regex (line 311), repeating `_table_family`.
   - It builds the review directory by hand (line 313). Meanwhile `migrated_run_keys`, which reads that same `migrated` record, builds the path through `CWF::Common::preserved_rel`. The writer and reader of one record spell its path two different ways.

3. **The migration rolls its own status handling.**
   - `status_of` (line 181) matches `**Status**:` anywhere in the file. The existing reader (`status_get`/`_find_status_line_lines`, TaskState.pm:527/6089) only looks inside the Status section.
   - `%TERMINAL` (line 48) repeats `status_is_terminal` (TaskState.pm:694).
   - `%OPEN` (line 49) hard-codes status values that `cwf-project.json` configures.

4. **New calls into TaskState's private functions from other files.**
   - `ReportPreserve.pm:282-283` calls `CWF::TaskState::_round_table()` (commented as a copy kept for the contract test) and `_round_step_of`.
   - The migration calls `_collect_review_states` (line 338).
   - Nothing else in `.cwf/` calls a `CWF::TaskState::_*` function from another file; the other matches are comments.
   - Fix: add a public lookup by table alone, and export it.

5. **The migration creates files at `0644`.**
   - `write_one` (line 410) is the only `atomic_write_text` call in `.cwf/` that creates with `0644`. Every other create uses `0600`, including the round records and `resolutions` that the new `migrated`/`blank` records sit beside (`ReportPreserve.pm:374`, `cwf-record-finding-resolution:159`).

6. **Smaller re-implementations.**
   - The migration defines its own `one_line` (line 347), shadowing `CWF::ArtefactHelpers::one_line`. The same changeset switches `review-report-preserve` to that helper, and the migration already imports ArtefactHelpers.
   - Its `header_of` (line 173) is a copy of `PhaseSetHistory::_header_of`.
   - `first_config_unparseable` (`WorkflowFiles.pm:832`) repeats `load_config`'s open/read/decode code instead of sharing a parse helper.
   - `trap_format_version` returns one `"class: detail"` string, which two callers immediately `split /: /` back into two values (`review-report-preserve`, `workflow-manager.d/control`). Returning a list would suit them.

7. **New cross-document references break `docs/conventions/cross-doc-references.md`.** It says to write new references as markdown links.
   - All five changeset agent definitions gain a new `§ "Caller-supplied path inputs"` citation.
   - `best-practice-review.md` ("`security-review.md`, Exec-phase prompt template") and `plan-review.md` ("`versioning-standard.md`") cite bare filenames.
   - `versioning-standard.md` cites "`INSTALL.md`, Update", but the target heading is "Format v2.2: migrating task trees".

8. **Formatting slips.**
   - `t/closure-gate.t:1748` has two statements joined onto one line, apparently an editing slip.
   - `ReportPreserve.pm` has `%CLASSIFY_ARGS =map` (missing space).

```cwf-review
state: findings
summary: the v2.1-to-v2.2 migration re-encodes the layout vocabulary, round tables, review-directory path and status set that the same change centralises elsewhere; new code calls TaskState private functions from other modules; migration-created records are 0644 where sibling records are 0600
```