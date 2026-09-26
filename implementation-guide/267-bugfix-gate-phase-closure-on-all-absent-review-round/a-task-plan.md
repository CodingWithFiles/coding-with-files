# Gate phase closure on an all-absent review round - Plan
**Task**: 267 (bugfix)

## Task Reference
- **Task ID**: internal-267
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/267-gate-phase-closure-on-all-absent-review-round
- **Baseline Commit**: 05b5b7af1bd5b9211caf446e36e235fa39999235
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Make a review round in which **every launched reviewer is `capture-absent`** consequential
at phase closure, rather than visible only per-section.

**Why (intent):** `capture-absent` is a State with no gate. A quality gate that has quietly
stopped producing evidence still reports green: the phase records five `capture-absent`
sections and closes `Finished` all the same. Task 239's `f` phase did exactly that, twice
(rounds 1 and 2), and was safe only because the owner happened to read all five reports from
task notifications in-context — safe by attention, not by contract. The residue is that **no
verbatim report existed on disk**, so every disposition recorded for those rounds was
unverifiable, and Pass 2 had to retract five of them. A round with zero captured evidence is
categorically different from a round with one gap, and nothing at closure says so.

**Explicit request:** the BACKLOG entry *A phase can close with every reviewer
capture-absent* (bugfix, High, identified in Task 239), quoted in full as the task's brief:

> `capture-absent` is a State with no gate. Nothing in `.cwf/docs/skills/security-review.md`
> § Classification, nor either exec SKILL, stops a phase closing when **every** launched
> reviewer was uncaptured. […] Scope: a phase in which every launched reviewer is
> `capture-absent` must surface that at closure rather than only per-section. The contract
> owner is `.cwf/docs/skills/security-review.md`; both exec SKILLs consume it.
>
> Note the interaction with the `--expect` work already shipped: `--expect` makes the
> shortfall *visible per reviewer*; this entry is about making an all-absent round
> *consequential at phase level*.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

**Scope tension surfaced to the owner (not resolved here):** the entry says "surface at
closure", which admits readings from *a louder warning* to *a refusal to close*. A hard
refusal would have blocked Task 239 itself, where the owner held valid evidence the record
could not see. Which reading is intended is Open Decision 2 below; the plan does not choose.

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A phase whose **entire launched roster** came back uncaptured cannot reach a terminal
      status without that condition being surfaced to the owner **and** left in the record.
- [ ] A reader of the task file alone — no session transcript, no task notifications — can
      tell an all-absent round from a partial shortfall and from a clean round.
- [ ] A round in which **at least one** reviewer was captured closes exactly as it does
      today: no new friction, no new output, on the path that is already working.
- [ ] A phase that legitimately launched **no** reviewers (on-main, empty changeset,
      over-cap with no docs) is not reported as all-absent.
- [ ] The rule is stated once and consumed by both exec phases; no second copy exists that
      can drift out of step with the first.

## Original Estimate
**Effort**: 1 day
**Complexity**: Medium — the code change is small; the hard part is choosing a locus that
an agent cannot skip and that does not fire on the legitimate no-reviewer cases.
**Dependencies**: see Dependencies below.

## Major Milestones
1. **Locate the closure path**: establish, from source, every point at which a phase reaches
   a terminal status, and which of them can see the round's per-reviewer states.
2. **Fix the definition**: settle what "all-absent" means against the roster, including the
   zero-launched and unusable-roster cases, so the condition is decidable from the record.
3. **Make it consequential**: land the surfacing/refusal behaviour at the chosen locus, with
   the owner-override path (if any) recorded rather than silent.
4. **Prove all four shapes**: all-absent, partial-absent, none-absent, zero-launched.

## Risk Assessment
### High Priority Risks
- **Risk 1 — the fix blocks a legitimate round.** Task 239's own all-absent rounds were
  substantively reviewed; the reports existed, just not on disk. A hard refusal with no
  override would have stalled the task that discovered the defect.
  - **Mitigation**: treat the override as a first-class part of the design, not an escape
    hatch bolted on. Whatever the owner does to proceed must be *recorded in the file*, so
    the next reader sees an acknowledged gap rather than a clean phase.
- **Risk 2 — the rule lands as prose an agent skips.** `capture-absent` is already
  documented per-section in both exec SKILLs and was still closed over twice. Another
  paragraph in the same place has already been shown not to work.
  - **Mitigation**: prefer a locus that is deterministic and already on the closure path
    over one that depends on an agent reading and obeying a sentence. Open Decision 1.
- **Risk 3 — narrowing the fail-wide direction.** `review_complete` deliberately only ever
  fails wide; `cwf-checkpoint-commit` deliberately never exits after a successful commit.
  A change that makes either narrow or abort mid-way trades a known-safe degrade for a new
  failure mode.
  - **Mitigation**: state the direction of every new branch explicitly in design, and keep
    the existing wide-failure behaviour as the default when the new check cannot decide.

