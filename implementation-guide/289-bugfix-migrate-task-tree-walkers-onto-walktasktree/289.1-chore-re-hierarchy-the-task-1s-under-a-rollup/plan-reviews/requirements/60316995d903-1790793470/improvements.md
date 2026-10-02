<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: requirements   Task: 289.1
     Plan revision: 60316995d90341d94e4c4e2812c524deaf721b76   Run key: 60316995d903-1790793470
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 NFR4 overstates (off-set entries drop): applied — FR5 and NFR4 state the real diff.
- 2 restatements: applied — NFR5 points at AC6, duplicate constraint removed, NFR3 folded into FR3.
- 3 FR4 content list vs AC4: applied — cut to why + the three moves.

**Improvements review: 289.1 requirements**

**Prior context:** I read the whole of 289.1 `a-task-plan.md`. From the parent I read only what the structural map pointed at: Task 289 `b-requirements-plan.md` FR9 (lines 145–158) and AC9 (lines 310–314), and `c-design-plan.md` D9 (lines 256–287). I did not read the parent `a-task-plan.md` Goal/Success Criteria sections, because 289.1's a- quotes the parent contract. There was no prior round and no worktree change record. The supplied `phase-baseline.json` history is one commit, and I read all of it.

**What I checked in the code:**
- `git grep` for live references to the three old paths outside task directories found only `CHANGELOG.md`, which is historical, and `implementation-guide/phase-baseline.json`.
- `implementation-guide/phase-set-approvals.json` is also keyed on task paths, but it has no task-1 entries. FR5's "only phase-baseline.json" holds.
- `.cwf/lib/CWF/PhaseSetHistory.pm` `_replay` follows same-basename renames, so the moved tasks keep their history origin.

**Premise:** The rollup is the owner's explicit request (quoted in a-), so it is not a de-scope target. The plan is already small. FR2 correctly drops D9's third commit (the `**Task**:` field edits), which the parent FR9 allows. That is the right simplification, and nothing else here should not be built.

**Findings** (all small; together they trim the plan, none changes scope):

1. **NFR4 claims more than the planned outcome, which makes FR5/AC5 harder to meet than needed** (NFR4, and the "hides the same warnings" wording inherited from parent AC9).
   - NFR4 says the refresh "only replaces which task paths the existing warnings are keyed on". But a-'s own Medium risk says off-set files are reported only for top-level tasks.
   - So after the move, the two `off-set` entries (`f-rollout.md` in 1.2, `g-maintenance.md` in 1.3) stop firing. They become stale and are dropped, not re-keyed. Only the three `no-templates` entries move to the new paths.
   - **Fix:** say this directly: the baseline shrinks from 5 task-1 entries to 3, the 2 off-set entries are dropped because the check no longer covers subtasks (BACKLOG entry), and no new suppression is added. That is simpler to verify than "same warnings", and it is true.
   - The same point matters for correctness (R1); the other lenses may raise it too.

2. **Some requirements and constraints restate each other** (R2/R3):
   - NFR5 and AC6 say the same thing ("validate OK").
   - The second Constraint (owner runs `update-phase-baseline` on this branch) repeats FR5.
   - NFR3 (one commit, renames only) is how FR3 is achieved, and AC2 already checks it.
   - **Fix:** drop NFR5 (AC6 covers it) and the duplicate Constraint, and fold NFR3 into FR3 as "the move commit holds renames only". The criteria stay the same with fewer lines to keep in step.

3. **FR4 specifies four content points for the rollup's a-, but AC4 checks only one of them** ("names the three moves").
   - **Fix, either:** (a) cut FR4's content list to what NFR2 and AC4 need (why it exists and the three moves), or (b) extend AC4 to check all four.
   - (a) is the smaller option. The rollup's a- is written through `/cwf-task-plan` anyway, and the exact wording is an implementation detail, not a requirement.

**No finding on:**
- Creating the rollup from the template pool with the other phases Skipped. A rollup with only an a- would save a handful of `cwf-set-status` calls, but would probably trade them for phase-set warnings. The helper route has less ongoing cost.
- AC6's `prove -r t/`: it is cheap and covers tests that scan the tree.

```cwf-review
state: findings
summary: the baseline refresh drops two off-set entries rather than re-keying them, so the "only re-keys paths" claim overstates it; a few requirements restate each other and the rollup content list goes beyond what its acceptance check verifies
```