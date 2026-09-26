# Audit reviewer docs for re-statement - Plan
**Task**: 249 (discovery)

## Task Reference
- **Task ID**: internal-249
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/249-audit-reviewer-docs-for-re-statement
- **Baseline Commit**: 7120163eb5448a176885ca0b7e7761b169f76481
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Audit the instruction and documentation surface the review sub-agents carry, find where
the same rule is stated more than once, and act on the one instance already proven.

**Why (intent):** Task 248 measured a security reviewer's peak context at 114k tokens and
attributed **~49,000 tokens (43%)** to the docs the reviewer reads — a larger share than
the changeset itself (37,585, 33%). Per-reviewer peak context rose across the board
between Task 242 and Task 248 (best-practice 96,630 → 172,034; robustness 78,052 →
116,871) *after* the changeset-shrinking lever had shipped and fired. The instruction
surface, not the changeset and not the agent bodies, is the growth driver
(`plan-review.md` 88 → 165, `alignment-review.md` absent → 304, skills docs 1,196 →
1,675, against agent bodies 513 → 570). Every restated rule is paid for once per reviewer
per run.

**Explicit request:** The user asked to "start a new task for it that pulls in both
backlog items". The two named items are, verbatim:
- `## Task: Audit reviewer instruction growth for re-statement` (discovery, Very High) —
  lever 3 of the retired "Reviewer token cost has crept up" item, the one lever with
  nothing recorded against it. It itself instructs: "`BACKLOG.md` already carries a
  separate item to hoist duplicated agent-body text into shared-rules — check for overlap
  before starting."
- `## Task: Hoist shared cwf-review verdict block into agent-shared-rules and de-dup the
  five changeset reviewers` (chore, Medium) — "The `cwf-review` verdict block is now
  inlined byte-identically across five changeset reviewer agents… Consider hoisting the
  shared Verdict block (and the 'Bash is intentionally withheld' paragraph) into
  `cwf-agent-shared-rules.md` and having each agent reference it, then de-dup the five
  changeset reviewers."

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

**Scope note surfaced for the owner (not resolved here):** the first item is discovery
(produce findings); the second is a chore (change files). This task is typed `discovery`,
which provisions `f-implementation-exec` — so an edit is legitimate — but the two have
different notions of "done". The plan below treats the audit as the deliverable and the
verdict-block hoist as its one worked instance: the instance the audit is validated
against rather than a separate remediation programme. If the owner wants the audit's
*other* findings remediated inside this task too, that is a widening and needs saying.

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] Every passage restated across two or more documents a reviewer loads is enumerated,
      each with its locations and its approximate cost per reviewer run.
- [ ] Each enumerated restatement carries a disposition — de-duplicate, keep (with the
      reason the repetition is load-bearing), or defer — with no entry left unclassified.
- [ ] A reviewer reaches the verdict rules and the withheld-Bash rule from a single
      authoritative statement of each, and no reviewer's behaviour changes as a result.
- [ ] The change in what a reviewer carries is stated as a measured before/after figure,
      taken by a method a later task can re-run, not as an estimate.
- [ ] Findings that this task does not act on are recorded where the next task will find
      them, and both source backlog items are dispositioned.

## Original Estimate
**Effort**: 1-2 days
**Complexity**: Medium
**Dependencies**: A fresh reviewer MAP run is required for measurement (see Risks).

## Major Milestones
1. **Corpus fixed**: the exact set of documents each reviewer loads is established from
   the agent definitions and shared rules, not assumed.
2. **Restatement inventory**: duplicated and near-duplicated passages across that corpus
   are enumerated with locations and sizes.
3. **Dispositions agreed**: each entry classified; the verdict-block instance confirmed as
   the worked case.
4. **Hoist landed**: single authoritative statement of the verdict and withheld-Bash
   rules, five reviewers de-duplicated, hashes and permissions reconciled.
5. **Measured and handed off**: before/after context figures recorded; residual findings
   written to `BACKLOG.md`; both source items dispositioned.

## Risk Assessment
### High Priority Risks
- **Measurement window is perishable**: subagent transcripts are no longer in
  `~/.claude/projects/<project>/*.jsonl` (all records `isSidechain:false`). They live at
  `/tmp/.../<session>/tasks/<agentId>.output` and are reaped, so a measurement not taken
  while the run is fresh cannot be taken at all. sibling project E cannot substitute — 34–45% of its
  records are "no model" and the active session was absent entirely.
  - **Mitigation**: capture the transcripts at the moment this task's own reviewer MAP
    completes, before doing anything else with the result; treat the capture as a step,
    not a follow-up.
- **Before/after is confounded by changeset size**: Task 242 (199 production lines) vs
  Task 248 (550) makes the recorded rise directional, not controlled. Repeating that
  mistake would produce a number that cannot support a conclusion.
  - **Mitigation**: report doc-read cost per reviewer as the measured quantity, isolated
    from changeset cost, and state production-line counts alongside any run comparison.
