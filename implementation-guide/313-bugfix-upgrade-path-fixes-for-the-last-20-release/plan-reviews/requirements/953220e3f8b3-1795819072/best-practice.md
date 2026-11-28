<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: requirements   Task: 313
     Window start: 953220e3f8b3f75f5e5e3737af2875c25e05c203   Run key: 953220e3f8b3-1795819072
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — a fix restarts every leg (Correct)
- best-practice-2: applied — Leg B's task files are v2.2 and each leg has its own end condition (Correct)
- best-practice-3: applied — the repeated order check is dropped (Simple)

Best-practice review of `/home/matt/repo/coding-with-files/implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/b-requirements-plan.md` (requirements, round 2).

**What I checked**

- I read all nine files under `/home/matt/analysis/requirements-best-practice/best-practice-analysis/`.
- I did not apply the golang, postgres or claude-code sources. The plan touches no Go, no SQL, and no agent, skill or prompt.
- I did not apply the perl sources either. This round's changeset holds one file, the plan itself. Everything else in the window is plan-review output, which is excluded, so there is no code to review.
- I sampled the cited `t/cwf-manage-update-steps.t` to test how FR3 relates to the existing subtests D5 and D6.

**Last round's three findings are all fixed in the current file:**

- FR3 is now three rules that can be checked.
- NFR2 requires every recorded step to name its source.
- FR1 and FR2 record the v1.1.x start and the file-copy method as "not rehearsed". That meets `domain-properties.md` § "Check Each Domain Property Against the World Before Relying on It": an assumption that has not been checked is now stated as one.

## Findings

1. **NFR5 does not say what a fix does to a leg that has already passed**
   NFR5 says AC2 comes "from the final combined tree, after the last fix", but also that a fix "restarts that leg" only. Suppose a fix to `INSTALL.md` is made during Leg B after Leg A has passed. The first sentence makes Leg A's record stale; the second says Leg A stands. Two careful readers will disagree, which fails the Unambiguous criterion in `quality-criteria.md` § "Check Each Requirement Against Five Criteria".
   Fix: say which applies. Either a fix restarts every leg whose source tree it changes, or a passed leg stands unless the fix touches a file that leg used.
   Grade: Correct, minor

2. **AC2 asks for a "migrated tree" that Leg B never produces**
   AC2 asks for each leg to end "with validate passing on the migrated tree". Only Leg A names a migration. Leg B starts "already at this branch" and does not say whether its task files are v2.1 or v2.2. So it is unclear whether Leg B's migration step is meant to run, be skipped, or do nothing. That fails Unambiguous (`quality-criteria.md`).
   Fix: state the format of Leg B's starting task files and what the migration step does in that leg. Or reword AC2 to "on the leg's final tree".
   Grade: Correct, minor

3. **FR3's second check repeats one FR3 says is already tested**
   FR3 opens by saying the `update` ↔ `INSTALL.md` agreement is already covered by D5 and D6, and that FR3 checks "the rest". But its second rule, that the printed remaining steps follow the runbook's order, is that same agreement. The D6 subtest "the step numbers and names are INSTALL.md's" already asserts it. This is the kind of requirement `precision.md` § "Every Requirement Must Earn Its Ongoing Cost" says must justify what it costs.
   Fix: either drop the second rule, or say what the live Leg B output shows that D6 cannot. One example is the steps `update` actually prints in a real install, rather than those printed by calling `print_remaining_steps` directly.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 3
summary: rule for re-running an already-passed leg after a fix is self-contradictory; the second leg's end state is called migrated but no migration is defined for it; one cross-check repeats an existing step-order test
```