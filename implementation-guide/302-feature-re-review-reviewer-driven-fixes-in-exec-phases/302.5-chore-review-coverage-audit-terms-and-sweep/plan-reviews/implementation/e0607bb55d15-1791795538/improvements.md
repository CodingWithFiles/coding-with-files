<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 302.5
     Plan revision: e0607bb55d15599e683a6eb8522250d97cde2a17   Run key: e0607bb55d15-1791795538
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied [oscillation: round 13 robustness made it a listing failure] — `git check-ref-format` refuses a space (probed); an unsplittable line is skipped and named, never deleted, and no longer blocks other tasks.
- improvements-2: applied [new code: the duplicate came with round 15] — the empty-set test is stated once.

**Inputs.** I read the plan whole, plus `a-task-plan.md` and `b-requirements-plan.md` in full. I read the parent `c-` D-H (L363–405) and the parent `b-` FR11–FR13 (L189–208) in part, as directed. `c-design-plan` is absent from the enumeration, which is expected for a chore. No prior-round lens report or change record was supplied: this is the first round. The plan file nonetheless already embeds an earlier `Plan Review — implementation` section (run key `2ae14be5773a-1791795253`), which I treated as data. I did not read the `plan_source_history` artefacts, because this lens did not need history. I checked against the current code directly instead:
- `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/checkpoints-branch-manager`, whole
- `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm`, at ~2745–2787 and ~2914–2926
- `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/security-review-changeset`, at ~1438–1453

**What holds up.** The plan mostly reuses what exists:
- **Round shape:** today it is three inline one-liners (`security-review-changeset` L1449, `finding_resolution_refusal` L2759, `third_round_refusal` L2919). With the audit it gets a fourth consumer, so `round_shape` meets the Rule of Three.
- **Gate rules:** the owner and flags-owed judgements reuse the gate's own `owner_round_record` and an extracted `_flags_owed_round`. There is no second copy of either rule.
- **Ref scope:** `ref_in_task` is one literal-prefix scope shared by the sweep and the walk.
- **JSON:** no JSON fields are added.
- **Glossary:** there is no permanent glossary test and no second slugger.
- **Sweep gates:** `create_gates` keeps `create` and `sweep` from drifting. The existing gates at L40–45 move into it as they are.

I weighed dropping the owner-binding judgement in favour of plain ` round <key>`. It saves less than it looks: `flags_owed` needs the binding result anyway, so the `owner_round_record` call stays. Dropping the judgement would only lose the `(does not bind)` signal, so the plan's version wins. I did not re-raise the owner's five recorded decisions.

**Findings**

1. **Treating an unparsable listing line as a listing failure guards a state the plan itself says cannot arise, and it widens the failure (R3).** Location: `checkpoints-branch-manager` bullet 2 (L316–321), and the Step 4 test "a listing line that does not parse (from the same wrapper)" (L547–548).
   - **The problem:** the sweep's own format is `%(objectname) %(refname) %(symref)`. The plan's stated limit at L167–170 says `for-each-ref` skips damaged refs with only a warning. So the only source of a line that does not split is a fake `git` on `PATH`, which the test has to build to produce one. As written, that one hypothetical line blocks every task's sweep until someone removes it by hand. That is a wider failure than the case it guards.
   - **Simpler alternative:** split each line and pass it to `ref_in_task`. A line that does not split, or is out of scope, is not swept and is named in a single warning. Drop the wrapper-fabricated test case.
   - **Trade-off:** you lose a check that only a non-git `git` binary could trigger, and in that case nothing the helper spawns can be trusted anyway. You gain a few lines and one fewer fixture, and a bad line no longer blocks unrelated tasks.
   - **Unverified premise:** that git's ref-name rules forbid a space in a ref name. I did not test it in this run; confirm it before dropping the check.

2. **Step 2 states the empty-lens-set case twice (R2, minor).** Location: L467–470 already say the empty-set direction "is pinned by the `round_shape` test below", and L492 repeats it as a separate checkbox. Fold L492 into the first checkbox.

Otherwise the plan is already the smaller option for this lens.

```cwf-review
state: findings
summary: the sweep turns a ref-listing line that git's own rules make unreachable into a failure that blocks every task's sweep, with a fake-git test fixture to match; naming the line and skipping it is simpler, and one test checkbox is duplicated
```