- **Editing hash-tracked files under review**: the hoist touches
  `cwf-agent-shared-rules.md` and five agent definitions, all hash-tracked; a stale
  `script-hashes.json` turns a legitimate edit into a tampering signal, and permission
  drift is fix-on-sight.
  - **Mitigation**: reconcile hashes and clamp permissions as part of the edit, never as
    cleanup afterwards; never propose a blanket recompute to silence a signal.

### Medium Priority Risks
- **Agent definitions are session-cached**: edits to `.claude/agents/*.md` do not take
  effect in the running session, so a post-hoist behaviour check in this session would
  measure the pre-hoist definitions.
  - **Mitigation**: any behavioural verification of the hoist happens in a fresh session;
    say so explicitly rather than reporting a cached result as a pass.
- **Local amplification**: here the reviewers review CwF's own reviewer documentation, so
  part of any doc-read cost is this repo reviewing itself, not a universal effect.
  - **Mitigation**: state the confound with the finding; do not generalise a CwF-local
    figure to installs at large.
- **Repetition that is load-bearing**: a rule restated where an agent would otherwise miss
  it is a deliberate redundancy; removing it is a regression that no test would catch.
  - **Mitigation**: the disposition step requires a stated reason for every "keep", and
    de-duplication requires the reader still reach the rule.

## Dependencies
- A reviewer MAP run inside this task, executed and captured while fresh, is the only
  available source of per-reviewer context figures.
- `cwf-manage validate` / `fix-security` for hash and permission reconciliation after the
  hoist.
- Both source `BACKLOG.md` entries must remain readable until dispositioned at the end.

## Constraints
- Agent `.md` files have no include mechanism — a shared passage can only be *referenced*,
  never textually included, so any de-duplication trades inline bytes for an extra read.
- Hash-tracked files carry recorded permissions as an upper bound; edits must clamp back,
  never raise.
- Reviewer behaviour must not change: this is a cost-of-carriage task, not a rules change.
- Markdown must be read via the markdown-reader script, not line-scraped.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- How does a reviewer reach a hoisted passage given agent files cannot include text — a
  pointer the agent follows as an extra read, or something else? And does the extra read
  cost less than the bytes it removes, or is the saving only realised when several
  reviewers share one cached read?
- What counts as a "restatement" for the inventory — byte-identical passages only, or
  semantic restatement of the same rule in different words? The two give very different
  inventories and very different effort.
- Which corpus boundary applies: only what a changeset reviewer loads, or also the plan
  reviewers and `alignment-review.md` (the single largest grower, absent → 304)?
- Is the deliverable of the audit a document inside this task, or backlog items, or both —
  i.e. where does the next task pick this up?
- Does lever 2 (per-lens payload), which the parent item deferred and the Task 248 evidence
  says should be reconsidered, belong in this task's findings or stay a separate item?
- What is the acceptance bar for the hoist's "no behaviour change" claim, given it can only
  be verified in a fresh session?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — no, 1-2 days.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — no.
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
      — yes: corpus audit, a file-changing hoist, and a perishable measurement.
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
      — the hash-tracked edits are routine for this repo and need no isolation.
- [x] **Independence**: Can parts be worked on separately? If yes, consider decomposition —
      yes: the verdict-block hoist stands alone and was a separate backlog item.

**Two signals triggered — surfaced, not silently resolved.** The recommendation would be to
split the hoist into a subtask. Against that: the user asked for one task pulling in both
items, the audit item explicitly says to check the hoist item for overlap before starting,
and the hoist is the audit's only already-proven instance — separating them costs the audit
its validation case. Kept as one task on that basis; **the owner may direct a split.**

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Four of five success criteria met. The corpus was enumerated with per-reviewer costs,
every entry dispositioned (remove 5 / keep 3 / defer 1) with a stated reason for each
keep, the before/after was measured by a re-runnable method, and both source backlog
items were retired to `CHANGELOG.md`.

The third criterion — "a reviewer reaches … the withheld-Bash rule from a single
authoritative statement" — is **partly met and recorded as partly met**. Agent-body
copies went 5 → 0, but four statements survive across two audiences. FR6's "one
statement" is not achieved.

Milestones 1–5 all reached, but 3 and 4 shrank: the audit found de-duplication recovers
≈ 2% of a reviewer's context, so the hoist became five deletions plus one clause and the
*findings* became the deliverable.

## Lessons Learned
The plan's premise — that restatement is what makes reviewers expensive — was wrong, and
the task only found out in the c- phase, after the first design was written. For any task
premised on a cost, **size the cost in the requirements phase**; here that would have
saved a second pass through c/d/e.

The risk register named the right hazards (perishable measurement window, confounded
before/after, hash-tracked files, session-cached definitions) and all four mitigations
held. It named no hazard in `t/`, and the deletion broke a test that asserted the deleted
text's presence.
