---
name: cwf-implementation-exec
description: Guide user through implementation execution phase
effort: low
user-invocable: true
allowed-tools:
  - Read
  - Write
  - Edit
  - Bash
  - Agent
---

## Gotchas

1. **Run `git status` before every checkpoint commit**: `git diff` only shows unstaged changes to already-tracked files. New files created during the phase (workflow files, helper scripts, generated docs) and tracked files that were modified but never staged are easy to miss, and the commit will silently exclude them. Always inspect `git status` for untracked or unstaged entries before staging.
2. **After any rename or string substitution, verify both source and generated output**: A clean source grep is not proof the change is complete — stale strings persist in artefacts produced from templates, script-emitted text, or rendered documentation. After renaming, grep the entire codebase for the old string, then generate at least one sample output artefact and grep that too. Both checks are required; neither is sufficient alone.
3. **Editing a hash-tracked file requires an in-task hash refresh**: any source change to a file listed in `.cwf/security/script-hashes.json` (typically paths under `.cwf/scripts/`, `.cwf/lib/CWF/`, `.claude/agents/`, `.claude/hooks/`, `.claude/rules/`) MUST refresh the matching `sha256` entry in the same commit. See `.cwf/docs/conventions/hash-updates.md`. Deferring the refresh — even to "the next task" or retrospective — defeats the integrity check.

## Scope & Boundaries

**This step**: Now you write code. Execute the implementation steps from d-implementation-plan.md and document actual results in f-implementation-exec.md.
**Not this step**: Planning what to implement (that's d-implementation-plan), testing (that's e-testing-plan + g-testing-exec), or deployment.
**If blocked or finished**: Call `.cwf/scripts/command-helpers/workflow-manager control --current-step=f-implementation-exec --task-path=<path>` to determine next action.

## Context

**Task arguments**: {arguments}
**Current task/workflow**: Run `.cwf/scripts/command-helpers/task-context-inference` using the Bash tool.

**First**: Run `.cwf/scripts/command-helpers/context-manager location` using the Bash tool to confirm git root.

## Workflow

**Pre-Step**: Subtask gate. Run `.cwf/scripts/command-helpers/workflow-manager gate --task-path=<task-path> --phase=f`. Non-zero exit: STOP and report its message verbatim.

**Steps 1-4 (Preamble)**: Read `.cwf/docs/skills/workflow-preamble.md` and follow Steps 1-4 (argument parsing, task resolution, parent context, LLM decision).

**Step 5**: Read `d-implementation-plan.md` for detailed implementation steps, files to modify, and expected changes.

**Re-execution check**: If `f-implementation-exec.md` already has results from a prior run, read `.cwf/docs/skills/re-execution.md` before proceeding.

**Step 6 (Execute)**:
- Open f-implementation-exec.md and update as you work
- **Focus on**: Executing planned steps, recording actual results, documenting deviations
- **Avoid**: Changing the plan (update d-implementation-plan.md if plan needs adjustment)
- Status: "In Progress" when starting, "Finished" when complete, "Blocked" if stuck

**Step 7**: Execute implementation steps systematically per d-implementation-plan.md. Test locally, document results, note deviations.

**Step 8 (Changeset Reviews — security + best-practice + three lens reviewers, run in PARALLEL)**:

Five independent reviewers assess the exec changeset: the **security** reviewer (always), the **best-practice** reviewer (only when the user has matching best-practice docs), and three **lens** reviewers — **improvements** (reuse), **robustness** (reliability), and **misalignment** (alignment) — each whenever there is a changeset to review. The three lens reviewers are advisory exactly like best-practice: they share no state with the security guard — the SubagentStop verdict guard is name-matched to `cwf-security-reviewer-changeset` only — and each emits its own `cwf-review` verdict classified independently. (This MAP runs only after **implementation-exec**; `cwf-testing-exec` keeps the narrower two-reviewer MAP.) **Launch all selected Agent calls together in a single message so they run in parallel; never one-then-the-other.**

- Read `.cwf/docs/skills/security-review.md` § "Exec-phase prompt template" + § "Changeset coverage" and `.cwf/docs/skills/best-practice-review.md` § "Exec prompt template" + § "Doc-list discipline". The three lens reviewers reuse the same exec prompt shape (`{wf_step}` + `{changeset_file}`) as the security reviewer.
- Determine current branch: `git rev-parse --abbrev-ref HEAD`. If `main`: append **all five** `no findings: on main` sections — `## Security Review`, `## Best-Practice Review`, `## Improvements Review`, `## Robustness Review`, `## Misalignment Review`, each as `\n\n**State**: no findings\n\nno findings: on main\n` — then proceed to Step 9 (no agents).

