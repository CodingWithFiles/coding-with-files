<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 320
     Window start: 059e8fe9cb8712db71bd48b02f7cf4ec1bf153b3   Run key: 059e8fe9cb87-1796808545
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- best-practice-1: applied — minor; the restructure for improvements-1 shortens the line anyway (Simple)

## Best-practice review: implementation-exec, Task 320

**What I reviewed.** The changeset is a Perl helper change in `.cwf/scripts/command-helpers/cwf-record-finding-resolution`, which adds a warning when a finding's judged weight is missing. It also touches two test files, `t/limit-decision-agreement.t` (new subtest) and `t/cwf-record-finding-resolution.t` (stderr expectation), and the rule text in `.cwf/docs/skills/plan-review.md` and `.cwf/docs/glossary.md`. I read the full helper, not just the diff, plus `author_response_line` in `.cwf/lib/CWF/ReportPreserve.pm`.

**Sources.** I listed every directory in the context file; all were readable. These were relevant and I read them:
- `~/analysis/perl-best-practices/best-practice-analysis/`: regular-expressions.md, error-handling.md, testing-debugging.md, variables.md, code-layout.md, and the ternary-layout part of control-structures.md
- `~/analysis/software-design-best-practice/best-practice-analysis/simplicity.md`
- `~/analysis/claude-code-best-practice/explainers/skill-smells.md`

I left the golang, postgres, agentic-saas, requirements and product-development sets unread. They were readable, but nothing in this changeset is Go, SQL, web or a requirements artefact.

**What conforms:**
- **Regex:** `/\A(?:important|minor)\b/a` follows the source: `\A` anchor, a non-capturing group, and `/a` for an ASCII word check (regular-expressions #149, #160, `/a`). The test regexes use `\A…\z` (#150).
- **Variable scope:** `my $weight_why` is declared at the smallest scope that covers its uses, the resolution block and the `warn` after it (variables #51).
- **The warning:** it goes to stderr, says what is wrong and how to fix it, and is listed in the POD (error-handling #177–178). It is a warning on a non-fatal condition, not a return-code flag.
- **Testing:** tests came first and failed before the change (f- records 8 failures). The cases cover the paths where an existing refusal still fires and no warning prints (cases 7 and 12). The test uses an edge case where "minority" only starts with "minor" (testing-debugging #229, #232, #233).
- **Ternary:** the nested ternary is laid out as a table (control-structures #79).
- **Rule text:** the plan-review rewrite has numbered steps, worked example lines, a decision list of allowed resolutions, and an explicit route to the owner. These are the remedies skill-smells.md gives for the Stepless Workflow, Missing Example, Missing Decision Tree and Never Asks Human smells.

One more thing I saw, which is not a best-practice divergence: for `declined`, the new block reads the report and parses the response line again, though the `declined` block just above already has it. That is for the improvements lens.

## Findings

1. **The new ternary line is about 127 characters, beyond the file's own line-length limit**
   In `.cwf/scripts/command-helpers/cwf-record-finding-resolution`, line 258 (`: $line->{reason} !~ /\A(?:important|minor)\b/a ? 'the reason does not start with important or minor'`) is the longest code line in the file. The file otherwise keeps code to about 100 columns; the only other code line over 100 is line 104, at about 104. code-layout.md #9 says to keep a limit, choosing 80, 100 or 120 per project; this line is past even 120. #17 gives the fix: move the long message into a named variable, or wrap the string, so the table layout still fits.
   Source: `~/analysis/perl-best-practices/best-practice-analysis/code-layout.md` (#9, #17).
   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the new missing-weight ternary in the finding-flag helper has one line of about 127 characters, past the roughly 100-column limit the rest of that script keeps; the regex, test-first order, stderr warning and docs match the Perl and skill-writing sources
```