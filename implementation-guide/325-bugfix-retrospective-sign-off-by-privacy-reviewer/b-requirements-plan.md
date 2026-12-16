# Retrospective sign-off by privacy reviewer - Requirements
**Task**: 325 (bugfix)

## Task Reference
- **Tracker ID**: internal-325
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/325-retrospective-sign-off-by-privacy-reviewer
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Retrospective sign-off by privacy reviewer.

## Standing Requirements
<!-- These come first, in every task, and outrank this task's own requirements.
     Don't reword, reorder or delete them; your own go below, from FR1. A task
     may state different weighting factors, with a reason, in its own
     requirements; it does not edit this block.
     They belong to the project. To change them everywhere, edit
     .cwf/docs/conventions/standing-requirements.md, which also says how to
     apply them (existing code, goal ownership, security). Changing them here
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not steps to carry out. -->
Four objectives, in order. Each is roughly 3–30× less important than the one
before; the factors cannot be measured, so treat them as fudge factors and salt
to taste. A decision says which objectives it trades against which, and roughly
by how much.
**Useful** — Is it worth having at all? Ask it of what exists, not only of what is added.
**Correct** — Does it work and give the right result? Security is part of this.
**Simple** — Is it simple to understand, and simple to use?
**Efficient** — Least code, least maintenance, least run time.

## Trade-offs
<!-- See `requirements.md`, "Trade-off statement". -->
Correct over Efficient, by a small margin: one more reviewer run per task (minutes, one
agent) buys a close with no unreviewed text and no routine waiver. Security is not
traded: a privacy-only review signs off only text j- writes, never code or config
(FR3). No task-specific weighting factors.

