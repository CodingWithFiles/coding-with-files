<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Plan type: design   Task: 283
     Plan revision: 4d6675d66d88a15930d1bc02640f5d4d6f8c02a7   Run key: 4d6675d66d88-1790321415
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 in-place rewrite leaves a valid-looking partial file: applied — temp file, checked prints and close, rename, lock on a separate file (D4).
- 2 mixed refusal styles: applied — create_allowed croaks like end_guard; check() keeps returning a verdict as data.

I reviewed the Task 283 design plan against the best-practice sources and found two things to fix.

**Inputs.** I could read every source listed in the bp context file.
- I enumerated all five directories. Three sources bear on this design: `/home/matt/analysis/golang-best-practice/best-practice-analysis/pre-commit-hooks.md`, plus `io.md` and `error-handling.md` under `/home/matt/analysis/perl-best-practices/best-practice-analysis/`. I also checked `modules.md` and `testing-debugging.md` there.
- Postgres does not apply.
- The claude-code sources cover Claude Code hooks, not git hooks. A search of them for git-hook, `core.hooksPath`, flock and state-file topics found nothing.
- The earlier report I was given names the best-practice lens and reviewed the requirements plan. It raised three findings. Two are carried into this design:
  - D2's out-of-step check means a skipped hook gets detected.
  - D11 step 2 stops with a warning when husky or `pre-commit` owns the hooks directory.
  - The third was about test obligations, which belong to phase e and were not re-checked here.
- I did not need the source-history artefact.

**Finding 1: D4 rewrites the stack file in place, and a failure part-way leaves a partial file that can read as valid.** Source: `io.md` §129 (check every open, close and print) and §130 (a write is only durable once `close` succeeds; closing promptly narrows the window in which another process sees a partial file).
- *What the plan does:* D4 truncates `.cwf/task-stack` and rewrites it in place while holding the lock. That keeps today's pattern in `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/task-stack:71-74`, where `truncate`, `print` and `close` are all unchecked.
- *Why it matters here:* if the process is killed or the disk fills after the truncate, the next reader sees one of two things.
  - A zero-length file reads as `empty`, and `empty` is a legal state. `create_allowed` then permits a new top-level task.
  - A file cut after its first few lines is an exact ancestor chain, so D2's compare passes. Only the out-of-step warning notices it, and that does not refuse.

  So the new rule does not detect this corruption. It also works against NFR5's "rerun completes", because the rerun cannot tell that anything was lost.
- *What to do:* in D4, specify either:
  - write a temp file in `.cwf/`, then `rename` it over the stack while holding a lock on a separate lock file (a lock on the stack file itself would not survive the rename, because the rename replaces the file's inode); or
  - keep the in-place rewrite, but check `truncate`, every `print` and `close`, and state what a reader does with a partial file.

**Finding 2: the new module signals refusal in two different ways.** Source: `error-handling.md` §171 and §175 (throw on failure, including recoverable failure, and let the caller decide how to recover). The §171 "when not" exception covers ordinary outcomes such as not-found; it does not cover a refused operation.
- *What the plan does:* `create_allowed` returns `(0, $message)` to refuse, while `end_guard` dies with a message (Interface Design, D5, D6). Both are refusals of the operation the caller asked for, and both belong to the same module.
- *What to do:* make `create_allowed` throw with `Carp::croak`, like `end_guard`. The caller in `template-copier-v2.1` already only exits on refusal, so nothing changes for it. If you keep the return-value form, D6 should say why this refusal differs from `end_guard`'s. `check()` returning a verdict is fine as it is: a verdict is data, not a failure.

**Consistent with the sources:**
- Hooks are kept under a tracked `.githooks/` with `core.hooksPath` pointing at it, and the parts run in name order (`pre-commit-hooks.md` § "Version the hook").
- There is one owner per hook slot, with detection of hook managers (§ "Coexistence checklist").
- The hook is not the only safeguard: out-of-step is detected even when the hook did not run (§ "Keep the Hook Honest").
- The stack logic has moved into one module (PBP 220, and `command-line.md` §191).
- The plan uses core modules only (PBP 227).

```cwf-review
state: findings
summary: the stack file is still rewritten in place, so a crash mid-write leaves an empty or cut-short file that the new check accepts as valid; the new module refuses a task create by returning a flag but refuses the pop on task end by throwing
```