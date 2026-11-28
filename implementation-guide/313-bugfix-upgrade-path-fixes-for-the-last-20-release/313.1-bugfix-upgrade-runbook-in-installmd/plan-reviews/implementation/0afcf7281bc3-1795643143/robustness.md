<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 313.1
     Window start: 0afcf7281bc301c7b2888c7e2cabb29339bda965   Run key: 0afcf7281bc3-1795643143
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — the re-run branch says fix what the Note: reason names (owner or read-only filesystem), not make the file writable (Useful)

I reviewed the robustness of the 313.1 implementation plan (round 3), `/home/matt/repo/coding-with-files/implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/d-implementation-plan.md`. It has one minor finding.

**What I checked**
- `_print_unfixable`, `_read_hashes_data`, `_apply_recorded_perms` and `cmd_fix_security` in the current `.cwf/scripts/cwf-manage` (1569–1771) and at `v1.1.155` (709–864).
- Both versions print the same `UNFIXABLE — <path>` block with `Field`, `Actual` and `Expected` lines, and add a `Note: chmod failed: $!` line only for a permissions failure.
- A missing, unreadable or unparseable manifest is also printed as an `UNFIXABLE` block, with no `Note:`. So "any other `UNFIXABLE` block goes to the committed undo" already catches it, including the case where the manifest is the only block.
- Repair lines and the summary line sit outside the blocks, as the plan says.
- The changeset contains only the plan file, so there was no code to apply the changeset rubric to.
- I did not need the `script-hashes.json` history.

**Prior rounds** (both marker files name robustness)
- Implementation round 2, robustness-1, is applied. The exit-1 rule now reads `UNFIXABLE` blocks and their `Note:` lines, and Step 4 checks the block format and what exit 1 means at `v1.1.155`.
- Design round, findings 1–4, still reach the plan through c-:
  - Step 3 says "commit or stash your own changes first".
  - The quit-Claude-Code instruction and the revert scope are carried "as c- gives them".

## Findings

1. **The re-run condition says "once the file is writable", but `chmod` does not fail because a file is not writable**
   - Where: Step 2, the third bullet (the runbook's step 5 `fix-security` exit-1 line, which the standing note's runs on a not-yet-upgraded install also use).
   - `chmod` works on a read-only file the reader owns. It fails with `EPERM` when the reader does not own the file, and with `EROFS` on a read-only filesystem. The cause is the `$!` text on the `Note:` line.
   - A reader told to make the file "writable" may add write bits, which does not fix either cause. Each re-run then hits the same block, and the reader ends up at the committed undo for a pure permission problem, the outcome round 2 set out to avoid.
   - Fix: word the condition on its real cause. For example: "stop, fix what the `Note:` reason names (usually the file's owner, or a read-only filesystem), then re-run".
   - Grade: Useful, minor.

```cwf-review
state: findings
findings: 1
summary: the fix-security exit-1 re-run branch says re-run once the file is writable, but chmod fails on ownership or a read-only filesystem, not writability, so following it can loop back to a needless full revert
```