<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 343
     Window start: 89744b4305e21b7212d49eb0177adbeacc662666   Run key: 89744b4305e2-1798217802
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; each route also asserts the run's exit status, and g- removes each of the two guards in turn to see its case fail (Correct)
- best-practice-2: applied — minor; the messages use the cause `record_state` returns, and the table goes (Simple)
- best-practice-3: applied — minor; the remark says "a file listed here" (Useful)

# Best-practice review: Task 343, implementation-exec

First round, so there is no prior report. I reviewed the changeset, plus the full current text of `./.cwf/scripts/migrations/migrate-v2.1-to-v2.2` and the parts of `CWF::Common`, `CWF::IO` and `CWFTest::Fixtures` it relies on. I read code only and ran no tests.

## Sources

All nine listed directories could be enumerated.

- **Read in full, Perl:** error-handling, variables, io, subroutines, testing-debugging, builtin-functions, command-line, regular-expressions, control-structures, miscellanea, documentation, modules, code-layout, naming-conventions, values-expressions, modern-perl-preamble.
- **Read in full, other:**
  - software-design: simplicity, interfaces, existing-systems, abstraction, decomposition, validation
  - agentic-saas: testing-conventions, pitfalls, documentation-conventions
  - requirements: software
  - claude-code: security-design, security-requirements, coding-best-practices
- **Not opened:**
  - By subject: Go, Postgres, product-development, and the Perl object, reference and static-analysis files. The changeset has no code in those areas.
  - Seen by file name only: the remaining claude-code, requirements, software-design and agentic-saas files.

## What is consistent

- `local @ENV{...} = values %own` localises and initialises in one statement, at the smallest scope (variables.md, 53/54/56).
- Captures are used only after a successful match, and patterns are anchored with `\A` and `\z` (regular-expressions.md, 149/150/161).
- `return undef` in `at_head` breaks the letter of subroutines.md 124 but is right here. `plan_records` calls it inside an argument list, where a bare `return` would shift the named arguments.
- `mkdir`, `symlink` and the config writes are all checked, and `$@` is used straight after the `eval` (error-handling.md, 172/184).
- Core `File::Temp` is used with cleanup (modules.md, 227).
- Help, header comment, exit-status text and `INSTALL.md` agree with the code (command-line.md, 190).
- The fourth positional argument of `status_records` exceeds subroutines.md 116. It matches the neighbouring `paths_differing_from_head`, and existing-systems.md prefers the local pattern, so I do not raise it.

## Findings

1. **The "nothing started" tests can pass without exercising the guard, and two guards have no planned falsification**

   In `t/migrate-v21-to-v22.t`, the subtest "no program that the target names is started" asserts only that `hits($m)` is empty. It discards the run's status and output. A run that stops early for an unrelated reason, or a fixture whose marker can no longer fire on a newer git, therefore still passes.

   The testing plan's TC-3 (old script, recorded by hand in g-) covers TC-1 and TC-2 only. TC-4's two guards are outside it:
   - Deleting the inherited location variables. The old script would not prove this one anyway: it fires the monitor through the target's own config, whatever `GIT_COMMON_DIR` says.
   - The empty `fsmonitor` line in the private config.

   Sources:
   - `~/analysis/agentic-saas-platform-go-postgres-bulma-llm-best-practice/best-practice-analysis/testing-conventions.md`, "Watch Every New Guard Fail Against Broken Code Before Trusting It". It names negative assertions as the kind that pass trivially.
   - `~/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md`, 232 and 234.

   Suggested fix:
   - Assert each route's expected outcome beside the marker check: written, refused with 2, or 1 for the missing commit.
   - In g-, remove each of the two TC-4 guard lines in turn and record that its case fails.

   Grade: Correct, minor

2. **`%CAUSE` is now a lookup table with one entry**

   Removing `git-failed` leaves `my %CAUSE = (unreadable => ...)`, still consulted in `stopped_elsewhere`, `plan_tree` and `record_disposition`. `record_state` already returns the same cause in `why` for that state, so the table is a second copy of one fact.

   Testing `defined $committed->{why}` and printing it would remove the table. It would also be slightly more accurate. `record_state` takes `state` from the record's own `State:` line, so a readable record that says `State: unreadable` is currently reported as not valid UTF-8. Nothing is lost by the removal except the exact wording, which can move to the messages.

   Source: `~/analysis/software-design-best-practice/best-practice-analysis/simplicity.md`, "The Best Part Is No Part".

   Grade: Simple, minor

3. **The conversion remark says "a file above", which is wrong in one of its two outputs**

   `changed_paths` appends `$CONVERTED` to the list of differing paths. The main loop prints that list one entry per line, so "a file above" reads correctly. `roll_back` instead joins the list with spaces into one sentence ("these differ from HEAD and from the stopped run's output: ..."), where nothing is above and the remark runs on from the last path.

   Wording that does not depend on layout, such as "a file listed here was edited, or ...", fits both.

   Source: `~/analysis/perl-best-practices/best-practice-analysis/error-handling.md`, 177 (write the message for whoever reads it).

   Grade: Useful, minor

```cwf-review
state: findings
findings: 3
summary: Marker tests check only that nothing ran, not the run's outcome, and the inherited-variable and empty-fsmonitor guards have no planned falsification; also a one-entry cause table duplicates a value already returned, and a conversion remark says "above" in a one-line message
```
