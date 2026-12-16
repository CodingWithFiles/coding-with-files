# Git-native sealed review change management - Requirements
**Task**: 324 (bugfix)

## Task Reference
- **Tracker ID**: internal-324
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/324-git-native-sealed-review-change-management
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,privacy,best-practice

## Goal
Define functional and non-functional specifications for Git-native sealed review change management.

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
- **Simple is weighted up for this task, to roughly equal Correct.** Reason: 323 failed
  on complexity, not on correctness; every added rule there created a new way for a
  correct owner decision to be refused. A requirement that adds a rule must show the
  failure it prevents.
- **Correct (provenance) traded for Simple and Useful by default**: an unsigned seal
  proves structure, not who decided. The owner chose this (a- "The model": assurance is
  the user's own git signing); signing is the user's opt-in.
- **Useful (reading old records) traded for Simple**: in-flight phases with records
  from before this change need one owner waiver each (FR8), and lose review credit
  from before it, rather than CwF keeping the code that reads every old record shape.
- **Correct (in-tool consent check) traded for Simple**: the default level drops the
  transcript-verified owner dialog; the owner runs the waiver command themselves, the
  agent's shell stays denied it, and forgery resistance comes only from signing (FR6,
  FR7).

## Background (owner, 2026-12-13)
Restated from a- because every requirement below executes it: a phase's work is a
sequence of commit ranges; each range from one review point to the next carries
exactly one review or one waiver; a range with nothing in it carries nothing.
Main's record machinery for this (round records, disposition records, owner records,
digests over them, record-time checks) is replaced, not extended; 323 added a further
layer on top of it, which is why 323 was archived. Baseline measured on main (94381391),
production lines in the review and closure code: `TaskState.pm` 7,564,
`OwnerDialog.pm` 333, `ReportPreserve.pm` 1,282, `SecurityReview.pm` 736,
`security-review-changeset` 2,979, `cwf-record-code-review-disposition` 914,
`cwf-checkpoint-commit` 647, `review-report-preserve` 1,362,
`cwf-record-finding-resolution` 404, `security-review-classify` 394,
`cwf-record-reviewers` 184: **16,799 lines**.

## Functional Requirements
### Core Features
- **FR1 — Coverage, read from git.** A task keeps two chains of ranges, one for plan
  reviews and one for exec reviews, each starting at the task's Baseline Commit. In each
  chain every range up to the last review point is covered by a passing review or
  waiver, and each range starts where the previous one ended. Each review or waiver
  records the phase it belongs to. The order and the range of each are read from the
  version history, never from file contents, timestamps or record order. Reviews and
  waivers cover committed content. One that fails FR2 or FR7, or whose ends are not
  ancestors of HEAD (an amend or rebase), is skipped: its range is a gap the next
  review or waiver fills. Where passing ones overlap, the later one by ancestry governs
  the range it contains; overlap is never an error.
  *Accept:* a chain with two reviews and a waiver lists its three ranges in order from
  git alone, each with its phase; an `error` review followed by a clean review of the
  same range closes; after a signed waiver from the Baseline Commit, turning signing
  off still closes; after an amended checkpoint, one waiver closes.
- **FR2 — A review counts only when it ran.** A range counts as reviewed only when the
  round has a report for every lens in the phase's declared lens set (as today, held in
  code; glossary "reviewers launched"), each arrived by the review-capture route (as
  today), none is `error` or absent, and every finding is resolved. An empty or unknown
  declared set refuses closure.
  *Accept:* a review with a missing, `error` or hand-written report, or an unresolved
  finding, does not cover its range; an empty declared set refuses closure.
- **FR3 — Work under review.** For plan reviews, the work under review is the task's
  plan files (a–e). For exec reviews, it is every tracked path outside the task's
  directory, plus files in the task directory other than its phase files and round
  output. Phase-file prose of f–j is not exec work under review, by the owner's
  decision ("code changes (for exec reviews)"). A round's own record and reports land
  with its review, so they fall outside every range; closure decides whether a range
  is empty before it writes anything. The existing review exclusions
  (`security-review.md` § "Exclusions") still apply, taken from the state at the last
  review or waiver; a change to the settings that define them is work under review.
  Nothing is excluded line by line.
  *Accept:* (a) a plan-body edit after the last review makes the plan range non-empty;
  (b) a code edit committed together with a round's reports makes the exec range
  non-empty; (c) recording a round leaves its range empty; (d) closure's own writes
  never fall inside a range it judges; (e) a new non-phase file in the task directory
  makes the exec range non-empty; (f) a wider exclusion committed with code changes
  leaves the exec range non-empty.
