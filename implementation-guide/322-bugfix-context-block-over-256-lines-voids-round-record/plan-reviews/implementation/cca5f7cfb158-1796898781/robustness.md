<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 322
     Window start: cca5f7cfb158c91a340838581f52a13cc5e1df4c   Run key: cca5f7cfb158-1796898781
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; Correct: `known_to_git` now answers `index`, `HEAD` or 0 (existing callers read it as a boolean); `log` runs from the repo root with the root-relative path; `_post_round_refusal` falls back to the generic text; a test covers a record deleted with `git rm`

- robustness-2: applied — minor; Correct: `waiver_cover` takes `records_only`, which skips `record_in_git`; `_limit_decision` passes it on, and a test asserts no git is spawned

- robustness-3: applied — minor; Useful: the recorder keeps the l.316 refusal for any reason but `record-absent`; a non-cover names the blocking run and its reason; a die maps to `EX_IO`, nothing recorded; each is tested

Robustness review of `./implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/d-implementation-plan.md` (implementation, pass 2).

**Predecessors.** Both prior reports are marked for the robustness lens.
- Last round's finding (a stale `.out` left by an oversize refusal) is applied in the tree: `security-review-changeset` l.2474 unlinks it through `unlink_guarded`.
- The design round's five findings are all in this plan:
  - the gate's run-key check takes the cover's key;
  - `_limit_decision` reads the cover;
  - `privacy_fix` skips covered runs, the latest included;
  - `record_in_git` refuses a deleted record;
  - covered runs' reports get a whole, check-only privacy scan.

**What I checked.** I read the plan against the current code:
- `round_records`, `waiver_records` and `round_waiver_record`;
- `latest_end`, `_letter_decide` and `_latest_chain`;
- `owner_round_record`, `_post_round_refusal`, `_at_limit`, `_count_owner`, `_round_count` and `_limit_decision`;
- the disposition writer, parser and `_disposition_carry`;
- `_judge_round`, `known_to_git`, `RoundRest::_history_check`, the recorder (l.190–420) and `privacy_fix`.

These hold:
- A cover record, as `kind waived` with `latest`, reaches `_latest_chain` and is accepted by `_end_accepted`.
- `_judge_round` reads a roster-only file with a verified waiver as COMPLETE.
- A superseded record-less waiver keeps a from/end pair through `_disposition_carry`, so it stays a candidate.
- `closure_refusal` refuses an unverified disposition before the round gate runs.
- `--dialog` already writes from the decision's records.

The changeset window holds pass-1 code. Most of it is the rest route that D5 deletes. The parts that stay (`unlink_guarded` exported, `$CONTEXT_MAX_LINES` made `our`) raise nothing for robustness.

## Findings

1. **`record_in_git` cannot produce the `at` that `record_deleted_text` depends on.**
   - **Where:** Files to Modify, `TaskState.pm`, the `record_in_git` and `record_deleted_text` bullets.
   - **What is wrong:**
     - The plan says `known_to_git` (l.3990) "answers `index` or `HEAD`". It does not: it returns `1` or `0`, from an index listing followed by `ls-tree HEAD`. So it cannot tell the two apart.
     - The repair text differs by case. `git show :<rel>` and `git checkout -- <rel>` fail for a record deleted with `git rm` (in HEAD but no longer in the index). So the printed repair would be wrong for that case.
     - Three further cases are not specified. `_history_check` ran `pinned_git` from the repo root with a root-relative path, but `known_to_git` runs from `$task_dir`, and the plan does not say which root the `log` pathspec is relative to. It also does not say what an unreadable baseline gives. Nor does it say what `_post_round_refusal` prints when its second `waiver_cover` call no longer answers `deleted`.
   - **Fix:**
     - Probe the index and HEAD separately: extend `known_to_git` to return which one holds the file, or add two probes.
     - Run the `log` from the repo root with the root-relative path.
     - State that an unreadable baseline dies like any other "git cannot say".
     - Give `_post_round_refusal` a generic fallback detail.
     - Test a record deleted with `git rm`, alongside the index and history-commit cases.

   Grade: Correct, minor

2. **`waiver_cover` spawns git under `limit_decision(records_only => 1)`, against that mode's contract.**
   - **Where:** the `_limit_decision` bullet ("returns `not-at-limit` when a cover exists") and the `waiver_cover` bullet (the `deleted` answer).
   - **What is wrong:**
     - `limit_decision`'s POD says that with `records_only` no git is spawned.
     - Three callers use that mode: `Validate/Workflow.pm` l.367, the status walk (TaskState l.3926) and `security-review-changeset` l.2360.
     - At the limit with a record-less latest run, `_count_owner` gives `undef`, so `_limit_decision` is reached. The planned cover check then runs `record_in_git`, which calls `known_to_git` and `git log`, for every covered run.
     - The existing resolutions deletion check (l.4436) is skipped under `records_only` for exactly this reason.
   - **Fix:** give `waiver_cover` a `records_only` option that skips `record_in_git`, and have `_limit_decision` pass it on. Closure and the checkpoint still run the full check, so a deleted record is still refused there. Add a unit test that asserts no git is spawned in `records_only` mode at the limit.

   Grade: Correct, minor

3. **The recorder's refusals for a record-less round that cannot be covered are not specified.**
   - **Where:** `cwf-record-code-review-disposition` bullets ("When `latest_round()` has no record, both are required"; "`waiver_cover(...)` must answer a cover").
   - **What is wrong:**
     - "Has no record" includes `record-unreadable` and malformed records as well as `record-absent`. For those, the plan now asks for `--window`/`--from-changeset` and then refuses through `waiver_cover`'s bare `()`. That replaces today's clear refusal at l.316–318 ("does not verify (<why>) … Re-review it instead") with one that says nothing.
     - The same bare `()` also covers an earlier run whose reason is not `record-absent`. The owner is not told which run blocks the waiver.
     - A `waiver_cover` die ("git cannot say") in the recorder is not trapped. Unlike the `EX_IO` "nothing recorded" path the recorder uses elsewhere, it would exit with a raw Perl message.
   - **Fix:**
     - Decide on the latest run's `why` before requiring the window: anything other than `record-absent` keeps the l.316 refusal.
     - On `()`, name the first run in the covered range whose reason is not `record-absent`, and that reason.
     - Call `waiver_cover` under `eval`, mapping a die to `EX_IO` with "nothing recorded".
     - Add a test for each case.

   Grade: Useful, minor

```cwf-review
state: findings
findings: 3
summary: the deleted-record check cannot tell an index copy from a HEAD copy, so its restore command is wrong after a git rm; the cover check spawns git in the records-only limit decision used by validate and the status walk; the recorder gives no usable refusal when a record-less round cannot be covered
```