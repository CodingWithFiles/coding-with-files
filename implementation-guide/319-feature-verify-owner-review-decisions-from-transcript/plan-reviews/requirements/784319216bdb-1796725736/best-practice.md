<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: requirements   Task: 319
     Window start: 784319216bdb6619dbd87673ce3b8c38a63c4c3b   Run key: 784319216bdb-1796725736
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — FR5 states closure refuses a dialog record whose transcript is absent; AC6 case (Correct)
- best-practice-2: applied — growth clause cut; NFR1 is a one-off g- measurement (Simple)

I reviewed `./implementation-guide/319-feature-verify-owner-review-decisions-from-transcript/b-requirements-plan.md` against the sources in `<scratch>/task-319/best-practice-context-plan.out`. Most findings rest on the requirements sources: quality-criteria, requirements-versus-design, software, precision and domain-properties. I also checked the claude-code `security-requirements.md`. The golang, postgres and agentic-saas sources do not apply to a requirements plan for a Perl helper and skill text, so I did not use them. I could read every source I used.

**Previous round.** The marker on the prior report names the best-practice lens. All four of its fixes are in the plan:
- **Transcript write control:** NFR4 now requires one, and AC8 tests it.
- **Performance load:** NFR1 and AC10 both use 100 MB.
- **AC4:** it now lists the attempts that must be refused.
- **Design in the NFRs:** NFR3 no longer says "named in one place", and the parser is no longer named.

AC4's new open-ended clause ("whatever other attempt the property chosen in design is meant to stop") hands part of its acceptance test to design. That is reasonable while the property is still undecided, so I have not raised it as a finding.

**Changeset.** The changeset contains only this plan file and excluded phase or review files, so there was no code to check against the changeset rubric.

## Findings

1. **Closure does not say what happens to a dialog record when its transcript is missing**
FR5 says closure re-verifies a dialog record "while the transcript exists". The NFR4 residual repeats that limit. FR6's missing-transcript refusal applies only when a decision is recorded. Nothing says whether closure passes or refuses a dialog record whose named session has no transcript. Two careful readers could disagree, and the more permissive reading is easy to exploit: a hand-written dialog record that names a session id that never existed would skip the check, so FR5 adds nothing. AC6 tests only a call the transcript does not hold, not a session with no transcript.
Source: `~/analysis/requirements-best-practice/best-practice-analysis/quality-criteria.md` § "Check Each Requirement Against Five Criteria" (Unambiguous, Verifiable).
Fix: state closure's behaviour for a dialog record whose transcript is absent. Options include refusing, refusing unless the owner accepts through the owner route, or accepting it as a named residual. Add an AC6 case for it.
Grade: Correct, important

2. **NFR1's "grows no faster than linearly" has no acceptance test**
AC10 measures one size, 100 MB, so it cannot show how run time grows with size. The 3 s limit at 100 MB already sets the load the requirement must hold under. The growth clause either needs a test at several sizes or adds a cost that nothing checks.
Source: `~/analysis/requirements-best-practice/best-practice-analysis/quality-criteria.md` § "Check Each Requirement Against Five Criteria" (Verifiable); `~/analysis/requirements-best-practice/best-practice-analysis/precision.md` § "Constrain to the Cusp".
Fix: cut the growth clause, or give AC10 a second size and a ratio to check.
Grade: Simple, minor

```cwf-review
state: findings
findings: 2
security: 1
summary: closure behaviour for a dialog record whose transcript is absent is unstated, so a record naming a non-existent session may pass unchecked; linear-growth performance clause has no acceptance test
```