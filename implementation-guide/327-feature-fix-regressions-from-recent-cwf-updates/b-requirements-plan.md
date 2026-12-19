# Fix regressions from recent CwF updates - Requirements
**Task**: 327 (feature)

## Task Reference
- **Tracker ID**: internal-327
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/327-fix-regressions-from-recent-cwf-updates
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Fix regressions from recent CwF updates.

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
Correct leads: every fix makes code, output and docs agree. Simple is weighted next, above
Efficient by the usual factor, and is the tie-break between ways of reaching Correct: where
a fix can be a docs change or a deletion instead of new mechanism, it is (the owner asked
for no "massive blow out in code"). One trade is made against Correct: the agent-close
route records the round-limit fixes under the next phase's letter, so history attributes
f-'s fixes to g-; accepted (owner, a-) because the flagged resolutions in f-'s round still
record them, and the alternative is a closure-gate exception.

## Functional Requirements
### Core Features
- **FR1 — Agent close says what the gate does.** At a phase's round limit, every text an
  agent follows describes the route the closure gate allows. The texts are: the glossary's
  "agent close" and "round limit", `checkpoint-commit.md` § "At the round limit",
  `plan-review.md` step 7, `.cwf/docs/abstractions/wf-phase.md` (which says an
  agent-closed phase "carries fixes"; it becomes "leaves its fixes to" the next reviewed
  phase), the "At the round limit" text in the plan and exec phase skills, and the line
  `control` prints. They agree with the glossary's `flag` entry (an agent-closed phase
  relies on the next reviewed phase); none gets wording of its own. `security-review.md`'s
  `note agent-closed` description is checked against the route. The route, in order: flag
  every finding; close the phase with a closing commit that carries no work under review
  (the status change and the round's own records only); then apply the fixes as the next
  reviewed phase's work, whose rounds review them. This holds when the fixes edit the
  phase's own file (a plan phase). The texts also state FR1a's g- rule.
  - Acceptance: a fixture reaches the round limit and follows the route through the real
    closure gate, once for a plan phase whose fixes edit its own file and once for an
    exec phase; the gate accepts the closing commit, the next phase's work commit carries
    the fixes, and the next phase's changeset includes the fixed paths and the
    `note agent-closed` line. A search at g-, recorded as evidence, finds no text saying
    the closing commit carries the fixes (a one-off check, not a test that pins wording).
- **FR1a — At g-, an applied fix at the round limit goes to the owner.** g- has no later
  reviewed phase to review a fix, so at its round limit any finding flagged `applied`
  sends the phase to the owner (today only a security one does). The owner's route is a
  waiver. If the owner declines it, g- stays blocked until the fix is withdrawn and its
  finding flagged `declined`, which is open only to a finding that is not a security
  finding (a security finding is never declined; for one, the waiver is the only exit).
  This is a known stop, stated as such. The gate becomes stricter, never looser (owner
  decision, a-, as applied at b- rounds 2–3).
  - Acceptance: a g- fixture with an applied non-security fix at the limit gets the owner
    condition, not an agent close; the same with the fix withdrawn and flagged
    `declined` gets the agent close; a security finding withdrawn and flagged `declined`
    is refused.
- **FR2 — Exec size measures again.** g-'s size-against-plan check reports a measured
  figure for f-'s work on a task whose f- has no Review Anchor line, which is every task
  since Task 324 (none of 325's or 326's f- files carries one; nothing writes it).
  The range is f-'s window as the seal chain defines it, so the measure and the changeset
  count on one basis.
  - Acceptance: on a fixture task with sealed f- work and no Review Anchor, the check
    prints the measured size over f-'s seal-chain window, and the fixture asserts the
    window's two ends. A task that does carry a Review Anchor,
    and the existing "no comparison" outcomes ("f- not closed", "d- missing"), behave
    as before.
- **FR3 — A phase with nothing left to commit still closes.** When every change of a
  phase, in any phase, is already in sealed work commits, the phase still gets a closing
  record that marks it Finished in history and that `cwf-active-hours` measures.
  `CWF::Seal::_write_seal`, the existing writer of a commit that changes no files, is the
  pattern c- reuses or rejects. (Evidence from b- of this task: a closing commit that
  carries the round's records succeeds even when the phase file is unchanged; the failure
  needs a phase with no uncommitted round records either.)
  - Acceptance: on fixtures where all of g-'s, and of a plan phase's, changes are in
    sealed work commits, closing succeeds and `cwf-active-hours` reports a figure for
    the phase, not "unmeasured". Closing is refused, with the same refusal as any
    closing commit, when a finding is unresolved, when the newest round is not terminal,
    when unsealed work exists, when g- is at the round limit with an applied fix and no
    owner waiver (FR1a), and when the closing record would carry work under review.
- **FR4a — No shipped text describes the dead cutover rule.** No shipped text
  (`cwf-manage validate` output, docs, POD) tells an adopter to set
  `preserve-cutover-task` or `round-binding-cutover-task`, or describes the task-number
  cutover rule: this includes `security-review.md` § "The vintage rule, and its limit" and
  the stale POD reference to `_lens_corroborated` in `TaskState.pm`.
  - Acceptance: a search of shipped files finds neither key nor that section's rule
    outside CHANGELOG history.
- **FR4b — No dead cutover code.** No symbol, comment or test fixture whose only subject
  is the two keys or their defaults remains. Today these are: `%CUTOVER_DEFAULT`,
  `_configured_cutover`, `cutover_unconfigured`, `preserve_cutover_unconfigured` (and its
  export), `%_cutover_cache`, `REVIEW_PRESERVE_CUTOVER`, `REVIEW_ROUND_BINDING_CUTOVER`
  and their rationale comment in `.cwf/lib/CWF/TaskState.pm`; the cutover note and its
  import comment in `.cwf/scripts/cwf-manage`; and the test fixtures that use them
  (`t/lib/CWFTest/ValidateTree.pm`, `t/cwf-manage-phase-set-history.t`,
  `t/cwf-manage-section-refs-guard.t`), whose key-setting config can become FR4c's
  fixture. `PRIVACY_LENS_CUTOVER`, which is still read, is out of scope.
  - Acceptance: none of those names remains in `.cwf/` or `t/`, and no code reads either
    key.
- **FR4c — A config that still sets the keys stays valid.**
  - Acceptance: `cwf-manage validate` on a config setting both keys reports no error
    about them.
- **FR5 — Phase ends chain; `control` asks only with something to ask.** Owner
  decision (2026-12-19, b- round 1): the workflow avoids stopping for the human except
  for a conflict over usefulness or architecture, or an owner route. In the glossary's
  terms, an "owner condition" is any case where `control` sends the phase to the owner:
  in code, `limit_decision`'s owner answers, `owner_question` returning `ask-user`, and
  the seal and format-version refusals. The conditions split by who can see them:
  - `control` judges the ones it detects: an open or raised finding, the round-limit
    owner route, a seal refusal, an unreadable format version, and a reviewed phase with
    no seal of its own or no commit yet.
  - The agent raises a usefulness or architecture conflict, and honours an explicit
    owner instruction to pause (as in this task: "review the plans before we exec"). An
    owner pause takes precedence over `continue`; that statement has one home, edited
    and checked (c- names it); no other text is edited for it.

  The positive "nothing open" result is `control`'s existing exit order: every condition
  it detects, or cannot read, exits `ask-user` before the Finished branch. So, for every
  phase, not only g-: reaching the Finished branch with a next phase named answers
  `continue`, with the `Next phase: /cwf-<stem>` line unchanged. A phase whose format
  keeps no review rounds (a-, e-, h-, i- in v2.2) has nothing to detect and chains. A
  phase that has been agent-closed and whose closing commit is made is Finished: it
  answers `continue` with `Next phase:`, not the "agent close: commit the phase" line
  (today it repeats that line after the commit; seen at this task's b-). Any other
  Finished case keeps `ask-user` and names its reason: the last phase ("Task complete"),
  a phase not in the task's type, a phase set that cannot be determined. Because the
  `Next phase:` line is unchanged, the phase skills' end-of-phase step and the glossary's
  `Next phase:` entry stay correct; their agreement is checked, not edited.
  - Acceptance: the existing Finished-branch cases in `t/workflow-manager-control.t`
    assert the new first token; TC-13 and the v22-rounds case already cover the seal
    refusal and the unreadable format. Added cases: the undetermined set (`ask-user`);
    an open finding and a raised finding (`ask-user`); a round-limit owner route
    (`ask-user`); a reviewed phase with no seal of its own (`ask-user`); a Finished phase
    with no review rounds (`continue`); an agent-closed phase after its closing commit
    (`continue` with `Next phase:`).
- **FR6 — Backlog closed.** The four backlog items this task fixes, and "cwf-manage
  validate suggests a later preserve-cutover-task than the documented rule" (made moot by
  FR4), are retired to CHANGELOG under Task 327. "cwf-project.json is read from the
  working tree, not the committed copy the security bound assumes" is already retired
  there as an accepted risk (done after a-).
  - Acceptance: none of those titles remains in BACKLOG.md; each is under Task 327 in
    CHANGELOG.md.

### User Stories
- **As the** agent at a round limit **I want** the docs to name the route the gate
  allows **so that** I close the phase instead of hitting a refusal.
- **As the** owner **I want** g- to report f-'s size against plan **so that** an overrun
  is visible before the retrospective.
- **As an** adopter **I want** validate to name only keys that do something **so that** I
  don't configure dead settings.
- **As the** owner **I want** phases to chain unless something needs me **so that** my
  turns go only to usefulness and architecture conflicts.

## Non-Functional Requirements
### Performance (NFR1)
- None: no change plausibly affects run time (dropped at b- round 1).

### Usability (NFR2)
- Any new or changed message is plain English, with no CwF-internal jargon, and names
  its object.

### Maintainability (NFR3)
- Production lines added, on `cwf-exec-size`'s edit-lines basis (added lines only; tests
  and docs excluded), are at most 80. FR4b is expected to delete more than the task adds.