### Medium Priority Risks
- **Risk 4 — cannot be verified in the authoring session.** Hook registrations and agent
  definitions load at session start, so a live all-absent round may not be reproducible
  here. Task 239 hit exactly this and had to predict-then-confirm across a session boundary.
  - **Mitigation**: unit-test the condition against fixture records, and plan the live
    confirmation as a fresh-session step rather than assuming it can be done in-task.
- **Risk 5 — the roster is the denominator, and it can be wrong.** An absent, empty or
  malformed `**Reviewers launched**` line changes what "every reviewer" even means.
  - **Mitigation**: decide the behaviour for each roster shape in design (Open Decision 4)
    rather than letting it fall out of the implementation.

## Dependencies
- `.cwf/docs/skills/security-review.md` — the contract owner named by the backlog entry.
- `.claude/skills/cwf-implementation-exec/SKILL.md` and `.claude/skills/cwf-testing-exec/SKILL.md`
  — both consume that contract and both record the states.
- `.cwf/scripts/command-helpers/security-review-classify` — emits the `missing:` lines that
  `capture-absent` is derived from; `--expect` already makes the shortfall visible
  per reviewer.
- `CWF::TaskState` (`.cwf/lib/CWF/TaskState.pm`) — `review_complete` already treats
  `capture-absent` as non-terminal, and `reviewers_launched_get` already parses the roster.
  Whatever this task adds must agree with both, not duplicate them.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` — the helper that writes `Finished`
  and is therefore on the closure path today.
- A **fresh session** for any live confirmation (Risk 4).

## Constraints
- Perl core modules only; POSIX-only; `use utf8;` in every file under `.cwf/`.
- Any script or behaviour-binding document must be registered in
  `.cwf/security/script-hashes.json`; recorded permissions are a ceiling, not a floor.
- CwF eats its own dog food: this task's own `f` and `g` phases will run the changed
  contract, so a regression here shows up immediately in this task.
- The existing shipped behaviour of `--expect` (per-reviewer visibility) is not being
  replaced. This is additive at phase level.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- **Where does the gate live?** The contract prose alone, `security-review-classify`'s exit
  status, `CWF::TaskState`, `cwf-checkpoint-commit`, a Stop hook, or some combination —
  which of these is both on the closure path and not skippable by an agent?
- **What does "consequential" mean?** Refuse the terminal status, exit non-zero before the
  commit, warn loudly, or require a recorded owner acknowledgement before `Finished` is
  written? (This is the goal/why tension surfaced above.)
- **Does an owner override exist, and what records it?** If a round can proceed on
  in-context evidence, what does the file have to carry for the next reader to know that
  is what happened?
- **What is the denominator when the roster is absent, empty or malformed?** Does
  all-absent even apply, and does it fail wide (treat as all-absent) or abstain?
- **Which phases are in scope?** Exec phases (`f`, `g`) only, as the entry's wording
  implies, or plan-phase review rounds as well?
- **Is zero-launched in scope or explicitly out?** A phase that launched nothing has no
  reviewers to be absent, but it also has no review — is that this task's problem or a
  separate one?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — no, ~1 day.
- [ ] **People**: Does this need >2 people working on different parts? — no.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? — no; one concern (a gate on
      one condition) touching one contract doc, two consumers and one helper.
- [ ] **Risk**: Are there high-risk components that need isolation? — no; the risks are
      about choosing the locus, not about isolating parts.
- [ ] **Independence**: Can parts be worked on separately? — no; the definition and the
      gate are the same decision.

**Result**: 0 of 5 signals triggered. No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria met. Effort 1 day against a 1-day estimate. All four milestones
reached; all six Open Decisions resolved in `b-`/`c-` (the gate lives in `CWF::TaskState`,
enforced by `cwf-checkpoint-commit` and `cwf-set-status`; "consequential" means refuse with
exit 4; the override is a digest-bound single-use off-record evidence marker; an unusable
roster abstains rather than failing wide; scope is the recorded-launch test rather than a
phase list; zero-launched is explicitly `ROUND_NONE` and closes).

The scope tension surfaced here — *louder warning* vs *refusal to close* — was resolved as
**refusal, with a recorded override**, which is what makes Task 239's own situation
expressible rather than blocked.

## Lessons Learned
The estimate was right on duration and wrong about where the difficulty sat. The plan
predicted the hard part was choosing a locus that an agent cannot skip; that took one review
round. The hard part was **defining the condition** — what "every reviewer" means against an
absent roster, an empty lens set, or an unclosed fence — which turned an assumed binary into
a five-value taxonomy. For a gate-shaped task, budget the definition, not the plumbing.

Risk 4 (unverifiable in the authoring session) did not materialise: dog-fooding meant this
task's own `f-` and `g-` checkpoints were the gate's first two live exercises.
