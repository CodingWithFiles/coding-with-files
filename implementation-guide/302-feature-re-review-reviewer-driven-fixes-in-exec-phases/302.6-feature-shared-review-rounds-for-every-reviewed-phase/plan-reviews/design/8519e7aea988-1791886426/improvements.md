<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: design   Task: 302.6
     Plan revision: 8519e7aea988262c9cb0fc096a77963db25f1d19   Run key: 8519e7aea988-1791886426
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied (membership rather than one last key, with robustness-1) — no ordering needed; circular per-call refusal dropped.
- improvements-2: applied — the migrated disposition quotes the migrated-rounds record's own text.
- improvements-3: applied — b- FR11 drops the route clause and the duplicate re-check; NFR5 excepts runs named in the migrated-rounds record.

**Improvements review: 302.6 `c-design-plan.md` (design), fix round 6, with the amended `b-`**

**What I read**
- **Prior plans:** `a-task-plan.md` and `b-requirements-plan.md`, both in full. I also read `amended_files_diff` whole.
- **`prior_lens_review`** (requirements run `90587e75730e-1791877923`): read whole, and its marker names improvements. Its one finding is still applied: blank records go only to Finished phases (`b-` FR11, `c-` D10 item 4).
- **`prior_round_lens_review`** (run `c8fd41515515-1791880971`): read whole, and its marker names improvements, design. All three findings are applied in the current file:
  - one boundary record per migrated phase, with the per-kind rules dropped (D6, D10 item 3, Not chosen);
  - the closure gate is re-run on the outcome (D10 Judgement items);
  - the duplicate fixed-text section is gone, and its variants now sit under the Round record interface.
- **Change records:** `plan_change_committed` (f9cc7bcc) and `plan_change_worktree` (only the Status flip), both read whole.
- **Source histories:** 5 supplied, none read. I checked the code at HEAD instead:
  - `CWF::PhaseSetHistory::_replay` is at `:211`.
  - `phase_round_records` sorts runs by run-key epoch (`TaskState.pm:1249–1280`, through `CWF::Common::run_key_epoch`).
- **Owner decisions:** I do not re-raise these: the `validate`-side history check reusing the replay, the boundary wording, keeping the blank record, and the unseeded `--write`.

**Findings**

1. **The boundary record has no position, so "before it" and "after a v2.2 run" cannot be computed.**
   - **Where:** D10 item 3 ("every run listed before it"), D10 ¶ "Boundary and blank records… A boundary record listed after a v2.2 run of its phase (by run epoch) is refused", D6 (count "after the phase's migration boundary record"), D4 (`migrated` "until a v2.2 run follows it"), and `b-` FR11's boundary bullet.
   - **Problem (R1, R3):**
     - Runs are ordered by the epoch in their key (`TaskState.pm:1280`).
     - The boundary is a fixed path, `<family>-reviews/<phase>/boundary`, and its record (Interface Design) has no epoch and names no run. So code has nothing to compare against.
     - The per-call refusal is also circular. A run counts as "v2.2" only because it comes after the boundary, so "boundary after a v2.2 run" needs the very ordering that is missing.
   - **Simpler alternative:** the migration writes one more fixed line into the boundary, `last <run-key>`, naming the latest run it migrated.
     - "Before" then means "epoch ≤ that key's epoch". D4, D6 and item 3 all read it the same way.
     - The per-call "listed after a v2.2 run" refusal can go. A run after the named key is v2.2 by definition. A boundary naming the wrong key, for example one written by hand later, is already reported by D10's `validate` provenance check, which is the accepted risk in `b-` NFR4.
   - **Trade-off:** one field is added to a fixed-text record, and one per-call rule with no defined input is removed. The digest already binds task and phase, and now also binds the key. The cost is that the migration must pick the latest key, but `phase_round_records` already returns runs in that order.

2. **The migrated-phase disposition quotes the blank record's text, but `migrated` now comes from the boundary.**
   - **Where:** D4 "Dispositions": "for a migrated phase `not supplied: this record intentionally blank, reason v2.2 migration backfill`".
   - **Problem (R1, R2):**
     - `previous_round` returns `migrated` for every phase that has a boundary. That includes phases whose re-sealed or unchanged records exist and have no blank record.
     - So a reopened migrated `g-` with real records would tell its reviewers the record is "intentionally blank", which is false.
   - **Fix:** take the disposition from the boundary: `not supplied: rounds before this were migrated from v2.1`. Keep the blank record's wording for the D10 item 4 block line only.
   - **Trade-off:** none.

3. **`b-` FR11 still has the route rule that `c-` dropped as undecidable, and states the re-check twice.**
   - **Where:** `b-` FR11 "Judgement items": "a phase's status changes only through its own skill or `cwf-set-status` … The code then re-checks the result". Also the new "Report mode" bullet: "re-applies the closure gate to every phase whose status the agent changed".
   - **Problem (R1, R3):**
     - The route clause is the requirement-level form of last round's finding 2. Nothing can check it, and `c-` D10 now says "the outcome is checked, not the route".
     - "Whose status the agent changed" is route-based wording again. `c-` uses the checkable form: "was a status item and is now terminal".
     - "The code then re-checks the result" duplicates the Report mode bullet.
   - **Fix:**
     - In Judgement items, delete the route clause and "The code then re-checks the result".
     - In Report mode, reword to "every phase listed as a status item that is now terminal".
     - Optionally, add one clause to NFR5 ("a damaged record … counts towards the round limit") excepting runs before a migration boundary. Otherwise NFR5 and FR11's "rounds before it do not count" conflict for a damaged pre-migration record.
   - **Trade-off:** none. The requirements get shorter and now match the design.

**Not findings**
- **Blank record beside the boundary.** Mechanically the blank record now does nothing the boundary does not: it counts zero and grants nothing, and `previous_round` reads the boundary. That makes it a second matched file kind with its own provenance check. It is kept by the owner's decision, as the "self documenting" marker `a-` quotes, so I do not propose cutting it.
- **No premise finding.** v2.2, the deprecation, the agent-run migration and the `validate`-only history check are owner decisions recorded in `a-` § Explicit request and in this round's caller context.

```cwf-review
state: findings
summary: the migration boundary record carries no run key or time, so "runs before it" and "boundary after a v2.2 run" cannot be computed — record the last migrated run key in it and drop the circular per-call refusal; the migrated-phase disposition wrongly says "record intentionally blank" for phases that have real records; the amended requirements keep the uncheckable status-route rule the design dropped and state the re-check twice
```