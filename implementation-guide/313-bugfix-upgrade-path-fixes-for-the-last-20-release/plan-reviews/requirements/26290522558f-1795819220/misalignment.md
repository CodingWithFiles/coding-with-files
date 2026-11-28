<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 313
     Window start: 26290522558f8524f38e3d56b844244acdc493b0   Run key: 26290522558f-1795819220
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — the test cases are cited as "Task 313.3 TC-4/TC-7 and TC-5" (Correct)
- step-back: no — round 3's findings are under-specified details of Leg B's commits and the record, not a structural class; reversal: none

Misalignment review (requirements), round 3, of /home/matt/repo/coding-with-files/implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/b-requirements-plan.md.

**What I checked**
- The prior-round marker names the misalignment lens. Both of last round's findings are applied in the current file. FR3 no longer has its own printed-order check and cites D5/D6 and TC-5 instead. Leg B is now justified by the runbook working as written, and the updater's own behaviour is cited to the tests.
- Alignment set: 18 entries, dropped 0, 1 defect (`central-template-pool` applies-when truncated). The defect does not matter here, because the plan touches no template or phase set. `tmp-paths.md` (NFR4), `hash-updates.md` (NFR4: no smoothing, clamp with `fix-security`) and `standing-requirements.md` (the block is verbatim and Trade-offs is in the required form) are all followed.
- The runbook claims the plan now makes hold against `INSTALL.md`:
  - step 2 lists the task stack, its logs and lock, and `.cwf/tool-check/*/settings.local.json`;
  - step 7 puts migration in a task of its own;
  - the local-clone conditions require a fetched released tag.
  FR2's start-state list and its two named deviations match these.
- The changeset has production 0: only the plan file is in scope, so there was no code to check.

## Findings

1. **Test-case citations are ambiguous in `t/cwf-manage-update-end-to-end.t`.** FR2 Leg B and FR3 cite "TC-4, TC-5, TC-7" and "TC-5" from that file without a task qualifier. The file holds three different TC-5s:
   - `TC-5 (Task 161)` at line 410, a copy-method update;
   - Task 293's `TC-5.x` assertions near lines 311 and 456;
   - `Task 313.3 TC-5` at line 842, the steps-left output the plan means.

   TC-4/TC-7 likewise exist only as `Task 313.3 TC-4/TC-7` (line 810). FR1's evidence table and AC3 depend on a reader finding the right case, and the bare label leads to the wrong one. Fix: write "Task 313.3 TC-4/TC-7 and TC-5" in both places, matching the subtest names.
   Grade: Correct, minor

Otherwise the plan is aligned. It reuses the existing tests as evidence rather than adding checks, cites the governing conventions, and puts fixes in the file that owns the text.

```cwf-review
state: findings
findings: 1
summary: the plan cites end-to-end update test cases by bare TC numbers that the test file reuses across several tasks, so the evidence points at the wrong copy-method TC-5 unless qualified as Task 313.3
```