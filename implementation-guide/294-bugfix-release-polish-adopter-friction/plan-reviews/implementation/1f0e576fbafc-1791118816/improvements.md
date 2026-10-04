<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 294
     Plan revision: 1f0e576fbafc1c5d81e881ec3c402e91ec55c084   Run key: 1f0e576fbafc-1791118816
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 duplicate all-unrecognised test / obsolete TC-17 shim: applied — TC-17 is rewritten on
  a real unrecognised status and the duplicate is dropped.
- 2 dead `:297` and stale comment: applied — `:291–297` is replaced as a block and the
  comment rewritten.

**Prior context:** I read `a-task-plan.md`, `b-requirements-plan.md` and `c-design-plan.md` in full. I also read the design-phase improvements report whole, and its marker names this lens. Of its three findings, findings 2 (exit 1, not 2) and 3 (the TC-17 comment) are applied in this plan. Finding 1 (delete `Core::aggregate`) was rejected with a reason: it is out of scope and already in the backlog. I do not re-raise it. This is the first round on this plan file, so there was no prior-round report and no change record. I did not need the source-history artefacts, because I checked the plan's claims against the code directly.

**What I verified:**
- The six test files the plan lists are the only `t/` files that invoke `cwf-checkpoint-commit`.
- Every path in the hash-refresh list is in `script-hashes.json`.
- The only references to `status_to_percent` are `WorkflowFiles.pm` and `t/workflowfiles.t`.
- The aggregator line numbers match.
- `hash-updates.md` § "Pre-refresh verification" does require the per-file `git log` check.

The plan follows the design closely and adds nothing new. I have two findings, both in Step 5.

1. **Step 5 adds a test that TC-17 already is, and keeps TC-17's obsolete shim (R3, R2).**
   - **The duplicate.** Step 5 adds a new "`state_done` with all statuses unrecognised gives undef" test. The supporting changes also say to reword TC-17's comment (`t/task-state.t:321–340`). TC-17 (`:341–367`) already asserts exactly that outcome. It has to fake it with `local *CWF::TaskState::status_percent = sub { return undef }`, because the comment explains that the path cannot be reached in the live tree.
   - **Why the shim is now obsolete.** After D5, an unrecognised status reaches that path for real. The shim and most of its 20-line justification no longer have a purpose.
   - **Alternative:** rewrite TC-17 to use a real unrecognised status in its fixture (`**Status**: Gibberish`) and drop the shim. Cut the comment to one or two lines, and do not add a separate all-unrecognised test.
   - **Trade-off:** you get one test instead of two, and it exercises the real code path instead of a mocked one. Nothing is lost, because the non-vacuity check at `:356` still applies.

2. **The new `state_done` shape leaves `TaskState.pm:297` dead (R3, R2).**
   - **What happens.** The Before/After block replaces only `:291`. After the change, `return undef unless grep { defined } @percentages` handles the "nothing recognised" case, and then `map { $_ // 0 }` runs. From then on `@percentages` is never empty, because `@statuses` is non-empty there (`:286`).
   - **What is left behind.** The existing `return undef unless @percentages;` at `:297` can never fire, and its comment at `:293–296` describes a mechanism that no longer exists.
   - **Action:** say explicitly in Step 5 that `:291–297` is replaced as a block. Move the comment onto the new `grep { defined }` line and delete `:297`.

Everything else is already the smaller option:
- It reuses `Getopt::Long`, the existing `t/status-terminality.t` template glob and `t/reviewer-report-contract.t`.
- It writes no new module.
- The test-file edits are limited to the six real invokers.

The repeated "restore modes; refresh hashes" in each step costs little and keeps each step green, so I leave it alone.

```cwf-review
state: findings
summary: plan adds a new all-statuses-unrecognised test duplicating TC-17 while keeping that test's now-obsolete status_percent shim, and its state_done rewrite leaves the old return-undef-on-empty line and comment dead
```