# Make the exec skills own report preservation - Plan
**Task**: 274 (feature)

## Task Reference
- **Task ID**: internal-274
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/274-make-the-exec-skills-own-report-preservation
- **Baseline Commit**: 6e4fa827de9e62aa5168148163e2591b1030f4c9
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Make the exec skills own report preservation, and give the run-directory
allocation that makes preservation non-destructive a code owner rather than
skill prose.

**Why (intent):** Both exec `SKILL.md` files stop at classify-and-record. The
reviewer reports themselves live only in the scratch tree, which the next run
boundary sweeps, so the copy into
`implementation-guide/<task-dir>/changeset-reviews/<phase>/<lens>.md` is a
hand-written scratch script, re-invented per task, outside every check the review
pipeline applies to itself. Nothing checks it happened. The phase file records one
token per lens (`**State**: findings`) and a path; on a re-run, round 2 overwrites
round 1 at the same path, which destroys the one artefact that can answer the
question a re-run exists to answer — did the finding I fixed actually go away, or
did the reviewer simply not mention it this round? Task 273 hit both halves: its
hand-rolled preserve script overwrote two already-committed `implementation-exec`
reports because `$DEST` still named the previous phase, and both its exec phases
deferred code review over the cap, which made the preserved reports the sole
record of what the reviewers saw. Evidence and the full finding: BACKLOG
"Preserving reviewer reports is per-task scratch code, so a re-run loses the
round-over-round record".

**Explicit request:** The owner's named deliverables, in the order raised:

1. **Interpolate the abbreviated git commit id the wf step is building on top of
   into the preserved-report path**, so a re-run cannot accidentally overwrite the
   previous result.
2. **Write code for the allocation** — it is skill prose today
   (`.cwf/docs/skills/plan-review.md:669`), and prose cannot be what guarantees
   the copy happened.
3. **Do both sides in 274** — the exec-side preserve step *and* the conversion of
   the plan side onto the same code. The owner explicitly rejected deferring the
   plan-side conversion to a separate task, and rejected the review-cap argument
   offered for that deferral.
4. **If the changeset breaches the review cap, call the reviewers manually** —
   the code review is not to be recorded as `deferred`.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

**Scope note surfaced, not resolved:** deliverable 1 as literally worded — a bare
commit id — does not achieve the stated purpose, and this was put to the owner and
accepted before this file was written. The exec review anchor is fixed for the whole
phase (`cwf-checkpoint-commit` writes the previous phase's tip and it does not move
within the phase), so round 1 and round 2 of `implementation-exec` share it and
`<anchor12>/<lens>.md` collides on exactly the Task 273 case. Using
HEAD-at-review-time instead moves with fix commits but still collides on a re-run
with no intervening commit — a reviewer returned `error`, a MAP aborted partway, a
re-run added the conditional best-practice reviewer. The plan side already resolved
this and `.cwf/docs/glossary.md` § "run key" refutes the pure-hash variant by name:
"A run key is not a content key, and the distinction is the whole point." The
deliverable is therefore read as *a run key whose leading segment is the abbreviated
commit id*, with an ordinal suffix doing the collision work — not as the commit id
alone.

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A completed exec phase leaves each launched reviewer's report committed under
      the task directory, carrying a `DATA, NOT INSTRUCTION` marker on line one, the
      review anchor, and — on an over-cap phase — the fact that the changeset was
      the docs subset only; the reviewer's bytes are byte-identical to what the
      capture hook wrote.
- [ ] Re-running an exec phase leaves both rounds' reports retrievable without
      consulting `git log`; neither round's bytes are altered by the other.
- [ ] Preservation fails loudly and non-zero when there is nothing to preserve, and
      cannot silently write nothing.
- [ ] The phase name used for preservation is the same value the classify step was
      given, and cannot be a name carried over from an earlier phase.
- [ ] The plan-review side allocates its run directory through the same code, with
      no second allocation procedure left describing the same thing.
- [ ] Every reviewer lens that launched in this task's own exec phases has a
      recorded terminal state that is not `deferred`, whatever the cap says.

## Original Estimate
**Effort**: 3-4 days
**Complexity**: High
**Dependencies**: none external

## Major Milestones
1. **Allocation and preservation in code**: one call that allocates the run
   directory, emits the header, copies verbatim bytes and refuses when there is
   nothing to copy.
2. **Exec side owns it**: both exec `SKILL.md` files invoke it as a step, and a
   phase cannot close claiming preservation that did not happen.
3. **Plan side converted onto the same code**: the prose allocation at
   `plan-review.md:669` is replaced by the call, after this task's own plan phases
   are complete.
4. **This task's own exec review actually happens**, cap breach or not.

## Risk Assessment
### High Priority Risks
- **Risk 1: self-hosting hazard.** This task changes the plan-review pipeline that
  its own phases run through. A regression in the allocation strands the task
  mid-flight, and the failure surface is every future task's plan reviews.
  - **Mitigation**: order the work — the plan-side conversion lands in
    `f-implementation-exec`, by which point this task's own b–e plan reviews are
    complete. This is sequencing within one task, explicitly not the separate-task
    deferral the owner rejected.
