<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 347
     Window start: 173eda916e88ea9e012c0b3765ca3cb0d6b5dcfe   Run key: 173eda916e88-1798455209
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; the terminal form also requires standard output to be a terminal (Correct)
- best-practice-2: applied — minor; a heading link (Correct)
- best-practice-3: declined — minor; a new public function for a pattern of one line that the note's own reader checks; remains: a change of the format must be made in each copy, and the tests of a message's answer fail if one is missed (Simple)
- best-practice-4: applied — minor; as robustness-4 (Efficient)

# Best-practice review: Task 347, implementation-exec changeset

## What I checked

I read the whole changeset (its header puts 41 files in scope). I also read `cwf-privacy-accept`, `posttooluse-owner-tap`, the new part of `CWF::Privacy`, and the changed sections of `security-review.md` as they now stand. Prior round: `none: first round`. This agent has no Bash, so I ran no tests; everything below comes from reading.

Source paths are given relative to the user's analysis directory, `/home/<user>/analysis/`.

**Sources read**
- **Perl** (`perl-best-practices/best-practice-analysis/`): regular-expressions, subroutines, control-structures, error-handling, command-line, testing-debugging, builtin-functions, io, static-analysis, values-expressions, modules, variables, documentation, naming-conventions.
- **Software design** (`software-design-best-practice/best-practice-analysis/`): interfaces, simplicity, abstraction, data, validation, existing-systems, decomposition.
- **Claude Code** (`claude-code-best-practice/`): the skill-smells explainer, and the analyses hooks-requirements, hooks-design, hooks-implementation, security-requirements, security-design, coding-best-practices, prompt-engineering-design, workflow-patterns-design.
- **Agentic SaaS** (`agentic-saas-platform-go-postgres-bulma-llm-best-practice/best-practice-analysis/`): llm-agent-conventions, pitfalls, process-conventions, documentation-conventions, testing-conventions.
- **Requirements**: quality-criteria, precision. **Product development**: ai-assisted-development.

**Sources listed but not opened**
- Every source directory could be listed, and no read failed.
- I did not open the Go and Postgres sets, because the changeset has no Go or SQL.
- I also left the remaining files of the other sets: Perl objects, class hierarchies, references and layout; Claude Code context, configuration and CLAUDE.md guides; and the rest of the requirements, product and SaaS files. This report says nothing about conformance to those.

## Where the change follows the sources

- **Regular expressions**: patterns are anchored with `\A` and `\z`, use `[0-9a-f]` rather than a loose digit class, and use captures only after a match.
- **Validation at the boundary**: the note file is checked field by field, unknown fields are refused, and one bad finding refuses the whole note. This fits `validation.md` and `interfaces.md`.
- **One source for the wording**: `note_wording` supplies the ask, the question, the check after the answer and the terminal list.
- **Rule backed by a mechanism**: the instruction that the agent never runs the accept command is enforced by the `TrustFiles` deny, as the hooks and security guides advise.
- **Old form removed in the same change**: the dropped options remain only in a usage-error test and in the backlog entry this task answers.
- **Hook failure is reported plainly**: the fallback text claims neither success nor failure and says what to do next.

## Considered and not raised

- The exported choice labels as package variables (Perl #225) match the module's existing pattern, which `existing-systems.md` favours.
- `return undef` instead of a bare `return` (#124) is deliberate where the value is used in a hash constructor.
- `OwnerTap` keeps its own copy of the choice labels, but this is commented and held in step by a test.
- `accept N` counts findings in the ordinary terminal form and entries in `--baseline`. The number is printed in the prompt each time, so nobody has to work it out.

## Findings

1. **The terminal form can ask for a choice without showing the finding**

   In `.cwf/scripts/command-helpers/cwf-privacy-accept`, `ask_each` prints each finding to STDOUT (line 230), but the prompts go to the terminal device through `typed` and `read_tty_line`. The start-up guard (line 77) tests only `-t STDIN`.
   - With STDOUT redirected to a file, the owner is asked "a = Always fine, ..." with no rule, place or scope on screen.
   - With STDOUT piped, neither the script nor `init_script` turns on autoflush, so the prompt can come before the finding it is about. The reply to a bad reason (line 244) has the same problem.
   - The final list does reach the terminal before the typed confirmation, so nothing is recorded unseen. That is why this is minor.

   Fix: also require `-t STDOUT` in the guard, or put the finding's text in the first prompt, as `confirm_typed` already does with its list.

   Source: `perl-best-practices/best-practice-analysis/io.md` (#138, testing for interactivity on both handles).

   Grade: Correct, minor

2. **`security-review.md` points to the wrong section for privacy findings**

   Line 621, in "Putting an owner choice", refers to "a privacy finding of the scanner's (next section)". The section it means, "Putting a privacy finding to the owner" (line 571), comes before it. The next section is "Seal signing". An agent following the pointer lands on unrelated text. A heading link fixes it and does not break when sections move.

   Source: `agentic-saas-platform-go-postgres-bulma-llm-best-practice/best-practice-analysis/documentation-conventions.md` (a wrong sentence in an instruction file is carried out, not just misread; cite by heading).

   Grade: Correct, minor

3. **The test for an uncommitted message's place is written out six times**

   The pattern for a place of the form "message, then 16 hex digits" appears in `cwf-privacy-accept` (lines 175 and 186), in `CWF::Privacy` (lines 457, 529 and 574) and in `cwf-privgrep` (line 775). If the format changes, every copy must change with it. A missed copy in `look_again` would make a message finding be judged as "no longer found where it was".

   Fix: one small predicate in `CWF::Privacy`, used by the module and by `cwf-privacy-accept`. The copy in `cwf-privgrep` can reasonably stay, because the scanner is a replaceable program on the other side of a contract. The cost is one more public function in the module.

   Sources: `software-design-best-practice/best-practice-analysis/data.md` (one module owns a representation); `perl-best-practices/best-practice-analysis/modules.md` (#220, factor out repeated code).

   Grade: Simple, minor

4. **`baseline` declares a variable it never uses**

   In `cwf-privacy-accept` line 310, `my (%seen, @lines, $list);` declares `%seen`, and nothing in the sub reads or writes it. Removing it loses nothing; removing duplicates is already done in `note_findings` and `note_entries`.

   Sources: `perl-best-practices/best-practice-analysis/static-analysis.md` (unused code); `software-design-best-practice/best-practice-analysis/simplicity.md` (the best part is no part).

   Grade: Efficient, minor

```cwf-review
state: findings
findings: 4
summary: Four minor divergences: cwf-privacy-accept can prompt without showing the finding when STDOUT is not a terminal, security-review.md calls an earlier section the next one, the uncommitted-message place pattern is repeated six times, and baseline has an unused variable.
```