# Simplicity reviewer questions the premise - Plan
**Task**: 242 (bugfix)

## Task Reference
- **Task ID**: internal-242
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/242-simplicity-reviewer-questions-the-premise
- **Baseline Commit**: 94bf26b6dce93a56110b345a3daa49d9987447c7
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Make `cwf-plan-reviewer-improvements` answer the half of its mandate it currently never
answers: whether the thing being planned should exist at all.

**Why (intent):** The reviewer has a two-part mandate. For `design` it is asked "Is the
architecture as simple as possible? Are there unnecessary components, layers, or
abstractions? Could the design achieve the same result with fewer moving parts?" It
reliably answers the *reuse* half and effectively never answers the *premise* half. Two
independent measurements say so: sibling project E semantic search over the session corpus returned 25
results for simplification recommendations and outcomes, every one a preamble or process
narration ("I'll review the design plan for improvements (simplicity, minimal
components)"), recurring verbatim May–July 2026 across four projects; and on disk across
240 tasks, 17 `c-design-plan.md` files mention "simplif" at all, 1 ties a simplification to
a review. The one improvements finding that reached the backlog (Task 237,
`check_realpath_contained` duplicated against `CWF::Common`) is a duplication finding —
the reviewer working, on the half it does answer.

The worked example is Task 241: a 347-line hook became 1,743 lines across five files to
gain a plugin architecture whose second plugin ships `ACTIVATION_DEFAULT => 'off'` with no
rules and no config directory. Available and unconsidered: register a second PreToolUse
hook script and let the harness compose — the house pattern, used by `Stop` (two scripts)
and `UserPromptSubmit` (two commands) in `.claude/settings.json`, and chosen by *that same
design* at DD9 for the payload capture. DD1 asserted the plugin unit with no alternative
recorded; DD9 reached for a second script nine decisions later. Five reviewers saw that
document; none raised it. Two of the task's own tests (TC-17 matcher starvation, TC-20
alarm leak) defend hazards that exist only because the checks now share one process and
one partitioned budget.

The reviewer is not forbidden from proposing an alternative — it holds `Read`, `Grep`,
`Glob`, `LSP` and `Bash`. It is *anchored*: it receives `{plan_file_path}` and
`{plan_type}` only, so the requirements the design claims to satisfy are not in front of
it; it reviews an advocacy document whose trade-offs argue *how*, not *whether*; and
"Be concise — report only actionable findings" points away from premise rejection, since
"Delete DD1–DD13" does not read as an action item beside twelve argued paragraphs.

**Explicit request:** "address the backlog item about the simplicity checks in the
subagent being ineffective" — `BACKLOG.md`, "Simplicity reviewer never questions the
premise — invite alternatives and give it the requirements" (Priority: Very High,
Task-Type: bugfix). That item names four changes, three asserted and one explicitly left
open to be weighed:

1. **Give it the requirements.** Pass `b-requirements-plan.md` (and for `implementation`,
   the design) alongside the plan under review, so "what is the smallest thing that
   satisfies these?" is answerable without a detour.
2. **Actively invite alternatives**, in the agent body, for both the requirements and the
   existing plan set: it is encouraged to look for a simpler approach than the one written
   down, including approaches nobody proposed, and including existing mechanisms elsewhere
   in the repo or the host tooling.
3. **Name premise rejection as a valid, expected outcome.** "This should not be built",
   "this belongs in an existing component" and "the status quo already covers this" are
   findings, not out-of-scope opinions. Say so explicitly, since nothing currently does.
4. **Consider inverting the input entirely** — hand it the requirements and the codebase
   and ask it to produce the simplest design that satisfies them, with the REDUCE comparing
   that against the authored design. The item marks this "worth weighing against the three
   above, not assumed", so it enters this task as an open decision, not a deliverable.

The item also records a warning to honour: requiring the *author* to write a "minimal
alternative considered" section into the design is the obvious-looking fix and is likely
to fail, because the anchored party writes the strawman.

**Added by the owner after the item was written** (verbatim): "also make sure the
simplicity checks should always consider the tradeoffs while also remembering the in
general simpler systems tend to have less ongoing costs."

This is a fifth change, and it constrains changes 2 and 3 rather than standing apart from
them. A reviewer that is told premise rejection is expected, and nothing else, argues for
whichever option has fewer parts today. What is wanted is a reviewer that weighs the
trade-offs of the simpler alternative against the authored one **and** carries a standing
prior that simpler systems generally cost less to keep running — maintenance, comprehension,
failure modes, and the cost of the next change — so that ongoing cost counts on the ledger
rather than being invisible next to a one-off build cost. It is a thumb on the scale, not a
rule that fewer parts always wins; a simpler design with a genuinely worse trade-off should
still lose, and the reviewer should say why.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] The improvements reviewer can judge "what is the smallest thing that satisfies
      these requirements?" from what it is handed, without going to find the prior-phase
      artefacts unprompted.
