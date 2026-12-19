<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: security   Phase: design   Task: 326
     Window start: b519f387297fa55ad23723ca1eb6e5b0d7ff609f   Run key: b519f387297f-1797440763
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- security-1: applied — important; D1: closure dies on ctx without end (tested), and only verify_squash builds such a context; D3 also makes "ancestor of origin" strict, with origin allowed only as the root commit (Correct)

I found one security finding in the design plan for task 326, round 3: one new way the start can be supplied by a caller that the design should close off. The previous round's finding has been applied, and no FR4 threat category is left open.

**What I checked.** I read the current `./implementation-guide/326-bugfix-anchor-seal-chain-at-previous-closure/c-design-plan.md` against `b-requirements-plan.md` (FR5a, FR6, FR12, NFR4, NFR5) and against `closure` in `./.cwf/lib/CWF/Seal.pm` (line 368). The round-3 changeset has one file in scope, the plan itself, so there is no code to check against the FR4(a–e) categories.

**Previous round's finding (security-1).** It is applied in the current text:
- D3 now takes the recorded start from passing seals only. A failing oldest seal counts as no record, so the start is derived and `verify_squash` runs.
- A subtask's recorded start must now be `start_of(parent)` or a passing seal on the parent's walk.
- The trade-off is stated: raising the signing level mid-task re-derives the start, and the task refuses if the evidence has gone.

**New text that is sound:**
- **D2 step 5** reads the predecessor branch's seals over `S^..<tip>` and applies rules 1 and 2 with passing seals only. Step 6 judges the chain at the configured signing level, so a forged local branch needs a signature that passes at that level.
- **D3 rule 2.** A `start` seal can only widen a top-level task's range. A subtask's confirmation can narrow its range, but the parent's next seal still reviews that work.
- **Refusals.** `Refusal` is blessed and a plain git failure is never accepted as one. D5 accepts a confirmation only for the start-waiver route, not for the format refusal in D9.
- **D9.** `seals_judge` is read once per process, and every path that can close a phase goes through `closure`.
- **D8.** The fixtures are built with `commit-tree`/`update-ref`, so nothing is staged from the working tree.

**A note for the implementation plan (d-), not a finding.** D3 rule 2 and D5 say a confirmed start must be an "ancestor of origin", and allow `origin` itself only for the root-commit case. `git merge-base --is-ancestor` counts a commit as its own ancestor. If d- uses it unchanged, a confirmation could name `origin` for any task with no squash candidate. That would leave the task's first commit outside every range, and the printed `origin..HEAD` would not show it. d- should state the strict test and the single root exception.

## Findings

1. **`closure(ctx => …)` lets a caller supply the start, which skips the start derivation and the check on whether seals judge the task**
   Location: D1, last bullet ("`closure` accepts `ctx => $ctx` with `end => $sha` and then skips `seals_judge` and `detect_format`"), and D2 step 6.
   - With this option, `closure` takes the start from a context the caller built. That skips `start_of`, `verify_squash` and `seals_judge`.
   - `verify_squash` is safe because it passes `S^` only after step 5 has checked it. But the plan doesn't say what happens when `ctx` is passed **without** `end`.
   - At HEAD, that call would run the phase-closure and squash gates from any start the caller chose. `start_of` exists to prevent exactly that (FR1, FR7).
   - The risk is reuse (FR4(e)): one later caller that builds a context "for speed" brings back a start that can be moved.
   - **Fix:** state in D1 that `closure` dies when `ctx` is given without `end`, and that `ctx` comes only from `task_context_at`. Add a test that calls `closure` with `ctx` and no `end` and expects it to die.
   Grade: Correct, important

```cwf-review
state: findings
findings: 1
security: 1
summary: the closure gate's new caller-supplied context option takes the chain start from the caller and skips start derivation; the design should refuse it except at a named past commit, so no later caller can judge HEAD from a start it chose
```