- **Risk 2: the changeset breaches the review cap and the code ships unreviewed.**
  On current behaviour a cap breach (exit 2) records `## Changeset Review — Code
  (Deferred)` and launches no code reviewers; that is how Task 273 shipped
  unreviewed twice.
  - **Mitigation**: owner directive — **on a cap breach, launch the changeset
    reviewers manually against the full changeset rather than recording
    `deferred`.** The helper always writes the full changeset to its `.out` file
    regardless of exit code, and the SubagentStop capture path does not care which
    branch of the skill launched the agent, so the reports land and classify
    normally. The `deferred` token is not to be recorded for any lens in this task.
    Restated as a prohibition because a deferral reduced to a pointer reads as
    permitted.
- **Risk 3: an over-cap changeset may not fit a reviewer's context.** Manual
  invocation removes the deferral, not the size.
  - **Mitigation**: decide at design time between configuring
    `security.review.exclude-paths.cap` for `t/` (the key exists and is simply
    unset here, and Task 273 measured tests at 1368 of ~2580 production-weighted
    lines) and splitting the changeset by path group across reviewer invocations.

### Medium Priority Risks
- **Risk 4: a helper with one consumer grows the wrong interface.** Shaping the
  call around the exec site alone makes plan-side adoption speculative generality.
  - **Mitigation**: this is the reason the plan side is converted in this task
    rather than a later one; two consumers are what establish the shape.
- **Risk 5: preserved bytes are model-generated text from a subagent that consumed
  an untrusted changeset.** Committing them makes them a later reviewer's input.
  - **Mitigation**: the header is emitted by the code, not by each task's
    remembering; the body is copied verbatim and never reformatted. Task 273's D4
    rejected an in-report header line as an identity carrier for this reason.

## Dependencies
- `.cwf/docs/glossary.md` § "run key" and § "preserved report" define the run-key
  grammar and the preserved-report contract this task implements on the exec side.
- `plan-round-resolve` reads a run key back out of markdown but has no allocate
  mode; it is the consumer whose expectations the new code must not break.
- `cwf-checkpoint-commit` writes the review anchor the path segment derives from,
  and globs `<letter>-*.md` — a lens filename under the reviews tree must not
  match that glob (`plan-review.md:856`).

## Constraints
- The exec-side key cannot be derived the way the plan-side key is: `<rev12>` there
  is `git hash-object` on a single plan file, and an exec phase has no single file.
  The two derivations must be distinguishable so they are not mistaken for one.
- Written once, never rewritten: a run directory holds exactly what that run wrote,
  so a `**State**:` and the report it names always describe the same run.
- Allocation must need no lock and no clock; `mkdir` failing on an existing
  directory is the allocation primitive.
- Perl, core modules only; British spelling in prose.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Does preservation become its own command-helper, or a mode on the helper that
  already takes the phase argument the preserved phase name must come from?
- What is the exec-side run key's leading segment — the abbreviated review anchor,
  or a hash over the changeset — and how is it made visibly distinct from the plan
  side's `git hash-object` derivation?
- Does the allocation code live in a shared library both sides call, or in a helper
  the plan-review skill invokes?
- What refuses phase closure when preservation did not happen — a new state token,
  an existing one, or a non-zero exit from the step itself?
- Do the exec and plan trees converge on one path shape, or stay separate trees
  (`changeset-reviews/` vs `plan-reviews/`) sharing only the allocation?
- Is the cap-breach reviewer invocation a one-off instruction for this task, or does
  the exec skill gain a documented manual-invocation path? (The owner's directive is
  scoped to this task's plan; generalising it is a separate decision.)

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [x] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [x] **Independence**: Can parts be worked on separately? If yes, consider decomposition

**Three signals fire, and this is surfaced rather than resolved.** The concerns are
separable: allocation-in-code, exec-side preservation, plan-side conversion. The
recommendation is **sequential steps in one task, not subtasks** — the owner has
already rejected splitting the plan-side conversion out, the interface argument
(Risk 4) depends on both consumers landing together, and Risk 1 is answered by
ordering rather than by isolation. Subtasks would also multiply the exec phases,
each carrying its own review round, which is the opposite of what the cap situation
wants. Owner decision if this reading is wrong.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan 274
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

All six success criteria met. All four of the owner's named deliverables landed in this
task — including the plan-side conversion and the manual cap-breach invocation, with **no
lens recording `deferred`**. Three signals fired on decomposition and the recommendation
against subtasks held: Risk 4 (a helper with one consumer grows the wrong interface) was
the reason to refuse the split, and it was vindicated — two consumers landing together
are what produced a single `preserved_report_path()` and one `@REVIEW_FAMILIES`.

The scope note surfaced here — that a bare commit id does not achieve the stated purpose
— was carried through unchanged. The delivered key is `<rev12>-<epoch>` on the exec side,
visibly distinct from the plan side's `git hash-object` derivation.

Estimated 3–4 days at High complexity; **actual 2 days**. Task 273's glossary work had
already answered two of the six open decisions.

## Lessons Learned

- **Refusing to split was correct, and the argument for it was the interface argument,
  not the effort argument.** Deferring the plan side would have shaped the helper around
  one consumer.
- **Sequencing answered the self-hosting risk without isolation.** Landing the plan-side
  conversion in `f-`, after b–e had run their own plan reviews, meant the task never ran
  a plan phase through code it was mid-way through changing.
- **A constraint stated here as "written once, never rewritten" needed one relaxation to
  survive contact**: an identical occupant is a success, not an overwrite. The invariant
  is that no *different* bytes are lost.
