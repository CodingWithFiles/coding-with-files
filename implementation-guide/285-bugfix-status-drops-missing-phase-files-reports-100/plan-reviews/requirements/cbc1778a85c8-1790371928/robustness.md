<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: requirements   Task: 285
     Plan revision: cbc1778a85c83e8d952a3a5c03abfe48828cc980   Run key: cbc1778a85c8-1790371928
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 discriminator file deleted → wrong version set: applied — FR7.
- 2 precedence with FR2 rows: applied — FR2 rows win over FR1, stated per case.
- 3 unparseable present phase is the same bug: applied as owner decision D2 / FR10 (recommended fold-in).
- 4 v2.0 aggregator: applied — out of scope with reason (all v2.0 tasks precede the cutover); score path covered by FR1/FR8.
- 5 pin 25: applied — FR1 AC.
- 6 task identity source: applied — task number (FR5).
- 7 0d stderr handling: applied — FR5 prefix rule, FR9.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/b-requirements-plan.md` (requirements).

What I checked: the plan against `.cwf/lib/CWF/TaskLayout.pm` (`resolve` and `compare`), `.cwf/lib/CWF/TaskState.pm` (`state_done`, `_get_all_statuses`), `status-aggregator-v2.1` and `-v2.0`, `CWF/VersionRouter.pm` (`detect_version`) and `.cwf/docs/skills/plan-review.md` step 0d. The plan's structure holds up: it names a single owner for the missing/present/extra comparison, keeps the lstat rule and gives the ACs concrete fixtures. The findings below are edge cases the ACs don't pin down.

1. **Deleting the version-discriminator file is not covered.** `TaskLayout::resolve` picks v2.1 only when `f-implementation-exec.md` passes `-f`. If a v2.1 task loses that file, it resolves to the v2.0 set, and three things go wrong:
   - every v2.0 name is reported missing (absent);
   - every real v2.1 file lands in `off_set`, so FR5 warns about each one as an extra;
   - `files_seen` is 0, so the task scores 0 as a "fresh task".
   The FR3 view and the FR4 warning would then name the wrong phases. `detect_version` routes by `TaskPath::detect_format`, a different rule, so the router and the layout can disagree about the same task. Every AC deletes `j-`, which never touches this path. Fix: add an FR/AC for "the discriminator phase is the missing one", with the expected answer. Either the correct v2.1 phase is named missing, or the task reads undeterminable with a warning. Silently scoring against the other version's set is not acceptable.

2. **FR1/FR4 don't say how they combine with FR2's rows.** Three cases need a stated answer:
   - (a) A fresh task with every expected file absent (row 1). Does FR4 now emit a warning for every phase? FR2 promises the score won't change but says nothing about the new warnings, and NFR2's volume check depends on the answer.
   - (b) Present files all unparseable, plus one absent phase. Row 3 says unknown; FR1 says the missing phase counts as 0%. Say which wins.
   - (c) Every expected name on disk but none a regular file. `present` is empty and `files_seen > 0`, so today this answers undef. Does FR1 turn it into a number?
   State the precedence, and give each case an AC.

3. **The same bug through another route, not raised as a decision.** `_get_all_statuses` drops a present phase whose status is `Unknown` (unparseable) from the MIN. So a task whose other phases are all Finished still reads 100 when one present phase has a broken status line. The Goal ("count every phase the task type requires … never reads 100%") arguably covers this. Folding it in or ruling it out is the owner's call. Record it either way, in scope or under "Out of scope, and why".

4. **The v2.0 aggregator is not addressed.** `status-aggregator-v2.0` also calls `state_done`, so FR1 changes the scores of v2.0 tasks whenever one is named directly. That route has its own per-phase view (`list`) and its own warning loop, and the plan doesn't say whether FR3–FR6 apply there. Add it to scope or to "Out of scope, and why". Either way, AC3's live-tree measurement should cover the v2.0 tasks.

5. **FR1's AC ("< 100") is weak.** Under the existing `MAX(MIN, 25 if any ≥ 25)` formula, "all other phases Finished + one missing" always comes out at exactly 25. Pin that value in the AC so the tests fix the result. A pinned value also makes NFR3's "count and view cannot disagree" checkable.

6. **FR4 doesn't say where the task's name comes from.** NFR4 says the directory slug is untrusted, and the existing aggregator deliberately never prints the directory name. FR4 should say the task is identified from a constrained source (the task number, or `TaskLayout::clamp_name` output) and that phase names come from the set. That lets the AC test it instead of leaving it to the design.

7. **FR7 omits plan-review 0d's handling of stderr.** Step 0d surfaces every `Warning:` line and treats `Warning: Unknown status` as a degraded enumeration. FR7 should require two things:
   - the new missing/extra warnings must not use or collide with that prefix;
   - a missing entry's `status` value must not trip the unknown-status warning path.
   Otherwise every plan review on a task with a missing or extra phase would drop its prior-plan grounding.

Files: `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskLayout.pm`, `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm`, `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/status-aggregator-v2.1`, `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/status-aggregator-v2.0`, `/home/matt/repo/coding-with-files/.cwf/lib/CWF/VersionRouter.pm`, `/home/matt/repo/coding-with-files/.cwf/docs/skills/plan-review.md`.

The supplied history for `workflow-steps.md` was not needed for these findings, and I did not read it.

```cwf-review
state: findings
summary: a v2.1 task that loses f-implementation-exec.md is scored against the v2.0 phase set, naming the wrong missing and extra phases; interactions with the fresh-task and unparseable-status rows, v2.0 aggregator scope and plan-review's handling of warning lines are left unspecified
```