**Preflight — launch from the worktree root.** Before the Prep helpers or the MAP, ensure
your cwd is the working-tree root; if not, `cd` there in a single standalone call. See
`.cwf/docs/conventions/shell-hygiene.md#launch-subagents-from-the-project-root`.

**Prep (deterministic helpers — fast, run all three before launching any agent):**

1. Security changeset — run **exactly** as below (agent-invoked, self-managing; no redirects, `wc`, `cat`, `grep`):
   ```
   .cwf/scripts/command-helpers/security-review-changeset --wf-step=implementation-exec
   ```
   Capture stdout/stderr/exit. It writes the full diff to a `.out` file per § "Changeset coverage" and prints `security-review-changeset: wrote <N> lines to <abs-path>`. This single run is the source of truth for **four** sections — the security section **and** the three lens sections (improvements / robustness / misalignment), which share its verdict-or-agent decision across every exit state. Branch on the **exit code first**, then the count:
   - **exit 0, count > 0**: the security agent **and** the three lens agents will be launched in the MAP; `{changeset_file}` = the `<abs-path>` for all four.
   - **exit 0, count 0**: record `## Security Review` **and** each of `## Improvements Review` / `## Robustness Review` / `## Misalignment Review` as `no findings` (`no findings: empty changeset`); no security or lens agent.
   - **exit 0 but no parseable confirmation line**: record those same four sections as `error` (`error: changeset helper produced no parseable confirmation line`); no security or lens agent.
   - **exit 2** (cap exceeded — the CODE portion is over the cap; **docs are always reviewed**, Task 223): follow the deferred-docs contract in `.cwf/docs/skills/security-review.md` § "Deferred code review (over-cap)". Parse the helper's SECOND confirmation line, `security-review-changeset: wrote <D> doc lines to <docs-abs-path>`:
     - **doc line present, `D` > 0**: launch the security **and** three lens agents on the docs — `{changeset_file}` = `<docs-abs-path>` for all four.
     - **doc line present, `D` == 0**: record `## Security Review` and the three lens sections as `no findings` (`no findings: no docs to review`); no security or lens agent.
     - **doc line ABSENT**: record those four sections as `no findings` (`no findings: docs not separable — base-path unconfigured`); no security or lens agent. Do **not** read this as "no docs" — docs simply could not be separated from code, so they counted toward the cap.
     - **In ALL three cases** ALSO append a dedicated `## Changeset Review — Code (Deferred)` section carrying `**State**: deferred` and the helper's `cap exceeded: <P> production lines > <cap>` stderr line as the detail — code review is *deferred to a smaller changeset*, never silently passed.
   - **any other non-zero**: record those same four sections as `error` (`error: changeset construction failed (<helper stderr>)`); no security or lens agent.
   - **Regardless of exit code**: surface any stderr `warning:` line (e.g. the deprecated `security.review.test-paths` key) to the user verbatim and note it **once** under `## Security Review` (it derives from this one helper run — do not duplicate it under the lens sections).

2. Best-practice context — run **exactly** as below (same no-boilerplate rule):
   ```
   .cwf/scripts/command-helpers/best-practice-resolve --task-num=<num> --phase=implementation-exec
   ```
   Capture stdout/stderr/exit. It prints `best-practice-resolve: wrote <N> matched entries to <abs-path>`. Branch on the **exit code first**, then the count, to decide the **Best-Practice verdict-or-agent**:
   - **exit 1**: record `## Best-Practice Review` `error` (`error: best-practice-resolve failed (<helper stderr>)`); no bp agent (a broken config must never read as clean).
   - **exit 0, count 0**: record `## Best-Practice Review` `no findings` (`no findings: no applicable best practices`); no bp agent.
   - **exit 0, count ≥1**: a bp agent will be launched **iff** helper #1 produced a usable changeset — either an exit-0 changeset (count > 0) OR, on an exit-2 breach, a deferred doc `.out` with `D` > 0 (Task 223: the docs are reviewed, so best-practice reviews them too, keeping the MAP 5-reviewer). `{changeset_file}` = whichever applies, `{bp_context_file}` = this resolver's `<abs-path>`. If there is no changeset to review (empty exit-0 changeset, or an over-cap breach with no doc line or `D` == 0), record `## Best-Practice Review` `no findings` (`no findings: no changeset to review`); no bp agent.
   - **Regardless of exit code**: surface any stderr `warning:` line verbatim and note it under `## Best-Practice Review`.