- [ ] Its mandate states that rejecting the premise — should not be built, belongs in an
      existing component, status quo already covers this — is an expected finding class,
      and that proposing an approach nobody wrote down (including host-tooling and
      in-repo mechanisms) is invited.
- [ ] Replayed against Task 241's `c-design-plan.md`, the reviewer raises the
      premise-level alternative it missed (compose by registering a second hook script
      rather than building a plugin layer) in a majority of repeated runs; the same replay
      against the unmodified reviewer is recorded first as the baseline.
- [ ] Replayed against a design plan whose premise is sound, the reviewer does not
      manufacture a premise objection — the change adds a finding class, not noise on
      every task.
- [ ] When the reviewer proposes a simpler alternative it states the trade-off against the
      authored approach rather than asserting fewer parts as self-evidently better, and it
      weighs ongoing cost — maintenance, comprehension, failure modes, cost of the next
      change — not just cost to build.
- [ ] No change asks a plan's *author* to argue against their own plan.
- [ ] The evidence for each replay above survives as an artefact on disk, not as a
      recollection in the task file.

## Original Estimate
**Effort**: 1-2 days
**Complexity**: Medium — the edit surface is small (one agent definition, one skill doc);
the difficulty is verifying a stochastic reviewer got better rather than wordier.
**Dependencies**:
- `.claude/agents/cwf-plan-reviewer-improvements.md` — the agent body (shipped to
  installs verbatim; `.claude/agents/cwf-*.md` are the source, symlinked from
  `.cwf-agents/` at install per `INSTALL.md`).
- `.cwf/docs/skills/plan-review.md` — the MAP/REDUCE contract, the core prompt template
  shared by improvements/robustness/security, and the misalignment template that already
  demonstrates a per-column extra input.
- Task 241's `c-design-plan.md` and `b-requirements-plan.md` as the regression fixture.
- Related but **not** blocking: the backlog item "Plan-review reviewer output is never
  persisted". This task must capture its own replay evidence regardless.

## Major Milestones
1. **Baseline the miss**: replay the *unmodified* improvements reviewer against Task 241's
   design plan, repeated runs, evidence captured. Establishes that the miss reproduces and
   is not a one-off.
2. **Decide the shape**: weigh the three asserted changes against the inverted-input
   variant (independent baseline design vs critique of an advocacy document), and settle
   which prior-phase artefacts each `plan_type` receives and who resolves their paths.
3. **Revise the reviewer**: agent body and caller inputs changed together, in the shape the
   existing reviewers already use.
4. **Re-replay and compare**: same fixture, same repetition, plus a sound-premise control;
   compare against the milestone-1 baseline.
5. **Record**: the harness property that agent definitions are session-cached, and whatever
   the comparison showed, written where the next person looking at reviewer effectiveness
   finds it.

## Risk Assessment
### High Priority Risks
- **Verification is the hard part, not the edit.** Plan-reviewer output is never persisted
  (its own backlog item), so "did the reviewer get better?" has no standing evidence
  trail. A change that feels right and does nothing is the default outcome here — that is
  precisely how the original defect survived 240 tasks.
  - **Mitigation**: baseline before changing (milestone 1), fixed fixture, repeated runs,
    artefacts on disk under the task scratch dir. Treat a single passing run as noise.
- **Overcorrection into noise.** A reviewer told that premise rejection is expected may
  produce a premise objection on every task. An author who learns to skip the improvements
  column is worse off than one who gets a reuse finding.
  - **Mitigation**: the sound-premise control replay is a success criterion, not an
    afterthought; weight the mandate wording toward "when warranted", and judge the change
    on both fixtures together.
- **Effectiveness is stochastic.** Neither a passing nor a failing replay proves the
  general case; the fixture is one document and the reviewer that missed it was reading a
  document written to persuade.
  - **Mitigation**: state the limit in the testing plan rather than overclaiming; prefer
    a criterion phrased over repeated runs to one phrased over a single run.

### Medium Priority Risks
- **Agent definitions are session-cached** — edits to `.claude/agents/*.md` are not live in
  the running session. A replay in this session reads the *old* definition and will be
  misread as "the fix did nothing".
  - **Mitigation**: run the post-change replay in a fresh session; note it in the testing
    plan so the g phase does not stumble into it.
- **Input growth costs tokens on every plan review, on every task.** Passing requirements
  plus design to a column that runs 4–5 wide, every plan phase, is a recurring cost.
  - **Mitigation**: weigh at design; consider whether the extra input is scoped to the
    columns that can use it rather than added to the shared core template.
