---
name: cwf-testing-exec
description: Guide user through testing execution phase
effort: low
user-invocable: true
allowed-tools:
  - Read
  - Write
  - Edit
  - Bash
  - Agent
---

## Scope & Boundaries

**This step**: Now you run tests. Execute test cases from e-testing-plan.md and document results in g-testing-exec.md.
**Not this step**: Planning tests (that's e-testing-plan), fixing bugs (that's f-implementation-exec), or deployment.
**If blocked or finished**: Call `.cwf/scripts/command-helpers/workflow-manager control --current-step=g-testing-exec --task-path=<path>` to determine next action.

## Context

**Task arguments**: {arguments}
**Current task/workflow**: Run `.cwf/scripts/command-helpers/task-context-inference` using the Bash tool.

**First**: Run `.cwf/scripts/command-helpers/context-manager location` using the Bash tool to confirm git root.

## Workflow

**Pre-Step**: Subtask gate. Run `.cwf/scripts/command-helpers/workflow-manager gate --task-path=<task-path> --phase=g`. Non-zero exit: STOP and report its message verbatim.

**Steps 1-4 (Preamble)**: Read `.cwf/docs/skills/workflow-preamble.md` and follow Steps 1-4 (argument parsing, task resolution, parent context, LLM decision).

**Step 5**: Read `e-testing-plan.md` for test strategy, test cases, and success criteria.

**Re-execution check**: If `g-testing-exec.md` already has results from a prior run, read `.cwf/docs/skills/re-execution.md` before proceeding.

**Step 6 (Execute)**:
- Open g-testing-exec.md and update as you work
- **Focus on**: Executing planned tests, recording results, documenting failures
- **Avoid**: Changing the test plan (update e-testing-plan.md if needed)
- Status: "Testing" when starting, "Finished" when all pass, "Blocked" if environment issues

**Step 7**: Execute test cases systematically. Record PASS/FAIL, document failure details with reproduction steps, measure coverage.

**Step 8 (Changeset Reviews — security + best-practice, run in PARALLEL)**:

Two independent reviewers assess the exec changeset: the **security** reviewer (always) and the **best-practice** reviewer (only when the user has matching best-practice docs). They share no state — the SubagentStop verdict guard is name-matched to `cwf-security-reviewer-changeset` only — and each emits its own `cwf-review` verdict classified independently. **Launch their Agent calls together in a single message so they run in parallel; never one-then-the-other.**

- Read `.cwf/docs/skills/security-review.md` § "Exec-phase prompt template" + § "Changeset coverage" and `.cwf/docs/skills/best-practice-review.md` § "Exec prompt template" + § "Doc-list discipline".
- Determine current branch: `git rev-parse --abbrev-ref HEAD`. If `main`: append both `## Security Review\n\n**State**: no findings\n\nno findings: on main\n` and `## Best-Practice Review\n\n**State**: no findings\n\nno findings: on main\n`, then proceed to Step 9 (no agents).

**Preflight — launch from the worktree root.** Before the Prep helpers or the MAP, ensure
your cwd is the working-tree root; if not, `cd` there in a single standalone call. See
`.cwf/docs/conventions/shell-hygiene.md#launch-subagents-from-the-project-root`.

**Prep (deterministic helpers — fast, run both before launching any agent):**

