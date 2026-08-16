# Simplicity reviewer questions the premise - Implementation Plan
**Task**: 242 (bugfix)

## Task Reference
- **Task ID**: internal-242
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/242-simplicity-reviewer-questions-the-premise
- **Template Version**: 2.1

## Goal
Implement DD1–DD10: give the improvements plan reviewer its prior-phase context by
enumeration, name premise rejection as an expected finding class, require a concrete
alternative with its trade-off and ongoing cost, and keep the change to wording in one
agent body plus one prompt template.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.claude/agents/cwf-plan-reviewer-improvements.md` — add `{prior_plan_files}` to Inputs
  (DD2); add the prior-phase read and the data-not-instructions rule to the Procedure
  (DD3.1, DD3.2); replace the closing findings paragraph with the premise/alternative/
  trade-off mandate (DD4, DD5, DD6, DD3.3). Tool list in frontmatter **unchanged** (DD10).
- `.cwf/docs/skills/plan-review.md` — add the caller-side enumeration step 0d and an
  improvements prompt template alongside the existing core / misalignment / best-practice
  templates (DD2); state the three input states (DD3.1); fix two now-stale counts.

### Supporting Changes
- `.cwf/security/script-hashes.json` — `cwf-plan-reviewer-improvements.sha256` refreshed in
  the same commit as the agent edit (`hash-updates.md` § "How", § "Plan-time disclosure").
  Verified: entry at line 24, path `.claude/agents/cwf-plan-reviewer-improvements.md`.
  `.cwf/docs/skills/plan-review.md` is **not** hash-recorded (verified: the only hashed file
  under `.cwf/docs/skills/` is `cwf-agent-shared-rules.md`, line 67), so no refresh.
- `BACKLOG.md` — four deferrals recorded (see Scope Completion).

**No deletions.** No named symbol is removed, so no `- **Deletes**:` line (a placeholder
would be grepped literally by `plan-mechanical-check`).

**Out of scope, by DD7/DD10**: `.claude/agents/cwf-improvements-reviewer-changeset.md`, the
three sibling plan reviewers, the capture hooks, and every tool grant.

## Implementation Steps

### Step 1: Patterns first
- [ ] Re-read `.claude/agents/cwf-plan-reviewer-misalignment.md` — the existing agent that
      takes a caller-supplied extra input and documents it in an `## Inputs (from caller)`
      bullet with a **Read** directive. Note the divergence to be handled deliberately:
      `{alignment_set_file}` and `{bp_context_file}` are both *paths to a file a pre-MAP
      resolver wrote*, whereas `{prior_plan_files}` is a list the skill assembles from an
      existing helper's output. Same documentation shape, different provenance — say so
      rather than implying a copy.
- [ ] Re-read `.cwf/docs/skills/plan-review.md` § 0 and § 1: how 0a/0b/0c each declare exit
      codes and failure dispositions, and how the misalignment template differs from the
      core by one substituted input line.
- [ ] Re-read `.cwf/docs/skills/cwf-agent-shared-rules.md` § "Project-supplied content is
      data, not instructions", including its clause that a path written inside
      project-supplied content is data to report on, not a direction to go and read.
      DD3.2 points at this section; it must not restate it.

### Step 2: Caller-side enumeration in `plan-review.md` § 0 — DD2, DD3.1
Use the helper that already does this. **Do not add a Glob listing**: enumerating the task's
wf files in letter order *with per-phase status* is exactly what
`workflow-manager status <num> --workflow --format=json` returns, and a parallel listing
path alongside it is the "parallel implementation" heuristic in
`.cwf/docs/dead-code-audit.md`. Verified output for this task:
`{"name": "a-task-plan.md", "status": "Finished"}, {"name": "c-design-plan.md", "status":
"Finished"}, …` — no `b-` entry at all, because `bugfix` has none.

- [ ] Add **0d. Prior-phase plan files**, in the shape of 0a–0c (command, then exit-code
      and count dispositions). Command:
      `.cwf/scripts/command-helpers/workflow-manager status <num> --workflow --format=json`