### Security (NFR4)
- No change lets unreviewed or unwaived work into a closing commit: the closure gate's
  changed-work and finding checks, and `verify` at the squash, behave as before, except
  that FR1a's g- case refuses more.
- FR3's closing record passes the same closure checks as any closing commit (rounds
  terminal, findings resolved, the owner's waiver at g- where required) and carries no
  work under review.
- FR5's `continue` is reached only after every condition `control` detects, or cannot
  read, has exited `ask-user`; `continue` never replaces one.

### Reliability (NFR5)
- `prove -rQ t/` passes; `cwf-manage validate` is clean; each FR has a test, except two
  text checks recorded at g- as one-off searches: FR1's text agreement, and FR5's
  owner-pause statement in its home.

## Constraints
- The closure gate gets no exception that admits unreviewed work (owner decision, a-); a
  change that makes it stricter (FR1a) is allowed.
- Hash-tracked files edited refresh their sha256 in the same commit.
- `.claude/skills/` is write-denied to sandboxed Bash; skill edits go through the Edit
  tool, or an owner step if refused.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes, five small ones.
- [ ] **Risk**: Are there high-risk components that need isolation? No; NFR4 keeps the
  gate unchanged.
- [x] **Independence**: Can parts be worked on separately? Yes.

As in a-: each part is small, and splitting would multiply the review rounds. One task.

## Acceptance Criteria
- [ ] AC1: FR1–FR5 acceptance checks pass: FR1's gate fixtures and recorded search,
  FR2–FR5's tests.
- [ ] AC2: NFR3's line count is met, measured on the squash diff.
- [ ] AC3: NFR4 holds: the existing closure and `verify` tests pass unchanged, and FR3's
  refusal cases and FR5's owner-condition case pass.
- [ ] AC4: FR6's retirements are in CHANGELOG.md; `prove -rQ t/` and `cwf-manage
  validate` pass.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
FR1–FR6 met (g- TC-1–10). NFR3 missed: 174 added / 147 deleted, accepted by the owner.

## Lessons Learned
Write size NFRs as net goals, not caps on added lines.
