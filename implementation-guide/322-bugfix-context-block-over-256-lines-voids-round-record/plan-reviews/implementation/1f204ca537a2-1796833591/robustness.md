<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 322
     Window start: 1f204ca537a2a1d343de2adb2230ee87b04d3c1b   Run key: 1f204ca537a2-1796833591
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; the size check runs before begin_review_run, with one line reserved for the keepalive-failed note, and a test asserts an oversize exit writes no marker and leaves no .out (Correct)
- robustness-2: applied — important; the writer counts exactly the lines read_context_block counts, tested at 256 lines written and read back and 257 lines refused (Correct)
- robustness-3: applied — minor; the phase-level skip covers blank too and matches only rest- followed by a $RUN_KEY_RE key, with a test that rest-x is still malformed (Correct)
- robustness-4: applied — minor; the rested reason string carries the reason prefix its siblings use (Correct)

Robustness review of `./implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/d-implementation-plan.md` (implementation).

**Predecessor.** The design-phase robustness report carries the robustness marker. Its three round-3 findings were applied at the round limit, and all three are in this plan:
- the denies are scoped to the review layout, with a test that a same-named file elsewhere stays writable (l.58, l.122);
- a corrupted `rested` record marks every record-absent run `rested-record-unusable`, and this is tested (l.41, l.97);
- `rest_apply` resumes after an interruption, and both interruption points are tested (l.49, l.108).

**What I checked.** The changeset holds only `c-` and `d-` plan text, so there was no code to apply the rubric to. I checked the plan's claims against the code:
- `security-review-changeset`: the run-boundary ordering (l.856–898), the `.out` write (l.900, l.1001) and `render_context_block` (l.2420)
- `CWF::IO::read_context_block` (l.322–345)
- `TaskState`: `review_runs_unaccounted`, `_review_run_names`, `%RUN_RECORD_KIND`, `compose_run_record` and `parse_run_record`
- the phase-level files tracked under `*-reviews/<phase>/`

`e-testing-plan.md` is still a stub, so this plan's test list is the only test specification so far.

## Findings

1. **The oversize refusal comes after the run marker is written, and it leaves the previous round's `.out` in place.**
   `begin_review_run` writes the new run marker and keepalive ref at l.861. That is before `render_context_block` runs at l.960, which is where Step 2.1 puts the size check. The begin-review comment says the `.out` is deliberately never swept, and `write_bytes` replaces it only on success.
   After an exit 1, scratch therefore holds a marker naming a new run nobody will review, next to the last good round's `.out`. That `.out` describes a different window. If anything reads it, or a skill misses the exit code, the stale changeset is reviewed and recorded under the new key. This task exists to close exactly this kind of record/run mismatch.
   Fix: do the line count before `begin_review_run`, with one line reserved for the `keepalive-failed` note (the only block line decided later). Failing that, unlink the `.out` on the refusal path. Either way, add a test that an oversize exit leaves no `.out`.
   Grade: Correct, important

2. **No test pins where the bound sits, so the writer and reader can disagree by one line.**
   `read_context_block` accepts at most 256 lines strictly between the header and the terminator. It refuses when `@lines >= $CONTEXT_MAX_LINES` before it pushes the next line. Step 2.1's only test is "many declared rules exits 1". A writer that counts the header or terminator, or uses `>` where the reader uses `>=`, still passes it. It would then either refuse a valid block or write a 257-line block every reader voids, which is the original defect.
   Fix: in Step 2.1, state that the writer counts exactly the lines the reader counts. Add tests that a 256-line block is written and read back by `read_context_block`, and that a 257-line block exits 1.
   Grade: Correct, important

3. **The phase-level skip in `review_runs_unaccounted` misses `blank`, and its `rest-*` match is not stated to be strict.**
   `_review_run_names` gives every plain file the kind `other`, so it is noted as `malformed`. Line 43 skips only the `%RUN_RECORD_KIND` names and the `rest-<run-key>` files. `blank` is also a phase-level run record: `compose_blank_record` writes it, and 432 are tracked in this repo alone. So `blank` would still show as malformed.
   Separately, if the `rest-` match is a prefix rather than `rest-` followed by a key matching `$RUN_KEY_RE`, a stray `rest-anything` would be hidden silently rather than flagged.
   Fix: skip `blank` as well, and match only `rest-` followed by a valid key. Add a test that an off-grammar `rest-x` is still reported as `malformed`.
   Grade: Correct, minor

4. **The `rested` entry for `%RUN_RECORD_KIND` drops the `reason ` prefix.**
   Line 35 gives the reason element as `'a round record was never written; the owner kept its reports'`. Both existing kinds' reason strings start with `reason `, and so does c-'s record grammar. `parse_run_record` compares the last line exactly, so the plan's string still round-trips. But a reader or test written to c-'s grammar, or the history scrub's re-seal check, would reject it, or the two strings would drift.
   Fix: write the reason string as `'reason a round record was never written; the owner kept its reports'`.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 4
summary: the oversize refusal fires after the new run marker is written and leaves the last round's changeset file in place; no test fixes whether the writer and reader agree at exactly 256 versus 257 lines; the unaccounted-runs skip misses the existing blank record; the new rested kind's reason line drops the reason prefix its siblings and the design use
```