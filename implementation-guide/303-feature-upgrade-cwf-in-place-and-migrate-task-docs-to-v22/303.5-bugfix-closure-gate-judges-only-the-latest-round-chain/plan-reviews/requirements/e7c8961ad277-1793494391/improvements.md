<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 303.5
     Window start: e7c8961ad27706d4e07e61cbc7d397455dbf6196   Run key: e7c8961ad277-1793494391
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Inputs read.** I read the plan file and `a-task-plan.md` in full. The parent 303 `a-task-plan.md` was offered as structural context only, and I didn't read it because nothing here turned on it. The changeset covers only this task's phase-file stubs (a–e), so it contains no code paths and the changeset rubric had nothing to apply to. I didn't read the two plan-source histories (`t/latest-end.t`, `workflow-steps.md`): none of my findings depends on their history. I checked the code directly instead: `latest_end` and `_letter_tip` in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm:1979-2094`, the BACKLOG entry at `/home/matt/repo/coding-with-files/BACKLOG.md:11422-11446`, and `CHANGELOG.md:287`.

**Premise check: is a smaller fix enough?** BACKLOG option A is the smaller alternative: about 10 lines that count tips only among chains that reach a mark. It is not enough. The BACKLOG records that after the earlier phase moves, every later round falls back to the ladder, so the later rounds fork from one tree. 303 c- shows this: five rounds, all starting at the same tree. Option A leaves that shape `end-ambiguous`, as TC-3.5 does. Only a recency rule satisfies the owner's request that the gate work "only on the most recent closure". The plan is right to require it.

FR5 also adds little cost. Both the window start (`accept => 'mark'`) and the gate reach `_letter_tip`, so a rule placed there serves both callers. Keeping the rule gate-only would take more code, not less.

**Findings.** All are cuts that tighten the plan without changing its scope. Each is R3.

1. **FR2 is a special case of FR3.** FR2 says `start-not-the-mark` still fires for the newest chain. FR3 says every other existing refusal still fires. Together they make one rule: every refusal the gate has today still applies to the newest chain. Fix: merge FR2 into FR3, keeping the definition of "the mark" in parentheses. The cost is losing one requirement ID, which is minor because AC1 tests per requirement anyway.

2. **FR6 restates NFR4.** NFR4 says a record that cannot be placed blocks closure, and only provably older records may be ignored. A tie in recency is exactly a record that is not provably older. Fix: keep one of them. A good option is to keep FR6 as a testable AC under NFR4, or drop NFR4's second sentence and let FR6 carry it. Keeping both means two places to update if c- changes how recency is decided.

3. **The test and acceptance items overlap four ways.**
   - FR4's AC says 303 g- resolves to Pass 2 with no record edits.
   - NFR5's first bullet says 303.1.4, 303 c- and 303 g- are reproduced as tests.
   - NFR5's second bullet says the full suite passes and validate is OK. This is the same text as AC2.
   - AC3 says 303 g- actually checkpoints.
   - The constraint "no hand edit to existing records" repeats FR4's "no edit to any record" clause.

   Fix: drop NFR5's second bullet, since AC2 covers it. Move the three real shapes into AC1 as named test cases, and drop NFR5. Remove "with no edit to any record" from FR4's AC, since the Constraint owns it. This leaves one place that says which shapes must close and one that says the suite is green.

4. **NFR4's second bullet repeats a standing project rule.** "Hash-tracked files get their sha256 refreshed in the same commit" is already required by the project's hash-updates convention, and a- already lists it as a mitigation. It is not a security property of this change. Fix: delete it. Keeping it costs another copy that can drift from the convention.

No requirement solves a problem the earlier phases don't state, and nothing here should go unbuilt.

```cwf-review
state: findings
summary: the recency rule is correctly required (the smaller tip-filter fix leaves forked rounds ambiguous), but the restated start-not-the-mark rule, the tie case duplicated as a fail-closed rule, and the overlapping 303 g- and suite-green checks and hash rule should be merged
```