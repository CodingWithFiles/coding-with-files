<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 324
     Window start: 2da29761721f902693f535b796dcd2c16fc5db99   Run key: 2da29761721f-1797251381
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; Step 4 starts only once slice A's last round is resolved (finding_resolution_refusal clean) (Correct)
- robustness-2: applied — important; the skill patch moves to the end of Step 3; the owner re-runs cwf-claude-settings-merge to prune stale grants and starts a fresh session (Useful)
- robustness-3: applied — minor; Step 3 edits or deletes tests of switched behaviour; slice D deletes only tests of unreached functions (Correct)
- robustness-4: applied — minor; split fallback dropped (Simple)
- robustness-5: applied — minor; added-line check at the end of Step 3 as a stop; slice D's --numstat shown before the waiver (Correct)
- robustness-6: applied — minor; ordered list dropped; the grep rule governs each deletion commit (Simple)
- robustness-7: applied — minor; plan waiver is the last act before f- closes; results go in f-/g-; a retrospective edit to a–e needs another plan waiver before the squash, stated (Correct)
## Robustness review: 324 d-implementation-plan.md (round 1)

**What I checked.** I read d-, c-, b- NFR3 and the design-phase robustness report. All four of that report's fixes are in c-. I read the changeset: its paths are c- and d- only, so there was no code to apply the rubric to. I read the mechanical check. Its symbol hits are the expected plan-time references, and its path-advisory hits are the four new files. In the code I checked TaskState symbol locations, the test files that reference the old records (`t/review-report-preserve.t` roster cases around L1452–1497, and the `review_block_set` cases in `t/security-review-changeset.t`), and `.claude/` references to the helpers being deleted.

## Findings

1. **The slice D waiver silently drops slice A's unresolved findings**
   Where: "Review of f-" items 1–2; Step 3's last bullet; Step 4's "Owner waiver over the slice".
   Under c- D8, finding resolution is judged for the tip only, and "a tip that is a waiver has nothing to resolve". D4 also resets the round count at a waiver. So once the slice D waiver lands, any finding from slice A's last round that was never fixed or flagged stops gating closure. The plan never requires slice A to be resolved before Step 4 starts.
   Fix: add one line to the end of Step 3 saying Step 4 starts only once slice A's last round is closed, meaning its findings are flagged or a fix round has passed. Equivalently, `finding_resolution_refusal` must be clean before the first deletion commit.
   Grade: Correct, important

2. **The skill and allowlist patch lands in slice R, but the code it describes governs from Step 3**
   Where: Supporting Changes (".claude/skills/ ... given as a patch file"), Step 4's grep over `.claude/`, Step 5.
   `cwf-implementation-exec/SKILL.md` (L76, L124) and `cwf-testing-exec/SKILL.md` (L74, L106) tell the agent to run `cwf-record-reviewers` and `cwf-record-code-review-disposition --halt`. Neither names `cwf-seal work`. `.claude/settings.json` (L119, 149, 152, 161–162) allowlists all three helpers being deleted, and the plan does not mention it.
   Three consequences follow:
   - From Step 3 on, the skill driving f- describes a flow that no longer governs.
   - After slice D, the skill points at helpers that no longer exist, and the slice R review round is run through that same skill.
   - Step 4's "zero live refs" across `.claude/` cannot be met until the owner applies the patch.

   Fix: move the owner patch to the end of Step 3, so the skill changes together with the caller switch. Add the `settings.json` entries to it. Note that the owner starts a fresh session so the patched skill loads.
   Grade: Useful, important

3. **Step 3 cannot be green while the test edits sit in slice D**
   Where: Step 3 ("`prove -rQ -j16 t/` green with old code still present but unreached"); "Review of f-" item 2 ("each with its tests deleted or edited").
   Step 3 changes behaviour, not just reachability. Preserve stops reading the reviewers-launched line, and `t/review-report-preserve.t` asserts the `roster-unreadable` refusal on it. The producer switches to `tip..HEAD` and refuses uncommitted work, yet `t/security-review-changeset.t` builds `review_block_set` records and expects worktree windows. Closure through checkpoint and set-status is switched too.
   Fix: say that Step 3 edits or deletes the tests of switched behaviour. Slice D deletes only the tests of functions that are now unreached. Test lines are not production lines, so slice A's cap is unaffected.
   Grade: Correct, minor

4. **The fallback for splitting slice A cannot work**
   Where: "If slice A exceeds the cap, split it at the Step 2 / Step 3 boundary".
   A review after Step 2 runs on the old producer and preserve and writes no seal. c- D7 says nothing reads old records, so Step 3's round still has window `baseline..HEAD`, covering all of slice A and exceeding the cap again.
   Fix, a reorder rather than an addition: make the split point "after the producer and preserve switch". Those two write and read seals, so the first part's review seals and the second part's window starts at that seal. The alternative is to drop the fallback.
   Grade: Correct, minor

5. **The NFR3 stop is checked only at the end, and slice D's added lines get neither review nor visibility**
   Where: Step 6; "Review of f-" item 2 ("pure deletions").
   Every addition lands in slice A. That includes ≈250 for Seal and `cwf-seal`, plus edits to preserve's regenerate-on-rerun, `_round_count`, `finding_resolution_refusal`, the producer, TrustFiles, and the allowlist moved into Common (counted as added lines there). The 300 ceiling is therefore tight, yet the overrun is found only after slice R. b- NFR3 says an overrun is "a stop: put it to the owner", and Step 6 only records the figures.
   Deleting callers in slice D also adds lines, and those reach no review under "waive deletes".
   Fix: run the NFR3 `--numstat` at the end of Step 3 and stop for the owner if it is over 300. Show the slice's production `--numstat` alongside the printed range before the slice D waiver, so any added lines are visible when the owner waives.
   Grade: Correct, minor

6. **The hand-written deletion order in Step 4 is not caller-first, and the grep rule makes it unnecessary**
   Where: Step 4's first bullet.
   The list deletes TaskState H, where `review_record_masked_hash` lives (L2794), before "the masked identity", whose callers are in `plan-mechanical-check` and the producer. It also places no commit for the J-cluster callers in `migrate-v2.1-to-v2.2`, `status-aggregator-v2.1`, `Validate/Workflow.pm`, `cwf-history-scrub`, `Privacy.pm` or `ArtefactHelpers.pm`.
   Fix, a simplification: drop the ordered list and keep the rule "each cluster's commit removes its symbols' remaining callers, found by the grep, and passes `prove`".
   Grade: Simple, minor

7. **"Waives the plan chain once" does not survive a later edit to d- or e-**
   Where: "Review of f-" item 4.
   d- and e- are plan work under review, and both carry Actual Results sections. An edit to either after the waiver reopens the plan range, which blocks f- closure, and g- closure too, since both run plan-chain closure first.
   Fix: record results in f- and g- only, and take the plan waiver as the last act before f- closes. Alternatively, drop "once".
   Grade: Useful, minor

```cwf-review
state: findings
findings: 7
summary: the deletion-slice waiver silently voids any unresolved findings from the reviewed new-code slice; the skill and allowlist patch that matches the new flow is scheduled after the deletions it depends on; switched-behaviour tests break before the slice that edits them; the slice-split fallback re-covers the whole slice; the 300-line add budget is checked only at the end
```