- **FR4 — Empty range needs nothing.** When the work under review in the tree about to
  be committed matches the last review or waiver, the phase closes with no further
  round and no owner sign-off. Uncommitted edits to work under review make the range
  non-empty; untracked files do not (sandbox placeholders included). The squash
  refuses while the exec range is non-empty, so an untracked file added later cannot
  reach main unreviewed.
  *Accept:* an unchanged phase closes with no round and no question; an uncommitted
  edit to a plan file or to code refuses closure; a code commit after g- refuses the
  squash.
- **FR5 — Waiver in one owner step.** The owner waives a range in one step, and
  closure accepts it with no further record or sign-off; only FR7's and NFR5's checks
  apply. The waiver shows the range it seals (its end, commit count and changed paths)
  and seals exactly the end the refused closure named, refusing if HEAD has moved.
  *Accept:* from a refused closure, one owner act and one retry close the phase; a
  commit made after the refusal is not covered by the waiver.
- **FR6 — Waivers come from the owner.** An owner act is a command the owner runs in
  their own terminal. CwF writes a waiver only from that command; the agent's skills
  never run it, and the agent's shell is denied it, as the owner route is today.
  *Accept:* the agent's tool-check denies the waiver command; no skill names it.
- **FR7 — Assurance is the user's choice.**
  - **FR7a** The repo user chooses whether reviews and waivers must be signed; the
    default requires no keys. *Accept:* with the default, unsigned ones close.
  - **FR7b** The choice, the trusted signers and the signing program are read only
    from the account's global and system git config (home found from the account, not
    the environment), and the allowed-signers file it names; environment overrides,
    includes and worktree config are ignored. These sit outside the repository, where
    the sandboxed agent cannot write. *Accept:* a value supplied by the environment,
    an include or the repository has no effect; g- confirms a sandboxed write to the
    global config and to the allowed-signers file is refused.
  - **FR7c** Closure refuses while any repo-local signing setting is present (signers,
    format, program, level), and names it. *Accept:* each, set repo-locally, refuses.
  - **FR7d** With signing required, closure refuses a review or waiver that git does
    not verify. Each is judged at the level in force at closure. *Accept:* an unsigned
    waiver is refused and a signed one accepted; a review or waiver made under the
    default is refused once signing is required, and one signed waiver from the
    Baseline Commit then closes.
  - **FR7e** The review docs say: at the default level closure cannot tell an owner's
    waiver from one forged with plain git (structure only); without the sandbox the
    signed level is no stronger than the default; a signature proves who decided only
    when each signing needs the user's presence (a hardware touch, or a passphrase not
    cached). *Accept:* the review docs state all three.
- **FR8 — Records from before this change.** Records written before this change are
  not read for coverage. A phase that has them closes through one owner waiver
  starting at the task's Baseline Commit; the waiver needs only commits and never
  parses an old record. No record is edited by hand.
  *Accept:* a fixture with the sibling install's records (record-absent rounds, two
  same-start window waivers, an over-cap halt, one malformed record) closes f- this
  way, and its next review window starts at the waiver's end, not at the baseline.
- **FR9 — Round limits and the cap still hold.** Unchanged:
  - **FR9a** the round limit holds;
  - **FR9b** a range too large for one reviewer stops and goes to the owner: review it
    or waive it.
  Deferring becomes leaving a range without a review or waiver, so the next review
  covers it; re-reviewing becomes reviewing again. Their records and closure tokens are
  retired.
  *Accept:* the existing tests for FR9a–b pass; a test changes only if c- names it as
  asserting a retired record format.
- **FR10 — Inspectable after the squash.** After the squash onto main, each phase's
  reviews and waivers, with their ranges, can be listed from the task's checkpoints
  branch.
  *Accept:* git's own log over the checkpoints branch lists each phase's ranges; no new
  listing command.
- **FR11 — Name what is replaced.** c- maps each glossary term this touches (seal and
  sealed, review end, review window, mark, disposition coverage, code-review waiver,
  owner route, supersession, halt discharge, reviewers launched, and the rest it finds)
  to keep, redefine or retire, and lists every consumer of the replaced records
  (closure, the next-window anchor, verdict summaries passed between phases, the
  declared lens set, validate, the retrospective tools, and the rest it finds), each
  with keep or drop.
  *Accept:* c- holds both lists; nothing it marks retired is referenced in installed or
  shipped paths (`.cwf/`, `.claude/`) after f-; task history is exempt.

### User Stories
- **As the** owner **I want** to waive a range in one step **so that** a decision I made
  is never refused by the tooling that recorded it.
- **As the** owner **I want** an unchanged phase to close without another round **so
  that** I am not asked to sign off on nothing.
- **As a** repo user whose signing needs my presence **I want** waivers to need my
  signature **so that** the agent cannot forge my decision (FR7).

