<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 302.6
     Review anchor: 3a33f9131654675e05981b35e374a2f6a32f8929   Run key: 3a33f9131654-1791909217
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Improvements review: implementation-exec, task 302.6 (round-5 fixes)

No `{prior_round_lens_review}` was supplied, so I reviewed the changeset as it stands with no previous-round context for this lens.

**What I checked**
- **`paths_differing_from_head` in `.cwf/lib/CWF/Common.pm`.** It replaces `index_flagged_paths`, which is deleted outright. Grep finds no remaining caller and no remaining use of the `index-flagged` reason string outside task docs, so nothing is left orphaned.
- **The two call sites.**
  - `_records_changed` in `.cwf/lib/CWF/PhaseSetHistory.pm` and `changed_paths` in `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` both call the one new helper rather than each rolling its own.
  - The log failure now reuses `CWF::Common::git_failed`.
- **`TaskState::max_review_rounds_invalid`** now reuses the existing `CWF::Common::printable` (Common.pm:563) to escape the step name.
- **Other existing "disk bytes against HEAD" comparisons**, to see whether the new helper reinvents one:
  - `CWF::CommittedStore::load` (one file, `cat-file` plus `read_regular`).
  - The migration's own `at_head` and `$differs` closure.
  - `plan-round-resolve`'s `derive_worktree`.
  - `security-review-changeset`'s `staged_as_on_disk`.

  The first three compare one file at a time. None of them hashes a batch of paths, so the new helper is not redundant with them.
- **The migration loop over `keys %$tracked_differ`.** It still runs `$differs`. For paths the run did not write, that re-read always says "dirty", so it does nothing. For write paths it is what excludes a stopped run's own output, so it is needed. No reduction is available there.

**Findings**

1. **The new helper is a second copy of `staged_as_on_disk`'s byte check (R3, reuse).** The helper's own comment says so: "The same rule as security-review-changeset's staged_as_on_disk".
   - **What is duplicated.** Both functions refuse symlinks and non-regular files, run `git hash-object --no-filters` over the paths and compare each result with a blob id. The only difference is where the blob ids come from: HEAD via `ls-tree` in the new helper, the staged index in `staged_as_on_disk`.
   - **They have already drifted.** `staged_as_on_disk` splits the hash output on `\n`; the new helper matches `^([0-9a-f]{40,64})$`. A comment telling readers to keep two copies in step is the drift hazard the cross-reference admits to.
   - **Reuse.** Make the comparison core the shared function, taking a caller-supplied path-to-blob map. `paths_differing_from_head` would build that map from `ls-tree HEAD`, and `staged_as_on_disk`'s `@$exact` branch (`.cwf/scripts/command-helpers/security-review-changeset:1566-1572`) would pass its staged-blob map.
   - **Cost.** This adds one file to the diff (`security-review-changeset` plus its hash entry) and leaves two consumers, below the Rule of Three. Deferring it is defensible; the note is so the second copy is a deliberate choice.

Nothing else in the diff duplicates existing code or adds avoidable new code.

```cwf-review
state: findings
summary: the new disk-against-HEAD byte check copies the hash-and-compare rule of the changeset producer's staging check (already drifted in how it parses git's output) instead of sharing one comparison that takes a blob map
```