<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: requirements   Task: 333
     Window start: 5485c8cf689593bb23a880e0eb8f20609f88fead   Run key: 5485c8cf6895-1797934088
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; NFR4's refusal on failure is limited to commits that are, or may be, checkpoint, squash or format-change commits; FR5 says so; the AC's unrelated commit is made concrete (Correct)
- best-practice-2: applied — minor; FR4 states that deleting or moving a phase file is outside it, and FR6 reads such a phase as not closed (Correct)

Best-practice review of `./implementation-guide/333-bugfix-closure-gate-bypassed-without-checkpoint-commit/b-requirements-plan.md` (requirements), round 3.

**Sources.** I reviewed against `~/analysis/requirements-best-practice/best-practice-analysis/`: quality-criteria, requirements-versus-design, domain-properties and precision. All the other directories in the source list exist and are readable: claude-code, golang, postgres, perl, product-development, software-design and agentic-saas. They cover code and platform practice, so none of them applies to this requirements plan.

**Plan-source history.** `#2` was not supplied (refused because of its path shape). No finding below depends on it.

**Last round's findings.** All three were applied, and I checked each in the current file:
- FR1 now covers merge commits, and FR7 lists the fast-forward.
- The Constraints line now limits the hooks dependency to FR1–FR4 and says FR6 applies with or without hooks.
- FR6 now requires every check the gate makes, using the records as the past commit holds them. The "only when" claim therefore holds without a carve-out.

**Rework.** This round also redefines "close" around the checkpoint subject. I reviewed the whole file, not only the diff. Two minor findings remain.

## Findings

1. **NFR4's fail-closed rule contradicts FR5 for ordinary task commits.**
   - FR5 says work commits, seals and `cwf-checkpoint-commit`'s own commits "are accepted whenever they are today".
   - NFR4 puts every commit whose subject begins `Task <num>:` in scope, and says any failure in the check refuses an in-scope commit.
   - Every work commit and seal in a CwF task has that subject. If the check fails on one (for example, format detection fails for a staged phase file), NFR4 refuses it and FR5 accepts it.
   - NFR4's AC adds to this. It speaks of "an unrelated commit", but in this repository an unrelated commit usually carries a `Task <num>:` subject too, so it would be in scope.
   - Two careful readers will disagree on which requirement wins. That fails "Unambiguous" in `quality-criteria.md` § "Check Each Requirement Against Five Criteria".
   - Fix: state the precedence. Either qualify FR5 ("…as today, unless the check fails, per NFR4"), or limit NFR4's refusal-on-failure to commits that are, or might be, checkpoint, squash or `Template Version` commits. Make the NFR4 AC's "unrelated commit" concrete (say whether it has a `Task <num>:` subject).

   Grade: Correct, minor

2. **FR4 does not say whether deleting a phase file "removes the `Template Version`".**
   - FR4 refuses any commit that "changes or removes the `Template Version` of a phase file" of a v2.2 task.
   - FR5 accepts any commit that "changes no `Template Version`".
   - Deleting a whole phase file of a v2.2 task (or renaming the task directory) removes that header. One reader takes FR4 to refuse it. Another takes FR4 to cover only a header edit inside a file that still exists.
   - The answer decides whether a file deletion is a way around FR4 and FR6's format judgement. It also decides whether such a commit is blocked even when it is legitimate.
   - This fails "Unambiguous" in `quality-criteria.md` § "Check Each Requirement Against Five Criteria". The domain fact (whether CwF ever legitimately deletes or moves a v2.2 phase file) should be checked before FR4 relies on it. That check comes from `domain-properties.md` § "Check Each Domain Property Against the World Before Relying on It".
   - Fix: say explicitly whether deleting or moving a phase file of a v2.2 task is covered. If it is, add an AC for it.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the fail-closed rule refuses any failed check on a Task-numbered commit, while another requirement promises work commits and seals are accepted as today, with no precedence stated; the ban on changing or removing a task's format header does not say whether deleting a phase file counts
```