<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: testing-exec   Task: 338
     Window start: fd2359008dc4646ab1582c351e65873015c8fe21   Run key: fd2359008dc4-1798097844
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; the refusal uses the same rule as control, so g- gets the right advice too (Correct)
- best-practice-2: applied — minor; the same defect and fix as security-1 (Correct)

# Best-practice review: task 338, testing-exec, first round

## What I checked

I read the whole changeset, then the changed code in its surroundings:
- `_closure` and `_round_problem` in `./.cwf/lib/CWF/Seal.pm`
- `limit_decision`, `_below_limit`, `finding_resolution_refusal`, `_declined_round_route` and `owner_question` in `./.cwf/lib/CWF/TaskState.pm`
- the related tests

All nine listed source directories could be listed. I chose files by subject:
- **Read in full, Perl:** control-structures, error-handling, testing-debugging, values-expressions, documentation, code-layout and references.
- **Read in full, other sources:** software-design simplicity and interfaces; claude-code skill-smells and prompt-engineering-implementation; requirements precision; product-development ai-assisted-development; agentic-saas llm-agent, documentation and testing conventions.
- **Listed but not opened:** the Go and Postgres sources, because the change has no Go or SQL, and the remaining files of the other directories, judged off-topic by name.

I ran no tests. I had no command to run them with, and neither finding depends on a run: both come from reading the code and existing test assertions.

## What is consistent with the sources

- The condition is pulled out into a named `$fix`, and the message is chosen with an aligned ternary (`code-layout.md` 17 and 20, `control-structures.md` 79).
- The refusal now names a remedy the reader can use (`error-handling.md` 177).
- The new assertion runs through a real `git commit` and checks the route text, not only that the commit was refused (`testing-debugging.md` 232; `testing-conventions.md`, "Test at the Seam Where the Defect Lives").
- `security-review.md` now points to the one statement of what an unreadable count costs, and no longer keeps a second copy (`documentation-conventions.md`, "Give Every Concept One Canonical Home").

## Findings

1. **The corrected advice does not reach `g-`, which still gets the wrong remedy**

   Where: `.cwf/lib/CWF/Seal.pm` line 986, the `$fix` condition.

   `$fix` needs `defined $d->{why}` as well as route `fix`. Below the limit, `limit_decision` works out a reason only for `b-`, `c-`, `d-` and `f-`. For `g-` it returns a bare `not-at-limit`.

   A `g-` round whose findings are all flagged `applied` therefore gets route `fix` with no reason. The refusal still says "record a flag for each finding", although every finding has one. This is the defect the change set out to fix.

   The case is reachable:
   - `t/retrospective-round.t` line 374 asserts "route fix" below the limit, and `limit_rounds(0, 'g')` runs it for `g-`.
   - The "g-" row in `t/limit-decision-agreement.t` asserts that no reason is given there.

   `control` handles the same state correctly. `owner_question` gives the fix-round text for route `fix` whether or not there is a reason, and asks for a flag only when `labels` is set. The two outputs therefore disagree at `g-`.

   Suggested fix: use the same rule as `owner_question`, which is route `fix` and no `$d->{labels}`. Then assert the route text for `g-`, for example beside the existing check at line 374.

   Sources: `~/analysis/perl-best-practices/best-practice-analysis/error-handling.md` (177, 178); `~/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md` (233).

   Grade: Correct, minor

2. **The new comment says an unreadable count "never closes a phase", but one can**

   Where: `.cwf/lib/CWF/SecurityReview.pm` lines 80-81. The reworded sentence in `.cwf/docs/skills/cwf-agent-shared-rules.md` lines 198-201 has the same gap.

   A phase closes below the limit with an unreadable count when every `findings` lens has a flag and every flag is `backlog` with its entry in `BACKLOG.md`:
   - `cwf-record-finding-resolution` refuses only `declined` on such a lens. `t/limit-decision-agreement.t` lines 258-262 assert that `backlog` is recorded.
   - `_below_limit` returns `not-at-limit` before it looks at the count, because nothing is `applied` or `raised`.
   - `finding_resolution_refusal` then judges per lens and returns the empty list. The count is only considered when a flag is `declined`.
   - `_round_problem` does not check the count, so the seal still passes.

   That behaviour is older than this change. The unqualified "never" is new, and a maintainer could rely on it as a guarantee.

   Suggested fix: say what the code does. For example, an unreadable count never gives an agent close, but a round whose flags are all `backlog` still closes. If that close is not wanted, it is a separate behaviour change to put to the owner, not something to settle in a comment.

   Sources: `~/analysis/perl-best-practices/best-practice-analysis/documentation.md` (96, "A comment can lie; code can't"); `~/analysis/agentic-saas-platform-go-postgres-bulma-llm-best-practice/best-practice-analysis/documentation-conventions.md` ("Re-Audit Authoritative Documents": check "always" and "never" statements first, and never state a rule more broadly than the code).

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the closing refusal still tells a testing phase to flag findings that are already flagged when fixes are owed, and a new comment says an unreadable finding count never closes a phase although a round with every flag sent to the backlog does close
```