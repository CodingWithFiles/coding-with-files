# Reviewer writes its own report - Plan
**Task**: 243 (feature)

## Task Reference
- **Task ID**: internal-243
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/243-reviewer-writes-its-own-report
- **Baseline Commit**: 95eddbcb2dfa22ae2f33c00bac7aba6607546232
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Keep the entirety of each reviewer's report out of parent context by inverting the
mechanism: the reviewer writes its own report to a file and returns only a disposition
and the report's location. Nothing needs redacting because nothing large is returned.

**Why (intent):** Three tasks have tried to solve this at the redaction layer and none
has succeeded. Task 234 built the PostToolUse `updatedToolOutput` rewrite but never
verified it; Task 237 observed full reports still arriving in a fresh session
(`BACKLOG.md:27-33`); Task 239 fixed async *capture* while explicitly accepting the
redaction loss as a stated cost. Task 239's E3 measurement sizes the residue at roughly
40–60k characters per MAP, resident for the remainder of the session and re-sent every
turn, on a path that is now every exec path. Redaction-after-the-fact keeps failing
because it fights the transport; not putting the report on the transport does not.

**Explicit request:** "Reviewer writes its own report — review-report-write helper and
two-line return contract". The backlog entry names three deliverables:
- a `review-report-write` helper under `.cwf/scripts/command-helpers/`, granted as
  `Bash(.cwf/scripts/command-helpers/review-report-write:*)` — entry 31 alongside the
  ~30 existing single-helper grants at `.claude/settings.json:76-105`; no `Write` tool
  on any reviewer, no general filesystem access;
- a reviewer agent-contract change across the ten definitions under
  `.claude/agents/cwf-*reviewer*.md` — emit the full report through the helper, return
  the two-line shape (`disposition:` + `report: <path>`);
- reconciliation with the four related backlog entries the request names (see
  Dependencies).

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
- [ ] A completed reviewer's full report is available to the parent on demand, while the
      parent's context gains only the disposition and a locator — measured as a
      before/after character count of what the MAP returns per reviewer, against Task
      239's E3 baseline of 40–60k characters.
- [ ] A reviewer cannot write anywhere but its designated report location, and gains no
      broader filesystem or command reach than it has today.
- [ ] A phase cannot close silently when a reviewer's report is absent or unreadable:
      the absence is surfaced and blocks, fail-closed.
- [ ] Every reviewer in every MAP family behaves identically under the new contract —
      no family is left on the old return shape.
- [ ] The four backlog entries this supersedes or contradicts are each resolved:
      retired, amended, or explicitly left standing with a reason.

## Original Estimate
**Effort**: 2-3 days
**Complexity**: Medium
**Dependencies**: Task 241 (discharged — see Dependencies)

## Major Milestones
1. **Contract settled**: the return shape, the report location scheme, and the
   fail-closed behaviour on a missing report are decided and written down before any
   code exists.
2. **Write path exists and is confined**: reviewers can emit a report through the
   sanctioned path and through nothing else.
3. **All ten reviewers converted**: every reviewer definition emits through the new path
   and returns the short shape; no reviewer straddles both contracts.
4. **Backstop question settled**: the Task 239 SubagentStop capture is either retained as
   a backstop with a stated cost, or removed with a stated argument for why voluntary
   capture is sufficient.
5. **Backlog reconciled**: the four related entries are dispositioned.

## Risk Assessment
### High Priority Risks
- **Voluntary capture is weaker than automatic capture**: hook-based capture fires even
  for a reviewer that says nothing; agent-contract capture depends on the reviewer
  actually calling the helper. This makes the existing High-priority failure mode "a
  phase can close with every reviewer capture-absent" *more* likely, not less. The
  backlog entry names this explicitly and says do not design past it.
  - **Mitigation**: the missing-report check is fail-closed and is a required part of
    the design, not an afterthought; retaining the Task 239 SubagentStop capture as a
    backstop is one candidate answer, at the cost of the simplification it would
    otherwise buy. Decide in design, not by default.
- **Reviewer tool grants must widen before they narrow**: five of the ten reviewers have
  no `Bash` at all today and five have it unrestricted (including
  `cwf-security-reviewer-changeset`, which consumes the untrusted diff). Granting the
  helper to all ten only reduces surface if Task 241's agent-scoped allowlist is
  genuinely the narrowing layer.
  - **Mitigation**: treat the allowlist rule and the grant as one change, verified
    together; a grant that lands without its narrowing rule is a regression.
- **The undocumented-harness-surface dependency**: `agent_id`/`agent_type` are
  undocumented. If a future build stops supplying them, every call reads as main-agent
  and `AgentScope` abstains — failing **open** despite being declared fail-closed.
  - **Mitigation**: carried limitation from Task 241, already recorded in
    `.cwf/docs/tool-check-rules.md`; re-confirm after any harness upgrade. This task
    inherits the limitation rather than adding to it, but must not obscure it.

### Medium Priority Risks
- **The injection surface moves rather than disappears**: the report quotes the
  untrusted diff and is now a file the parent later reads.
  - **Mitigation**: the gain is that the parent reads it deliberately and selectively
    rather than unconditionally; the design must state how the parent reads it and
    under what trust assumption. Do not claim the surface is removed.
