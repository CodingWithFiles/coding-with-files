<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 322
     Window start: b57dcd18d3c5c187af90633c245c01506a46fb9f   Run key: b57dcd18d3c5-1796893053
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — important; Correct: covered runs include the latest record-less run

- misalignment-2: applied — important; Correct: covered runs' reports are still privacy-scanned, whole and check-only

- misalignment-3: applied — minor; Correct: the five subs are added to D5, the grep patterns widened and anchored, and the four test files listed

## Misalignment review: design, Task 322 (pass 2)

**What I read.** I read the plan, the alignment set, the changeset's file list, both predecessor reports and `dead-code-audit.md` § Plan-time heuristics.
- Both predecessor markers name the misalignment lens.
- The alignment set has one defect: `central-template-pool` has a truncated applies-when. It does not apply here.
- I did not need the plan-source histories (6 of 14 cited paths were not supplied because of the path cap). I read the current code directly: the recorder l.255–320, `privacy_fix`, `phase_round_records`, and a `git grep` of every rest-route name under `.cwf/`, `.claude/` and `t/`.
- The changeset's code paths are mostly the first-pass rest route, which D5 removes. I found no separate misalignment in them beyond what is listed below.

**Earlier findings.**
- Last design round's three findings were about scrub, TrustFiles and unaccounted runs for the rest records. They are moot now that D5 removes those records. D5 names the scrub bindings, the TrustFiles `rest-*` entry and the `%RUN_RECORD_KIND` entries.
- Both requirements-round findings are reflected: FR5 removes the route, and D2's message names the project setting.

**What conforms.**
- D3 reuses the existing window waiver: `--waive --window --from-changeset`, the `# window-record` read and the tree check (recorder l.279–304). The plan's citations match the code.
- The refusal at l.316–318 is the right place to relax.
- `hash-updates.md`, `docs/conventions/perl.md` and `design-alignment.md` (removal audit) are covered by Constraints and D5.

## Findings

1. **D4 lets `privacy_fix` skip earlier record-less runs only, but its loop refuses the record-less latest run too, so the sibling still cannot close**
   - **What is wrong:** `cwf-checkpoint-commit` l.319–326 refuses every run in `phase_round_records` with `unless $run->{record}`, the latest included. D3 waives a latest round whose reason is `record-absent`. D4 relaxes `latest_end` for that round, but its `privacy_fix` change skips only "a `record-absent` run that is not the latest". Step 3 of the Data Flow assumes closure passes, yet `privacy_fix` still refuses the waived latest round as `record-absent`.
   - **What to do:** have the `privacy_fix` skip also cover the latest record-less run when the verified waiver names its key. Add that case to the Data Flow and to a test.

   Grade: Correct, important

2. **The skip drops the existing Author Response privacy check instead of reusing it**
   - **What is wrong:** a record-less round's reports are on disk and committed. Today's code (l.335–358) does not leave such reports unchecked: it runs `CWF::Privacy::private_findings` over their Author Response regions, because CwF does not rewrite a round with no record. D4's "skips" removes that check along with the rest route, so private text in a waived round's reports would reach a closed phase unscanned.
   - **What to do:** for the runs the waiver covers, keep the `private_findings` scan, with the existing "remove by hand or discard" refusal. Take the report set from the run directory, not from a rest file. Otherwise state the residual and get the owner to accept it.

   Grade: Correct, important

3. **The FR5 grep check misses names that would survive the removal, and catches unrelated words**
   - **What is wrong:** D5's check greps for `RoundRest`, `round-rest`, `rested` and `rest-<`.
     - It misses `rest-*`: TrustFiles `@RUN_RECORD_NAMES`, `run_record_globs` (TaskState l.4619) and `.claude/settings.json` l.191–194.
     - It misses `compose_rest_detail`, `rest_detail_parse` and `rest_detail_read` (TaskState l.1926–2045). D5's TaskState list also omits those three subs, so they could survive as dead code while the check passes.
     - `rested` matches the plain English "rested on" in `t/phase-set-consumers.t` l.413 and `t/workflowfiles-v21.t` l.434. As written, the check can never return nothing.
     - The Tests bullet omits the rest cases in `t/history-scrub.t` (TC-17), `t/review-report-preserve.t`, `t/cwf-claude-settings-merge.t` and `t/trust-files.t`.
   - **What to do:**
     - Add the three subs to D5's TaskState list.
     - Widen the patterns to `rest-\*` and `rest_detail`, and anchor `rested` to identifiers or tokens (for example `\brested\b` outside those two comments, or `round-rested|rested round|rested-`).
     - List the four test files as changing.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: closure still refuses the waived latest round because the checkpoint privacy step's new skip covers only earlier rounds; that skip also drops the existing Author Response privacy scan of reports with no record; the removal grep misses the rest glob and three rest-detail subs and matches unrelated prose
```