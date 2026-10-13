<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: requirements   Task: 302
     Plan revision: adb3cd4c7eb134722e80e63dad2611aaf31d8d15   Run key: adb3cd4c7eb1-1791441429
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- FR9 changeset half repeats FR5: applied — FR9 now states roster and cap only.
- FR10 is part of FR8: applied — folded into FR8's exemption and acceptance; number retired.

**Prior context:** I read `a-task-plan.md` in full. I also read the worktree change record, which shows the whole requirements body is new this round. There was no previous round of this review and no committed change record. I did not read the history for `.cwf/docs/workflow/workflow-steps.md`, because no finding depends on it. Plan sources #1 and #2 were refused as "path shape". I did not need them: I read the plan's main citation, Task 276's `c-design-plan.md` (D3, D4, D6, D7, D9 and Interface Design), as a codebase file. I also checked `cwf-checkpoint-commit` (`record_review_anchor`, which is gated on `review_complete`) and the exclusion rules in `security-review-changeset`.

**Premise check.** I checked whether FR8 (the closure gate) is needed once FR1–FR7 exist. With a recorded end, an `f-` fix would already fall into `g-`'s window, so it would not go unread. A smaller option is to rely on that carry-forward and gate only `g-`. That option loses for three reasons:
- `g-` reviews with two lenses, not five, which breaks FR9's "no weaker review".
- It loads `f-`'s fixes onto `g-`'s review cap.
- The owner asked for the fixes to be re-reviewed during the exec phases.

So FR8 covering both `f-` and `g-` is justified, and FR1–FR7 have to exist for it. The requirement set is mostly lean. Two FRs repeat requirements that already exist.

**Findings**

1. **FR9's changeset half repeats FR5 (R3).** Once the window starts at the last disposition (FR5), "a fix round's changeset is the content changed since the previous round's end" follows automatically. FR9's acceptance ("contains the fix and nothing the previous round already read") is FR5's acceptance ("only the content changed since that round") restated. The only new content in FR9 is the lens roster. **Do:** cut FR9 to "a fix round's lens roster equals the phase's MAP", or fold that roster clause into FR8. Trade-off: none of substance. FR5's test already exercises the window, and keeping both means two acceptances that can drift apart.

2. **FR10 is part of FR8, not a separate requirement (R3).** FR10 defines what FR8's "differs from what the last round reviewed" excludes: the phase recording its own round. It has no meaning without FR8, and FR8's acceptance is incomplete without it. **Do:** add "recording the round in the phase's own wf file does not trip the gate; round → record → checkpoint needs no second round" to FR8's acceptance, and delete FR10. Note for the merged text: the `--wf-step` file is in the unexcludable floor (`security-review-changeset` `_derived_stub` / floor comment, around line 1208). That floor is also the clause FR3 says stays "unchanged". The merged FR8 should say that this exemption applies to the closure decision only and does not change review membership. Otherwise FR3 and FR10 contradict each other, and having them in separate FRs hides that.

No other cuts. FR11 extends the existing `status-aggregator-v2.1` walk (Task 276 D9) rather than adding a new reader, which is the reuse case. FR12 and FR13 are deliverables named in `a-`. The NFRs carry 276's settled controls forward and add nothing new.

```cwf-review
state: findings
summary: the fix-round changeset requirement repeats window-starts-at-last-disposition, and the loop-termination requirement is really part of the closure gate's acceptance; merging both removes two near-duplicate FRs
```