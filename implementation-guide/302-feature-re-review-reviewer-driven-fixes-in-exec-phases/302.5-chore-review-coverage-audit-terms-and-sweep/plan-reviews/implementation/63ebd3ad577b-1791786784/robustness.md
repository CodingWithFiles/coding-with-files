<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: implementation   Task: 302.5
     Plan revision: 63ebd3ad577b9b89b90c3132f7d81742777af243   Run key: 63ebd3ad577b-1791786784
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — the sweep is gated on the task's own `j-` being terminal, in code.
- robustness-2: applied — before `j-` an absent ref reads `no keepalive ref`, not `content swept`; after `j-` the inference limit is documented.
- robustness-3: applied — `capture_git` replaces the `_git_line`-style spawn; a failed listing adds no marker, with a test.
- robustness-4: applied — `resolutions_why` is shown as `flags: unverified (<reason>)` and carried in the JSON.
- robustness-5: applied — the sweep runs before `git branch`, after the gates, so a re-run has still swept; tested.
- robustness-6: applied — superseded by improvements-1: there is no filter, so no listed ref is skipped.

## Robustness review: 302.5 `d-implementation-plan.md` (first round)

I checked the plan against `checkpoints-branch-manager`, `TaskPath::cwf_ref`, `TaskState::{phase_round_records,resolutions_read}`, `security-review-changeset` (`keep_end_alive`, `round_records`), `status-aggregator-v2.1` and the step order in `retrospective-extras.md`. The ref-pattern logic is sound. `for-each-ref` matches with `WM_PATHNAME`, so `302.*/*` covers 302.5 and 302.5.1 but not 3020. A single atomic `update-ref --stdin` with a re-list on failure is also the right shape. I have six findings.

1. **No code check stops the sweep from running before the retrospective.** The scope says "the sweep never runs before the retrospective's audit and commit". Decision 2 relies on two things: the step order in the docs, and `create` refusing uncommitted files. `create_checkpoints_branch` checks only for open children and uncommitted files. It never checks that this task's `j-` is terminal. If `create` runs early (by mistake, or in a re-run), it deletes the refs before the audit, and nothing reports it. The `j-` is already stamped Finished before Step 10.1 (retrospective-extras § "Retrospective Checkpoint Commit"), so a check costs nothing. **Fix:** in `create`, sweep only when the task's own `j-` status is terminal; otherwise skip the sweep with a note. Add a TC-5.2 case: `create` with a non-terminal `j-` deletes nothing.

2. **"content swept" can be reported for a ref that was never written.** Decision 3 says a round is swept when `j-` is terminal and its ref is absent. But `keep_end_alive` can fail and still exit 0. It only adds a `keepalive-failed` note to the changeset context block, not to the `round` record. So a round whose ref was never written shows as "content swept" once `j-` is terminal. That is a false positive in an audit line. **Fix:** either record `keepalive-failed` in the round record and print it instead of `swept`, or reword the label to what is actually observed (for example `no keepalive ref`). Add a test case for a round whose ref was never written.

3. **The ref listing in the status walk cannot detect its own failure as specified.** The plan says the `for-each-ref` goes "through the existing `_git_line`-style list-form spawn" and that "a failed listing adds nothing". `_git_line` returns only the first line and ignores the exit status (`close` is unchecked). A failed git and an empty listing both come back as `undef`. Copied as-is, a git failure reads as "no refs", and every round of a task with a terminal `j-` gets `swept`. **Fix:** use `CWF::Common::capture_git` (which `checkpoints-branch-manager` already uses) or check `close`/`$?`, read every line, and test the failure path.

4. **`resolutions_why` is computed but never shown.** `phase_review_audit` returns `resolutions_why`, and Step 2 tests it. But the output lines in Files to Modify have no slot for it, and the JSON field list does not mention it. An unreadable or tampered `resolutions` file (`digest-unverified`, `record-field-invalid`, …) would then print as a clean round with no flags. That breaks the plan's own fail-wide rule (NFR5). **Fix:** add a form such as `; flags: unverified (<reason>)` to the round line, and include `why` and `resolutions_why` in `review_rounds` JSON. Cover both in TC-5.1.

5. **The sweep cannot be retried through `create`.** The sweep runs "after the branch is made", and `create` dies at `git branch` if `<branch>-checkpoints` already exists. That happens when the retrospective is re-done or Step 10 is retried after a failure. In that case the sweep never runs and no warning names the refs left. The only remaining route is the manual `update-ref` line in the docs. **Fix:** either sweep before branch creation (after the checks in finding 1), or let an existing checkpoints branch fall through to the sweep. Say which in the plan and test it.

6. **The sweep says nothing about refs it skips.** Step 4.2 keeps only names that `cwf_ref_parse` accepts. A non-conforming ref under `refs/cwf/<num>/` is left silently while the output says `swept N keepalive refs`. **Fix:** warn and name each listed ref that is not deleted, as the failure path already does.

```cwf-review
state: findings
summary: keepalive-ref sweep has no check that the retrospective is finished; "swept" can be claimed for refs never written or after a failed git listing; unreadable resolutions are hidden from the audit; a re-run cannot repeat the sweep
```