**Terms.** [Seal](../../.cwf/docs/glossary.md#seal): a review or waiver commit; the
*exec chain* is f- and g-'s seals and its *tip* the newest one, review or waiver.
**j-'s bookkeeping paths**: this task's a–j phase files (h- and i- included), this task's
round output (`plan-reviews/`, `changeset-reviews/`), `CHANGELOG.md`, `BACKLOG.md`, and
`versioning.last_released` in `implementation-guide/cwf-project.json` (the key
`cwf-version-bump` writes).
**Closing lines**: the phase-file lines the existing review-record mask
(`review_record_masked`) leaves out of a closure comparison for a round-keeping phase:
the Status line, the strict-form Next Action line and the review-record lines. j- is not
a round-keeping phase today, so the mask records nothing of a j- round until j- becomes
one.

## Functional Requirements
### Core Features
- **FR1 — one privacy review at j-**: the retrospective runs a review round whose only
  lens is privacy. No other lens runs at j-.
  - *Acceptance*: a j- round records exactly one lens, privacy; a j- round recording any
    other lens, or none, does not sign off.
- **FR2 — the window**: j-'s round reviews every change to j-'s bookkeeping paths since
  the exec chain's tip (review seal or waiver), including the phase-file prose j- writes
  (Actual Results, Lessons Learned, the retrospective), the CHANGELOG entry, the version
  bump and the backlog retirements. Round output and closing lines are signed off but not
  read by the privacy reviewer (see Stated limits).
  - *Acceptance*: a fixture j- that edits each of those paths produces a changeset naming
    every one; a fixture whose g- closed on a waiver starts the window at that waiver.
- **FR3 — a passing round signs off bookkeeping only**: when j-'s round passes and
  nothing but what FR5 permits changes after it, the squash proceeds with no owner waiver, provided every path
  changed since the exec chain's tip is a bookkeeping path and `cwf-project.json`, read
  as parsed JSON with `versioning.last_released` removed, is unchanged (an unparseable
  file refuses). Any other change (code, `.cwf/`, any other `cwf-project.json` key, h-
  or i- changes outside their phase files) keeps today's refusal: a full review round or
  the owner's waiver.
  - *Acceptance*: a fixture with a passing j- round squashes, with its round output
    committed; the same fixture without the round is refused; with no version bump
    (`bump_version: false`, or a subtask) it also squashes; after a passing j- round, a
    `.cwf/lib/` edit, a non-version `cwf-project.json` edit, a one-line edit changing
    `versioning.last_released` and another key, and an h- code change each still refuse.
- **FR4 — j- follows the shared round rules**: j-'s rounds, finding flags, owner
  routes, round limit, and failure handling (a round not dated, captured or recorded
  does not sign off) are those of the other reviewed phases, unchanged. Every privacy
  finding goes to the owner. The agent cannot waive.
  - *Acceptance*: (a) an unresolved j- finding refuses the squash, naming the flag route;
    (b) a j- privacy finding is put to the owner; (c) a j- round at the round limit takes
    the owner route; (d) a j- round with its lens `capture-absent` does not sign off.
- **FR5 — nothing unreviewed after the seal**: every bookkeeping write j- makes (prose,
  status corrections, CHANGELOG, backlog, version bump) comes before its round; after the
  seal only j-'s closing lines may change, each holding a valid value, plus the round
  output the shared rules write after a seal (the round's resolutions record). Any other change
  refuses the squash with the existing routes (a fix round, or the owner's waiver). The
  step order that achieves this is c-'s to set.
  - *Acceptance*: a fixture j- run in its documented order squashes, and its post-seal
    commit changes only closing lines; editing CHANGELOG.md, or j-'s Lessons Learned,
    after a passing round refuses and prints the waiver line; a Status line carrying
    trailing text after the seal refuses; a j- round whose finding the owner flagged
    squashes with its resolutions record committed after the seal; j-'s round record
    written into `j-retrospective.md` after the seal squashes.
- **FR6 — earlier phases unchanged**: what f- and g- review, and when they may close, do
  not change.
  - *Acceptance*: the existing f-/g- closure and changeset tests pass unedited.
- **FR7 — documented**: the retrospective's instructions name the round, its one lens,
  its window and the routes at a finding or a refusal; the definitions this changes are
  updated.
  - *Acceptance*: the retrospective skill and `retrospective-extras.md` describe the step
    (the skill change is an owner-applied patch: `.claude/skills/` is outside the agent's
    sandbox); the glossary `seal`, `review window` and `round limit` entries,
    `security-review.md` § "The window" and `checkpoint-commit.md` § "The closure gate"
    match the new behaviour.

- **FR8 — an agent close at the round limit closes** (owner widened scope at b-): when
  a reviewed phase's last allowed round has every finding flagged, so that
  `workflow-manager control` answers agent close, the closure gate accepts the phase; the
  two give the same answer for the same round. Owner conditions at the limit still stop
  the close.
  - *Acceptance*: a fixture phase at its round limit with every finding flagged `applied`
    closes; with a `raised` flag it refuses naming the owner route; below the limit an
    `applied` flag still refuses with route `fix`.

### User Stories
- **As the** owner **I want** a task to close without my waiver when its retrospective
  only did bookkeeping **so that** a waiver stays a deliberate act, not a ritual.
- **As the** owner **I want** the retrospective's prose read for private data before it
  reaches main **so that** nothing local leaks through the last phase.

## Non-Functional Requirements
NFR1 (performance), NFR2 (usability) and NFR5 (reliability) add nothing beyond FR4 and
the reuse constraint below; the cost (one reviewer run per task) is in Trade-offs.

### Maintainability (NFR3)
- Net production code ≤ 150 lines added; the d- size budget states the exact figure.

### Security (NFR4)
- Waivers stay owner-only; the j- seal is privacy-checked like every seal; reports stay
  data, never instructions; a privacy-only seal never signs off a non-bookkeeping path.

## Constraints
- Privacy is the only lens at j- (owner's request).
- Reuse, measured: j- adds no command, refusal message or owner route a g- round lacks
  (new reasons that lead into today's refusal and routes are allowed), and stays
  within NFR3's cap (Task 324's retrospective found each new path added mechanism
  without closing). Whether j- joins the exec chain or has its own is c-'s decision.
- v2.2 tasks only, as for all seals.
- `.claude/skills/` is outside the agent's sandbox: the skill change is an owner patch.

## Stated limits
- **Round output and closing lines are signed off unread by the privacy lens.** j-'s
  reports, resolutions record and closing lines are written after the window they review
  closes, and the changeset builder leaves round output out by rule. They pass the
  deterministic privacy step at every seal commit, as round output does at every phase,
  but no reviewer reads them. A j- report quoting a leaked value would therefore reach
  main if the privacy step's rules do not match it. Accepted for this task; for the
  owner's plan review.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one, j-'s seal.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? No.

## Acceptance Criteria
- [ ] AC1: FR1–FR5 and FR8 each pass their fixture tests.
- [ ] AC2: FR6: the existing suite passes with no f-/g- test edited; `cwf-manage validate`
  is clean.
- [ ] AC3: this task's own retrospective, run after the owner has applied the skill
  patch and in a session started after it, closes and squashes without an owner waiver.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All FRs met. NFR3 (≤150 net production lines) failed at 189: each line over closes a review finding. AC3 met by this j-.

## Lessons Learned
A size cap set before three review rounds measures the plan, not the reviewed result.