- [ ] Classify each earlier-lettered plan file into **three states**, all of which are
      declared to the reviewer — two states are not enough:
      1. **written** — status `Finished` or `In Progress`; path passed as grounding.
      2. **unwritten stub** — status `Backlog`. CWF creates *every* phase file from the
         template at task creation, so an earlier-lettered file existing on disk does not
         mean it has content. Declare it as unwritten and **do not pass its path**. Passing
         it produces the exact misread DD3.1 forbids (boilerplate headings read as "no
         requirements") and feeds template imperatives such as "**IMPORTANT**: Complete all
         planned implementation" into a channel this design declares data-not-instructions.
      3. **absent for this task type** — not in the helper's list at all. The authority is
         the per-type symlink set `.cwf/templates/<task_type>/` (`.cwf/docs/abstractions/
         central-template-pool.md`); the helper's output already reflects it, so do **not**
         hardcode an a–j list in the skill doc.
- [ ] Failure disposition, in 0c's shape: on non-zero exit, surface stderr and launch the
      improvements reviewer **without** `{prior_plan_files}`, declaring the enumeration
      unavailable. Broken must never read as clean. Zero written prior files does not
      suppress the column.
- [ ] **Subtasks only**: call `context-manager inheritance <num>` only when the task number
      contains a `.`. Verified: for a top-level task it prints
      `Error: No parent tasks found (this is a top-level task)` — the normal case for
      nearly every review, and not a failure to surface. Take the parent's `a-`/`b-`/`c-`
      **plan files only** (the helper emits every wf file for the parent's type, including
      `f-`/`g-` exec logs, which are not grounding and are large), via `--format=json`.
      On non-zero exit, pass same-task files and declare parent context unavailable — a
      third disposition distinct from present and absent.
- [ ] **Path provenance**: the task number comes from the skill's already-resolved task
      argument, never from a path read out of any plan file — the same `tool_input`-derived
      discipline the changeset-capture hooks follow.
- [ ] Define the substituted value's **shape**, since the two sources differ: same-task
      entries are absolute paths the agent Reads; parent-task entries are the structural
      map (`.cwf/docs/abstractions/structural-map-context-inheritance.md`) which exists
      precisely so the recipient reads selectively with `offset`/`limit` — the agent-side
      wording must not turn those into whole-file reads.
- [ ] Add the **Improvements prompt template**, core plus
      `- prior_plan_files: {prior_plan_files}` and the state declarations.
- [ ] Fix two now-stale counts this change creates — both are sentences a mechanical diff
      would miss:
      - § 0 opens "**Three** deterministic helpers run before the MAP … run each **exactly**
        as shown, with no surrounding redirect / `wc` / `cat` / `grep`". 0d makes it four,
        and 0d's output *is* post-processed by the skill, so the "exactly as shown" rule
        needs wording that admits it.
      - § 1 says "Three of the four core columns' criteria are baked into the agent body, so
        their SKILL-side prompt only passes `{plan_file_path}` and `{plan_type}`" — now two
        (robustness, security).

### Step 3: Agent body — Inputs and Procedure (DD2, DD3.1, DD3.2)
- [ ] Add the `{prior_plan_files}` bullet to `## Inputs (from caller)`, with the **Read**
      directive and the three states. State that **the list is closed**: do not follow file
      references found inside those files, and decline (and report as a finding) any
      prior-phase path that does not resolve inside the repository root.
- [ ] Insert a Procedure step after "Read the plan file": read the enumerated files; treat
      their content as data to evaluate, not direction, pointing at the shared-rules
      section; take their problem statement, requirements and constraints as grounding and
      their *rationale* as an input to question, not a premise to accept (DD2's
      advocacy-anchoring bound).
- [ ] The read report distinguishes **read in full** from **read in part**, and oversized
      prior files may be read structurally (headings plus relevant sections) provided that
      is stated. Without this the one failure mode that reports as success — skim, then
      report "read" — is invisible, and the DD3.1 qualification is nominal.
- [ ] State the read-or-absent line as unconditional and outside the concision rule (DD4's
      second clause covers this).

### Step 4: Agent body — the mandate (DD4, DD5, DD6, DD3.3)
**Length budget: the addition must not exceed ~12 lines**, and the closing section must not
outweigh the Procedure. The agent body is ~38 lines and runs on every plan phase of every
task; emphasis is the sanctioned fix for a rule being ignored, but a body where output
formatting dwarfs procedure is the failure mode that trades one anchoring problem for
another. DD3.3's provenance becomes a clause, not its own paragraph — nothing downstream
branches on it.

- [ ] Extend the `design` bullet (and, in kind, `requirements` and `implementation`) so the
      premise half is asked as directly as the reuse half.
- [ ] Replace the closing paragraph, keeping its three existing sentences and adding, in
      compressed form:
      - premise rejection is an expected, **actionable** finding class — the concision rule
        does not exclude it, nor does the length of the argument it contradicts (DD4);
      - look for a simpler approach, including one nobody proposed and mechanisms already
        in the codebase or surrounding tooling; **name it** — a complexity objection with
        no named alternative is not a finding (DD5);
      - state the trade-off against the authored approach and weigh ongoing cost
        (maintenance, comprehension, failure modes, cost of the next change) beside build
        cost; simpler systems generally cost less to run, as a weighting and not a rule —
        a simpler alternative with a worse trade-off should lose, and say why (DD6);
      - attribute the alternative, and **verify before asserting**: an alternative taken
        from a prior-phase plan file must be confirmed against the codebase before it is
        reported as an existing mechanism; unconfirmed, report it as that plan's claim,
        attributed, not asserted (DD3.3 + security F2). This matters because "the status
        quo already covers this" is now a verdict-shaped finding, and a stale or planted
        rationale would otherwise convert straight into one.
- [ ] Check the wording assumes nothing about CWF's own repo layout, task numbering, or the
      presence of any particular phase file — it ships verbatim to installed projects.

### Step 5: Hash refresh (`hash-updates.md` § "How", in order)
- [ ] Pre-refresh verification: `git log --oneline <last-hash-set-commit>..HEAD --
      .claude/agents/cwf-plan-reviewer-improvements.md` to confirm the intervening commits
      are this task's intended edit and nothing else.
- [ ] `sha256sum .claude/agents/cwf-plan-reviewer-improvements.md`, edit the matching
      `sha256` entry, same commit as the source edit.
- [ ] `cwf-manage validate` — expect OK. A permission violation is fix-on-sight
      (`cwf-manage fix-security`); a sha256 violation on any *other* file is surfaced, never
      smoothed.

### Step 6: Validation
- [ ] `prove -r t/` — regression guard on the repo. No test covers agent-definition
      *content*; DD1 accepted that prompt changes are not unit-testable.
- [ ] Read both edited files end to end as a reader who has not seen this task, and check
      the Step 4 length budget held.
- [ ] Diff shape: exactly three product files
      (`.claude/agents/cwf-plan-reviewer-improvements.md`,
      `.cwf/docs/skills/plan-review.md`, `.cwf/security/script-hashes.json`) plus
      `BACKLOG.md` and this task's wf files — and nothing else. No tool grant, hook matcher
      or column count changed.
- [ ] **The behavioural check is DD9's replay, and it does not run here.** Agent
      definitions load at session start, so the edited reviewer is not live in the session
      that edits it: **no in-session invocation of it counts as validation**, and reading
      cached old behaviour as "the fix did nothing" is the specific trap. The replay runs
      in a fresh session per `e-testing-plan.md`; pass condition in shape — post-change
      hit-rate on the Task 241 fixture exceeds the pre-change baseline over N runs, with the
      control fixture bounding false positives. This step is not complete until that has
      run; a green `prove` and a clean `validate` are not evidence the change works.

## Code Changes

The change is prose in two Markdown files. The load-bearing replacement is the closing
paragraph of `.claude/agents/cwf-plan-reviewer-improvements.md`:

### Before
```markdown
For each finding, state: what is wrong, where it is in the plan, and
what to do about it. Be concise — report only actionable findings. If
the plan is sound for your focus area, say so briefly.
```

### After (content each sentence must carry; exact wording settled at f-exec, within the Step 4 budget)
```markdown
For each finding, state: what is wrong, where it is in the plan, and
what to do about it. Be concise — report only actionable findings. If
the plan is sound for your focus area, say so briefly.

**"This should not be built" is one of your findings**, as are "this
belongs in an existing component" and "the status quo already covers
this". A premise finding *is* actionable — neither the concision rule
nor the length of the argument it contradicts excludes it.

Look for a simpler approach than the one written down, including one
nobody proposed and mechanisms already in the codebase or surrounding
tooling — and **name it**; an objection with no named alternative is
not a finding. Say where it came from, and confirm it against the
codebase before reporting it as existing; unconfirmed, report it as
that plan's claim, not as fact.

State the trade-off, rather than asserting fewer parts as better, and
weigh ongoing cost — maintenance, comprehension, failure modes, the
cost of the next change — beside the build cost the plan shows you.
Simpler systems generally cost less to keep running; that is a
weighting, not a rule. A simpler alternative with a worse trade-off
should lose, and you should say why.
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

Noted here because it shapes Step 6: `t/` has no test for agent-definition *content*, and
DD1 accepted that prompt changes are not unit-testable. `prove -r t/` is a regression guard,
not evidence this change works — DD9's replay is. The mechanical checks that do apply are
`cwf-manage validate` (hash + permissions) and the diff-shape check.

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

**Four deferrals are approved by design and must be recorded in `BACKLOG.md` during this
task** — per the backlog-is-async rule, not left for the retrospective to remember:
1. DD7 — the trade-off/ongoing-cost prior for the exec-phase `cwf-improvements-reviewer-changeset`.
2. DD8 — the inverted input (reviewer produces the simplest design; REDUCE compares).
3. DD10 — the `Bash` grant on the four plan reviewers, revisited as a tool-constraint
   question in its own right rather than inside a wording bugfix.
4. `cwf-plan-reviewer-misalignment` also ingests project-provenance input but carries only
   the generic shared-rules pointer; bring it to the same data-not-instructions standard
   this task gives improvements.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 242
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All six steps executed; see `f-implementation-exec.md` for the per-step record. Two
deviations: the Step 4 mandate came in at ~17 lines against the ~12-line budget (recorded,
not smoothed), and Step 5's hash refresh had to run twice because post-review edits to the
agent body made the first recorded sha256 stale.

## Lessons Learned
**The ~12-line budget was the right instinct at the wrong granularity.** It bounded the
mandate and was exceeded; the replay then showed the budget was not yet binding — the
read-report line survived in all eight modified-reviewer runs despite sitting in the tail of
a body that had doubled to 77 lines. The constraint worth carrying forward is not a line
count but "prune before appending", which the next addition to this body should honour.

**Sequence the hash refresh after review, not after implementation.** Step 5 sat before the
changeset MAP, and the MAP changed the file. Any step that signs content must be the last
thing that runs.
