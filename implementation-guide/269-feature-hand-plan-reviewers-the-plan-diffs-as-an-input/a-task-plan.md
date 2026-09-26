# Hand plan reviewers the plan diffs as an input - Plan
**Task**: 269 (feature)

## Task Reference
- **Task ID**: internal-269
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/269-hand-plan-reviewers-the-plan-diffs-as-an-input
- **Baseline Commit**: 44c188d6717ebc13b5e82a7e6ddbf9cd3c91ac1e
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Hand plan reviewers the plan diffs as an input.

**Why (intent):** A plan reviewer is handed `plan_file_path`, `plan_type` and
`prior_lens_review`, and nothing else (`.cwf/docs/skills/plan-review.md:273-294`).
Everything else it wants, it must fetch with tool calls it may not be permitted to
make. Task 256's live observation is the evidence: one `cwf-plan-reviewer-robustness`
run made 14 Bash calls and **0 were permitted**, and the reviewer was not
misbehaving — every call had a legitimate review purpose. `Read`, `Grep` and `Glob`
show the current tree; none shows a **change**. A reviewer without history reviews
the state, not the delta. Supplying the delta as an **input** closes the intrinsic
half of that need without granting any new capability.

**Explicit request:** the backlog entry, verbatim — *"Plan reviewers are given a file
path and no changeset; hand them the plan diffs as an input"*, whose Proposal reads:
*"supply the plan reviewer with the diff of the plan files for the current and
previous workflow steps, as an input rather than as something to retrieve."*
The owner additionally directed that this entry be done **before** the companion
`agent-scope` entry (Very High), per that entry's own sequencing ruling.

**Scope boundary — stated, not resolved here.** The backlog draws a division this
task must respect: a plan reviewer's need for **plan** history is *intrinsic*
(universal, predictable, closable by an input) and is this task's subject; its need
for **source** history (`.cwf/lib` and the like) is *incidental* — real, but nobody
can know in advance which source files a plan's claims will turn on, so it cannot be
pre-supplied. Source history is **out of scope** and stays with the `agent-scope`
entry, which is to be re-measured once this lands.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A plan reviewer can see how the artefact under review **changed** — what the
      author did between the reviewed revisions — without issuing any tool call to
      retrieve it, and without holding `Bash`.
- [ ] The delta reaches every lens that the phase launches, or the plan states which
      lenses receive it and why the others do not; no lens is left unable to consume
      it because of the tools it holds.
- [ ] Every state of the input is **declared** to the reviewer and distinguishable:
      supplied, none-to-supply (first round / first phase), and unavailable
      (retrieval failed). An absent delta never reads as "nothing changed".
- [ ] The delta is marked and handled as untrusted data, not instruction, on the same
      terms as `prior_lens_review`; a path handed to a reviewer is constructed from
      resolved task inputs, never taken from file content.
- [ ] Reviewer independence is not measurably eroded: the added context does not turn
      an independent lens into one that reviews the author's edits instead of the
      plan. The task states how it checked this, not merely that it intends to.
- [ ] A re-measurement of the Task 256 denial trace is recorded, saying which of the
      remaining denials this input removes and which survive for the `agent-scope`
      entry.

## Original Estimate
**Effort**: 1–2 days
**Complexity**: Medium
**Dependencies**: Task 256 evidence and Task 257's re-measurement, both at
`implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/evidence/`.

## Major Milestones
1. **Establish what the delta actually is** — which pair of artefacts a plan reviewer
   needs differenced, settled against the evidence rather than assumed from the
   entry's one-line proposal.
2. **Resolve retrieval** — how the bytes of a *previously reviewed* plan revision are
   still obtainable at the next review, given the plan file is uncommitted at review
   time and is edited again when findings are applied.
3. **Wire it into the pre-MAP resolvers and prompt templates**, with all failure
   states declared, alongside the existing `0a`–`0f` shape.
4. **Re-measure and hand off** — record the residual denial set and update the
   `agent-scope` backlog entry with it.

## Risk Assessment
### High Priority Risks
- **Risk 1 — the input erodes reviewer independence.** `plan-review.md:242-244`
  states the property directly: *"breadth of prior context is what erodes the
  independence the MAP exists to provide."* A diff invites the reviewer to review the
  author's edits rather than the plan.
  - **Mitigation**: treat the independence framing that already guards
    `prior_lens_review` (anchoring, different-artefact, data-not-instruction) as the
    floor, not the ceiling; bound what is supplied to the narrowest delta that serves
    the need, and state the bound.
- **Risk 2 — a new untrusted-content channel into a reviewer prompt.**
  `plan-review.md:337-341` names `prior_lens_review` as *"the one place a preserved
  report flows into a prompt"*. This task adds a second, carrying author-edited plan
  prose.
  - **Mitigation**: security lens must review it as a channel, not as a convenience;
    reuse the existing `DATA, NOT INSTRUCTION` marking and the construct-never-take
    path rule rather than inventing a second discipline.
- **Risk 3 — the deliverable ships and changes nothing measurable.** The `agent-scope`
  entry records exactly this failure shape for its own Issue B: a permit that would
  not have admitted the calls it was written for. A diff input that does not match
  what reviewers actually reach for repeats it.
  - **Mitigation**: the re-measurement criterion above is a gate, not a report; derive
    the design from the 14-call trace, not from the proposal sentence.

### Medium Priority Risks
- **Risk 4 — retrieval has no obvious mechanism.** The plan file is uncommitted at
  review time (`plan-review.md:118-122`), and `git hash-object` as used by `0e` does
  **not** write the object, so the reviewed bytes are not retained anywhere today.
  - **Mitigation**: name it as an open decision (below) and settle it in design; do
    not assume a `git` command will reach the bytes.