1. Security changeset — run **exactly** as below (agent-invoked, self-managing; no redirects, `wc`, `cat`, `grep`):
   ```
   .cwf/scripts/command-helpers/security-review-changeset --wf-step=testing-exec
   ```
   Capture stdout/stderr/exit. It writes the full diff to a `.out` file per § "Changeset coverage" and prints `security-review-changeset: wrote <N> lines to <abs-path>`. Branch on the **exit code first**, then the count, to decide the **Security verdict-or-agent**:
   - **exit 0, count > 0**: a security agent will be launched in the MAP, `{changeset_file}` = the `<abs-path>`.
   - **exit 0, count 0**: record `## Security Review` `no findings` (`no findings: empty changeset`); no security agent.
   - **exit 0 but no parseable confirmation line**: record `## Security Review` `error` (`error: changeset helper produced no parseable confirmation line`); no security agent.
   - **exit 2** (cap exceeded — the CODE portion is over the cap; **docs are always reviewed**, Task 223): follow the deferred-docs contract in `.cwf/docs/skills/security-review.md` § "Deferred code review (over-cap)". Parse the helper's SECOND confirmation line, `security-review-changeset: wrote <D> doc lines to <docs-abs-path>`:
     - **doc line present, `D` > 0**: launch the security agent on the docs — `{changeset_file}` = `<docs-abs-path>`.
     - **doc line present, `D` == 0**: record `## Security Review` `no findings` (`no findings: no docs to review`); no security agent.
     - **doc line ABSENT**: record `## Security Review` `no findings` (`no findings: docs not separable — base-path unconfigured`); no security agent. Do **not** read this as "no docs".
     - **In ALL three cases** ALSO append a dedicated `## Changeset Review — Code (Deferred)` section carrying `**State**: deferred` and the helper's `cap exceeded: <P> production lines > <cap>` stderr line as the detail — code review is deferred, never silently passed.
   - **any other non-zero**: record `## Security Review` `error` (`error: changeset construction failed (<helper stderr>)`); no security agent.
   - **Regardless of exit code**: surface any stderr `warning:` line (e.g. the deprecated `security.review.test-paths` key) to the user verbatim and note it under `## Security Review`.

2. Best-practice context — run **exactly** as below (same no-boilerplate rule):
   ```
   .cwf/scripts/command-helpers/best-practice-resolve --task-num=<num> --phase=testing-exec
   ```
   Capture stdout/stderr/exit. It prints `best-practice-resolve: wrote <N> matched entries to <abs-path>`. Branch on the **exit code first**, then the count, to decide the **Best-Practice verdict-or-agent**:
   - **exit 1**: record `## Best-Practice Review` `error` (`error: best-practice-resolve failed (<helper stderr>)`); no bp agent (a broken config must never read as clean).
   - **exit 0, count 0**: record `## Best-Practice Review` `no findings` (`no findings: no applicable best practices`); no bp agent.
   - **exit 0, count ≥1**: a bp agent will be launched **iff** helper #1 produced a usable changeset — either an exit-0 changeset (count > 0) OR, on an exit-2 breach, a deferred doc `.out` with `D` > 0 (Task 223: the docs are reviewed, so best-practice reviews them too). `{changeset_file}` = whichever applies, `{bp_context_file}` = this resolver's `<abs-path>`. If there is no changeset to review (empty exit-0 changeset, or an over-cap breach with no doc line or `D` == 0), record `## Best-Practice Review` `no findings` (`no findings: no changeset to review`); no bp agent.
   - **Regardless of exit code**: surface any stderr `warning:` line verbatim and note it under `## Best-Practice Review`.

**MAP (launch in parallel)**: in ONE message, issue the Agent calls for whichever reviewers the Prep selected (0, 1, or 2 calls):
- security: `subagent_type="cwf-security-reviewer-changeset"`, `{wf_step}` = `"testing-exec"`, `{changeset_file}`.
- best-practice: `subagent_type="cwf-best-practice-reviewer-changeset"`, `{wf_step}` = `"testing-exec"`, `{changeset_file}`, `{bp_context_file}`.

**Classify + record**: each reviewer's report is captured **for you** by a hook — you run **no** classify/write shell command on the happy path. Which hook depends on how the Agent call returned:

- **Synchronous return** — `.cwf/scripts/hooks/posttooluse-changeset-review-capture` (PostToolUse) writes the report and redacts the parent-visible result to the two-line shape below.
- **Async return** — when the Agent call returns an `async_launched` stub and the report arrives later as a task notification, PostToolUse sees no report to capture. `.cwf/scripts/hooks/subagentstop-changeset-review-capture` (SubagentStop) writes the same `.out` from the subagent's own stop event instead. It **cannot** redact the parent-visible result — SubagentStop has no `updatedToolOutput` — so on this path you will see the reviewer's full report rather than two lines. That is expected, not a failure; use the Fallback below.