## Non-Functional Requirements
### Performance (NFR1)
- None: no performance failure is named, and closure reads a short commit chain.

### Usability (NFR2)
- Every closure refusal names its cause and one route that leads to closure (review,
  waive, or fix). *Check:* each refusal test asserts a cause and a route.
- No new owner concept: the owner meets "review" and "waive" only.

### Maintainability (NFR3)
- New production code for this task: at most 300 lines added (a- Line Budget).
- Net change: at least **2,000 lines deleted**. Going over the new-code budget or
  under the deletion target is a stop: put it to the owner.
- Measure: `git diff --numstat <Baseline Commit> HEAD -- .cwf/lib .cwf/scripts`,
  excluding tests and docs; added lines count against the budget, added minus deleted
  against the target. (Main's review and closure code, for scale: 16,799 lines in the
  files listed under Background.)

### Security (NFR4)
- At a signed level, a review or waiver closure accepts cannot be produced without the
  user's signing key (FR7).
- Reviewer output stays untrusted data: a report's verdict gates whether a review
  counts (FR2), but never decides order or range. *Check:* a report claiming a
  different range changes nothing.

### Reliability (NFR5)
- Fail closed: when history cannot be read or a value fails to parse, closure refuses;
  it never reads as reviewed. *Check:* a corrupted value refuses closure.

## Constraints
- Perl code follows `docs/conventions/perl.md`; git path output follows
  `docs/conventions/git-path-output.md`.
- Hashed files updated through the hash convention.
- Single-developer, linear git, forward-only tooling.
- Records already written are superseded by an owner act (FR8); never rewritten by
  hand.
- Nothing ported from the 323 archive; lessons only.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one record (FR1–FR8)
- [x] **Risk**: Are there high-risk components that need isolation? The record every
  review reads
- [ ] **Independence**: Can parts be worked on separately? No

One signal; no subtasks (a- agrees).

## Acceptance Criteria
- [ ] AC1: FR1–FR11 acceptance checks and the NFR2, NFR4 and NFR5 checks pass; the
  sibling-install fixture (FR8) closes f- end to end.
- [ ] AC2: NFR3 holds by its measure: at most 300 lines added and at least 2,000 net
  deleted.
- [ ] AC3: `prove -rQ t/` passes and `cwf-manage validate` is clean.

## Review: requirements

Run key: `e0220e8bf859-1797204202`

### Improvements Review

**State**: findings

Summary: excluding status and launched-lens lines inside phase files keeps the line-masking machinery the task deletes, when retiring the launched line and writing status after the emptiness check needs none; the fixed baseline list misses plan-round-resolve; doc and route clauses repeat

Report: `implementation-guide/324-bugfix-git-native-sealed-review-change-management/plan-reviews/requirements/e0220e8bf859-1797204202/improvements.md`

### Misalignment Review

**State**: findings

Summary: required-lens rule re-labels the existing code-declared lens set as "configuration", inviting a new config key; "seal" is used undefined while the glossary already uses "sealed" for the record digest being replaced

Report: `implementation-guide/324-bugfix-git-native-sealed-review-change-management/plan-reviews/requirements/e0220e8bf859-1797204202/misalignment.md`

### Robustness Review

**State**: findings

Summary: two passing seals that overlap leave the phase permanently unclosable; an empty or missing configured lens set passes every review; an unadded new code file, an amended checkpoint and free-text status lines each escape or stall closure

Report: `implementation-guide/324-bugfix-git-native-sealed-review-change-management/plan-reviews/requirements/e0220e8bf859-1797204202/robustness.md`

### Security Review

**State**: findings

Summary: agent-editable review exclusions can make their own commit read as empty and skip review; git config from the agent's environment, worktree config or includes bypasses the out-of-repo signing settings; a one-step waiver can seal commits the owner never saw

Report: `implementation-guide/324-bugfix-git-native-sealed-review-change-management/plan-reviews/requirements/e0220e8bf859-1797204202/security.md`

### Privacy Review

**State**: no findings

Summary: requirements plan and its changeset name no person, host, account, private project or internal URL; the other install is described only generically

### Best-Practice Review

**State**: findings

Summary: the signed level still relies on an unchecked claim that the sandboxed agent cannot write the outside-repository signing settings; fail-closed, refusal-route and several docs clauses have no acceptance check

Report: `implementation-guide/324-bugfix-git-native-sealed-review-change-management/plan-reviews/requirements/e0220e8bf859-1797204202/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 324
**Blockers**: None

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Every FR was met. Two exceptions: FR10 was checked at j- on the checkpoints branch, and half of FR7b (an allowed-signers file) was not run (see g-).

## Lessons Learned
The three b- rounds raised 15 findings, all applied. None of them added any mechanism.
