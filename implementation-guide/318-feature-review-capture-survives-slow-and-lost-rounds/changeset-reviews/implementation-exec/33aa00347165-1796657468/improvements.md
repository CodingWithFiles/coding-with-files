<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 318
     Window start: 33aa00347165c6ddb6a4bcf7ebd0a076472b69bc   Run key: 33aa00347165-1796657468
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — @order is pushed in the main loop; the second walk is gone (Simple)
- improvements-2: applied — privacy_inputs is shared by both callers (Simple)

## Improvements review: implementation-exec fix pass, Task 318 (round after `2f23804ca4fe-1796656730`)

I read the whole changeset and the previous round's improvements report, whose marker names this lens. I checked each of its five findings against the code as it stands now:

- **1, applied:** `_collect_review_states` now carries `summary` through its fence-aware, heading-closing walk (TaskState.pm:7146). `refresh_block` reads state, report, summary and order from it, and its private loop is gone.
- **2, partly applied:** `held_summary` only fixes and summarises now, and a broken scanner refuses the lens. But the resolution of the private locations and the scanner was copied into `refresh_run` rather than shared (finding 2 below).
- **3, applied:** `is_aside_name` and its export are gone, and the comment is corrected.
- **4, applied:** `held_reports` keeps the `admitted` answer and its reason (`admit_why`), and `refresh_run` reads them instead of asking again.
- **5, applied:** the family is checked once, through `run_marker_family_for_phase`.

New code checked for reuse:
- `$LINE_BREAKING` now has one definition in IO.pm and Common aliases it. Grep finds no other copy of the class.
- `not-recorded` reuses the `key` that `latest_run` already returns, now passed through `previous_round`.
- `_phase_state` goes through `review_wf_file` and `status_get`.
- The `review_lock` guard on a failed lock call and the `held_reports` problem list add nothing that an existing helper already provides.
- The `held: unknown (...)` line is formatted inline in three places (the record step, the refresh and the checkpoint commit). It is a single string, so a helper would cost more than it saves.

## Findings

1. **`_collect_review_states` walks the block a second time just to get the lens order**
   The new loop at TaskState.pm:7154–7159 repeats the main loop's own fence skip, `$head_re` match and `%lens_of` lookup to build `@order`. The main loop already reaches each lens heading at line 7105–7108, where `$states{$name} ||= {}` marks the first time a lens is seen. Adding `push @order, $name unless $states{$name};` before that line gives the same first-seen order in the same pass. `%seen_order` and the second walk could then go. Nothing is lost.
   Grade: Simple, minor

2. **`refresh_run` copies the record step's privacy-input resolution instead of sharing it**
   review-report-preserve:706–711 repeats lines 278–285 of the same script: `private_locations`, then `scanner_state` if locations resolved, then turning a broken state into `scanner-broken`, then refusing on no locations. Its comment says it does this "as the record step does", so the two blocks are kept in step by hand.
   A local sub in the script returning `($locs, $pstate)` or `(undef, undef, $cause, $detail)` would serve both callers, and each caller would keep its own refusal wording. This is the shared routine the previous round's finding 2 asked for. It now covers the resolution only, because `held_summary` has shrunk to fix plus summarise. Removing the copy loses nothing.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: the lens-order list in the shared review-block reader walks the block a second time instead of being collected in its main pass; the refresh copies the record step's private-location and scanner setup instead of sharing one routine; the previous round's other findings are resolved
```