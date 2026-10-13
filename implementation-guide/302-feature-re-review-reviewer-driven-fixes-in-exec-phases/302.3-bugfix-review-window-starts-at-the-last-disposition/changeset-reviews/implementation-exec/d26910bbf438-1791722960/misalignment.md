<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 302.3
     Review anchor: d26910bbf4382f6fc6350ecb7ff5d4b8fbacfb82   Run key: d26910bbf438-1791722960
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Misalignment review: `implementation-exec` fix round for task 302.3**

**Alignment set:** `dropped: 0`, `defects: 1`. The defect is a truncated `applies-when` on `.cwf/docs/abstractions/central-template-pool.md`. It doesn't affect this review: the diff touches no template and doesn't change how the phase set is read.

**Entries that apply, and the result for each:**
- **`.cwf/docs/conventions/hash-updates.md`** — followed. All four hashed files that changed (`security-review.md`, `CWF/Common.pm`, `CWF/TaskState.pm`, `security-review-changeset`) have refreshed sha256 entries in `.cwf/security/script-hashes.json`. No permissions changed.
- **`docs/conventions/git-path-output.md`** — followed. The new `ls-files -z -m` call splits on NUL, the same way as its sibling call.
- **`docs/conventions/perl.md`** — followed. The new git call goes through the file's own `capture_git_soft` wrapper, with the existing `:(top,literal)` pathspec.
- **`.cwf/docs/glossary.md`** — the terms are consistent. "In the index" / "staged" matches the wording `review-report-preserve` already uses for the same question.

**What matches existing abstractions:**
- `TaskState.pm` now uses `is_decline_reason` in `decline_reason_of`, `code_review_disposition_set` and `_disposition_state`. That leaves `is_decline_reason` itself as the only place that reads `%DECLINE_REASON` directly, which fits its "the one membership test" comment.
- `resolve_anchor_from_baseline` is now memoised per directory instead of through a step-0-only `$baseline_once`. Its three callers share one read and one warning. This reuses the function rather than adding a second baseline reader.
- `tracked_reports` was already in the file. Adding `-m` to it doesn't reinvent `CWF::TaskState::_tracked_set`, which is private, takes an explicit path list, and answers only the in-index question.
- The `preserved_rel` and `count_production_lines` rewrites are behaviour-preserving and fit local style.

**Findings**

1. **`round_records` re-implements the classification that `round_record_of_wf` and `%DECLINE_OF` already own** (`.cwf/scripts/command-helpers/security-review-changeset`, `round_records`, new lines ~1342–1346).
   - The new guard runs `$named =~ $CWF::Common::RUN_KEY_RE` itself and hard-codes the token `'record-unreadable'`.
   - `round_record_of_wf` (`.cwf/lib/CWF/TaskState.pm` ~1408–1413) already makes the same two decisions and names them `wf-unreadable` and `run-key-unreadable`.
   - `%DECLINE_OF` / `decline_reason_of` (~1477–1507) is the documented single mapping from those reasons to the closed set. Its comment names `round_record_of_wf`'s reasons explicitly.
   - The helper now holds a third copy of the key-validity test (the others are `_wf_named_keys` ~1353 and `round_record_of_wf` ~1413), plus a hand-copied result of the mapping. If either changes, the copies drift apart.
   - Suggested fix: run `round_record_of_wf` first, and decline with `decline_reason_of($named_why)` when the reason is one of its unreadable reasons. Keep `wf_run_key` only to obtain `$named`.
   - Related: the new comment ("The round the wf file names, read once") and the f-file note ("`round_records` reads the key once") are wrong. When `$found` is true the file is read twice: once by `wf_run_key` here and again inside `round_record_of_wf`.

These findings are advisory.

```cwf-review
state: findings
summary: the step-0 round reader hand-rolls the run-key validity test and hard-codes its decline token instead of taking round_record_of_wf's reason through decline_reason_of, a third copy that can drift; its "read once" comment is wrong, since the wf file is read twice
```