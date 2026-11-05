<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 303.5
     Window start: b06e9b59aa68c0c3042ddda2a75b7c345cdddf0a   Run key: b06e9b59aa68-1793861547
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- raised: improvements-1: same two dead test lines as best-practice-1. Owner: waive round 3, leave them.

One minor finding, in the tests only. The production change reuses what already exists.

**Prior round.** The input is the improvements report (its marker names this lens). Its one finding, the waived-window string built inline at five sites, is applied. `waived_window_of` sits next to `end_of` at `t/security-review-changeset.t:3483`, and a grep shows no inline `kind waived` construction left in that file.

**What I checked**
- **`.cwf/lib/CWF/TaskState.pm`**: `_mark_walk` now takes named arguments and validates them with the existing `check_named_args` (line 4923), the same way `_letter_decide` does. Both call sites (lines 2066 and 2074) are updated. No new helper and no second validation path.
- **`script-hashes.json`**: only the hash is refreshed. Nothing to reuse.
- **wf-file edits**: these are records only.
- **`t/security-review-changeset.t`**: the new helper builds on `window_record_of`, and the LC-39 assertions use the existing `credited_of` and `window_start_of`.

**Finding**

1. **R3: dead code left in LC-39 by this change** (`t/security-review-changeset.t:4477-4481`).
   - The old `isnt(window_start_of($out), $rec->{end}, …)` assertion was the only use of the second `($rec) = CWF::TaskState::round_record_read(...)` call (lines 4477-4478). The replacement assertions never read `$rec`, so that call is now dead.
   - `my $wend = end_of($w) // die …` (line 4481) assigns a variable that is never read; it only works as a guard.
   - Fix: delete lines 4477-4478 and fold the guard into the value you actually use: `waived_window_of($w) // die 'fixture: no window record'`.
   - This is test-only and low value. Whether to do it is your call.

```cwf-review
state: findings
summary: production change reuses the existing named-argument checker and the earlier waived-window helper suggestion is applied; one over-cap waiver test still re-reads a round record it no longer uses and assigns an unused end variable as a guard
```