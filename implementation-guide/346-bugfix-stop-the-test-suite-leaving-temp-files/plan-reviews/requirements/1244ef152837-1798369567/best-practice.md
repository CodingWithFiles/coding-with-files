<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: requirements   Task: 346
     Window start: dafa45ef11ea64401874799963f2648fbb08d4ac   Run key: 1244ef152837-1798369567
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; same fix as robustness-1 (Correct)

I reviewed the requirements plan as it stands, using the changeset for what moved since the last round.

**Sources consulted**
- Requirements (`~/analysis/requirements-best-practice/best-practice-analysis/`): `precision.md`, `quality-criteria.md`, `requirements-versus-design.md` and `software.md`, read whole.
- Perl (`~/analysis/perl-best-practices/best-practice-analysis/`): `testing-debugging.md`, read whole.
- Software design (`~/analysis/software-design-best-practice/best-practice-analysis/`): `validation.md`, read whole.
- All listed `best-practice-analysis` directories were searched for temp-file and clean-up guidance; no rule there conflicts with the plan.
- Golang, postgres, product-development, agentic-saas and claude-code were not read beyond that search. I judged from file names that they do not bear on a requirements plan for a Perl test suite. The claude-code `explainers/` directory was neither listed nor searched.

**Last round's finding is resolved.** AC1 now runs with a new, empty `TMPDIR`, and any other new entry that cannot be traced to its program fails the criterion. That meets "Constrain to the Cusp" (`precision.md`): a real leak can no longer pass.

**Other changes that are consistent**
- FR1's new clause, that leftovers which cannot be removed are named and fail the test file, has its own check in AC4. This follows guideline 232, test the error path (`testing-debugging.md`).
- The signal constraint is now worded as "not required", which commits to less ("Prefer Requirements That Are Cheap to Reverse", `requirements-versus-design.md`).
- The backlog task the plan cites exists under that title in `./BACKLOG.md`.

## Findings

1. **FR1 and the new scratch-directory constraint disagree about a test that writes to the checkout's own scratch directory**
   - **What the plan does**: the temp area is defined to include all of CwF's scratch base, so it includes the checkout's own scratch directory. FR1 says nothing a test made may remain in the temp area, and that what cannot be removed fails the test file. The new constraint says that directory is never cleaned, and leaves writes to it to another task. One reader would have such a test fail as an unremovable leftover; another would have it ignored.
   - **Conflict**: `~/analysis/requirements-best-practice/best-practice-analysis/quality-criteria.md`, "Check Each Requirement Against Five Criteria": Unambiguous means two careful readers reach one interpretation.
   - **What to do**: put the exception in the definition, for example "CwF's scratch base, `/tmp/claude-<euid>`, except the checkout's own scratch directory". The constraint can then keep only the reason and the backlog reference.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the requirement covers the whole scratch base, but a new constraint exempts the checkout's own scratch directory, so it is unclear whether a test that writes there must fail or is ignored; exclude that directory in the temp-area definition
```