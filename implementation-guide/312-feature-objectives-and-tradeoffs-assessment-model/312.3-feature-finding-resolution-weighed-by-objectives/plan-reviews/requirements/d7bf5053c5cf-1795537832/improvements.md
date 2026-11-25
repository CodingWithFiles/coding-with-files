<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 312.3
     Window start: d7bf5053c5cf81a11f7b39d4b42fed6125e2aedb   Run key: d7bf5053c5cf-1795537832
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — Today lists dropped's existing checks; FR2/FR5 carry them over under the new name, fixtures renamed not added (Simple).
- improvements-2: applied — the limit clause is deleted from the open decision (Simple).
- improvements-3: applied — FR7 names phase_review_audit's per-round roll-up; AC10 deleted (Correct, Simple).

I re-checked last round's five improvements findings against the current file, read the changeset (it covers only the b- file, so there is no code to apply a changeset rubric to), and checked the plan's claims against the helper, the closure gate and the status walk.

**Prior context read:** a-task-plan.md (312.3), read in full. I did not read the `phases.md` history artefact: b- cites that file only for status values, and none of my findings depend on it. Last round's improvements report was read whole; its marker names this lens.

**Prior round:** all five findings were applied in the current file. NFR3 is gone. Security is stated once, in FR5. The step-back question sits in FR1's home. `dropped` is renamed and widened. One leftover: AC10 now only points back at FR5's AC (see finding 3).

**Checked against code:**
- /home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/cwf-record-finding-resolution L140–189
- /home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm: `finding_resolution_refusal` L3383–3423, `phase_review_audit` POD L3444–3461, closure flag loop L3988–4065
- /home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/status-aggregator-v2.1 L377–390

## Findings

1. **FR2 and FR5 describe as new several checks that `dropped` already has. Say they carry over under the new name.** The recorder already does all of this:
   - It refuses a missing Author Response line, the wrong verb and an empty reason, one check each (helper L171–176).
   - It refuses a security finding when the flag is recorded (L164).
   - It keeps designations raise-only across a rewrite (L143–146).
   - It refuses a security `applied` at the g- limit (L181–182).

   The closure gate already re-checks a dropped security finding at closure (TaskState L3998–3999). So FR5's "runs when the flag is recorded and again at closure", and most of FR2's and FR5's ACs, pass today for `dropped`. As written, c- and d- may plan and build these again.
   - Fix: in "Today", say that these checks exist for `dropped`. Restate FR2/FR5 as "`dropped`'s reason and security checks carry over unchanged to `declined`; their existing fixtures are renamed, not added".
   - What is actually new:
     - (a) the recorder's at-limit-only refusal (L162–163) is removed;
     - (b) `finding_resolution_refusal` treats a `declined` flag like a settled `backlog` (L1416, one predicate);
     - (c) the rename.
   - Trade-off: none lost. This is `Simple`/`Efficient`: one tested path renamed, not a second one beside it.

2. **The second half of open decision 2 does not need deciding.** It asks how the recorder tells a below-limit round from an at-limit one. The recorder already calls `at_limit` (helper L152–158). Once `declined` is allowed in every round (FR2), it no longer needs a limit test at all. The only limit-dependent rule left is the g- security `applied` refusal, which already exists and FR5 keeps unchanged.
   - Fix: delete that clause, and keep the open decision to how the step-back answer is spelled.
   - Trade-off: c- has one fewer question to answer, and there is no new branch to maintain (`Simple`).

3. **FR7 points at the wrong "today", and AC10 repeats AC5.**
   - FR7: drops are counted only on the agent-close line (status-aggregator L390). `phase_review_audit`'s per-round `resolutions` hash counts `applied`, `backlog` and `raised`, not `dropped` (TaskState POD L3453). Below-limit declines need one more key there, which is the real work, and "as it counts drops today" hides it.
   - AC10 adds nothing beyond AC1–AC8's inclusion of FR5's AC, plus the Constraints line on owner routes.
   - Fix: reword FR7 as "`phase_review_audit` counts `declined` per round, as it counts `applied`". Delete AC10.
   - Trade-off: none lost (`Simple`).

What I weighed and kept:
- **FR4 as an enforced refusal, rather than a prompt-only convention.** Convention is cheaper to build. But a model skips optional steps, so a prompt-only step back fails the a- criterion that "what was decided is on record". The enforced version costs one parsed line per round, which is the better trade-off.
- **The rename with permanent legacy reading of `dropped`.** The owner named `declined` as a deliverable, and a- limits compatibility to exactly this.

```cwf-review
state: findings
findings: 3
summary: the decline's reason and security checks already exist for the at-limit no-fix value and only need renaming; the below/at-limit distinction need not be decided; the audit count and one acceptance criterion are misdescribed or redundant
```