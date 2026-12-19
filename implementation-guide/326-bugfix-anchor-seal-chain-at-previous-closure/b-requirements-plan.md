# Anchor seal chain at previous closure - Requirements
**Task**: 326 (bugfix)

## Task Reference
- **Tracker ID**: internal-326
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/326-anchor-seal-chain-at-previous-closure
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Anchor seal chain at previous closure.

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
Correct (security) over Simple, by a moderate margin: deriving the chain's start from
history and checking the previous squash commit adds a judgement where today a line is
read; that buys a start no edit can move. Simple over Efficient: one judgement shared by
every caller, even where a caller needs only part of it. Useful constrains both: adopters
whose history does not look like this repository's get a named outcome, not a broken
gate. No task-specific weighting factors.

**Terms** (glossary terms where one exists). [Seal](../../.cwf/docs/glossary.md#seal): a
review or waiver commit. A task has two chains, as the glossary's `## seal` § Chains
defines them: the plan chain (b–e) and the exec chain (f, g, j), each with its own tip.
The task's *start* is the one commit both chains' first seals start from. A *passing
seal* is one the seal checks accept today: a well-formed review seal whose round
verifies, or a well-formed waiver seal, at the configured signing level. The [squash
commit](../../.cwf/docs/glossary.md#squash-commit) and the [checkpoints
branch](../../.cwf/docs/glossary.md#checkpoints-branch) keep their glossary meanings.
*Verified*: as FR6 defines it. A *route* is the one action a refusal names, in the
form closure refusals already use (`CWF::Seal::closure` returns a cause and a route). The
*phase closure gate* is the existing [closure
gate](../../.cwf/docs/glossary.md#closure-gate); this task does not rename it.

## Functional Requirements
### Core Features
- **FR1 (start from history)**: a task's chain start is fixed by committed history
  alone. Editing, moving or deleting the recorded Baseline Commit line, in the working
  tree, the index or a commit, does not change the range any seal check, phase closure,
  squash gate or review changeset judges.
- **FR2 (other gating inputs)**: the other inputs that decide a task's range or whether
  seals judge it at all are fixed by history too: the task's first commit, whether it is
  a subtask and of which parent, and its format version. Changing a phase file's header,
  `Parent Task` line or directory after the first commit does not move the start or opt
  the task out of seals; a change that cannot be reconciled refuses.
- **FR3 (first commit)**: a task's first commit is defined from history so that deleting
  and re-adding the task's files, renaming its directory or editing its plan cannot make
  it later. A case the definition cannot decide refuses.
- **FR4 (top-level start)**: a top-level task's start is the newest squash commit
  reachable from its first commit (the owner's decision, 2026-12-16: commits between that
  squash and the task are reviewed in the task's first range). That squash commit must be
  verified; if it is not, the task refuses with its cause. An older squash commit is
  never used in its place.
- **FR4a (recognising a squash commit)**: the mark by which a trunk commit is taken as a
  squash commit is stated as one rule. A commit that carries the mark only partly, or
  ambiguously, refuses. A commit without the mark is not a squash commit: it falls in
  the task's first range and is reviewed there (FR4), and the refusal or closure output
  names that range.
- **FR5 (subtask start)**: a subtask's start is the newest passing seal, of either of its
  parent's chains, reachable from the subtask's first commit; with no such seal, the
  parent's own start. Parent work after that point falls in the subtask's first range.
- **FR5a (judged once)**: the start is judged by FR4, FR5 or FR12 before the task's first
  seal, and recorded as the `CwF-Start` of each chain's oldest seal (the existing
  trailer; no second record). The first seal of whichever chain comes second takes the
  start from the first chain's record and does not judge it again. Every later check
  reads the recorded start and does not re-judge evidence that may since have changed:
  pruning, restoring or duplicating a checkpoints branch mid-task neither moves the start
  nor refuses a task that could close. Later checks refuse a recorded start that is not
  an ancestor of the task's first commit, that the two chains disagree on, or that is
  not one of the shapes a later check can confirm without that evidence: a commit
  carrying the squash-commit mark (FR4a), a passing seal of the parent (FR5), or an
  owner confirmation (FR12).
- **FR5b (tasks sealed before this change)**: a task whose oldest seal was made before
  this change has its recorded start judged once against FR4 or FR5 at its first check
  after the change; a mismatch refuses through FR11 and FR12.
- **FR6 (verifying a squash commit)**: a squash commit is verified only when (a) exactly
  one task and exactly one checkpoints branch can be identified for it, (b) the
  checkpoints branch has the same content, (c) the start recorded on that checkpoints
  branch (FR5a) equals the squash commit's parent, and (d) the chain from that start
  closes at that content as the squash gate judges it. Verification reads only that
  task's own record, so it never recurses into earlier tasks. Any other commit is
  refused, naming which condition failed; no match, several matches and a task number
  that disagrees each refuse.
- **FR7 (one answer)**: for the same task and commit, the phase closure gate, the squash
  gate, squash-commit verification, the start derivation and the review changeset's window
  give the same answer about where the chain starts and whether it closes.
- **FR8 (no regression)**: at HEAD, today's results of every existing seal check are
  unchanged for tasks whose derived start equals their recorded line, this task included.
- **FR9 (every reader of the line)**: every reader of the Baseline Commit line is listed
  with its outcome: a reader that decides what is reviewed, or how (the seal checks, the
  review changeset, the alignment set's anchor, the files-since-baseline reader), uses the
  derived start; any other (timing, task deletion, the release gate) keeps the line only
  with a stated reason.
- **FR9a (glossary)**: the glossary entries that say a chain starts at the Baseline
  Commit (`## seal`, `## review window`, `## code-review waiver`) say it starts at the
  derived start, and `## seal` and `## code-review waiver` describe the owner's start
  confirmation (FR12) and how it is told apart from a phase waiver.
- **FR10 (verify on request)**: the owner can ask whether a task's squash commit is
  verified, for the current task or a named finished task, and gets the answer with its
  cause.
- **FR11 (no verifiable start)**: when FR4 or FR5 refuses, every seal check of the task
  refuses with a route that names the range it would leave unreviewed. Covers a
  repository's first task, history from before seals (squash commits before Task 324),
  a missing checkpoints branch and an adopter's first task after upgrading.
- **FR12 (owner confirmation)**: the owner can clear FR11's refusal by confirming a start.
  The confirmation (a) is the one action FR11's refusal does not block; (b) names a start
  that is an ancestor of the task's first commit; (c) is accepted only while FR4 or FR5
  refuses, never in place of a start they derive; (d) under required signing, is signed
  at that level; (e) is told apart in history from an ordinary phase waiver and serves
  both chains: it becomes the recorded start of FR5a; and (f) stays the owner's: it runs
  under the same guard as the owner waiver today, the agent issuing it is refused, and
  FR11's route words it as an owner action. The guard is a hook, which detects rather
  than prevents; under the default signing level the residual risk is the same as for
  any waiver and is stated in the documentation.
- **FR13 (adopter trunks)**: a squash commit reaches the trunk by fast-forward (CwF's
  documented route), by a host's squash-and-merge, or by a merge commit. For each, the
  design states whether FR6 verifies it or FR11 applies; none is silently accepted.

### User Stories
- **As the** owner **I want** a task's review range fixed by history **so that** no edit
  to a phase file can leave work unreviewed.
- **As the** owner **I want** to ask whether a past task really closed **so that** I can
  trust the trunk before building on it.
- **As an** adopter upgrading CwF **I want** my first task to tell me how to start its
  chain **so that** the upgrade does not block me or silently trust nothing.

## Non-Functional Requirements
### Performance (NFR1)
- The phase closure gate and the squash gate on Task 325's checkpoints branch tip take at
  most twice their time at trunk commit `5d9a9720` (the commit this task branched from),
  measured before and after on this repository.

### Usability (NFR2)
- Every refusal names the failed condition and one route, in the existing
  closure-refusal form.

### Maintainability (NFR3)
- Net production lines (excluding tests and docs) at most 150. Code removed from callers
  that move to the shared judgement counts against the added lines.

### Security (NFR4)
- Under `cwf.reviewSigning=required`, a squash commit counts as verified only if the
  seals on its checkpoints branch verify at that level. Under the default level the
  documentation calls the check an integrity check, not proof against a forged record.
- No path falls back to the recorded line or a merge-base when evidence is missing.
- Values read from history or given by the owner (a task number from a commit, a named
  task) are checked before they build a ref name or a git argument: a task number is
  digits and dots only, a task is resolved by exact match, and git runs with an argument
  list, never a shell string.

### Reliability (NFR5)
- Unreadable or missing evidence (history, checkpoints branch, round files) refuses; it
  never passes and never narrows a range. A range widens only as FR4 and FR4a state, and
  the output names the widened range.

## Constraints
- One implementation of "does this task's chain close at commit X", used by every caller
  in FR7: the owner asked that this functionality be reused and refactored for all callers,
  and FR7's agreement is cheapest to keep that way.
- No new owner command: FR10 extends `checkpoints-branch-manager verify`; FR12 uses the
  existing owner waiver route, `cwf-seal waive`.
- FR3's first commit and FR2's format version at the first commit come from
  `CWF::PhaseSetHistory`'s existing origin and first-raise derivations, made public and
  reused (a per-task variant if NFR1 needs one), not a second definition.
- Core Perl modules only; `use utf8;` in every Perl file; hash-tracked files rehashed in
  the editing commit.
- v2.1 tasks are not judged by seals (Task 324); this task does not change that, but FR2
  stops a v2.2 task from becoming one by an edit.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one concern, where the chain starts and how a squash commit is known to have closed.
- [x] **Risk**: Are there high-risk components that need isolation? The closure gate, which is the whole task.
- [ ] **Independence**: Can parts be worked on separately? No: the start derivation needs squash-commit verification.

One signal; no subtasks.

## Acceptance Criteria
- [ ] AC1 (FR1): a fixture moves the Baseline Commit line forward over unreviewed work, committed and uncommitted; the phase closure gate and the squash gate still refuse that work.
- [ ] AC2 (FR2, FR3): fixtures that edit a header to 2.1, edit the `Parent Task` line, rename the task directory, and delete and re-add the plan each leave the start unchanged or refuse; none narrows the range.
- [ ] AC3 (FR4, FR6): fixtures where the previous squash commit verifies, has no checkpoints branch, has a different tree, has a chain that does not close, has a checkpoints branch whose recorded start is not its parent, and shares its task number with a second branch; the first verifies, each other refuses naming its cause, and none falls back to an older squash commit. A trunk commit carrying the mark only partly refuses; a newest squash commit without the mark falls in the task's first range, which the output names.
- [ ] AC4 (FR5, FR5a, FR5b): a subtask fixture's first range starts at the parent's newest passing seal of either chain reachable from it, and at the parent's start when the parent has none; deleting the previous task's checkpoints branch mid-task, between the plan chain's and the exec chain's first seals, and restoring it after a confirmation, each leave the recorded start unchanged and the task closable; a recorded start that is not an ancestor of the first commit, that the chains disagree on, or that has none of the confirmable shapes (a first seal recording a start newer than the derived one) is refused; a task sealed before the change with its line moved forward is refused at its first check.
- [ ] AC5 (FR7, FR8): every caller in FR7 gives the same start and closure answer on the same fixtures. The shared test helper builds a verifiable start (a squash commit and a checkpoints branch whose chain closes), and the existing seal tests' assertions hold with that helper changed and no test edited.
- [ ] AC6 (FR9): f- records each Baseline Commit reader with its outcome; a reader that decides review scope reads the derived start.
- [ ] AC6a (FR9a): the three glossary entries name the derived start, and `## seal` and `## code-review waiver` describe the start confirmation.
- [ ] AC7 (FR10): on fixtures, asking about a verified task reports verified, and about a task from before seals reports unverifiable with its cause; the same check run once on this repository (Tasks 319–325) is recorded in g-.
- [ ] AC8 (FR11, FR12): a fixture with no verifiable start refuses with a route naming the unreviewed range; the owner's confirmation runs from that refusing state and clears it, and a later closure check of the other chain reads the confirmed start; a confirmation that is not an ancestor of the first commit, or made while a start is derivable, is refused; an ordinary phase waiver is not taken as a start confirmation; the confirmation issued by the agent is blocked by the owner guard.
- [ ] AC9 (FR13): fast-forward, host squash-and-merge and merge-commit fixtures each verify or refuse per the design's stated rule.
- [ ] AC10 (NFR1, NFR3, NFR4): timings recorded before and after; net production lines counted; a required-signing fixture with an unsigned seal on the checkpoints branch is refused, and so is an unsigned start confirmation; a crafted task number in a commit subject is refused before any ref is built.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Met, except NFR3 (441 net code lines against 150), which the owner accepted at f-.

## Lessons Learned
NFR3's 150-line cap was set before the caller count was known; refactoring every reader of the anchor is where the size went.
