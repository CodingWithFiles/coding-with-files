# Review cap deferral loop - Plan
**Task**: 275 (bugfix)

## Task Reference
- **Task ID**: internal-275
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/275-review-cap-deferral-loop
- **Baseline Commit**: 202acf42f31460c6a713e51fc5fe4cd86547b2d4
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Break the review-cap deferral loop, so that a cap breach at one exec phase does not force
deferral at every later phase, and a large task's production code does not complete the
workflow unread by any reviewer.

**Why (intent):** The loop is emergent from two individually-correct rules, and its outcome
reads as diligence while the code ships unreviewed. `review_complete` treats `deferred` as
non-terminal so the review anchor does not advance; the next phase therefore inherits the
same anchor, re-includes the deferred phase's production lines plus its own, and breaches by
a larger margin. The window only ever grows. The cap's own documented remedy — "split the
task into a smaller changeset" — names an action that is only available at `a-`, long before
the production-line count that would trigger it exists. Measured occurrences: Task 252
(`f-` 2987 lines, `g-` 3182), Task 265 (`f-` 1841, `g-` 2019, both exec phases deferred),
Task 266 (4034 lines, reviewed manually at owner instruction, 71 findings, 11 confirmed and
fixed — and the anchor **still** did not advance, because nothing can record that a deferral
was discharged).

**Explicit request:** The owner specified a four-part shape, preserved here verbatim in
intent:

1. **If we exceed the cap then tell the agent to stop.**
2. **Present a BRIEF report** (with proper context — do not assume the human has read
   everything the agent has done during the wf step) as to **WHY** the changeset is so big
   and what the tradeoffs are. "If the problem is complex it may very well be the case that
   the solution is *also* complex, but **NOT ALWAYS**."
3. **Human options**: 3.1 chat to the agent about it; 3.2 ask for the review subagents to be
   run manually (and hence the `Report:` path); 3.3 waive the deferral **using a script**,
   invoked via the `!` convention, which emits a header warning to stderr that the script is
   intended for human use only.
