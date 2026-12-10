<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 322
     Window start: 6af715bbc0407793f2f44015e6bf51552a54643e   Run key: 6af715bbc040-1796831619
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; NFR1 replaced by a structural bound, as robustness-7 (Efficient)
- improvements-2: applied — important; FR1 narrowed to derived-upstream, FR4 covers the rest, as robustness-4 (Simple)
- improvements-3: applied — important; FR5/FR6 now extend an existing owner route and its run-record kinds rather than add an approval path; FR7's round-limit answer follows the discard precedent (counts 1) (Simple)
- improvements-4: applied — minor; NFR2 scoped to refusals this task adds or changes, reusing the existing remedy texts (Simple)

## Improvements review: 322 b-requirements-plan.md

**Prior context:** I read `a-task-plan.md` in full; it was the only prior plan file supplied. I read the changeset artefact's file list: it holds only the a- and b- plan diffs, with no code paths to apply a rubric to. I did not read `plan_source_history[.cwf/docs/workflow/phases.md]`, because the plan cites that file only for status values and nothing in this lens depends on it. `plan_source_history[#1]` was refused by the caller ("path shape"), and nothing I assessed needed it. There was no prior round.

**What I checked:** `CWF/IO.pm` (`$CONTEXT_MAX_LINES = 256`, l.322), the closure refusals and owner routes in `CWF/TaskState.pm` (`owner_round_record` l.3422, `_post_round_refusal` l.3445, `%RUN_RECORD_KIND` l.4391), and `cwf-review-round-discard`.

The size-contract half (FR1–FR4, NFR3, NFR5) is about the right size. FR2 and FR4 are cheap, and each guards a real failure. Four findings follow.

## Findings

1. **NFR1's 10% timing bound solves a problem no prior phase states.** The a- plan raises no performance concern; the defect is a size refusal. A relative timing bound needs a before/after benchmark of the same 1000-file changeset on this repo, and on a ~2 h task it would be a noisy, flaky gate. Fix: delete NFR1. If a guard is wanted, use a structural requirement that the fix adds no per-file subprocess or git call. The FR1 1000-file test already exercises the path. Trade-off: you lose a measured number, but no stated risk needs one.

2. **FR1 widens to every per-item record type when FR4 already covers them.** FR1 asks that the block is "never refused … for any number of … verdicts, unrepresentable nodes, notes". FR3 asks that the reader stays bounded "beyond anything the helper can write". Taken together, those two force every one-per-item record type out of the block or into a count-derived bound, which means redesigning record types that have never overflowed. FR4, the build-time check, already turns any future overflow from a silently voided round into a loud failure before review. That removes the hazard a- Risk 3 names. Fix: limit FR1 to the derived-upstream lines, the defect actually seen, and let FR4 stand as the net for the other types. Trade-off: a huge count of notes or verdicts would fail at build instead of succeeding. That failure is early and visible, and there is no evidence those counts grow.

3. **FR5–FR7 do not point at the existing owner-route mechanism, and FR6's "same approval surface" is ambiguous.** Two surfaces already exist:
   - (a) owner-run terminal helpers with a typed confirmation, which write a sealed run record: `cwf-review-round-discard`, writing `%RUN_RECORD_KIND` in `TaskState.pm:4391`;
   - (b) the dialog-recorded code-review disposition, `waived`/`re-review`.

   (b) deliberately cannot reach this case: `owner_round_record` refuses a `waived` answer when the round has no record (l.3437), and `_post_round_refusal` skips the waiver for `round-end-unusable` (l.3457).

   The natural fit is a third kind in `%RUN_RECORD_KIND`, written by a sibling of the discard helper or by a keep-reports mode of it. Two kinds is the point where the Rule of Three says to reuse, not invent. That precedent also answers most of FR7: `migrated` counts 0 and `discarded` counts 1, so a recovered round counts 1 and buys no extra round.

   Fix: in FR6, name surface (a). Then either fold FR7 into FR5 with the round-limit answer stated, leaving only the anchor question for design, or state that FR5 extends the existing run-record kinds. Trade-off: this fixes one design choice in the requirements, but it removes an open question and a possible second approval path.

4. **NFR2 is unbounded in scope.** "Every refusal names the round key, the cause, and the command that resolves it" reads as a requirement on every existing gate refusal. `TaskState.pm` already routes owner-choice refusals through one text (`$OWNER_CHOICE_TEXT`, l.205) and `%LIMIT_REPAIR`. Fix: limit NFR2 to the refusals this task adds or changes: the FR4 build failure, the FR5 ineligible-record refusal, and the record-absent closure refusal, which should name the new route. Reuse the existing remedy-text tables.

```cwf-review
state: findings
findings: 4
summary: drop the unasked-for 10% timing bound; narrow the never-refused requirement to derived-upstream lines since the build-time check covers other record types; build the recovery route on the existing discard-helper run-record kinds and name which owner approval surface it uses; limit the refusal-wording rule to refusals this task adds
```