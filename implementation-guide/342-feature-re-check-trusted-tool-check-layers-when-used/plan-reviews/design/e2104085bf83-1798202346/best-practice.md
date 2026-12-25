<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: design   Task: 342
     Window start: e2104085bf83c40bfb8e7067d189ac0b00d46d9c   Run key: e2104085bf83-1798202346
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; the function sends the length before the bytes, and end of file before a whole answer is `no-answer`, at once (Correct)

Best-practice review of `./implementation-guide/342-feature-re-check-trusted-tool-check-layers-when-used/c-design-plan.md` (design, third round).

**Sources used**
- Read whole:
  - `~/analysis/software-design-best-practice/best-practice-analysis/`: `interfaces.md`, `validation.md`, `decisions.md`
  - `~/analysis/perl-best-practices/best-practice-analysis/error-handling.md`
- Searched by keyword only: the rest of the perl set (process handling; it has no guidance on it) and the claude-code best-practice set.
- Not opened, as I judged them not to bear on this design: golang, postgres, product-development, requirements, agentic-saas, the claude-code explainers, and the other software-design files.
- No source I tried to open was unreadable.

I checked the plan against the requirements plan, the current hook, `ToolCheck.pm`, `BashRules.pm`, the load and verdict half of `AgentScope.pm`, and `capture_cmd` / `run_quiet` in `CWF::IO`. I ran nothing, so the plan's timings are taken as stated. I did not open the three source-history files, and no finding rests on them.

**Last round's two findings are resolved in the current text**
- D4 now gives the child its own process group, a separate answer pipe, and reading while it waits. AC8 has the matching cases: a long `sleep` run as a program, and a very large guidance text.
- A child that cannot be started counts as `matcher-raised`, and an always-on plugin is then judged in the hook's own process.

**Conforms**
- The child answers with a value, not a call into live state ("Pass Values Across Internal Boundaries", `interfaces.md`).
- Leaving to d- whether `call_in_child` and `capture_cmd` share code is sound. The choice is hidden inside one module and can be reversed ("Settle Open Design Issues Before Coding Them", `decisions.md`).
- `--check` loads rules in its own process, but a checked-in pattern cannot hang it there. `BashRules::load` compiles no pattern, and `AgentScope::load` compiles only trusted ones.

One gap remains, in the text added this round.

## Findings

1. **The child-process contract does not say how the reader knows an answer is complete, and "never at end of file" conflicts with the `no-answer` result**

   D4 says the hook "stops at the end of the answer or when time is up, never at end of file". Two things do not fit:
   - `call_in_child($code, $seconds)` returns whatever bytes `$code` returns, and `CWF::IO` "knows nothing of layers or plugins". The only end marker, "one line of JSON", is stated as the plugin answer's format, not as part of this function's contract. As written, the function cannot recognise the end of an answer.
   - A child that dies early closes the pipe. Read literally, the hook must not stop there, so it waits out the share, or spins on empty reads, and reports `timeout`. D4 also says that a child ending without a whole answer counts as `matcher-raised`, which is the `no-answer` result. The hook can only learn that promptly from end of file.

   The outcome is still a denial for a fail-closed plugin. The cost is up to a whole share of delay, and the wrong kind in the reason the user reads.

   Sources: `interfaces.md`, "Comment an Interface With What It Does, and an Implementation With Why" (state what a caller relies on); `validation.md`, "Trace the Highest-Priority Scenarios Through the Design Before Building It".

   What to do:
   - Put the framing in the `call_in_child` contract. For example, the function itself sends the length before the bytes, or `$code` must return exactly one line.
   - Replace "never at end of file" with: it does not wait for end of file once the answer is whole, and end of file before that is `no-answer`.
   - Add a test in e-: a child that exits without answering gives `no-answer` well before its share is up.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the new run-code-in-a-child function never says how the reader recognises a complete answer, and its rule never to stop at end of file would make a child that dies early look like a timeout instead of a failed answer, wasting that check's whole time share
```