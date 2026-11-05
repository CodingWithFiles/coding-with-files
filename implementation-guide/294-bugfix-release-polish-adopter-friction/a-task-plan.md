# release polish adopter friction - Plan
**Task**: 294 (bugfix)

## Task Reference
- **Tracker ID**: internal-294
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/294-release-polish-adopter-friction
- **Baseline Commit**: 879ae074e76f8f64d487ca2ba9145bde6653d704
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Clear the adopter-visible defects a release would otherwise ship, so the next tag does not
carry them into adopters' repositories and history.

**Why (intent):** a release is imminent. These defects are seen by adopters, not only by
CwF's maintainer: wrong data in their git history, false-green artefacts, stray files in
their worktree, garbled output, and two disagreeing status-lookup functions.

**Explicit request:** the owner chose the backlog items 1–5 from the triage, with item 4
widened at plan time (owner decision, below):
1. `cwf-checkpoint-commit hardcodes a stale model attribution and does not wrap the why-text`
2. `g-testing-exec template ships a placeholder row reading PASS`
3. `Reviewer agents write experiment scaffolding into the project root`
4. `Audit atomic_write_text callers for the bytes-vs-text contract` — this replaces the
   Task 219 "Incidental" `Wide character in print` line. That line is stale: Task 260
   fixed the named call site, and `t/plan-mechanical-check.t:434` guards it.
5. `status_percent and status_to_percent disagree on case handling; one silently reports 0%`

Also retire two stale backlog entries: `Status value mismatch: planning-phase skill
templates suggest 'Planning'…` (no skill emits `Planning` now, and the templates default to
`Backlog`), and the Task 219 Incidental line.

**Scope decision (owner, 2026-10-04):** item 4 was widened from the stale single-site line
to the 8-caller `atomic_write_text` audit.

## Success Criteria
- [ ] A checkpoint commit made through the shipped helper names the model that actually
      did the work, in the project's `Co-developed-by: <AI-Model-Name> <model-id>` form. It
      never carries a hardcoded model and never commits without an attribution. Its body
      lines respect the commit-message wrap width.
- [ ] A freshly created task's wf files contain no cell or field that reads as a verdict
      (`PASS`, a tick) before the phase has run.
- [ ] A Bash-holding reviewer agent is bound by a stated rule to put any file it creates
      outside the worktree. A review round leaves `git status` unchanged.
- [ ] Every `atomic_write_text` caller writes non-ASCII text (paths, descriptions, model
      report text) as correct UTF-8, with no `Wide character` warning. The text/bytes
      contract is stated once and is consistent across callers.
- [ ] Exactly one status-string-to-percentage lookup exists, with one documented
      case-policy, and a caller can tell an unrecognised status from a 0% status.
- [ ] `prove -r t/` passes and `cwf-manage validate` is clean on the task branch.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 0.5 h · c Design: 1 h · d Implementation plan: 0.5 h
- e Testing plan: 0.5 h · f Implementation: 3 h · g Testing: 1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 7.5 h
**Complexity**: Medium (five independent small fixes; item 4 carries the one real design choice)
**Dependencies**: none external

## Major Milestones
1. **Attribution and template fixes**: items 1 and 2 shipped with tests.
2. **Reviewer scratch discipline**: item 3 rule in force for every Bash-holding agent.
3. **Encoding contract settled**: item 4 decision taken and applied to all callers.
4. **Single status lookup**: item 5 converged; suite and validate green.

## Risk Assessment
### High Priority Risks
- **Item 4 double-encoding**: if `atomic_write_text` changes to a text contract, any caller
  that already passes bytes (`plan-mechanical-check` does, since Task 260) silently
  double-encodes.
  - **Mitigation**: take the contract decision deliberately in design. Enumerate every
    caller's current argument type before changing anything. Add a non-ASCII round-trip
    test per caller class.
- **Item 1 breaks every existing caller**: the owner's decision makes the attribution a
  required argument, so every documented invocation, skill and test that calls
  `cwf-checkpoint-commit` without it now fails.
  - **Mitigation**: find all invocation sites (skills, `.cwf/docs`, tests) and update them
    in the same change. Fail loudly with a usage message that names the missing flag.

### Medium Priority Risks
- **Item 3 is prose-enforced only**: an agent can ignore a rule, so it changes behaviour
  without guaranteeing it.
  - **Mitigation**: state the rule where every Bash-holding agent reads it. Record the
    advisory nature openly rather than claim prevention.
- **Hash-tracked files**: most touched files are in `script-hashes.json`, so hashes and
  permissions need refreshing. This task's own baseline already showed permission drift.
  - **Mitigation**: refresh through the documented hash-update path. Restore recorded
    modes after editing. Validate after each phase.
- **Item 5 sentinel change**: changing `status_percent`'s unknown-status return from `0`
  could break arithmetic in the aggregators.
  - **Mitigation**: audit call sites (StatusAggregator::Core, status-aggregator-v2.0/v2.1,
    TaskState) before choosing the sentinel.

## Dependencies
- Item 1 policy: `docs/conventions/commit-messages.md` § "AI Attribution" (kernel-style
  `Co-developed-by:`, never `Co-Authored-By:`, never an AI `Signed-off-by:`).
- Item 3 target: `.cwf/docs/skills/cwf-agent-shared-rules.md`. Bash-holding agents today:
  the security changeset reviewer and four plan-review lenses.

## Constraints
- Perl core modules only. No heredocs or inline scripts.
- Owner decision already taken for item 1 (Task 289.1): attribution becomes a required flag
  and the helper refuses to commit without it. Restated because it is a decision, not
  rationale.
- Never smooth a sha256 violation. Fix permission drift on sight.

## Open Decisions
- Item 1: how does the calling model learn its own name and id to pass? It needs a stable
  documented source, since the helper itself cannot know.
- Item 1: should the wrap be applied to caller-supplied why-text by the helper (reflow), or
  should over-long lines be refused?
- Item 2: what should replace the `PASS` cell: blank, `—`, or a named non-verdict token?
  Do the sibling templates share the pattern?
- Item 3: does the rule bind only Bash-holding agents, or every agent, and where does an
  agent get the scratch path (the injected context, or a resolver)?
- Item 4: should the contract stay bytes (callers encode) or become text (the sub
  encodes)?
- Item 5: which implementation survives? `status_to_percent` has no production caller, only
  `t/workflowfiles.t`. What is the unknown-status sentinel: undef, or a two-value return?

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No (~7.5 h)
- [ ] **People**: Does this need >2 people? No
- [x] **Complexity**: 3+ distinct concerns? Yes — five independent defects
- [ ] **Risk**: High-risk components needing isolation? No — item 4's contract choice is the
      only real risk, and it is contained to one sub and its callers
- [x] **Independence**: Can parts be worked separately? Yes

Two signals are triggered, but no subtasks: each item is small (S to S–M). Subtask overhead
(a full a–j set per item) would exceed the work. The owner asked for one release-polish
task. Each fix stays separable in the exec log.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five items shipped; backlog entries retired. 1.0 active hours against 7.5 estimated. See `j-retrospective.md`.

## Lessons Learned
The two scope widenings (all shipped commit text; a caller audit) were right: the audit is what reached `cwf-claude-settings-merge`.