Both hooks write to the same path, `<scratch>/<reviewer>-review-output-testing-exec.out`. The redacted shape is exactly two lines:

```
disposition: <no findings|findings|error>
report: <abs-path>
```

For each reviewer you launched, read those two lines and record `**State**: <disposition>` above a pointer to the `report:` path (`security` → `## Security Review`, `best-practice` → `## Best-Practice Review`). **Do NOT inline the full report** — Read the `.out` only if you need the reviewer's reasoning. The disposition read is **exact-shape**: only a result that is exactly one `disposition: <token>` line (token ∈ {`no findings`, `findings`, `error`}) plus one `report: <path>` line counts.

**On the synchronous path**, any launched reviewer whose result lacks a well-formed `disposition:` line — hook not honoured, tool-level Agent failure, leaked/partial result — **is recorded `**State**: error`**, never `no findings`, never silently dropped. **On the async path this rule does not apply**: SubagentStop cannot redact, so a full report *is* the expected shape there and is not an error — use the Fallback below.

**Fallback (whenever a returned result is the full report rather than the two-line shape** — the async path always, and any case where PostToolUse redaction was not honoured): the SubagentStop hook still wrote each `.out`, so classify them all in ONE invocation — no shell loop, no `< <file>` redirect (this single literal argv matches the allowlist and raises no prompt). Pass `--expect` naming **exactly the reviewers you launched**, comma-separated, so a report that was never written is reported rather than inferred from an absent line:

```
.cwf/scripts/command-helpers/security-review-classify --dir <scratch-dir> --phase testing-exec --expect <r1,r2,...>
```

`<r1,r2,...>` is **the reviewers the Prep actually selected**, not both by default — a bp agent is legitimately not launched on a zero-count or failed resolve. Naming a reviewer that never launched produces a spurious `missing:` line and a `capture-absent` state over a section already correctly recorded, which is how a new state gets learned as noise and then ignored.

It prints one `<reviewer>: <token>` line per discovered `.out`, then one `missing: <reviewer>` line for each expected reviewer whose `.out` is absent. Map each `<reviewer>:` prefix to its heading as above and record `**State**: <token>`; record `**State**: capture-absent` for each `missing:` line, naming the reviewer and noting that neither hook wrote its report. The helper is the sole classifier — do NOT apply any prose/heuristic rule, and do NOT read an absent report as `no findings`.

**A non-zero exit stops the line**: exit 1 is a usage error (bad or absent `--expect`), not "no reports found". Fix the invocation and re-run; never proceed as though the reviewers were clean.

**Catch-all — a launched reviewer in neither list is `error`.** The two rules above cover the two line shapes the helper emits. A reviewer you launched that appears in *neither* — no `<reviewer>:` line and no `missing:` line — has no disposition at all, which can happen if stdout was truncated or its name was left out of `--expect`. Record it `**State**: error`, never `no findings`. Absence of evidence is never evidence of a clean review.

Do NOT block on `findings` from either reviewer. Surface them; the user decides whether to fix-and-re-run or accept-and-record before Step 9.

**Step 9**: Checkpoint commit. See `.cwf/docs/skills/checkpoint-commit.md`. Stage: `g-testing-exec.md`

**Step 10 (Next Steps)**:
- **Primary**: Move to rollout → `/cwf-rollout <task-path>`
- **Alt**: Return to `/cwf-implementation-exec` to fix bugs
- **Alt**: Return to `/cwf-testing-plan` to add tests
- **Alt**: Return to `/cwf-design-plan` if tests reveal design flaws

## Success Criteria
- [ ] Task directory resolved, test plan reviewed
- [ ] All functional test cases executed with results recorded
- [ ] Non-functional tests executed (if applicable)
- [ ] Test failures documented with reproduction steps
- [ ] Test coverage metrics recorded
- [ ] Security review subagent invoked; result recorded in g-testing-exec.md
- [ ] Next steps suggested with reasoning