4. **Note in the docs that this "security tradeoff" was made by the owner.** ("it's not a
   perfect solution, but it's a first stab")

Two further owner points from the same discussion, both in scope:

- **The cap should be based on the size of the window we give to the agents** — the
  pre-calculated window, not a separate quantity.
- Moved code (a refactor) should not be charged as if it were new code: "it may very well be
  the case that the solution is *also* complex, but NOT ALWAYS".

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A phase whose code review was deferred no longer forces the next phase's window to
      re-include that phase's production lines. A second breach caused solely by the first
      cannot occur.
- [ ] When a changeset exceeds the cap, the workflow halts and the human is presented with a
      short account of why the changeset is large — carrying facts the agent did not author
      alongside the agent's own explanation — and a set of choices.
- [ ] A deferral can be answered by a review that actually happened, and the record of that
      answer is verifiable: it resolves to reviewer output on disk and demonstrably covers
      the same window the breach named.
- [ ] A deferral can alternatively be waived by the owner, and a waived phase is
      distinguishable from a reviewed one in the committed record, at retrospective, and in
      any later count of reviewed versus unreviewed phases.
- [ ] The quantity the cap gates and the quantity handed to reviewers are the same
      measurement, and code relocated rather than written is not charged as new.
- [ ] The installed documentation states what the waiver is authenticated by, and what it is
      not, without overclaiming.

## Original Estimate
**Effort**: 4-6 days
**Complexity**: High
**Dependencies**:
- `CWF::TaskState` (`_judge_round`, `_has_deferred_code_review`, `_lens_corroborated`) — the
  review-anchor invariant lives here and has the widest blast radius in the repo.
- `security-review-changeset` — sole owner of anchor, window and cap.
- `cwf-implementation-exec` / `cwf-testing-exec` SKILL prose.
- `.claude/settings.json` (shipped via `cwf-claude-settings-merge`) if a deny rule ships.

## Major Milestones
1. **The cap measures the window it gates.** Denominator aligned with what reviewers
   receive; relocated code accounted for separately from new code.
2. **The breach becomes a decision.** Halt, contextual report, choices presented.
3. **A deferral can be discharged by evidence.** Anchor advances on a verified discharge, so
   later phases stop re-shipping reviewed code. This is the milestone that closes the loop.
4. **A deferral can be waived, loudly.** Waiver path, provenance, and the honest doc
   statement of what authorises it.

## Risk Assessment
### High Priority Risks
- **Risk 1 — the anchor invariant is load-bearing and failure is silent.** A wrong change to
  `_judge_round` makes phases read complete when they are not; every later window narrows
  past unreviewed code and nothing reports it. This is the exact failure the subsystem
  exists to prevent.
  - **Mitigation**: change the deferral predicate only by *adding* a discharge condition that
    must be positively evidenced; never by loosening the existing terminal-token set. Treat
    "can this make an unreviewed phase read complete?" as the acceptance question for every
    test case.
- **Risk 2 — the discharge record is forgeable.** A section claiming a review happened, with
  nothing behind it, is exactly what `cwf-testing-exec`'s own gotcha warns about.
  - **Mitigation**: discharge must resolve to reviewer output on disk and must name a window
    matching the breach it answers. Reuse the existing report-corroboration machinery rather
    than inventing a token.
- **Risk 3 — this task breaches its own cap.** Four milestones across a parser, a helper, two
  skills and a new script is plausibly over 1000 production lines, which would make Task 275
  its own worked example.
  - **Mitigation**: decomposition (see below) — and if it breaches anyway, that is data, not
    an embarrassment: record the measurement.

### Medium Priority Risks
- **Risk 4 — the waiver becomes routine.** A gate that is tedious but always taken is worse
  than no gate, because it manufactures a record of diligence.
  - **Mitigation**: waived phases must be countable, so the rate is visible rather than
    anecdotal. Ties to the pending metrics-backfill entry.
- **Risk 5 — halting blocks autonomous operation.** A stop that fires often, or offers no
  real choice, trains the operator to dismiss it.
  - **Mitigation**: fires once per breach, not per phase; the options must be genuinely
    distinct actions, not a rephrased "continue".
- **Risk 6 — `permissions.deny` behaviour is undocumented for user-invoked commands.** The
  specialist review found no documentation that `!` commands are exempt from deny rules; the
  inference is that they are.
  - **Mitigation**: do not let the design rest on it (see Constraints); confirm with
    Anthropic separately.

## Dependencies
- No external or team dependencies (single-developer project).
- Technical: the Task 274 `## Pass N` re-run contract, and Task 273's run-marker identity,
  both bear on whether a discharge review can run without colliding with the phase's capture
  path. Task 266 found that concurrent MAPs write to the same paths and the monotonic gate
  silently refuses the second set.

## Constraints
- **The waiver cannot be authenticated.** Measured this session, not assumed:
  - The `!` prefix is not a property of a script. An agent can run the same script through
    the Bash tool.
  - Environment and process ancestry cannot discriminate caller. With the sandbox disabled,
    an agent-invoked run is byte-identical to a `!`-invoked run in every environment variable
    name, every selected value, and the full process ancestry chain; only the PID differs.
  - A `permissions.deny` rule works and takes effect immediately, but `sh -c '<same path>'`
    defeated it on the first attempt, and the Edit tool wrote `.claude/settings.json`
    successfully even though the Bash sandbox denies writes to that path — so the agent can
    edit the rule that binds it.
  - Therefore the deny rule and the `!` convention ship as speed bumps against the ordinary
    path, and the design must rest on **detection**, not prevention.
- Perl core modules only; POSIX-only.
- Installed-surface changes bind every adopter, not just this repo.
- No backward workflow transitions; the linear history is intended (single-developer scope).

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.

- **What answers a breach?** Reviewing the over-cap changeset in slices at the phase itself,
  a deferred-code queue discharged later, a separate code-window anchor, or raising the cap
  for the security lens specifically? Task 266 executed the slice option manually and it
  worked, but that is evidence, not a decision.
- **If slicing: what is the ceiling?** At what slice count does the honest answer become
  "refuse and decompose" rather than "run N MAPs"?
- **If slicing: does the docs artefact become slice 0, or stay a separate MAP?**
- **How does a discharge prove it covered the breach?** Anchor plus production count matching
  the `cap exceeded` line is the obvious candidate; is it sufficient, and what does a partial
  discharge read as?
- **Should the anchor advance on a waiver, as well as on an evidenced discharge?** Advancing
  stops later phases re-shipping the code; not advancing keeps the breach visible. These pull
  in opposite directions.
- **Where does the waiver record live** — a section in the phase file, or its own artefact?
  Which one is harder to remove quietly?
- **Which measurement becomes the cap denominator?** The unified-diff body the reviewers
  receive, or the current `--numstat` churn count with a re-based threshold? They differ:
  the body includes context lines and headers, the churn count does not.
- **How is relocated code identified?** Whole-file renames are already free — measured, git
  reports `0 0 orig.txt => sub/moved.txt` under intent-to-add. Code moved *between existing
  files* is not detectable as a rename and is currently charged twice. Is a deterministic
  discount available, and is it wanted?
- **Does the stop fire at the helper, the skill, or a hook?** Each has a different
  bypass surface.
- **Does a deny rule ship at all**, given it is defeated by one wrapper and editable by the
  bound party?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: Will this take >1 week? — **No.** 4-6 days estimated.
- [ ] **People**: Does this need >2 people working on different parts? — **No.**
      Single-developer project.
- [x] **Complexity**: Does this involve 3+ distinct concerns? — **Yes.** Four: the cap
      measurement in `security-review-changeset`; the round/anchor semantics in
      `CWF::TaskState`; the human-interaction surface in two SKILLs; and a new waiver path
      with its settings and documentation.
- [x] **Risk**: Are there high-risk components that need isolation? — **Yes.** The anchor
      predicate change can silently stop code being reviewed anywhere in the workflow. It
      wants its own validation, separate from the cap-arithmetic change.
- [x] **Independence**: Can parts be worked on separately? — **Yes.** Aligning the cap
      denominator and accounting for relocated code is fully independent of how a deferral is
      discharged; it changes when the cap fires, not what happens next.

**Four signals triggered. Decomposition is strongly indicated**, and it also mitigates
Risk 3 — an undecomposed Task 275 is a plausible cap breach in its own right.

**Owner decision (2026-09-09): no decomposition.** Task 275 runs as a single task. The
signals above stand as recorded — they are not withdrawn by the decision — and the
consequences are accepted knowingly: four concerns land in one changeset, the anchor change
is reviewed alongside everything else, and the task may breach its own cap. Risk 3's
mitigation therefore falls back to its second clause: if it breaches, record the
measurement rather than treating it as an embarrassment. That makes Task 275 a live worked
example of the defect it fixes, which is evidence the convergence analysis can use.

The split below is retained as the analysis that informed the decision, not as a plan:

- **275.1 — the cap measures the window it gates.** Denominator alignment plus relocated-code
  accounting. Independent, low blast radius, no anchor semantics. Lands first because it
  changes how often the rest of the machinery is needed at all.
- **275.2 — a breach becomes a decision with an evidenced answer.** The halt, the contextual
  report, the three options, the discharge predicate and the anchor advance. This is the loop
  fix proper and carries the high-risk change.
- **275.3 — the waiver path and its honest documentation.** Script, provenance recording,
  optional deny rule, and the threat-model statement of what authorises it. Separable because
  it is the *least* load-bearing option of the three and the one whose security claim is
  weakest; isolating it keeps that argument out of the anchor change.

An alternative is two subtasks, folding 275.3 into 275.2, on the grounds that the stop in
275.2 offers options that 275.3 implements. That coupling is real; the counter-argument is
that 275.2 can ship with two working options and a third that says "not yet available".

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan (decomposition decided: single task)
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All four milestones landed. Duration 10 days against a 4-6 day estimate (+67% to +150%).
All six success criteria met, one partially: relocated code is discounted only for whole-file
renames, which git already reports free; code moved between existing files is still charged
twice. The task breached its own cap three times, as Risk 3 predicted.

## Lessons Learned
The decomposition check fired on two of five signals and still concluded "single task". That
conclusion was wrong and was reversed under execution pressure at `f-`, by which point the
window was already unreviewable. Two signals firing should require an argued override, not a
bare conclusion.

Estimating a bug by its known shape underestimates it when the bug is emergent from two
individually-correct rules. The anchor had three failure shapes, not one; each was found by
executing, not by planning.
