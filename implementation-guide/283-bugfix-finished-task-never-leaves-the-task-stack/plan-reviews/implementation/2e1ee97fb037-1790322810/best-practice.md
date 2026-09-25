<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Plan type: implementation   Task: 283
     Plan revision: 2e1ee97fb0373e6a1a28736dc1332c8178c57998   Run key: 2e1ee97fb037-1790322810
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 stdin piping ignores write failures / SIGPIPE: applied — SIGPIPE ignored, writes and close checked, EPIPE non-fatal, test with a non-reading part before one that must still run (D10, Step 2).

I reviewed the Task 283 implementation plan against the best-practice sources and found one thing to fix.

**Inputs**
- I read every listed source.
- The ones that bear on this plan are `/home/matt/analysis/perl-best-practices/best-practice-analysis/io.md`, `testing-debugging.md` and `error-handling.md` in the same directory, and `/home/matt/analysis/golang-best-practice/best-practice-analysis/pre-commit-hooks.md`.
- The postgres and claude-code sources do not apply: this plan has no database work and no Claude Code hooks.
- The earlier report I was given names the best-practice lens and reviewed the design plan. This plan applies both of its findings:
  - The stack file is now written to a temp file and renamed into place, a symlinked stack is refused, and the lock is held on a separate `.cwf/task-stack.lock` (Step 3).
  - `push_task` and `create_allowed` now throw on refusal (Code Changes, Step 4).
- I did not need the three source-history files. None of the 32 cited paths that were not supplied matters for this lens.

**Finding 1: the dispatcher's stdin forwarding copies a pattern that ignores write failures, and a part that does not read stdin can kill the dispatcher.**
- **Source:** `io.md` §129 says never to print or close without checking the result. §130 says a write's failure is only reported at `close`.
- **What the plan does:** Step 2 says stdin is "slurped once and piped per child via fork/exec", following `classify_message`'s pattern. That pattern, at `/home/matt/repo/coding-with-files/.cwf/lib/CWF/SecurityReview.pm:81-82`, calls `print { $parent_out } $msg; close $parent_out;` without checking either.
  - That is safe for `classify_message`, which has one child that always reads.
  - The dispatcher runs many parts, and any of them may exit without reading stdin. The next write then gets SIGPIPE, and Perl's default for SIGPIPE ends the process.
  - The dispatcher would stop silently: the remaining parts would not run and no `[CWF] ERROR:` line would be printed. That breaks D10's "every part runs, each failure named" contract.
  - `post-checkout` receives no stdin, so 283.1's own hook never hits this. Any later hook that git feeds on stdin (`pre-push`, `post-rewrite`, `reference-transaction`) would, and the dispatcher is built to serve any hook on git's list.
- **What to do:**
  - In Step 2, set SIGPIPE to be ignored around the write, and check the `print` and the `close`.
  - Treat EPIPE as "the part did not want its input", not as a failure; the part's exit status alone decides pass or fail. Git treats a hook that ignores its stdin the same way.
  - Add a matching FR8 test case (Step 2's first bullet): a part that exits without reading, placed before a part that must still run, fed stdin larger than the pipe buffer.

**Consistent with the sources**
- Tests are written first and shown failing before each step's fix, and failure paths are tested: refused create, not-top refusal, interrupted rerun, corrupt stack (`testing-debugging.md` 229, 232, 234).
- Refusals throw and verdicts are returned as data (`error-handling.md`, as settled at design).
- Hooks live in the tracked `.githooks/` and are enabled through `core.hooksPath`. Opt-in is a single installer step, existing hooks are kept as a `50-repo-default` part, and hook managers such as `.husky/` are tested for (`pre-commit-hooks.md` § "Version the hook", § "Coexistence checklist", § "Keep the Hook Honest").
- The hook is not the only safeguard: the out-of-step check (`out_of_step`, Step 3) catches a skipped hook, and the hook takes the lock without blocking (`pre-commit-hooks.md` § "Keep the Hook Honest", "fast, not exhaustive").
- Child processes exit with `POSIX::_exit`, as project practice requires.

```cwf-review
state: findings
summary: the hook dispatcher copies a stdin-piping pattern that never checks its writes, so a hook part that exits without reading its input kills the dispatcher with SIGPIPE and the remaining parts silently never run
```