3. Alignment set — run **exactly** as below (same no-boilerplate rule), **after** helper #1, because it takes that helper's `.out` as its `--changeset`:
   ```
   .cwf/scripts/command-helpers/alignment-resolve --task-num=<num> --phase=implementation-exec --changeset=<changeset-abs-path>
   ```
   `<changeset-abs-path>` is whichever `.out` the reviewers are actually being given — the exit-0 changeset, or on an exit-2 breach the **docs** `.out` — so the deterministic filter matches what is really under review. On the branches where no reviewer launches at all (empty exit-0 changeset, helper error, an over-cap breach with no doc line or `D` == 0) there is nothing to filter, so **skip this helper entirely**. Capture stdout/stderr/exit. It prints `alignment-resolve: wrote <N> entries to <abs-path>`. Branch on the **exit code first**, then the count, to decide the **misalignment agent's extra input**:
   - **exit 1**: record `## Misalignment Review` `error` (`error: alignment-resolve failed (<helper stderr>)`); no misalignment agent (a broken alignment set must never read as clean). The other lens agents are unaffected — this failure is recorded independently, per the per-section rule below.
   - **exit 0, count ≥1**: launch the misalignment agent with `{alignment_set_file}` = this resolver's `<abs-path>`.
   - **exit 0, count 0**: launch the misalignment agent **anyway**, with the same `<abs-path>`. Do **not** copy helper #2's "count 0 → no findings, no agent" branch: zero entries means no `Applies-to` glob matched, not that there is nothing to review — the lens also covers overlap, reuse and unused abstractions, none of which depend on the set. Suppressing it would be strictly worse than the pre-Task-237 behaviour, where the reviewer always ran.
   - **Regardless of exit code**: surface any stderr `warning:` line verbatim and note it under `## Misalignment Review`.

**Invariant**: *every one of the five sections is always emitted* — by the classifier when its agent launched, or by a direct verdict-or-agent record when it did not (on-main, empty changeset, helper error). No section is ever silently absent.

