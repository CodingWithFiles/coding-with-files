<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: security   Plan type: implementation   Task: 302.5
     Plan revision: d9b7187fb380ec6626be075c580cbe0be22b64ce   Run key: d9b7187fb380-1791788962
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- security-1: applied — the audit calls the gate's own `owner_round_record` under `eval`, as its three existing callers do; no second copy of the binding rule; both branches tested against the gate's answer. An unverifiable disposition prints `(unverified)`.

Security review of `/home/matt/repo/coding-with-files/implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.5-chore-review-coverage-audit-terms-and-sweep/d-implementation-plan.md` (implementation plan). This is the first round on this plan file, so there was no prior report or change record to read. I did not open the three plan-source history artefacts. I checked the plan against the current code instead: `checkpoints-branch-manager` (lines 1–130), `TaskPath.pm` (`validate`, `cwf_ref`, `$TASK_NUM_RE`) and `TaskState.pm` (`owner_round_record`, `_phase_runs`, the resolution-line regex and the owner-record write validation).

**What holds:**
- **The ref sweep stays inside the task's own refs (FR4 a/b).**
  - The task number is validated by `parse_branch` against `$TASK_NUM_RE`.
  - The patterns `refs/cwf/<n>/` and `refs/cwf/<n>.*/*` rely on `for-each-ref` path matching, where `*` does not cross `/`. TC-5.2 pins this with the 3020 negative.
  - Each ref gets a prefix check just before it is deleted.
  - `update-ref --no-deref -d <ref> <oid>` deletes the ref itself, never what it points to, and refuses a ref that moved since it was listed.
  - Git hooks are switched off with `core.hooksPath=/dev/null`.
  - Every name starts with `refs/`, so none can be read as a command option.
  - Git is spawned through `capture_git`, with no shell.
  - The `croak` stops an empty pattern list, which would list every ref in the repository, from ever reaching git.
- **The sweep cannot run early.** It needs the task's own `j-` to read exactly `Finished`, checked by lstat so a symlinked `j-` cannot open the gate, and nothing under the task can be uncommitted. Both are checked on this worktree's path, not the main checkout's.
- **The new status lines print only checked values (FR4 c).** Backlog UIDs and run keys are regex-checked. Reasons come from closed sets. The audit spawns no git.
- **No new environment-variable reads, hook registrations or file writes outside the hash-recorded files.** The plan refreshes hashes and restores recorded modes in the same commit.

**Finding (FR4 e — a second copy of a security check):**

1. **The new "does this owner record bind" check copies the gate's rule by hand, and the plan only specifies half of it.**
   - **Where:** Files to Modify → `TaskState.pm` → `phase_review_audit`, the paragraph citing `owner_round_record` lines ~2630–2648.
   - **What is wrong:** The plan restates only the test "names the latest run key and its `round_digest` equals that round record's digest". The real check (`TaskState.pm:2640–2646`) has a second branch, for a latest round whose record does not verify:
     - a `Waived` record never binds;
     - a `Re-review` record binds only if it carries no `round_digest`.

     Under the plan's half, a `Re-review` record with no digest over an unverifiable round is shown as `(does not bind)`, though the gate accepts it. In the other direction, any later change to the gate's check leaves the status display out of step, and it could then show an owner waiver as binding when the gate refuses it. That hides a tampering signal rather than surfacing it. The plan copies the check because `owner_round_record` dies on an unverifiable record, and that need is real.
   - **What to do:**
     - Move the pure test out of `owner_round_record` into one helper that takes the parsed record and the runs.
     - Have `owner_round_record` keep its die-on-unverified wrapper and call that helper.
     - Have `phase_review_audit` call the same helper.
     - In Step 2, test both branches: a `Re-review` record with no digest over an unverified round, and a `Waived` record over an unverified round.
     - Print the record's ` round <key>` only when the disposition record verifies; otherwise show it as unverified, as the walk already does.

```cwf-review
state: findings
summary: the status display re-implements the owner-waiver binding check instead of sharing it with the gate, and the plan specifies only half of that check, so the display can disagree with the gate on whether an owner waiver binds; the ref sweep itself is sound
```