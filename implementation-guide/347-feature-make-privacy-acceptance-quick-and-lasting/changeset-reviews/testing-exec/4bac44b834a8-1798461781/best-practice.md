<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 347
     Window start: 4bac44b834a8a5680a521c57b9d62efc9e9c7729   Run key: 4bac44b834a8-1798461781
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; the case moves into the subtest that already skips where there is no `script` (Correct)
- best-practice-2: applied — minor; the remedy is tied to a ledger that is not trusted, and an unreadable one points to `cwf-privacy-accept`, which names the fault. Text only; passing the cause up was weighed, and costs code for a rare refusal (Correct)
- best-practice-3: applied — minor; the caller list goes, and the stricter reader is named (Simple)

# Best-practice review: Task 347, testing-exec

This is the first round for this lens, so there is no prior report. I reviewed `<scratch>/task-347/security-review-changeset-testing-exec.out` and the current text of the files it touches.

## Sources consulted

I enumerated all nine source directories; every one was reachable. I read in full only the documents that bear on this diff (Perl code, comments, messages and tests, plus one agent-read doc):

- **perl**: testing-debugging, error-handling, documentation, naming-conventions, subroutines, regular-expressions
- **software-design**: validation, simplicity, interfaces
- **agentic-saas**: testing-conventions, documentation-conventions, pitfalls
- **claude-code**: prompt-engineering-implementation, hooks-implementation, security-design, and the skill-smells explainer
- **requirements**: precision
- **product-development**: ai-assisted-development

I did not open the golang and postgres files, because the diff has no Go or SQL. I judged the unopened files in the other directories by title only.

I had no Bash, so nothing here comes from running a test. Each finding rests on reading the code.

## Checked and consistent

- **`bad_reason` in `cwf-privacy-accept`**: dropping the separate tab test is safe. `record_free_text_ok` refuses `$LINE_BREAKING`, which contains `\p{Cc}`, and that includes tab. This removes a redundant check, as simplicity.md asks.
- **`_id_and_glob` renamed to `_id_and_scope`**: the rename is complete. No "glob" is left in `Privacy.pm`, `cwf-privacy-accept` or `cwf-history-scrub`. The new name is right now that a scope can be a message.
- **Error-path tests**: both new tests assert a refusal and its message, not only an exit code (Perl guideline 232).
- **`_unheld_accepts` called directly in a test**: other tests here also call `CWF::Seal` private subs, so I do not raise it.
- **`security-review.md`**: the added limit of 500 bytes, with no triple backtick or `<!--`, matches what `OwnerTap.pm` enforces. It tells the agent the rule before a refusal does.

## Findings

1. **The new terminal test runs without the guard its helper needs**

   In `./t/privacy-commit.t` lines 397-399, subtest TC-2.2 now calls `typed(...)`, which runs util-linux `script -c ... -qe`. The other subtest that uses `typed`, at line 555, first skips when `$HAVE_TTY` is false. `t/cwf-release-check.t` line 269 also skips on its own `$HAVE_TTY`.

   TC-2.2 has no such guard. It could not use the existing one as placed: `$HAVE_TTY` is assigned at line 449, after TC-2.2 has run, so it is still undefined there. On a host without util-linux `script(1)`, such as macOS, the message assertion fails instead of being reported as skipped. That looks like a product fault when it is a missing precondition.

   Source: `~/analysis/agentic-saas-platform-go-postgres-bulma-llm-best-practice/best-practice-analysis/testing-conventions.md`, "Report Database Tests That Did Not Run as Skipped, Never as `ok`". It is written for databases; the part that carries over is to name the missing precondition in a skip.

   Smallest fix: move the three lines into the guarded subtest at line 555.

   Grade: Correct, minor

2. **The squash refusal gives a remedy that does not fix one of the causes it names**

   In `./.cwf/lib/CWF/Seal.pm` lines 683-686, the message now asks whether the ledger is "not trusted or not readable here", and gives one remedy for both: enable the sandbox and run `cwf-claude-settings-merge`. That fixes only the untrusted case. `acceptance_ledger_read` reports a ledger as broken for other reasons, such as a malformed line, wrong file or directory permissions, or a ledger made for another repository. The settings merge repairs none of those.

   The exact cause is known and then dropped. `_only_accepts` line 825 takes only the first return value of `acceptance_vouch`, discarding `$why`, and does not look at `untrusted`. The j closure path does better: `_unheld_accepts` line 848 dies with the reason.

   Sources: `~/analysis/software-design-best-practice/best-practice-analysis/simplicity.md`, "Make Data Flow and Dependencies Explicit" (a reader should see why a failure happened), and `~/analysis/perl-best-practices/best-practice-analysis/error-handling.md`, guidelines 177-178.

   Smallest fix: attach the remedy to "not trusted" only. For "not readable", point to `cwf-privacy-accept`, whose `ready()` prints the ledger's exact fault. Passing the reason up from `_only_accepts` would be more exact, but costs more code.

   Grade: Correct, minor

3. **The edited comment extends a hand-kept caller list, and claims more than the code does**

   In `./.cwf/lib/CWF/Privacy.pm` lines 1316-1318, the comment on `acceptance_lines` lists its callers. This change exists because that list had gone stale, and it fixes it by adding two more names, which can go stale the same way.

   The new wording also says the review checks in `CWF::Seal` read the record through this "one reader". That holds for `_unheld_accepts`. It does not hold for `_added_accepts` (`Seal.pm` lines 806-809), which splits the text itself and applies `$ACCEPTANCE_LINE_RE` directly, with stricter rules: it refuses the blank and comment lines that `acceptance_lines` skips.

   Sources: `~/analysis/perl-best-practices/best-practice-analysis/documentation.md`, guideline 96 (comments drift, and a stale one is worse than none), and `~/analysis/agentic-saas-platform-go-postgres-bulma-llm-best-practice/best-practice-analysis/documentation-conventions.md`, "Re-Audit Authoritative Documents on Triggers and on a Schedule" (never state a rule broader than the code).

   Smallest fix: drop the caller list, and say that `CWF::Seal::_added_accepts` is deliberately stricter. This loses only a list that a search reproduces.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 3
summary: A new terminal test lacks the skip guard for hosts without util-linux script(1); the squash refusal offers a sandbox fix for an unreadable ledger, which it cannot repair; a comment's caller list overstates that one parser reads the acceptance record. All minor.
```