<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 303.1.2
     Window start: 75d68f6ed7d0ea12d169f59c07fef3f1d7f41ad2   Run key: 75d68f6ed7d0-1792051393
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

misalignment-1: applied. The read_json top-level rule is labelled a d- addition (round 2), not in c- D6.
**Misalignment review, 303.1.2 implementation plan (round 4)**

**What I checked**
- I read the plan as it stands now against the 18-entry alignment set. The set's header reports `defects: 1`: the `applies-when` for `central-template-pool` is truncated. That does not affect this review because the plan touches no templates.
- I applied the dead-code plan-time heuristics.
- I read this round's changeset. The only in-scope file is this plan, so there is no code for the FR4 rubric to apply to.
- I adjudicated the 0a mechanical findings. They are unchanged from last round:
  - The `[path-high]` hits are the short script names that `site-inventory.md` also uses, not wrong paths.
  - The `[symbol]` hits are this task's own planned deletions.
- I did not open the plan-source histories. I checked each claim I relied on against HEAD instead.

**Last round's finding: resolved**
- Step 3 (lines 179–183) now has `Common.pm`'s own `context_records_of` (:1607) import `read_context_block` from `CWF::IO`. It also runs the paths that reach it through `cwf-record-code-review-disposition` and `review-report-preserve`.
- `git grep` confirms those two scripts, plus `security-review-classify:119` and `ReportPreserve.pm:39`, are the complete caller set outside `t/`.
- Step 6's new check, "every remaining call in `Common.pm` resolves to a `CWF::IO` import", also covers `Common.pm:1987`'s internal `run_quiet` call. Step 2's "every remaining caller moves" sentence handles that call too.
- The Step 5 checkbox was restored, and the stale "Step 1's move" reference now correctly reads "Step 2's deletion".

**Still aligned**
- Helpers are moved into `CWF::IO`, not rewritten, and each is deleted only behind the `git grep -w` gate.
- `capture_git` stays the git-capture path, as `perl.md` requires.
- Each commit refreshes hashes and restores modes, per `hash-updates.md`.
- `tempdir` is used only for process-private files, per `tmp-paths.md`.
- The Before/After example follows the existing `read_knob` pattern of branching on reason values.

**Finding (minor)**

1. **The new `read_json` null rule is a design change that the design does not record.**
   - **What is wrong:** Step 1 (lines 76–78, 90) adds a new rule: `read_json` returns `invalid-json` for a top level that is not an object or array. The plan files the matching subtest under "new subtests only for what c- changes", and line 84 promises that behaviour is unchanged "except where c- says otherwise".
   - The cited design (303.1 `c-design-plan.md` D6, :121–135) lists the reasons but has no such rule.
   - Today's `read_json_file` (`.cwf/lib/CWF/ArtefactHelpers.pm:~45–52`) has no top-level type check either, so this is new behaviour from d-.
   - **What to do:** Either record the rule in 303.1 c- D6, or change the d- wording to call it a d- addition (citing the round that introduced it), so the "only what c- changes" rule stays true. The rule itself is sound.

```cwf-review
state: findings
summary: last round's gap is fixed (Common's own context_records_of now moves to the new IO module with the other importers); minor: the plan adds a rule that a JSON null or bare-scalar file reads as invalid-json but files it under design changes, and the design does not contain it
```