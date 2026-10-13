<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Plan type: implementation   Task: 302.5
     Plan revision: d850aeaf621b419490fed5e1b3411a78925b6399   Run key: d850aeaf621b-1791790902
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — option 2: the plan records the doc command as an accepted duplication of `sweep_refs`, and why a gate-off subcommand is not built.

Best-practice review of `/home/matt/repo/coding-with-files/implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.5-chore-review-coverage-audit-terms-and-sweep/d-implementation-plan.md` (implementation). I found one finding, and it is advisory.

**Sources checked**
- All five listed directories were readable.
- Perl: I read `/home/matt/analysis/perl-best-practices/best-practice-analysis/error-handling.md` in full. For `testing-debugging.md`, `regular-expressions.md`, `subroutines.md` and `builtin-functions.md` I read only the section headings.
- Claude Code: I read `/home/matt/analysis/claude-code-best-practice/explainers/skill-smells.md` in full. It applies because the plan edits two skill docs.
- Go and Postgres: I listed both directories but did not read them. The plan contains no Go code and no database work, so they do not apply.

**Where the plan matches the sources**
- **`croak` when the caller is at fault** (error-handling.md §176). The plan croaks in `cwf_ref_patterns` on a task number that `validate` refuses, and keeps `undef` returns for ordinary "not found" cases (§171, "When not").
- **Catching errors.** error-handling.md prefers native `try`/`catch` or `Try::Tiny`. The project allows core modules only and must run on macOS system Perl, so neither is available. The plan uses `my $ok = eval { …; 1 }` and decides on `$ok`, never on `$@`. That avoids both problems the source names: `$@` being overwritten, and a false-looking error passing as success.
- **Literal prefix check, not a regex.** `ref_in_task` uses `index($ref, $prefix) == 0`, which follows regular-expressions.md § "Fixed strings (170)". The plan gives the reason: task numbers contain dots, and an unescaped dot in a regex matches any character.
- **Tests first, including unlikely cases** (testing-debugging.md §229, §233). The plan writes tests before code and covers the odd cases: a symlinked `j-` file, a symbolic ref, a listing that fails, an `update-ref` that fails, a linked worktree, and status text containing control characters.
- **Failures are reported, not dropped.** A phase whose audit fails prints a fixed token, never the error text, and the walk carries on. The fixed token keeps the output's wording stable (§177–178).

**Finding 1 (advisory): the manual secret-removal command stays as shell in a doc, while the same logic gets written in Perl.**
- **What the plan does.** It rewrites the manual command in `.cwf/docs/skills/security-review.md` § "What this exposes" (about line 377). The new command has to carry four protections: both `cwf_ref_patterns` patterns, `--no-deref`, `-c core.hooksPath=/dev/null`, and an expected old value for each ref. Step 4's `sweep_refs` / `ref_in_task` will build exactly those protections, and test them, in `checkpoints-branch-manager`.
- **Which practice it conflicts with.** `/home/matt/analysis/claude-code-best-practice/explainers/skill-smells.md` names two smells this fits:
  - "Missing Utility Script": a skill describes a task that a script would handle more reliably.
  - "Series of Commands": a skill prescribes exact commands to run in order.
- **Why it matters here.** The plan itself notes that today's command follows a symbolic ref to its target. That is exactly the drift that untested shell in a doc allows. The rewritten command will have a second copy of the safety rules with no test behind it.
- **What to do.** Choose one, and record the choice in `d-`:
  1. Let the doc call the helper's own deletion path without the `j-` gate, for example a `checkpoints-branch-manager` subcommand that runs `sweep_refs` with the gate off. The doc then names that command and the `gc`/reflog steps only.
  2. If adding a subcommand costs more than it saves (it is a new part), keep the doc command, but state in the plan that it duplicates `sweep_refs` and why that is accepted.

Option 2 is reasonable, given that this is a rare emergency path.

```cwf-review
state: findings
summary: the manual command for removing a captured secret is rewritten as a four-protection shell recipe in a skill doc, though the same protections are being built and tested in the sweep helper; expose that helper path instead, or record why a second untested copy is accepted
```