- **Risk 5 — context cost.** A plan file is large; a whole-file predecessor plus a
  diff multiplies what every lens carries, across four or five parallel agents.
  - **Mitigation**: weigh supplying the delta *instead of* rather than *in addition
    to* existing whole-file inputs; state a size disposition.

## Dependencies
- Task 256's live denial trace and Task 257's re-measurement (paths above) — the
  evidence this design is derived from.
- `.cwf/docs/skills/plan-review.md` § "0. Pre-MAP resolvers" and § "1. MAP: Launch
  Subagents" — the resolver and prompt-template contract this extends.
- The five `cwf-plan-reviewer-*` agent definitions; note
  `cwf-plan-reviewer-best-practice` holds `Read, Grep, Glob, LSP` and **no `Bash`**,
  which bounds every retrieval this task can specify.
- **Depends on this**: the `agent-scope` backlog entry (Very High) is sequenced
  behind this one and is to be re-measured, not designed, until this lands.

## Constraints
- **No new bounded-agent capability.** This task supplies an input; it must not widen
  the `agent-scope` permitted set. That is the other entry's subject.
- **Narrowest-grant rule.** Any retrieval instruction must fit the least-granted
  consumer (`Read`-only), per `plan-review.md:315-324`.
- **Absolute paths only** for file inputs handed to a reviewer, constructed from the
  resolved task directory — never read out of a plan file
  (`plan-review.md:148-157`, `:178-193`).
- **Fail-closed dispositions.** Every new input needs its own declared failure state;
  `plan-review.md:229-234` — absence is never a `no findings` claim, and broken must
  never read as clean.
- Perl core modules only; POSIX-portable; any new helper is a `script-hashes.json`
  entry.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- **Which delta?** The entry says "the plan files for the current and previous
  workflow steps". Two readings are open and they are not the same deliverable:
  (a) the current plan file differenced against its **own previously reviewed
  revision** (what the author changed in response to the last round's findings), or
  (b) the current phase's plan file against the **previous phase's** plan file (two
  different documents, so a textual diff of them may carry little signal). Which one
  — or both — does a plan reviewer need?
- **How are the previously reviewed bytes retained?** The plan file is uncommitted at
  review time and is edited again when findings are applied. Is the reviewed revision
  persisted (and where — object store, run directory, elsewhere), or is the delta
  derived from something already retained?
- **Which lenses receive it?** `prior_plan_files` today goes only to improvements,
  deliberately: *"adding their extra inputs here would give the other columns inputs
  none of them uses."* Does the delta belong in the core template, or in one or two
  lens-specific templates?
- **Supplied as a path or inline in the prompt?** Every existing file input is an
  absolute path the reviewer `Read`s. Does the delta follow that, or does it go inline
  — and what does that cost across four or five parallel agents?
- **What is the size disposition?** Is there a bound on how much delta is supplied,
  and what does the reviewer see when the bound is exceeded — truncated, summarised,
  or declared unavailable?
- **Does it replace or accompany `prior_plan_files`?** If a delta is supplied, is the
  whole-file prior-phase input still earning its context cost?
- **Is a new helper warranted, or does an existing resolver extend?** The `0a`–`0d`
  helpers are all agent-invoked and self-managing; a sixth resolver is one more file
  under `script-hashes.json`.
- **What does the reviewer do with it?** An input with no stated use is an input that
  gets skimmed. Does each consuming agent definition need a criterion change, or does
  the prompt line carry it?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — **No**, 1–2 days.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — **No**.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition — **No**: one concern (a reviewer input), with retrieval and prompt wiring as parts of it, not separate subjects.
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition — **No**: the untrusted-channel risk is reviewed by the security lens in this task's own review rounds.
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition — **No**: the prompt wiring is meaningless without the retrieval decision.

**Result**: 0 of 5 signals triggered. No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 269
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Delivered in 2 days against a 1–2 day estimate. Five of six success criteria met;
SC5 (independence not measurably eroded) **partially met** — addressed by
construction, not measured, which is exactly what the criterion said not to do.

The two open decisions that mattered resolved as follows. **"Which delta?"** was
resolved to reading (a) — the plan file against its own previously reviewed
revision — and reading (b) was dropped without being put to the owner; that
narrowing is recorded in `j-retrospective.md` and carried as a BACKLOG entry.
**"How are the previously reviewed bytes retained?"** was answered by *not
retaining them*: the commit-anchored model derives the range from the run key
already present in the plan file's history, so the retention mechanism round 1
designed disappeared entirely.

**Risk 4 was realised.** It was named on day one — the plan file is uncommitted at
review time and `git hash-object` does not write the object — and round 1 designed
a retention mechanism anyway. Killing it cost a full `b`–`e` re-plan.

**Risk 3's mitigation fired.** The required re-measurement says **zero of the 14
denied calls are removed**: calls 5 and 7 wanted history over `.cwf/lib` source,
and this task supplies plan history only. The intrinsic/incidental division the
goal drew holds exactly, and the `agent-scope` entry is not closed by this.

## Lessons Learned

- **A risk recorded is not a risk resolved.** Risk 4 and the retention open
  decision described the same wall, and the design walked into it. When an open
  decision and a named risk are the same fact, it should gate the phase that
  depends on it rather than being carried forward as a note.
- **A gate that can only return good news is not a gate.** SC6 was written as a
  re-measurement rather than a report, and it returned zero-of-fourteen. That is
  the criterion working.
- **An outcome-shaped criterion can still be closed with a disposition.** SC5 said
  "states how it checked this, not merely that it intends to" and was closed on a
  framing. The wording was not the weak point; nothing forced evidence at closure.
