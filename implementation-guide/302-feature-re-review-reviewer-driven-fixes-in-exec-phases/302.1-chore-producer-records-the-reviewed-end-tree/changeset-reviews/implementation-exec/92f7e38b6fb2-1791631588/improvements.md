<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 302.1
     Review anchor: 92f7e38b6fb2b5d5a1fbc59d0dfc9346ca42671c   Run key: 92f7e38b6fb2-1791631588
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Improvements review: Task 302.1 implementation-exec, round 2**

I read the whole `.out` and the round-1 improvements report, then grepped `.cwf/` and `t/` for helpers the diff could have reused.

**Round-1 items**
- Finding 1 is fixed. `begin_review_run` now returns the parsed marker, and `keep_end_alive` calls `CWF::Common::run_key($marker->{rev}, $marker->{epoch})`. That is the same call `CWF/ReportPreserve.pm:88` makes, so the producer no longer re-parses the epoch itself.
- Finding 2 (the diff-hardening flags typed out inline) was left as it was, and finding 3 (the `real_git` test copy) was deferred. The owner has decided both, so I don't raise them again.

**Reuse that holds up**
- `cwf_ref` uses TaskPath's own `validate` and `$RUN_KEY_RE`.
- `scrub_token` takes over the renderer's closure, so the scrub class exists in one place.
- `window` and `breach` both come from one value.
- `parse_run_marker` reads `rev` and `end` in one loop.
- The `:(top,literal)` paths follow the existing `derived_stub_rules` pattern.
- The phase letter still comes from `phase_letter_of`.
- The body diff no longer needs `@body_specs`.
- One `GIT_Z_CALL_EXEMPT` entry has gone.

**Searched, nothing better to reuse**
- **`refuse_clean_filters`:** no existing filter-config or `check-attr` helper. `PhaseSetHistory.pm:199`'s `--get-regexp` asks a different question.
- **`masked_by`:** `plan-mechanical-check:370` and `TaskLayout.pm:366` also walk path prefixes, but each stops on a different test. Sharing a 5-line loop would add an abstraction without saving code (R3).
- **The `--show-toplevel` chdir:** several sites capture it (`TaskStack.pm:550`, `task-workflow.d/delete:171`, `sessionstart-hooks-check:97`), each in its own way. No shared helper exists, and adding one here would mean more files changed.
- **Test helpers:** `commit_files` adds named files, while `CWFTest::Fixtures::commit_all` does `add -A` with fixed dates, so they are not the same thing. `index_sha` and `private_index_of` already existed.

**Finding (advisory, small)**
1. In `t/security-review-changeset.t`, `marker_of` (around line 3622) works out the scratch parent with its own `s{/[^/]+/[^/]+\z}{}`. The file already has `scratch_of` (line 2347) for this, and TC-8 (line 2374) uses it as `my (undef, $parent) = scratch_of(out_path($out))`. That form saves a line and keeps one way of deriving the path in the file. It is test-only and low value, so leaving it is also reasonable.

```cwf-review
state: findings
summary: one small test-only reuse gap — the new marker_of test helper re-derives the scratch parent with its own regex instead of the file's existing scratch_of; the production changes reuse the existing run-key, task-number, scrub and pathspec code
```