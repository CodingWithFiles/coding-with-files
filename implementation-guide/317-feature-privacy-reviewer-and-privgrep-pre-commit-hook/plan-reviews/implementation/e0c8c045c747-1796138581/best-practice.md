<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation   Task: 317
     Window start: e0c8c045c747b6c48df6fa53a90bb72f6921001e   Run key: e0c8c045c747-1796138581
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — superseded by improvements-1: paths_differing_from_head is left unchanged, so no fourth argument and no rename (Simple)

Best-practice review of the d- implementation plan for Task 317, round 3 (the round limit).

Plan reviewed: ./implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/d-implementation-plan.md

**Sources.** I enumerated the Perl and claude-code best-practice directories. I read:
- Perl: `subroutines.md` §116, plus targeted searches of `builtin-functions.md`, `command-line.md`, `io.md` and `error-handling.md` for timeout, process-kill and in-place-write guidance.
- claude-code: `security-design.md` § "Deny Rules Protect What Allow Rules Cannot Enumerate", and searches of `hooks-implementation.md` and `hooks-design.md`.

Go, Postgres and agentic-SaaS do not apply: the plan uses none of them. Requirements, product-development and software-design were applied in earlier phases. Every source I opened read without error.

**Changeset.** It holds only d-implementation-plan.md and contains no code, so there was nothing to check against a changeset rubric. One cited source file supplied; nothing else was needed.

**Earlier findings.**
- Round 1's best-practice-1 (one form for the commit check) is still applied. The "After" sample runs the `cwf-privacy-check` helper, and Part 2 step 5 holds the core refusals.
- Round 1's best-practice-2 (tests for the libraries) is still applied. Part 1's `t/privacy.t` list now has a negative case for every refusal path, including the new rule-file and late-`require` cases.
- The design-phase worktree finding is moot now that the local layer is dropped (owner decision).

**Consistent with the sources:**
- The new trust-file rule in `BashRules` documents its own limits: it fails open, it matches strings, and its script lives in the repo. It is recorded as an owner-accepted risk. This fits security-design.md's advice to deny writes to the paths future sessions load, and not to overclaim a control.
- The plan routes timeout and spawn through the existing `capture_cmd` as a named option, and in-place writes through the existing `write_bytes`. This reuses existing code instead of adding a second hand-rolled routine.

## Findings

1. **`paths_differing_from_head` gains a fourth positional parameter, and its name stops being true**
   - **What the plan does:** Files to Modify (`Common.pm:359`) adds a ref argument (HEAD, or the checkpoints branch) to `paths_differing_from_head($root, $git_prefix, $paths)`. That makes four positional parameters, with the ref optional for its two existing callers (`PhaseSetHistory.pm:506`, `migrate-v2.1-to-v2.2:678`). The function will then compare against a ref that is not HEAD, which its name says it never does.
   - **Why it conflicts:** perl `subroutines.md` §116 says that past three parameters, especially optional ones, the sub should take named arguments, so callers do not depend on argument order and the call site documents itself.
   - **Fix:** take the ref as a named option, e.g. a trailing `{ ref => ... }` defaulting to `HEAD` so the two existing callers do not change. Either rename the function (e.g. `paths_differing_from_ref`) or state in the plan that the name is kept for its callers.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: earlier best-practice findings stay applied; the path-comparison helper gains an optional fourth positional ref argument where Perl practice calls for a named option, and its HEAD-only name becomes inaccurate
```