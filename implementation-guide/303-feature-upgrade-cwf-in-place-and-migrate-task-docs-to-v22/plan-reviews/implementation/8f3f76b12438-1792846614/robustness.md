<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 303
     Window start: 8f3f76b124383fe59d93ff4fbec34c3ffaddcdce   Run key: 8f3f76b12438-1792846614
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

I found two robustness problems in the current d- plan. I left the changeset out after confirming that round 1's fixes are applied and that the window adds nothing a robustness check would catch beyond what the plan file shows.

**Inputs.** The prior-round report's marker names robustness (run key 596aa9ca06be-1792844670), so I used it. All five of its findings are applied:
- The resume defect is now subtask 303.3 (Step 0.5).
- The Step 2.6 gate is judged per tree, and Step 2.7 stages every `written` tree across all runs.
- The record path is corrected to `implementation-guide/.migrations/v2.2/`.
- Step 3.4 now runs report mode before the judgement commit.
- Step 1.10 and Step 4.4 include 1.9.
- Step 3.5 says how a phase is tested before any edit (`ROUND_EVIDENCE_FREE` or `ROUND_NONE`).

I checked the migrator's main loop, `record_state`, `write_record` and `changed_paths` (`.cwf/scripts/migrations/migrate-v2.1-to-v2.2`, lines 120–209 and 397–495).

**Findings**

1. **Report mode overwrites a `written` record, so the Step 0.5 fix can still be defeated (Step 0.5.1–0.5.2).**
   - The record checks at lines 125–137 only treat a record reading `writing` specially.
   - Take a tree that `--write` finished but nobody has committed yet. `plan_tree` reads HEAD, so it still plans that tree as `migrate`. A report-mode run then reaches `write_record($tree, $plan, 'report')` (line 171) and replaces `State: written` / `HEAD:` with `State: report`.
   - That record is the evidence Step 0.5's property depends on ("`written` at the current HEAD"). Once it is gone, the next `--write` sees a dirty tree with no `written` record, refuses it, and exits 2 — the original defect again.
   - The record is also what Step 2.7 stages from, so the tree would drop out of the mechanical commit.
   - This is a realistic order for a user after a partial failure (look at the state, then re-run), and the AC1 interrupt smoke could do it too.
   - Fix: add to 303.3's property and test that report mode leaves a `written`-at-HEAD record unchanged and reports the tree as written but not yet committed. That is the same protection lines 134–136 already give `writing`.

2. **The abandoned-tree sequence skips report mode, the gate and the mechanical commit (Step 3.5).**
   - Step 3.5 runs hand edit → waiver → judgement commit → validate → `--write` and stops there.
   - It has the gap that round 1 finding 3 fixed in Step 3.4: no report run before the judgement commit. The tree's record would first appear at `--write` with empty `reason:` lines, and Step 3.6 / FR7 cannot fill them afterwards.
   - It also ends at `--write`, with no Step 2.6 gate, mechanical commit or final validate.
   - Fix: hand edit → `--waive --abandoned` → report mode → `reason:` lines → judgement commit → validate → `--write` → Step 2.6 gate → mechanical commit → validate. Or state that abandoned trees go through Step 3.4's per-class sequence once the waiver is in place.

```cwf-review
state: findings
summary: a report-mode run overwrites a finished-but-uncommitted tree's written record as report, undoing the planned resume fix and dropping the tree from staging; the abandoned-tree sequence skips report mode, the per-tree gate and the mechanical commit
```