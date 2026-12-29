<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 350
     Window start: e22f88d4f4130518009d89face69774bb1a88758   Run key: e22f88d4f413-1798551686
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; AC1 now covers a v2.1 chore too, with one case in the v2.1 test file. Corner case: v2.1 has its own lookup sub, and goes when v2.1 support does (Correct)
- robustness-2: applied — minor; the criteria say each lens is given what the previous round recorded for it, and the test uses a round with findings (Correct)
- robustness-3: applied — minor; AC4 covers every description of the lookup as a table, in the document and the script's comments (Correct)

I checked the plan against `.cwf/scripts/command-helpers/plan-round-resolve`, `CWF::ReportPreserve`, `plan-review.md`, `t/v22-rounds.t`, `t/plan-round-resolve.t` and the per-type templates.

The rule is sound. "The task has" is defined by the file being there, so an unreviewed design phase is not skipped, and AC2 tests that case. Chore and hotfix are the only shipped types with no `c-`, and both have a `b-`. No earlier phase and an unreviewed earlier phase already share one wording in the code, so AC2 and AC3 fit the "wording does not change" constraint. I read the source files as they stand now, not the supplied history of `phases.md`, because no finding turns on it.

The gaps are in the acceptance criteria.

## Findings

1. **The v2.1 half of the rule has no acceptance criterion**

   Where: Constraints ("v2.1 tasks read the same table, so they get the same rule"), and AC1 to AC4.

   The table is shared, but the lookup is not. `resolve_cross_phase` (v2.1) and `resolve_cross_phase_v22` each read it in their own sub, so each call site must change. FR3 and the criteria name no format, and `a-` names only `t/v22-rounds.t`. The v2.1 suite, `t/plan-round-resolve.t`, only checks that a `prior_lens_review[` line is printed, never its value. A missed or wrong v2.1 change would therefore pass every criterion.

   Do: say in AC1 that it holds for a v2.1 chore too, with one short case in `t/plan-round-resolve.t`.

   Grade: Correct, minor

2. **AC1 and AC2 promise a report path for every reviewer, but only some lenses get one**

   Where: AC1 ("`d-`'s reviewers are given the path of `b-`'s report") and AC2 ("`d-` is given `c-`'s report").

   A path is given only for a lens whose previous state was `findings` or `error`. A clean lens is told that it reported no findings, and a skipped or unlaunched lens gets `not supplied`. The Constraints keep that wording. Read literally, AC1 fails for a chore whose `b-` review was clean, and a test built on a clean round would fail against correct code.

   Do: word both as "each lens is given what the previous phase's round recorded for it: the path where that lens had findings", and have the FR3 test use a `b-` round with findings.

   Grade: Correct, minor

3. **AC4 can pass while the document still says the lookup is a fixed table**

   Where: FR2 and AC4.

   `plan-review.md` line 71 also describes step 0f as "a lookup in a fixed table". It lists no phases, so AC4 passes with it left in place, and the document then contradicts its own new rule. The script's comments at lines 70 and 542-543 say the same.

   Do: extend AC4 to "and neither the document nor the script still calls it a fixed table".

   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: The rule is sound, but no criterion checks the separate v2.1 lookup, two criteria promise a report path that clean lenses never get, and a leftover "fixed table" description in the review document could survive unnoticed
```