<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 302.5
     Plan revision: e29a8544310d4f8ff0577e0c98658452ab75da4b   Run key: e29a8544310d-1791792451
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: raised [old code: the per-round marker dates from rounds 3–5] — a per-task ref count instead of a per-round `content swept` marker changes the `a-` success criterion and TC-5.1, which are worded per round; that is the owner's scope call. Owner decision: per-task line; applied to Decision 3 and the walk, with the scope change recorded for the Step 5 amendment note.
- improvements-2: applied [new code, oscillation: the tails were added by rounds 7, 8 and 10] — one fixed `retrospective not Finished` line; the status walk already prints which state applies.

**Context read.** I read the plan and the prior `a-` and `b-` files in full. `c-` is absent from the enumeration; this chore has no `c-`, and I used the parent `c-` instead. Of the parent files I read only the ranges given: `c-` L363–405 and `b-` L189–208. I did not read the four supplied `plan_source_history` artefacts because neither finding depends on them. The other three are not supplied, two of them for refs that are not files. No citation I needed was missing.

**Input inconsistency.** The caller says this is the first round on this plan file, but the plan already carries a previous round (`3fa37f87eba2-1791791786`) and an owner Re-review record. The improvements report from that round was not supplied and is not in the closed input list, so I did not read it. Going by the summary embedded in the plan:
- Its first point (a repair subcommand instead of re-running `create`) is the owner's settled decision, so I do not raise it again.
- Its second point (echoing the clamped status) has been applied: the plan now uses fixed tails.

**Checked against the codebase.** `owner_round_record`, `_phase_runs`, `phase_round_records`, `round_family`, `latest_end`, `cwf_ref`, `capture_git` and the walk's `code_review or next` (~541) all exist where the plan says. The `checkpoints-branch-manager` gate order (subtask gate, then `refuse_task_record_gaps`) matches. So does the `security-review.md` manual command at ~377, which pipes into `update-ref --stdin`. The plan reuses what exists: the owner-record judgement, `_phase_runs`, `SectionRefs` `_slugs`, `@NO_HOOKS`. It adds no JSON and no permanent glossary test. `round_shape` replaces three hard-coded copies of one rule, which is justified.

**Findings**

1. **The per-round `content swept` marker can be one line per task (R3).** Where: Decision 3; the status-aggregator entry (the listing, `cwf_ref` per round, the undef guard, the `keepalive refs: not listed` line); and the TC-5.1 swept and no-marker cases in Step 3.
   - **Why it costs more than it gives:**
     - To decide one inferred word per round, the walk has to repeat the sweep's `j-`-is-`Finished` predicate, build a ref name for each round, guard an undef name it cannot reach, and only run the listing in some conditions.
     - The plan concedes the result is an inference that can mislead: a ref that was never written also reads as swept.
     - The sweep deletes a task's refs all at once, so per-round detail only adds information after a partial delete failure. `create`/`sweep` already name the refs left in that case.
   - **Alternative:** print one line per task under `--workflow`, from the same single `for-each-ref` over `cwf_ref_patterns($num)`. For example `keepalive refs: none` or `keepalive refs: N kept`, and `keepalive refs: not listed` on failure. This is a fact, not an inference.
   - **What it removes:** the second copy of the `Finished` predicate in the walk, the per-round `cwf_ref` lookup and its untested guard, and about four TC-5.1 cases. The audit still never raises an error on swept content, which is what FR1 and D-H require.
   - **Trade-off:** a round no longer says on its own line that its content is gone. The reader has to combine the task line with the `j-` status.
   - **Owner decision:** TC-5.1 and the `a-` success criterion are worded per round ("one swept round"). Raise this with the owner rather than apply it silently.

2. **The five fixed tails on the `keepalive refs kept:` line can be one (R3).** Where: Decision 2's tail list, `sweep_refs` step 1, and the Step 4 cases (open, `Skipped`, unreadable, symlink, absent, not in the phase set, undetermined).
   - **Why:** the extra tails only explain why the gate refused. The status walk the retrospective already runs prints that: the phase set, `missing (absent|not-a-regular-file)`, and the `j-` status.
   - **Alternative:** a single fixed line, `keepalive refs kept: task <num>: retrospective not Finished`, plus the separate `branch names no task` line.
   - **What it removes:** four output branches and their per-tail assertions. The gate itself and its tests over every `j-` state stay; only the message assertions shrink.
   - **Trade-off:** a reader of `create`'s output alone learns less and has to look at the walk. That is weaker if `sweep` is run by hand, away from the retrospective.

Everything else is the smaller of the options I weighed. In particular, keep `ref_in_task` even though the listing patterns already bound the set: it is two `index` calls guarding a destructive delete. And the accepted duplication in `security-review.md` is cheaper than a gate-off subcommand.

```cwf-review
state: findings
summary: the status walk's per-round "content swept" marker repeats the sweep's retrospective-finished check and builds a ref name per round only to report an inference; one per-task line counting the keepalive refs left reports the same fact with less code, and the five reasons on the refs-kept line collapse to one the status walk already explains
```