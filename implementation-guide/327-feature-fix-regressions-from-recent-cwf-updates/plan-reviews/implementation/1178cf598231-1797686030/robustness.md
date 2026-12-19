<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 327
     Window start: 1178cf5982312563a693550aeff41892390301f6   Run key: 1178cf598231-1797686030
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; the walk is `lower..HEAD` (the origin's parent), or HEAD alone when rootless, as `task_context` computes; the a- fixture's checkpoint commit is the task's first commit (Correct)
- robustness-2: applied — important; `cwf-checkpoint-commit` calls `phase_closed` before `privacy_fix` and the gate; the test asserts the "is already closed by" text on a plan-chain phase (b-) and on an unreviewed one (a-) (Correct)
- robustness-3: applied — minor; a phase with no chain (`chain_of` undef: a, e, h, i) has no own seals, so only its checkpoint commit decides; `records` is not called for it (Correct)
- robustness-4: applied — minor; moot after improvements-1 drops the waiver step (existing code gives the answer whatever the status); the waive → `control` fixture calls `control` with the phase In Progress (Correct)

Robustness review of the Task 327 implementation plan (d-), round 1.

My predecessor input was the c- design report. Its marker names robustness. Its one finding was that `control` asked the owner to waive again between the waiver and the closing commit. That fix is applied in c- D4 and carried into d- (the `control` bullet and the waive → `control` → commit fixture). I do not re-raise it, but finding 4 notes that the d- wording no longer says which statuses the check covers.

What I checked:
- the gate and commit sequence in `cwf-checkpoint-commit`;
- `Seal.pm`: `closure`/`_closure`, `changed_since`, `chain_specs`, `chain_of`, `records`, `task_context`, `_origin`;
- `PhaseSetHistory::origin`;
- `workflow-manager.d/control` lines 115–203;
- `limit_decision` and `_agent_close_violation`;
- this task's own commit history;
- the users of the symbols FR4b deletes, all of which the plan covers.

D1, D2, D7 and FR4 are sound for robustness.

## Findings

1. **`phase_closed`'s range leaves out the commit that closes a-**
   - **What happens:** The plan walks "`_origin`..HEAD". In git range syntax that excludes `_origin`'s commit itself, which is the task's first commit. In practice that first commit is a-'s checkpoint commit: this task's is 32286cb8 "Task 327: Complete task plan phase".
   - **Result:** a- never reads as closed. `control` then tells the agent to "commit the phase" for a Finished a-. `cwf-checkpoint-commit`'s second-close refusal does not fire, so `--allow-empty` writes a second a- boundary. That is exactly the skew in `cwf-active-hours` that D3 exists to prevent.
   - **Where:** Files to Modify, the `Seal.pm` bullet.
   - **Fix:** Walk from the origin's parent to HEAD, or HEAD alone when the origin is a root commit. This is the lower/rootless form `task_context` already computes. Make the a- fixture's checkpoint commit the task's first commit.
   Grade: Correct, important

2. **The second-close refusal runs after the closure gate, so for b-, c- and d- the gate refuses first, with a route that undoes the guard**
   - **Why the gate refuses first:** A close writes the phase file's status after the seal tip. For the plan chain, `chain_specs` covers `[a-e]-*.md`, so on a second close `changed_since` is not empty. The gate then refuses with "work changed since the last review or waiver", and its route says to run a review round or have the owner waive.
   - **Why that route undoes the guard:** Following it adds an own seal newer than the closing commit. `phase_closed` then reports not closed, and a second boundary commit gets through.
   - **What runs first:** `privacy_fix` also runs before the gate and can rewrite the file on a re-run.
   - **f- and g-:** The exec specs exclude f- and g- phase files, so for them the refusal does fire. The two chains behave differently.
   - **Why the test misses it:** The planned test checks only "exit 4". The gate also exits 4, so a gate refusal passes it.
   - **Where:** Files to Modify, the `cwf-checkpoint-commit` bullet ("after the gate (~136)"); Step 2, the `checkpoint-commit-staging.t` case.
   - **Fix:**
     - Call `phase_closed` before `privacy_fix` and before the gate.
     - Have the test assert the "is already closed by <sha7>" text, on a plan-chain phase as well as an unreviewed one.
   Grade: Correct, important

3. **The plan does not say how phases with no review chain (a, e, h, i) get their own seals**
   - **What happens:** The plan takes own seals from `records($ctx, chain_of($letter))`. `chain_of` returns undef for a, e, h and i. `records` then calls `_letters(undef)`, which looks up `round_table()->{ $FAMILY{undef} }` and is likely to die under strict refs.
   - **Result:** `control` maps that die to `ask-user` for every Finished a-/e-/h-/i- phase of a v2.2 task.
   - **Where:** Files to Modify, the `Seal.pm` bullet.
   - **Fix:** State that a phase with no chain has no own seals, so only its closing commit decides.
   - The "a- and e- Finished and closed chain" fixture would catch this, but only at f-.
   Grade: Correct, minor

4. **The plan does not say which statuses `control`'s waiver-at-tip check covers**
   - **What happens:** The `control` bullet opens "for a Finished phase: `phase_closed` …", then "For a reviewed phase not closed: own waiver seal at the tip …".
   - **Where it bites:** The case this check exists for (c- D4, from the prior round's finding) is the owner's waiver at g- before the closing commit. The phase is still In Progress then: `cwf-checkpoint-commit` sets Finished. If the check is placed only under Finished, the repeat waiver question comes back.
   - **Fix:**
     - Say that the waiver check runs before `limit_decision` whatever the status.
     - In the waive → `control` fixture, have the phase In Progress when `control` is called.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 4
summary: closed-phase walk excludes the task's first commit so a- never reads closed; second-close refusal sits behind a closure gate that refuses plan phases first with a route that re-opens them; chain-less phases and the waiver check's status scope are unstated
```