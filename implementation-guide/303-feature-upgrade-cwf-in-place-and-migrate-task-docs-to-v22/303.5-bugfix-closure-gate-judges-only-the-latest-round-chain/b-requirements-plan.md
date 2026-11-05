# Closure gate judges only the latest round chain - Requirements
**Task**: 303.5 (bugfix)

## Task Reference
- **Tracker ID**: internal-303.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: bugfix/303.5-closure-gate-judges-only-the-latest-round-chain
- **Template Version**: 2.2
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define functional and non-functional specifications for Closure gate judges only the latest round chain.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
Terms: a phase's **round records** (glossary) and **code-review waivers** (glossary), the
latter either a **round waiver** or an **over-cap waiver**
(`.cwf/docs/skills/security-review.md` § "The owner's answer for a round (Task 302.4)");
each has a start and an end. The **mark** (glossary) is where a phase's review starts. A
**chain** is records linked end-to-start, as the existing tip walk follows them. The
**latest round** is the round the existing selector of a phase's previous round names
(run-key epoch order, ties by key).

- **FR1 (owner's instruction)**: The closure gate judges a phase only by the latest
  chain. A record is on it if and only if the walks below reach it; every other record
  neither satisfies nor blocks the gate. From the latest round:
  - walk back through records whose end is the current start;
  - walk forward, repeatedly, through records whose start is the current end, to a tip.
  
  The gate's checks apply to that tip.
  - AC: a phase whose earlier chain is cut off from its mark, with a latest chain that
    starts at the mark and passes every other check, closes (303.1.4 d- shape).
  - AC: K rounds fork from one ladder start; the latest passes; the phase closes (303 c-
    shape).
  - AC: an older chain that would pass does not let a phase close when the latest chain
    fails.
  - AC: a clean round A whose epoch is skewed later, then an over-cap waiver, then a
    newer round B with open findings: the forward walk reaches B and the phase does not
    close.
  - AC: a round followed by an over-cap waiver still closes (today's TC-3.4 shape).
  - AC: an over-cap waiver on a superseded or round-less side chain does not block
    closure.
  - AC: 303's g- (Pass 1 round `3f8eaa46b397-1793441467`, Pass 2 rounds
    `5ea8fdcbc223-1793479851` and `46182627866a-1793479974`, and the owner's round waiver
    of the last) resolves to the Pass 2 chain.
- **FR2**: Walk edge cases:
  - a record other than the latest round whose start equals its end neither extends the
    chain nor forms a fork. The latest round itself is always on the chain, even when its
    start equals its end (a re-review of unchanged content);
  - going back, the chain reaches the mark when any path back does;
  - going forward, the walk never enters a record already on the walk back (a reverted
    tree); any other revisit ends the walk with `end-ambiguous`;
  - going forward, two records that start at the current end with different ends are a
    fork, and the gate refuses `end-ambiguous`.
  - AC: a same-tree record beside the chain changes nothing; a same-tree latest round is
    still judged.
  - AC: two records ending at the chain's start, one path reaching the mark, close.
  - AC: a fork after the latest round refuses `end-ambiguous`.
  - AC: round 1 reviews X→Y, the change is reverted, round 2 reviews Y→X: the gate judges
    round 2 at X.
  - AC: records whose forward links form any other cycle end with `end-ambiguous`.
- **FR3**: "Latest" uses that existing selector. No second ordering is introduced, and
  nothing new is written into existing records. A round waiver stands where the round it
  names stands.
- **FR4**: Any round in the phase whose run-key epoch cannot be read refuses closure,
  because the latest round cannot then be chosen. Today such a round sorts as earliest.
  Run keys are written by CwF's own helper, so an unreadable one is a tampering or
  corruption signal. The block is deliberate and is not cleared by a waiver or a
  re-review. It clears only when the owner repairs the record outside the gate, for
  example by restoring it from git history.
  - AC: a round whose run-key epoch cannot be read, on or off the chain, refuses closure,
    and the refusal names that run key.
  - AC: once the record is restored, the phase closes.
- **FR5**: Every refusal the gate has today still fires for the latest chain: a change
  after the round, a non-terminal round, an unresolved finding, and `start-not-the-mark`
  when the chain does not start at the mark (the previous phase's tip, or the phase's own
  ladder start).
  - AC: each of these refusals, already covered in `t/latest-end.t` and the closure
    tests, still passes with the latest chain substituted.
  - AC: a latest chain that starts at neither mark refuses `start-not-the-mark`.
- **FR6**: A declined or unprobeable latest round refuses, even when an older chain would
  pass. Today a declined record beside a usable one is skipped. Any other declined round
  is still ignored, even when it has no start or end (an aborted round).
  - AC: a declined latest round beside a passing older chain refuses.
  - AC: an unprobeable latest round (its end tree absent) beside a passing older chain
    refuses.
  - AC: an aborted older round beside a passing latest chain closes.
- **FR7**: The next review round's window, the gate, and the previous phase's tip used as
  this phase's mark all apply this rule. A refusal while deriving the previous phase's tip
  blocks only a chain that needs that tip. A chain that starts at the phase's own ladder
  start is unaffected. When no mark is reached, the gate's refusal names the
  previous-phase refusal as its reason, rather than falling back silently.
  - AC: one test drives both callers (window start and gate) over the same cut-off-chain
    records and checks they pick the same end.
  - AC: when the previous phase has its own cut-off chain, this phase's mark is the
    previous phase's latest-chain tip.
  - AC: the previous phase refuses, and this phase's chain starts at its ladder: it
    closes.
- **FR8**: The rule is not applied when the selector finds no round to name. Today's rule
  applies unchanged in two cases:
  - a phase with only waivers (`none`);
  - a phase whose every round is a migrated v2.1 round (`migrated`).
  - AC: a waiver-only phase, and an all-migrated phase, each close or refuse exactly as
    they do today.

### User Stories
- **As the** owner **I want** a phase to close on its latest review chain **so that**
  revising an earlier phase does not leave a later phase permanently unclosable.
- **As the** owner **I want** stale rounds to have no say **so that** a superseded
  "clean" round cannot close a phase whose current review failed.

## Non-Functional Requirements
### Performance (NFR1)
- Not applicable: the gate reads a handful of records per phase.

### Usability (NFR2)
- A refusal still names its reason from the existing decline vocabulary; no new token
  unless c- shows one is needed.

### Maintainability (NFR3)
- The changed rule, and its reversal of Task 276 D6 (two unrelated ends are ambiguous),
  are documented where the rule lives.

### Security (NFR4)
- Content from the mark to the worktree stays fully reviewed: the latest chain must start
  at the mark, and the gate's change-after-round check runs from its tip.
- Accepted limit: run-key epochs are the reviewing machine's clock. Skew along the latest
  chain is harmless, because the forward walk follows linkage. Skew between two unlinked
  chains, and a same-second tie broken by key, can pick the wrong chain as latest. That is
  accepted for a single-developer tool and recorded here.

### Reliability (NFR5)
- Not applicable beyond the acceptance criteria below.

## Constraints
- Perl core modules only; `use utf8;`.
- No hand edit to existing round records or dispositions anywhere in the repository.
- 303's stashed g- work is restored and committed only after this subtask lands on 303.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No: already a subtask
- [ ] **Independence**: Can parts be worked on separately? No

## Acceptance Criteria
- [ ] AC1: every FR's acceptance criteria pass as automated tests.
- [ ] AC2: full `prove -rQ t/` passes; `cwf-manage validate` OK.
- [ ] AC3: after the fast-forward into 303, `cwf-checkpoint-commit 303 g` succeeds with
  the restored g- work.

## Review: requirements

Run key: `a16614483992-1793495005`

### Security Review

**State**: no findings

Summary: whole-chain forward walk and refusal on an unreadable round timestamp close both earlier gaps; full coverage from the mark is kept, forks and declined latest rounds fail closed; no new attack surface

### Best-Practice Review

**State**: findings

Summary: the waiver-only and migrated-phase fallback, the cycle-stop rule and the unprobeable-latest refusal still have no acceptance tests; the unreadable-timestamp refusal does not say whether an off-chain or ignored aborted round triggers it, or which waiver clears it

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.5-bugfix-closure-gate-judges-only-the-latest-round-chain/plan-reviews/requirements/a16614483992-1793495005/best-practice.md`

### Improvements Review

**State**: no findings

Summary: both earlier simplifications are applied (the recency refusal is gone and being on the chain now means the walk reaches it); the plan reuses the existing selector, tip walk and refusals, and its one new refusal (an unreadable round timestamp) stops the gate from choosing an older chain and closing over it

### Robustness Review

**State**: findings

Summary: the forward walk's result is undefined when a reverted tree makes the records loop, so the gate may judge an older round; an unreadable round timestamp refuses closure, but the waiver or re-review offered as the way out may not clear it, leaving the phase blocked for good

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.5-bugfix-closure-gate-judges-only-the-latest-round-chain/plan-reviews/requirements/a16614483992-1793495005/robustness.md`

### Misalignment Review

**State**: no findings

Summary: the requirements reuse the existing previous-round selector, the tip walk and its refusal names, the glossary terms, and the existing tests; nothing is reinvented and no convention is broken

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR8 are implemented and tested (g-). AC3 is pending 303's own g-.

## Lessons Learned
See j-retrospective.md.

## Review: Owner Choice (Waived)

**State**: waived

round 4 fixes add stated outcomes and tests only, rule unchanged; security clean two rounds

```text
round a16614483992-1793495005 digest-of-round 86c641e3134d
superseded re-review
digest 6e711377a387
```