- **Scope creep into the sibling reviewers.** Misalignment, robustness and security have
  the same anchoring, and "while we are here" is how this becomes a five-agent change.
  - **Mitigation**: it is an open decision below, to be answered deliberately — the
    backlog item is scoped to improvements.

## Dependencies
- No external or team dependencies; the change is confined to this repo's own reviewer
  definitions and the skill doc that calls them.
- Verification depends on being able to run the reviewer against a checked-in fixture —
  Task 241's plan files, which are on `main` as of the baseline commit.

## Constraints
- The reviewer must remain in the same shape as its four siblings: one agent definition,
  invoked from the plan-review MAP, reporting prose into the REDUCE. This task fixes a
  reviewer; it does not redesign plan review.
- Any new input must be resolvable from what the caller already knows (task number and
  plan type); a bugfix task's step set has no `b-requirements-plan.md`, and several task
  types omit other phases, so "the requirements file" is not guaranteed to exist.
- The house prohibition applies to this task's own reasoning: prefer the smallest change
  that achieves the goal, and record the alternative considered — a fix for premise
  blindness that itself asserts a mechanism with no alternative recorded would be a
  self-refuting artefact.
- Agent bodies ship verbatim to installed projects; wording must not assume CWF's own
  repo layout.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Three asserted changes, or the inverted input? Does the reviewer critique the authored
  plan with better context, or independently produce the simplest design satisfying the
  requirements and let the REDUCE compare? The backlog item leaves this open explicitly.
- Which prior-phase artefacts does each `plan_type` receive — requirements for `design`,
  requirements+design for `implementation`, and what does `requirements` itself get (the
  task plan)?
- Who resolves those paths: the caller (skill-side, like `{alignment_set_file}`), a
  deterministic pre-MAP helper (like `alignment-resolve` / `best-practice-resolve`), or
  the agent itself from the plan path?
- What happens when the artefact does not exist for this task type — silently absent,
  or explicitly stated to the reviewer so a missing input never reads as "no
  requirements"?
- Does the extra input join the shared core prompt template, or does improvements get its
  own template the way misalignment does?
- Does this change apply to the improvements column only, or to the sibling plan
  reviewers that share the same anchoring?
- How strongly is the "simpler systems generally cost less to run" prior weighted, and
  where does it live — the improvements agent body alone, or a shared statement the
  changeset-phase improvements reviewer draws on too?
- Is the same anchoring present in the *exec-phase* `cwf-improvements-reviewer-changeset`,
  and is it in scope here or a separate item?
- How is the fix verified given plan-reviewer output is not persisted — an ad-hoc capture
  scoped to this task, or does this depend on the separate persistence item first?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — no, 1–2 days.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — no.
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition — borderline: reviewer inputs, mandate wording, and verification method. They are not separable; the verification exists to judge the other two.
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition — no; the risk is verification quality, not blast radius.
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition — no.

**Result**: 1 signal triggered. No subtasks — the edit surface is two files and the work
is one indivisible question.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 242
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All seven success criteria met. The reviewer receives prior-phase plans via a caller-side
enumeration (`plan-review.md` § 0d); its mandate names premise rejection as an expected
finding class and requires a concrete alternative, a stated trade-off and an ongoing-cost
weighing; nothing asks a plan's author to argue against their own plan. Replay against Task
241's `c-design-plan.md`: **0/5 → 4/5 HIT**, baseline captured first. Sound-premise control:
**0/3 false positives**. Evidence survives as 21 files on disk plus the summaries in `g-`.

Estimate 1–2 days; actual ~2h of workflow wall-clock plus ~1.05M subagent tokens over 27
replay runs. The estimate located the cost correctly (verification, not the edit) and used
the wrong unit.

Of the nine open decisions, all were resolved at design: DD1–DD6 took the three asserted
changes plus the owner's fifth, DD7 scoped to one agent, DD8 deferred the inverted input
with the reasoning recorded, DD9 fixed the verification method, DD10 kept the `Bash` grant.

## Lessons Learned
The "Why" section's two independent measurements — sibling project E semantic search and the on-disk
scan across 240 tasks — were what made this task tractable. A defect described as "the
reviewer feels ineffective" cannot be verified as fixed; one described as "1 of 240 tasks
ties a simplification to a review" tells you what to measure.

The Constraints section's demand that this task not itself assert a mechanism with no
alternative recorded was honoured at DD8 and was not decorative: a fix for premise
blindness that skipped the weighing would have been self-refuting.

The risk register was accurate on all three high-priority items. The one it missed was
**fixture contamination** — that CWF writes outcomes back into the artefacts a replay would
use as input.
