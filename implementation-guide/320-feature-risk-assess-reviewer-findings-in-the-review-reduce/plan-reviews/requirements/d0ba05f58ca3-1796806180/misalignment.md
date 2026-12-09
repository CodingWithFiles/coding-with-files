<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 320
     Window start: d0ba05f58ca359debb1c12022c67d7096465858c   Run key: d0ba05f58ca3-1796806180
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — FR5 requires recognition by the existing `is_security_finding` test, extended if need be; NFR3 lists the two security glossary entries (Correct)

Misalignment review of `./implementation-guide/320-feature-risk-assess-reviewer-findings-in-the-review-reduce/b-requirements-plan.md` (requirements), round 3.

**What I checked**
- Alignment set: 18 entries, 0 dropped, 1 defect. The defect is a truncated `applies-when` on `central-template-pool`, which does not apply to this plan. The entries that apply are `.cwf/docs/glossary.md`, `.cwf/docs/conventions/standing-requirements.md`, `docs/conventions/cross-doc-references.md` (FR2 adds a link), `docs/conventions/design-alignment.md` and `.cwf/docs/conventions/hash-updates.md`. NFR3's hash bullet covers the last one.
- The changeset touches only the plan file. All of it is requirements text, so there is no code to check against the changeset rubric.
- Last round's finding (misalignment-1) has been applied. FR2, FR5, NFR4 and AC4 now use the glossary term `security designation`, and FR5 leaves the choice of record to design.
- FR2's new link `../../.cwf/docs/glossary.md#security-designation` resolves to the glossary heading at line 1528. It uses the markdown-link form, which `cross-doc-references.md` has preferred since Task 253.
- The new text agrees with the glossary entries it touches:
  - FR5 raises security issues to the owner at the round limit and in `g-`. This matches `security finding`: a security finding is never declined, and in `g-` its fix is not closed by the agent.
  - FR2 keeps an important `Correct` finding to applied or raised. This is consistent with `important finding` and with "Applying the model".
- FR1's "name only the objectives the fix moves" extends step 2 of `plan-review.md` § "Weighing a finding" ("Name the objectives the fix serves and costs, by name") rather than duplicating it.

## Findings

1. **FR5 attaches a security designation to an author-found issue, but the designation and its one test are keyed to a reviewer finding, and NFR3 does not list them.**
   The glossary entry `security designation` (`.cwf/docs/glossary.md:1528`) defines a designation as either the reviewer's `security:` key or the author's `--security` flag, recorded as `security <lens> <sha12>`. `CWF::TaskState::is_security_finding` (`.cwf/lib/CWF/TaskState.pm:4103`) is "the one test" for a security finding. It takes `($lens, $n)` and matches only a lens label: the `security` lens, a lens's `security:` list, or a resolutions `security` entry keyed on `<lens>-<n>`. An issue the author finds has no lens and no reviewer number. So FR5 either needs a label scheme that existing code can test, or the definition and the test have to change. NFR3 lists the places to bring into agreement: the glossary entries `flag`, `important finding` and `grade`, the shared rules, the phase skills, and the helper's refusal text and POD. It does not list the `security designation` or `security finding` glossary entries, or `is_security_finding`. The design could then add a second test, or leave author-found security issues without the protections a designation gives. Either way the glossary would no longer be the one statement of what a security finding is.
   Fix: in FR5 or NFR3, say that an author-found security issue must be recognised by the existing `is_security_finding` test, extended if needed, not by a parallel check. Add the `security designation` and `security finding` glossary entries to NFR3's list of places to bring into agreement if design changes their form.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: an author-found security issue has no lens label, yet the security designation and its one code test only recognise reviewer lens labels, and the list of places to update omits both, inviting a second security test
```