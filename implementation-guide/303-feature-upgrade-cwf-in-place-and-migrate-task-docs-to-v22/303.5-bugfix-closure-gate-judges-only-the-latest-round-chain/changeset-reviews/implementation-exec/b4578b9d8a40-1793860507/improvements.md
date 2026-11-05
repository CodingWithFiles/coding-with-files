<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 303.5
     Window start: b4578b9d8a406efde0fc1e03001a09cb4974bf7b   Run key: b4578b9d8a40-1793860507
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- applied: improvements-1: waived_window_of beside end_of replaces all five sites; the strip-and-reappend of the end was a no-op, so it appends " kind waived".

One advisory finding, in the tests only. The production change reuses what already exists.

**What I checked**
- **`.cwf/lib/CWF/TaskState.pm`**:
  - The new `_mark_walk` is the existing per-letter loop moved out of `latest_end`, not new code. Gate mode no longer calls `latest_end` recursively with `accept => 'mark'`; it calls the same walk mark mode uses. So the shared FR7 rule now lives in one function instead of two call paths. That is a net reduction in duplication.
  - `_latest_chain` now takes `_letter_decide`'s named arguments, which `check_named_args` already validates in `_letter_decide`. It adds no second check.
- **BACKLOG and wf-file edits**: these are records only, with nothing to reuse.
- **`t/latest-end.t`**: the LC-34b gate twins use the file's existing `$g`, `round`, `latest` and `$ph` helpers.
- **`t/security-review-changeset.t`**: the new subtests use the existing `probed_once`, `put_round`, `put_migrated`, `rename_run_key`, `credited_of`, `window_start_of` and `end_of` helpers, plus `CWFTest::Fixtures::sealed_disposition` and `must_read_text`. LC-37 strips the `Run key:` line with its own regex. That is a different operation from `rename_run_key`, so it is not a duplicate.

**Finding**

1. **R3 — the waived-window string is now built inline at five sites.** Each site takes a window record and swaps its `end` field for `end <tree> kind waived`. Three copies already existed, at `t/security-review-changeset.t:3980`, `:4111` and `:4300`. This changeset adds two more: LC-36 (line 4429) and the new LC-39 over-cap case (line 4476). The Rule of Three was already met before this change. A small helper next to `window_record_of` / `end_of` (lines 3472–3480) would replace all five, e.g. `waived_window_of($stdout)` returning `window_record_of` with the `end` field cut off and `" end " . end_of($stdout) . " kind waived"` appended. It is test-only and low value; whether it is worth doing is your call.

```cwf-review
state: findings
summary: the production change reuses the existing walk (the mark walk is moved out, not copied, so gate and mark share one loop); the tests add a fourth and fifth inline copy of the waived-window string, which a helper next to end_of in the test file would replace
```