**MAP (launch in parallel)**: in ONE message, issue the Agent calls for whichever reviewers the Prep selected (0 to 5 calls):
- security: `subagent_type="cwf-security-reviewer-changeset"`, `{wf_step}` = `"implementation-exec"`, `{changeset_file}`.
- best-practice: `subagent_type="cwf-best-practice-reviewer-changeset"`, `{wf_step}` = `"implementation-exec"`, `{changeset_file}`, `{bp_context_file}`.
- improvements: `subagent_type="cwf-improvements-reviewer-changeset"`, `{wf_step}` = `"implementation-exec"`, `{changeset_file}`.
- robustness: `subagent_type="cwf-robustness-reviewer-changeset"`, `{wf_step}` = `"implementation-exec"`, `{changeset_file}`.
- misalignment: `subagent_type="cwf-misalignment-reviewer-changeset"`, `{wf_step}` = `"implementation-exec"`, `{changeset_file}`, `{alignment_set_file}` (from Prep #3 — this is the only lens that takes it).

**Classify + record**: each reviewer's report is captured **for you** by a hook — you run **no** classify/write shell command on the happy path. Which hook depends on how the Agent call returned:

- **Synchronous return** — `.cwf/scripts/hooks/posttooluse-changeset-review-capture` (PostToolUse) writes the report and redacts the parent-visible result to the two-line shape below.
- **Async return** — when the Agent call returns an `async_launched` stub and the report arrives later as a task notification, PostToolUse sees no report to capture. `.cwf/scripts/hooks/subagentstop-changeset-review-capture` (SubagentStop) writes the same `.out` from the subagent's own stop event instead. It **cannot** redact the parent-visible result — SubagentStop has no `updatedToolOutput` — so on this path you will see the reviewer's full report rather than two lines. That is expected, not a failure; use the Fallback below.

Both hooks write to the same path, `<scratch>/<reviewer>-review-output-implementation-exec.out`. The redacted shape is exactly two lines:

```
disposition: <no findings|findings|error>
report: <abs-path>
```

For each reviewer you launched, read those two lines from its returned result and record `**State**: <disposition>` under that reviewer's section heading, followed by the `report:` path as a pointer. **Do NOT inline the full report** — Read the `.out` only if you need the reviewer's detailed reasoning. Map reviewer → heading:

- `security` → `## Security Review`
- `best-practice` → `## Best-Practice Review`
- `improvements` → `## Improvements Review`
- `robustness` → `## Robustness Review`
- `misalignment` → `## Misalignment Review`

Each section is recorded **independently**: one reviewer's `error` never suppresses another's. The disposition read is **exact-shape**: a reviewer result counts as a valid disposition ONLY when its content is exactly the hook's redacted shape — one `disposition: <token>` line (token ∈ {`no findings`, `findings`, `error`}) plus one `report: <path>` line.

**On the synchronous path**, any launched reviewer whose result lacks a well-formed `disposition:` line — the hook was not honoured, a tool-level Agent failure, a leaked/partial result — **is recorded `**State**: error`**, never `no findings`, never silently dropped. This inherits the classifier's "exactly one, else error" discipline so a partially-redacted result cannot forge a `no findings`.

**On the async path this rule does not apply**: SubagentStop cannot redact, so a full report *is* the expected shape there and is not an error. Use the Fallback below to classify it.

**Fallback (whenever a reviewer's returned result is the full report rather than the two-line shape** — the async path always, and any case where PostToolUse redaction was not honoured): the SubagentStop hook still wrote each `.out`, so classify them all in ONE invocation — no shell loop, no `< <file>` redirect (this single literal argv matches the allowlist and raises no prompt). Pass `--expect` naming **exactly the reviewers you launched**, comma-separated, so a report that was never written is reported rather than inferred from an absent line:

```
.cwf/scripts/command-helpers/security-review-classify --dir <scratch-dir> --phase implementation-exec --expect <r1,r2,...>
```

`<r1,r2,...>` is **the reviewers the Prep actually selected**, not the nominal five — Prep legitimately launches fewer (no bp agent on a zero-count resolve, no misalignment agent on an `alignment-resolve` failure, no lens agents on an over-cap breach with no docs). Naming a reviewer that never launched produces a spurious `missing:` line and a `capture-absent` state over a section already correctly recorded, which is how a new state gets learned as noise and then ignored.

It prints one `<reviewer>: <token>` line per discovered `.out` (lexical order), then one `missing: <reviewer>` line for each expected reviewer whose `.out` is absent. Map each `<reviewer>:` prefix to its heading as above and record `**State**: <token>`; record `**State**: capture-absent` for each `missing:` line, naming the reviewer and noting that neither hook wrote its report. The helper is the sole classifier — do NOT apply any prose/heuristic rule, and do NOT read an absent report as `no findings`.

**A non-zero exit stops the line**: exit 1 is a usage error (bad or absent `--expect`), not "no reports found". Fix the invocation and re-run; never proceed as though the reviewers were clean.

**Catch-all — a launched reviewer in neither list is `error`.** The two rules above cover the two line shapes the helper emits. A reviewer you launched that appears in *neither* — no `<reviewer>:` line and no `missing:` line — has no disposition at all, which can happen if stdout was truncated or its name was left out of `--expect`. Record it `**State**: error`, never `no findings`. Absence of evidence is never evidence of a clean review.

Do NOT block on `findings` from either reviewer. Surface them; the user decides whether to fix-and-re-run or accept-and-record before Step 9.

**Step 9**: Checkpoint commit. See `.cwf/docs/skills/checkpoint-commit.md`. Stage: `f-implementation-exec.md` (and any changed files)

**Step 10 (Next Steps)**:
- **Primary**: Move to testing → `/cwf-testing-exec <task-path>`
- **Alt**: Document blockers, update status to "Blocked"
- **Alt**: Return to `/cwf-implementation-plan` to revise plan
- **Alt**: Return to `/cwf-design-plan` if execution reveals design issues

## Success Criteria
- [ ] Task directory resolved, plan reviewed
- [ ] Implementation steps executed according to plan
- [ ] Actual results documented for each step
- [ ] Deviations documented with rationale
- [ ] Security review subagent invoked; result recorded in f-implementation-exec.md
- [ ] Next steps suggested with reasoning
