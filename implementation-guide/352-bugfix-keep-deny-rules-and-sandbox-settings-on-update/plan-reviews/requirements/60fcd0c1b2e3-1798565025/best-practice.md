<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: requirements   Task: 352
     Window start: 60fcd0c1b2e39466fc388b628cda1d63b05cacaa   Run key: 60fcd0c1b2e3-1798565025
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — important; the classes will be disjoint, with the three cases settled
- best-practice-2: applied — important; as robustness-2, decided by the owner

## Best-practice review: task 352, requirements plan

**Read against the plan**
- Requirements: `quality-criteria.md`, `precision.md`, `requirements-versus-design.md`, `domain-properties.md`, `software.md`, `elicitation.md` and `flow.md`, in `~/analysis/requirements-best-practice/best-practice-analysis/`.
- Claude Code: `configuration-requirements.md`, `configuration-design.md`, `security-requirements.md` and `security-design.md`, in `~/analysis/claude-code-best-practice/best-practice-analysis/`.
- Software design: `existing-systems.md`, `data.md` and `driving-requirements.md`, in `~/analysis/software-design-best-practice/best-practice-analysis/`.
- The current behaviour, in `./.cwf/scripts/command-helpers/cwf-claude-settings-merge` (`reconcile_sandbox`, lines 896-935).

**Not read**
- Perl, product-development and agentic-saas: I listed the files but did not open them. By title they cover code, product process or a Go/Postgres platform.
- Golang and postgres: not listed or opened, as no Go or SQL is involved.
- The remaining Claude Code and software-design files: not opened.

**Consistent with the sources**
- The purpose matches `configuration-design.md`, which puts deny rules for secrets in the team `settings.json`. That is the file the merge clears today.
- The requirements mostly state observable behaviour and leave the ownership mechanism to design.
- Each requirement carries the cost of dropping it, as `precision.md` asks.

## Findings

1. **The three ownership classes overlap, so AC1 and AC3 can demand opposite results for the same file**

   What the plan does:
   - "CwF's entries" covers paths "on its list", and "the user's entries" is "every other" rule. Read literally, a rule for a path just taken off the list becomes the user's. FR1 then keeps it and FR2 removes it.
   - "Unknown" is anything both could have written "with nothing in the project to settle it", and the Constraints say an existing install has no record. Read literally, every leftover from an earlier release is unknown, so FR3 keeps what AC3 says must go.
   - The sharpest case is a `sandbox` block holding only `enabled: true` and `failIfUnavailable: true`, with the feature off. If a user wrote it, AC1 says it survives. If the current release wrote it and the feature was then turned off, AC3 says it goes. The two blocks are identical.

   Conflicts with: `domain-properties.md`, "Write Down What Each Term Means in the World", and `quality-criteria.md`, "Unambiguous" (two careful readers reach one interpretation).

   What to do:
   - Make the classes disjoint, and include paths formerly on the list.
   - State what evidence is enough to call an entry CwF's in a file with no record. Keep this to observable evidence and leave the mechanism to c-.
   - Settle by example at least these cases: the bare two-key block above; a complete set of one `denyRead` entry and two `Read(...)` rules for an off-list path; and a lone `Read(X)` with no matching `denyRead`.
   - Limit AC1 or AC3 to match, so that one file has one expected result.

   Grade: Correct, important

2. **Nothing says what happens to a user's own `enabled` or `failIfUnavailable` when the feature is turned on and then off**

   What the plan does:
   - FR1 promises the user's entries stay "when it is turned on or off". The definitions, though, make these two keys CwF's while the feature is on, and FR4 overwrites them.
   - A user who already had `sandbox.enabled: true` can turn the feature on and later off. FR2 then removes the key, and their sandbox is off. That is the loss the goal describes.
   - The same applies to a user's `Read(...)` rule for a path that CwF's list also names for a while.
   - AC2 tests only "another `sandbox` key" and the user's own paths, so an implementation that loses these would pass.

   Conflicts with: `precision.md`, "Constrain to the Cusp", whose second condition is that nothing you would reject satisfies the requirement.

   What to do: state the intended result for an entry the user had before CwF also wanted it, and add an acceptance criterion for it. If the loss is accepted because nothing can tell the two apart, say so as a limit under FR1, and have FR3's printed line cover it. Accepting it narrows a requirement the owner named, so it is the owner's decision.

   Grade: Correct, important

```cwf-review
state: findings
findings: 2
summary: the definitions of CwF-written, user-written and unknown settings overlap, so one identical sandbox block must be both kept and removed; and a user's own sandbox-enabled value can be lost when the feature is turned on then off, with no criterion covering it
```
