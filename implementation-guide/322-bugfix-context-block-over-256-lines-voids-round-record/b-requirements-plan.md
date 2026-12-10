# context block over 256 lines voids round record - Requirements
**Task**: 322 (bugfix)

## Task Reference
- **Tracker ID**: internal-322
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/322-context-block-over-256-lines-voids-round-record
- **Template Version**: 2.2
- **Reviewers launched**: security,robustness,improvements,misalignment,privacy,best-practice

## Goal
- **Purpose:** an adopter can always close a phase that was reviewed, and CwF does not
  lose review records in the first place. Every requirement is judged against this, not
  against the task's name.
- **Task:** a review round in an upgrade task gets its record, however many vendored
  files the upgrade lays down (the trigger: a context block over 256 lines). A phase
  whose round has already lost its record closes when the owner waives it.

## Revision (2026-12-10)
The first pass added a separate owner "rest" route (old FR5–FR12), because the code had
narrowed the waiver to rounds with a verifying record. At g-, the rest route could not
close the stuck sibling task: its latest round had no record, and redoing it halted over
the cap, which the waiver could not get past. The owner set the waiver's meaning: "I
realise this does not fully conform; I accept the risk; move on." A waiver needs only
authenticity (the owner answered) and scope (what it accepted). The old FR5–FR12 are
replaced by FR4 below, and every requirement states the cost it earns ("the best part is
no part").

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
- **Useful over Correct, by the owner's act.** A phase with a lost record must be able to
  close (Useful). The waiver gives up the round-record check on what it names; that is
  what a waiver is, and the owner's verified answer is the control (FR4). Nothing else
  about the missing record is checked, shown or bound: whether it was never written or
  removed falls within the risk the owner accepts. The waiver still surfaces: it is
  recorded, kept when superseded, and reported at the retrospective.
- **The rule FR4 relaxes.** Task 302.4 made a round waiver require the digest of a
  verifying round record (`owner_round_record` in `.cwf/lib/CWF/TaskState.pm`), and the
  closure gate reads no owner answer for a round-end-unusable refusal. FR4 removes both
  limits; the glossary's meaning of a code-review waiver never had them.
- **Simple over completeness for FR1.** FR1 covers the derived-upstream lines, the record
  type that actually overflowed. The other one-per-item record types (verdicts,
  unrepresentable nodes, notes) have never overflowed, so redesigning them is not worth
  it. FR3 turns any future overflow of theirs into a loud failure at build time instead
  of a silently voided round.
- **Correct over Simple for the disclosure.** Collapsing the per-path set-aside lines into
  a count would be the simplest fix. It would weaken what a reviewer with no Bash can see
  (Task 309). FR2 keeps each path visible, at the cost of a little more design.
- **Owner decisions.** 2026-12-09: the owner widened the task to include recovery ("Also
  add recovery"), recorded in the a- phase's Open Decisions. 2026-12-10: recovery is the
  waiver at its stated meaning, with no separate route.

## Functional Requirements
### Core Features
Each requirement says what it earns; one that could not would be cut.

- **FR1: the context block's size does not depend on the number of files set aside as
  derived-upstream**, so that number does not affect whether the round's record can be
  read. The reader stays bounded and keeps its existing refusals.
  - Earns: this is the defect. Without it every large upgrade loses its round record.
  - AC: an upgrade changeset that sets aside 1000 vendored files produces a round whose
    record is written and reads back, and the round closes through the gate in the
    ordinary way. A block one line past the bound is still refused `oversize`.
- **FR2: a reviewer holding only Read can see every path set aside as
  derived-upstream**, from the inputs it is handed for this round, as data. A path the
  scrub changes (NFR4) is shown with a visible marker, and the number of changed paths is
  stated, so no path is silently dropped or passed off as verbatim.
  - Earns: before the fix each set-aside path was listed (Task 309). Collapsing them to a
    count would let a file that is not vendored hide among them unseen.
  - AC: for the changeset in FR1, every one of the 1000 set-aside paths is in those
    inputs. The fixture includes a path the scrub changes, which appears marked and
    counted.
- **FR3: a block too big to read back fails when the changeset is built, not at
  closure.** The helper exits before any reviewer runs and opens no round. Its message
  names the cause: the project's `security.review.exclude-paths` setting when declared
  rules make up most of the block, otherwise a CwF defect to report.
  - Earns: any future overflow, of any record type, costs one failed command instead of a
    full review round and a stuck phase, and an adopter is not told to report a CwF bug
    for their own configuration.
  - AC: with the bound forced low in a test, the build exits non-zero naming the block
    size and the cause, and no round is opened; with many declared rules, it names the
    setting.
  - AC: the test seam can only lower the bound. Nothing reachable at run time raises it.
- **FR4: a verified owner waiver settles a phase whose review round has no record.** It
  uses the existing waiver (`--waive`, put by the owner question and confirmed from the
  transcript), and relaxes two checks that stop it today:
  - a waiver of a round with no record is accepted (today `owner_round_record` needs the
    round's record digest);
  - a round with no record, the latest or an earlier one, no longer refuses closure when
    a waiver covers it (today no owner answer is read for `round-end-unusable`).

  "No record" means the record is absent, or refused `oversize` (NFR5). A record that is
  present but fails to parse or verify is an integrity refusal that no waiver clears
  (owner decision, 2026-12-10). The waiver is bound to the run key it names and to the end
  tree the owner answered against, both computed by the helper at the owner's act. It
  covers every round up to and including that key, their open findings included: the
  owner accepts the phase as it stands. It does not cover content changed after its end
  tree, or a later round.
  - Earns: without it a phase with a lost record can never close. The stuck sibling task
    has a record-less latest round whose redo halts over the cap, and nothing else gets it
    past that.
  - AC: a fixture in the sibling's shape (an earlier and the latest round both without a
    record, and the window over the cap) closes with one owner waiver. A change made after
    the waiver is refused as post-round content, and a later record-less round is not
    covered.
  - AC: a fixture with a record-less earlier round and a recorded latest round closes with
    one waiver of the latest round.
  - AC: a present record altered after the round is refused even with a waiver.
  - AC: after the waiver, the phase's next changeset starts at the waiver's end tree and
    is within the cap.
- **FR5: the first pass's rest route is removed.** `CWF::RoundRest`,
  `cwf-review-round-rest`, the `rest-<run-key>` record, `phase_rests` and the readers'
  rest handling, its test, its hash entries, the "rested round" glossary entry and every
  doc and skill reference to it go. The run-record protections the first pass built stay
  for the records that remain (`migrated`, `discarded`, `blank`): the Edit/Write denies,
  the TrustFiles Bash rule and the narrowed review exclusion; only their `rest-*` entries
  go. The owner removes the stale `rest-*` denies from `.claude/settings.json`, which the
  merge helper never prunes.
  - Earns: the Constraints forbid a second owner route; code that still provides one
    would keep the overlap bugs the revision cites. The protections earn their keep on
    the remaining records, which are as forgeable as `rest-*` was.
  - AC: nothing under `.cwf/`, `.claude/` or `t/` reads, writes or names `rest-<run-key>`,
    `rested` or `cwf-review-round-rest`, and `checkpoint-commit.md` and the glossary name
    the FR4 waiver as the route for a round with no record.

### User Stories
- **As an** adopter upgrading CwF across many releases, **I want** the exec phase's review
  rounds to be recorded **so that** the phase closes without discarding a correct review.
- **As the** owner of a task stuck on a record-less round, **I want** to waive it **so
  that** the phase closes.
- **As a** reviewer with no Bash, **I want** to see which files an upgrade set aside **so
  that** I can tell whether something that is not vendored was hidden from me.

## Non-Functional Requirements
### Performance (NFR1)
- No subprocess or git call per set-aside path. Earns: an upgrade sets aside thousands.

### Usability (NFR2)
- The refusal for a round with no record names the waiver as the owner's route, not only
  "re-run the review step". Earns: re-running cannot help when the redo halts over the
  cap, which is how the sibling looped.
  - AC: in FR4's sibling-shape fixture, the refusal printed before the waiver names it.

### Maintainability (NFR3)
- One statement of the block's bound, shared by the writer and the reader. Earns: two
  numbers kept in step by hand are how the defect arose.

### Security (NFR4)
- The context block and the FR2 path list stay data, never instruction: each path
  scrubbed to its closed character set and a bounded length. Nothing in CwF parses the
  list to make a decision. Earns: the list carries untrusted path names into a
  reviewer's context.

### Reliability (NFR5)
- An artefact or round record written by v2.0.321 still reads, and a recorded round keeps
  its meaning. One whose block is past the bound is refused `oversize`, and its phase
  closes by the FR4 waiver. Earns: adopters have rounds recorded before the fix.

## Constraints
- Perl, core modules only. `use utf8;` in every Perl file under `.cwf/`.
- Every hash-tracked file changed refreshes its `script-hashes.json` entry in the same
  commit.
- No change to how derived-upstream paths are classified (`CWF::Upstream`). Only how
  they are disclosed and read changes.
- No new run-record kind and no new owner route. Earns: the first pass broke exactly this
  (the `rested` record and `cwf-review-round-rest`), and the overlap bugs that followed
  cost three review rounds.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No. There are two: the
  size contract (FR1–FR3) and the waiver (FR4, with FR5 removing what it replaces).
- [ ] **Risk**: Are there high-risk components that need isolation? FR4 touches the
  closure gate, but it widens one existing check, judged by the same reviews.
- [ ] **Independence**: Can parts be worked on separately? Yes, in principle, but FR4 is
  tested with a round that FR1's defect produced, so the two stay together.

One signal (independence) applies weakly, so there are no subtasks.

## Acceptance Criteria
- [ ] AC1 (FR1, FR2): a 1000-file upgrade round is recorded, closes, and discloses every
      set-aside path.
- [ ] AC2 (FR1, FR3): the reader's refusals hold, and an oversize block fails at build
      time as a reported CwF defect.
- [ ] AC3 (FR4, NFR2): in fixtures of the sibling's shape, one owner waiver closes the
      phase, the refusal before it names it, and content or rounds after it are not
      covered; an altered record is not waivable. The owner confirms the same on a copy of
      the sibling task at g-.
- [ ] AC4 (NFR5): artefacts and records from v2.0.321 still read; one past the bound is
      refused `oversize`, and its phase closes by the FR4 waiver.
- [ ] AC6 (FR5): the rest route and its record are gone, and the remaining run-record
      protections hold.
- [ ] AC5: `prove -rQ t/` passes.

## Review: requirements

Run key: `07e1e98ca90b-1796892131`

### Security Review

**State**: findings

Summary: the owner waiver for a record-less round binds no run-key set or end tree, so a record lost later is silently covered; a present-but-tampered record is not excluded from the waiver; the plan is silent on keeping or removing the already-shipped run-record denies; the lower-only test-seam bound was dropped

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/plan-reviews/requirements/07e1e98ca90b-1796892131/security.md`

### Robustness Review

**State**: findings

Summary: a waiver on a round with no record has no stated anchor, so content after it cannot be refused; one waiver's reach over several record-less rounds and a recorded latest round's findings is undefined; the abandoned rest route stays in the tree; scrubbed set-aside paths cannot be found as promised

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/plan-reviews/requirements/07e1e98ca90b-1796892131/robustness.md`

### Improvements Review

**State**: findings

Summary: the replaced owner rest route (module, helper, test, rested records, about 20 file references) is still in the tree and no requirement removes it; the waiver requirement restates the existing anchor ordering rather than naming the two checks it relaxes

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/plan-reviews/requirements/07e1e98ca90b-1796892131/improvements.md`

### Misalignment Review

**State**: findings

Summary: the requirements replace the owner rest route with the waiver but never require removing the rest helper, record kind, glossary entry and docs already in the tree; the build-time refusal calls every oversize block a CwF defect, ignoring the project's own exclusion rules

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/plan-reviews/requirements/07e1e98ca90b-1796892131/misalignment.md`

### Privacy Review

**State**: no findings

Summary: the requirements plan and its changeset name no people, hosts, accounts, internal URLs or local tool output; the affected sibling project stays unnamed, and session ids and fixtures are generated or synthetic

### Best-Practice Review

**State**: findings

Summary: first-pass rest route still in the tree with no criterion requiring its removal; build-time overflow always blamed on CwF though project exclusion rules can cause it; waiver's next-window anchor untested; scrubbed set-aside paths cannot all be found as promised; old artefacts judged against a bound no requirement changes

Report: `implementation-guide/322-bugfix-context-block-over-256-lines-voids-round-record/plan-reviews/requirements/07e1e98ca90b-1796892131/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
FR1–FR4 met as written. The AC5 route changed twice after b-: the rest route (pass 1) was replaced by the latest-round waiver covering earlier record-less rounds, and a record-less latest round is redone, with an over-cap window waiver starting its next window (g-).

## Lessons Learned
AC3's "one waiver" did not survive contact with the sibling's real state; checking an AC against the motivating case early would have caught it.

## Review: Owner Choice (Re-review)

**State**: re-review

The owner chose this in the question dialog.

```text
round f410bc3f31dc-1796832058 digest-of-round 524707720d61
path dialog session f33ff01f-2078-44e9-be08-b00a525688f7 call toolu_01SsECa4YfsSoDLfaDCgAUfx
digest 318c2a379b0e
```
