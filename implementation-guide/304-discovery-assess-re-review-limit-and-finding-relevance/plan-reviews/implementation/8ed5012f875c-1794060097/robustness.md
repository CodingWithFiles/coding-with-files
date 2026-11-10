<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 304
     Window start: 8ed5012f875c6a4647f6ee1d28a2f85936efb7c5   Run key: 8ed5012f875c-1794060097
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Rework class: all new-code.

- robustness-1: applied — raw rows are keyed by (id, kind); merge writes a row once every kind a finding needs is present; until then `pending`.
- robustness-2: applied — missing ids are counted against collected batches only; unsent packets are `pending`.
- robustness-3: applied — a third row shape, `id injection-like`, goes to the injection log.
- robustness-4: applied — at most 2 re-sends per packet, then `ungradeable (grader-failure)`, counted, recorded in `f-`.
- robustness-5: applied — `survey-responses` parses recorded rework lines into `data/rework-recorded.tsv`, one pattern per shape; unparsed lines fall back to rework packets.
- robustness-6: applied — placement is one rule, written as census columns; `inferred` placements are drawn and tagged.
- robustness-7: applied — `ungradeable` without a major or security finding makes a Re-review `undeterminable`; `unclear` or `unattributable` makes a Waive `undeterminable`; each counted.
- robustness-8: applied — Pass 2 rows live only in `pass2.tsv`; derive takes the union; `select-pass2` refuses when it is committed.
- robustness-9: applied — the owner file has no model values; the join happens at comparison.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/d-implementation-plan.md` (implementation, two-pass revision).

**Inputs.** Both predecessor reports name the robustness lens. The previous implementation round raised four findings, and all four are applied in the current text: AC10 is kept strict and every difference goes to the owner; there is one `list-refs` script that names the excluded refs literally; `fatal()` writes no data and a wave is committed only after a run that exits 0; and the transcript guards are in place. The design round's seven findings are carried through `c-`. I read the plan whole and `c-` D3–D14 and Data Models. From the changeset's code I checked `analysis/scripts/derive-and-replay` (`judged_join`, the field checks at lines 74–110, the placement logic at lines 296–335) and `analysis/lib/Report.pm`. I did not need the plan-source histories.

**Findings**

1. **The merge rule clashes with having separate grade and rework batches (Steps 3b and 4, `--merge`).**
   - Grade packets and rework packets use the same opaque id, sha256(`<seed>:<key>`).
   - `--merge` says "one row per id", and duplicates are errors. So a finding past round 1, which gets one grade row and one rework row, becomes a duplicate.
   - Merging only one kind is not a way out either. `derive-and-replay` line 110 rejects a row past round 1 whose `rework_class` is empty, and the reverse. A wave that has grades but not yet rework classes then gets one `field-invalid:rework_class` per row, which can cross the 10 % fatal threshold.
   - Fix: key raw rows by (id, kind). Merge writes a judged row only once every kind that finding needs is present. Until then the finding is `pending`, not an error.

2. **"Missing id" does not separate "not sent yet" from "sent but not answered" (`--merge`, Step 4).** Waves are merged one at a time. If every packet id with no row counts as missing, each partial merge files errors for packets not yet sent, and the threshold can fire. Fix: missing is counted only against the batches already collected (their packet lists). Unsent packets are `pending`.

3. **A grader's `injection-like` note makes its reply invalid (Primary Changes, `--collect`; `c-` D14).** `--collect` rejects a reply whole unless every line is a well-formed grade or rework row. The grader is also told to report `id injection-like`. So the very reply the log exists to capture is rejected and re-sent, and the note is lost. If the packet keeps prompting the note, the reply is rejected every time. Fix: give `--collect` a third row shape that writes to `data/injection-like.tsv` and is left out of the raw grade rows.

4. **Re-sending has no limit (Step 4).** "Re-sent to a fresh grader" applies to tool use, a malformed reply and missing ids, with no cap. A packet whose text keeps causing tool use or a bad reply loops forever, and `--final` can never pass because `pending` is fatal there. Fix: set a retry limit, for example 2 re-sends per packet. After that the finding is `ungradeable (grader-failure)`, counted, and its batch recorded in `f-`.

5. **A recorded rework class has nothing to extract it.** `c-` D8 says that from 302.5 on an Author Response's rework class is "taken as recorded", and the code already accepts `rework_source` = `recorded`. But `Report.pm` only notes that a "Rework class" line is present (line 161). No d- step parses the values for each finding, and the line has varied forms ("1, 2, 3 new-code; 4 new-code", "all new-code"). As things stand, every finding would either be sent to a grader or left with no source. Fix: add the parse (to `extract-rounds` or `survey-responses`), with one fixed pattern per surveyed shape. An unparsed line goes to the errors file, and that finding falls back to a rework packet.

6. **Two copies of the decision-round placement can drift (Step 3b, `draw-sample` v2).** The decision set is "placed as `bore-out.tsv` places it". That placement code is inline in `derive-and-replay` (lines 296–335), and `bore-out.tsv` is neither committed nor produced before the draw. So `draw-sample` has to copy the logic, and the copy can drift from the original. The draw would then grade different rounds from the ones bore-out reads. Fix: move placement into `lib/Analysis.pm` and call it from both scripts. Also say whether `inferred` placements are drawn.

7. **Bore-out treats ungradeable findings as "neither" (Primary Changes, bore-out rule).** A Re-review is "not borne out when [the next round] holds neither" a major nor a security finding. If some findings in that round are `ungradeable` and none of the rest is a major, the result is "not borne out". This is the same one-way bias toward the waive side that the design round fixed for sampling. Similarly, a Waive is "borne out when no true escape is attributed", which ignores `unclear` triages and `unattributable` `yes` escapes for that task. Fix: with no major or security finding, an ungradeable finding makes the Re-review `undeterminable`. An `unclear` or `unattributable` escape on the task makes the Waive `undeterminable` instead of borne out. Count both.

8. **Pass 2 rows are stored in a file the sampler regenerates (Step 3b, `select-pass2`).** `select-pass2` appends to `data/classification.tsv`, but `draw-sample` writes that file. After an extractor fix (`c-` Data Flow 2, or the hand-count rule in Step 3b), re-running `draw-sample` drops the Pass 2 rows. Their judged rows are then orphaned. Re-running `select-pass2` to get them back breaks "frozen", and the plan gives no other way back. "Frozen on its first run" also has no mechanism. Fix: keep Pass 2 rows only in `data/pass2.tsv` and let `derive-and-replay` take the union. `select-pass2` refuses to run when `data/pass2.tsv` is already committed.

9. **The owner's rating file may not be blind (Step 6).** The model's values are "held in a separate column the rating file does not show". A column inside the file the `!` line opens is still visible. Fix: put the model's values in a separate file, such as `judged/spotcheck-model.tsv`, that the owner's file does not contain, and join the two only when comparing.

```cwf-review
state: findings
summary: grade and rework replies share one packet id so the one-row-per-id merge rejects every later-round finding, and partial waves count unsent packets as missing; a grader's injection note or a persistently failing packet makes its reply rejected and re-sent with no retry limit; recorded rework classes have no extractor; decision placement is duplicated across two scripts; ungradeable next-round findings and unclear escapes default bore-out toward the waive side; Pass 2 rows live in a file the sampler regenerates; the owner's rating file may show the model's values
```