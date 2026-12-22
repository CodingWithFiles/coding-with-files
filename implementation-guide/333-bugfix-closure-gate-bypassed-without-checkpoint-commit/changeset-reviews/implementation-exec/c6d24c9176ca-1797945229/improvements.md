<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 333
     Window start: c6d24c9176ca03458d5abfbd70e89a6409304a96   Run key: c6d24c9176ca-1797945229
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: declined — minor; Simple: it would state the family rule a second time, as the finding itself says. The remaining defect is one inline table lookup
- improvements-2: applied — minor; fixed after the checkpoint commit, as one check that also covers security-1 (Simple)

# Improvements review: Task 333, implementation-exec (third round)

## What I checked
I read the changeset whole, then the code it touches or could reuse:
- `CWF::Seal`: `_closure`, `blob_at`, `phase_close_state` and the whole commit judgement
- `CWF::TaskState`: the round table lookups, `stem_round`, `backlog_uids`, `finding_resolution_refusal`, `_round_count`
- `CWF::TaskLayout`: `review_token_of`, `checkpoint_stem`
- `CWF::WorkflowFiles`: `round_table`, `phase_letter_of`
- `CWF::Common`: the git wrappers
- `t/commit-closure.t`

I read the previous improvements report; its marker names this lens. I could not run anything, so the findings come from reading the code.

## Conclusion
Last round's three findings are fixed as described:
- `_closure` always passes the seals it already read.
- `backlog_uids` uses the now-public `blob_at`. No `_blob` caller is left in `Seal.pm`.
- The directory check comes before the file check.

The rest of the diff mostly reuses what exists:
- The location-variable fix uses `@GIT_LOCATION_VARS`.
- `_subjects` got simpler while covering more cases.
- The three documents still point to one definition of the masked lines.

I considered these and do not raise them:
- **Two `stripspace` calls in `_commit_refusal`.** They work on different text (cut and uncut), and the difference is the point of the fix.
- **The inline `git -c core.commentChar=;` block in the test.** It repeats part of `refused()`, which cannot take options before `commit`. It is a few lines, and changing the shared test helper would cost about as much.

Two small findings remain, both in `_checkpoint_refusal` and both from this round's change to where the letter comes from.

## Findings

1. **The step's letter is found by a hand-written table scan, and the family and token are then worked out again from it**
`./.cwf/lib/CWF/Seal.pm:1141-1143` gets the review token, then greps every family of `round_table()` for its letter. Later, lines 1182-1184 call `letter_family($letter)` to get the family and `round_phase($family, $letter)` to get back the token already held in `$token`.
`CWF::TaskState` already has both parts. `stem_round` (`TaskState.pm:1095-1103`) derives the family from the token, and `round_phase_letter($family, $token)` is the exported pure lookup. `stem_round` itself does not fit here, because it needs a task path before one is resolved. The same two steps do fit:
   - `$family = $token eq $stem ? 'changeset' : 'plan'`
   - `$letter = CWF::TaskState::round_phase_letter($family, $token)`

   `$family` and `$token` then go straight to `preserved_rel`, and the `letter_family` and `round_phase` calls go. `CWF::TaskState` is already loaded by `_commit_refusal`.
The `// return ()` after `chain_of($letter)` can also go. Every token `review_token_of` returns is in the round table, and `chain_of` reads the same table, so it cannot be undefined there. `$chain` is used once, at line 1198.
What it loses: the family rule would be written a second time, unless the pure half of `stem_round` is split out for both callers.
Grade: Simple, minor

2. **The "2 phase files" refusal and the new "is not named" refusal are one check written twice**
Lines 1162-1164 refuse when more than one file matches the step. Lines 1174-1175 refuse when the one match is not `$letter-$stem.md`. The first existed because an extra file's letter could decide the phase. The letter now comes from the step, so both only say that the commit must hold exactly one file for this step, with its proper name.
One refusal at the later position covers both: refuse unless `@wf == 1 && $wf eq "$rel/$letter-$stem.md"`, list what the commit holds, and give the expected name in the route. That removes one return block and one route text. No v2.2 case stops being refused.
What it changes:
   - The two tests that match the present wordings (`./t/commit-closure.t:239` and `:247`) need the shared one.
   - A pre-v2.2 task with two such files would no longer be refused. The gate leaves those tasks alone otherwise.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: Last round's reuse fixes hold; two minor simplifications remain in the commit-time checkpoint check: it scans the round table by hand for the phase letter and then re-derives the family and token it already had, and its refusals for an extra phase file and for a wrongly named one could be a single check
```