- **Ten definitions drifting apart**: a per-file contract edit across ten agent
  definitions invites one being missed or worded differently.
  - **Mitigation**: single shared source for the contract wording, referenced rather
    than duplicated where the agent-definition format allows; otherwise a mechanical
    check that all ten agree.
- **Path collisions between concurrent runs**: if the helper owns path construction it
  must carry run identity, or two concurrent reviews overwrite each other.
  - **Mitigation**: this is the substance of one of the backlog entries being
    reconciled; settle it as part of the location scheme, not afterwards.

## Dependencies
- **Task 241 (multi-check PreToolUse hook plugin architecture) — discharged
  2026-08-16.** The evidence probe confirmed a subagent Bash call carries top-level
  `agent_id` **and** `agent_type` (a plain `[A-Za-z0-9_-]+` token) and a main-agent call
  carries neither; field names and presence only were recorded. See Task 241
  `f-implementation-exec.md`, M-2. Task 241 also pulled DD7 forward, so `AgentScope`
  abstains without a well-formed `agent_type` — this task's first allowlist rule
  therefore cannot lock the main agent out of Bash on the same commit.
- **Task 239** owns the SubagentStop capture path this task may retain or remove, and
  the E3 measurement the first success criterion is measured against.
- **Backlog entries to reconcile** (the request names all four):
  - "Fresh-session exec-review-redaction spike and gated `--dir` retirement" — largely
    moot if the report never transits the parent, but its gated `--dir` decision (D2)
    still needs settling.
  - "Make the exec-review capture path unique per concurrent run" — the helper owns path
    construction, so it can carry run identity by construction.
  - "Align reviewer tool grants within each MAP family so the tools prefix caches" —
    that entry argues to align *downward* (strip `Bash`); this needs it *upward* on all
    ten. The two contradict and whoever takes either must settle both. If Task 241's
    hook is the narrowing layer, that entry reduces to its 1667-token schema question
    alone.
  - The Task 239 SubagentStop capture's possible redundancy — see the named risk above
    before assuming it.

## Constraints
- Reviewers get no `Write` tool and no general filesystem access; the write path is a
  single narrow helper grant.
- The helper is a CwF helper script: Perl, core modules only, `use utf8;`, recorded in
  `script-hashes.json` with recorded permissions as an upper bound.
- `.claude/settings.json` is the sanctioned home for the grant, written only via
  `cwf-claude-settings-merge` — which currently fails under the Bash-tool sandbox
  (`EBUSY` on rename onto a bind mount, open High-priority bugfix in the backlog). Plan
  for that friction; do not fix it here and do not route around it by disabling the
  sandbox reflexively.
- Ten agent definitions are session-cached: contract changes are not live in the running
  session and can only be behaviourally verified in a fresh one.

## Open Decisions
- Where does a report live, and what names it? Does the helper construct the path
  entirely (carrying run identity by construction), or does the caller supply part of it?
- What exactly is the return shape's contract — is `report:` an absolute path, a path
  relative to a known root, or an opaque token the parent resolves?
- Is the Task 239 SubagentStop capture retained as a backstop, or removed? What is the
  fail-closed behaviour when `disposition:` arrives with a `report:` path that does not
  exist — block the phase, re-run the reviewer, or something else?
- Does the parent read the report eagerly, on demand, or only on a non-clean
  disposition? This is what decides whether the context saving is real in practice.
- How is the contract wording shared across ten agent definitions without ten copies?
- Does the same contract apply to the five plan reviewers (which reduce into a
  plan-review synthesis) as to the five changeset reviewers (which end with a
  machine-parseable verdict block), or do the two families need different shapes?
- Is the gated `--dir` decision (D2) settled here or left to its own entry?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

**Verdict: no decomposition.** Only one signal fires. The three concerns — helper, agent
contracts, grant/allowlist — are not independently shippable: a helper with no callers
saves nothing, and converted reviewers with no helper are broken. Splitting would create
an intermediate state where reviewers straddle two contracts, which is worse than the
single change. The backlog reconciliation is bookkeeping that follows the outcome rather
than a separable concern.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 243
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The goal was delivered; none of the three named deliverables was built. No
`review-report-write` helper, no settings grant, no two-line return contract — the
SubagentStop hook already held the full report at stop time, so the reviewer never needed
a write path. Delivered instead as *capture-then-block re-emit* (Alternative A).

Against the five success criteria: (1) mechanism yes, benefit **unproven** — net ≈ zero,
confounded; (2) **exceeded** — reviewers gained no tools at all; (3) met — fail-closed
reconcile; (4) met in code, plan family unverified live; (5) met — all four entries
dispositioned. One day against a 2–3 day estimate, because the estimated work was not done.

## Lessons Learned
- **The goal was owner-owned and holding it verbatim was right, but the mechanism it named
  was a hypothesis.** Recording all three deliverables in this file is what made it
  possible to state clearly, later, that they were dropped and why. A lossy paraphrase
  here would have let the substitution pass unnoticed.
- **Two of the three high-priority risks were discharged by design, not by mitigation.**
  "Voluntary capture is weaker than automatic capture" and "tool grants must widen before
  they narrow" both evaporated once capture stayed automatic and nothing was granted. A
  risk register entry can be closed by removing its surface.
- **The decomposition verdict (no split) held.** The three concerns really were not
  independently shippable — and two of them ceased to exist.
