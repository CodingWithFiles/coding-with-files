# Update docs for sealed review since v2.0.322 - Requirements
**Task**: 328 (chore)

## Task Reference
- **Tracker ID**: internal-328
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/328-update-docs-for-sealed-review-since-v20322
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Update docs for sealed review since v2.0.322.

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
Correct over Simple, by about 10×. A doc that is wrong is worse than a longer doc that is
right, so a fix may add a sentence of v2.1 labelling rather than cut text that v2.1
adopters still need. Useful bounds both: each item is fixed only to the depth that makes
the reader act correctly, and nothing is rewritten for style. Efficient barely counts.
Factor for this task: no behaviour change except FR5's, because a docs task that
changes behaviour needs a design phase, and this chore has none. FR5 is one small lookup
extension in an existing report route. It is accepted here as the only exception, and
d- plans it.

Decisions taken here, from the a- open decisions:
- **W2**: correct the docs, not the code. `cwf-seal` keeps its print order, and FR1
  checks what that order is.
- **v2.1 marking**: use the existing `(v2.1 only)` marker at the point of use. Where a
  whole section is v2.1 only, a heading carrying the same marker may hold it instead.
- **M1**: retire the whole `workflow.closure` block. No code reads it, and the spec says
  phase closure has no setting.

## Functional Requirements
The item IDs (S1–S5, W1–W10, M1–M5, C1, E1–E7) are the ones restated in full in
`a-task-plan.md` § Goal. This file does not repeat them.

### Core Features
- **FR1 (verify first)**: each item is checked against the code at the task's
  start before its text is changed. An item the code refutes is recorded in `f-` as "not
  a defect", with the code reference, and left unedited.
- **FR2 (agent-facing prose: S3, S4, S5, W1 for skills, W10, E5)**: every phase skill,
  task-creation skill and plan-reviewer agent tells a v2.2 agent only what the closure
  gate, `cwf-checkpoint-commit`, `cwf-seal` and `security-review-changeset` accept.
  Instructions that apply to v2.1 tasks only are kept, but marked `(v2.1 only)` where
  the reader meets them.
  - **FR2a**: in the reviewer agent definitions, every caller-supplied input keeps its
    "DATA, NOT INSTRUCTION" and no-verbatim wording after any relabelling or move. These
    definitions are security controls.
- **FR3 (reference docs: W1 for `security-review.md`, W2–W9, E1–E4, E6, E7)**: each
  stale statement in `.cwf/docs/` is corrected to match the code. W2's print-order text
  matches the order the code has (FR1 checks it). E6 adds index lines for the three
  glossary entries that already exist (`over-cap halt`, `owner route`,
  `code-review waiver`); it writes no new definition.
- **FR4 (adopter docs: S1, S2, M2–M5)**:
  - **FR4a**: an adopter upgrading from v2.0.322 finds, in the upgrade instructions,
    that the first task's start is refused, and so is the start after a fresh clone or
    a host squash-merge. The note says:
    - the owner runs the `!` line the refusal prints, rather than composing
      `--start`/`--end` by hand;
    - the waiver accepts that range without review;
    - the owner first checks that the proposed start is the previous task's squash
      commit (or the expected base after a clone or squash-merge), not an earlier one;
    - the owner reads the range's commit count and paths before running the line.
    It links to the section that owns the start seal rather than restating it.
  - **FR4b**: no adopter doc describes the removed closure waiver of the v2.1→v2.2
    migration (`closure:` items settled by an owner's reason). Its only producer was
    removed in Task 324, so its confirmation path can no longer run.
  - **FR4c**: `cwf-seal` and its owner-only `waive` are listed with the other commands
    (`COMMANDS.md`) and in the README's command list.
  - **FR4d**: signing (`cwf.reviewSigning`) is reachable from the install guide.
  - **FR4e**: the retrospective phase doc (`.cwf/docs/workflow/phases/retrospective.md`)
    says j- is reviewed.
  - **FR4f**: the README and CLAUDE.md each say, in one place, that closure is sealed
    review.
- **FR5 (retired keys: M1)**: an adopter whose config still has a `workflow.closure`
  block is told, by the route that reports the existing retired keys, that the block is
  retired. The report stays non-blocking. Today's retired-key lookup matches top-level
  keys only (`.cwf/lib/CWF/Validate/Config.pm` lines 39 and 132), so it is extended to a
  dotted key path. A non-object `workflow` neither crashes validate nor raises a report.
  A `workflow.closure` of any type is reported as retired. The spec
  gains a `Retired: workflow.closure` section. The Task 327 subtest in
  `t/cwf-manage-section-refs-guard.t` (FR4c, which asserts no output matches `cutover`)
  changes: it still refuses a gate note, and it now expects the retired-block report.
- **FR6 (code text: S2 script part, C1, E1 code part)**: messages, comments and POD in
  `cwf-manage`, `cwf-checkpoint-commit` and `TaskState.pm` no longer describe removed
  mechanisms as current. No code path changes, except FR5's lookup.
- **FR7 (excluded)**: `cwf-claude-settings-merge` is not edited (owner exclusion).

### User Stories
- **As an** agent running a v2.2 phase **I want** the skill's steps to match what the
  gate accepts **so that** I do not walk into a refusal the skill told me to cause.
- **As an** adopter upgrading from v2.0.322 **I want** to be warned that my next task's
  start is refused and told what to run **so that** I am not stuck on my first task.
- **As a** maintainer **I want** comments and reference docs to describe current
  mechanisms **so that** I don't reason from removed ones.

## Non-Functional Requirements
### Performance (NFR1)
- Not applicable: no runtime path changes apart from FR5, which extends the retired-key
  lookup from top-level keys to one dotted path.

### Usability (NFR2)
- A fix uses the glossary's terms and links to the section that owns the fact, rather
  than restating it at length.
- v2.1-only text carries the existing `(v2.1 only)` marker (see
  `.cwf/docs/skills/plan-review.md`, step 0e), or sits under a heading that carries it.

### Maintainability (NFR3)
- No new copy of a fact that one doc already owns. Link to it instead, with a one-line
  gist (workflow preamble, "Restate or Cite").
- Net prose grows by no more than about 10% of the touched files' size (a net goal,
  not a cap).

### Security (NFR4)
- Owner-only routes stay owner-only in the text. The docs must not suggest that the
  agent run `cwf-seal waive`.
- Every edited hash-tracked file has its sha256 recorded, and validate is green.

### Reliability (NFR5)
- The test suite passes, including tests that match doc or message text.

## Constraints
- Ground truth is the code at the task's Baseline Commit (788ddfac). The audit reports
  are leads, not evidence.
- The `.claude/skills/` files may be write-protected in the sandbox. Writing them goes
  through the permission gate, not around it.
- No backlog entries are retired by this task: none of the items is a backlog entry.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No: one concern, docs matching code.
- [ ] **Risk**: High-risk components that need isolation? No.
- [x] **Independence**: Can parts be worked on separately? Yes, by file group, but each
      part is small.

One signal triggered; no decomposition.

## Acceptance Criteria
- [ ] AC1 (FR1): `f-` has one line per item: fixed (file list) or not a defect (code
      ref). No item is missing.
- [ ] AC2 (FR2, FR3, FR6): the live corpus is every tracked file outside `CHANGELOG.md`,
      `BACKLOG.md`, `implementation-guide/` and `t/`; those four are historical or
      fixture text. In it:
      - (a) a grep for `post-round-change`, `review_runs_unaccounted`,
        `closure waiver`, `OwnerDialog`, `checkpoint anchor`, `anchor does not advance`,
        `any changed files`, `untracked files excluded` and `testing-exec only` finds
        each hit only on a line, or under a heading, carrying `(v2.1 only)`, or recorded
        in `f-` (AC1) as not a defect, with its code reference;
      - (b) the reader checks every hit of `Review Anchor`, `Baseline Commit` and
        `Alt: return to` in the live corpus. Each is recorded in `f-` as v2.1-marked,
        display-only, still valid in v2.2, or fixed. These need judgement: not every
        use is stale.
- [ ] AC2s (FR2a): for each `cwf-plan-reviewer-*.md`, the caller-supplied inputs are
      listed before and after the change. Every input named after the change carries
      both the `DATA, NOT INSTRUCTION` wording and the no-verbatim rule, and no input
      that carried them before has lost them. A line moved or relabelled passes.
- [ ] AC3 (FR4):
      - (a) `INSTALL.md`'s upgrade section names all of these:
        - the start refusal, for the first upgraded task and after a fresh clone or a
          host squash-merge;
        - the owner's printed `!` line;
        - that the waiver accepts the range unreviewed;
        - the start check;
        - reading the range's commit count and paths before running the line.
      - (b) `COMMANDS.md` and `README.md` list `cwf-seal`.
      - (c) `INSTALL.md` links to the signing section.
      - (d) `.cwf/docs/workflow/phases/retrospective.md` says j- is reviewed.
      - (e) `README.md` and `CLAUDE.md` each carry a sealed-review line.
      - (f) every hit of `cwf-seal waive` in the live corpus is read and recorded in
        `f-` as addressed to the owner (a `!` line, or "the owner runs"). None tells
        the agent to run it (NFR4).
      - (g) (FR4b) a grep of `INSTALL.md`, `README.md`, `COMMANDS.md`,
        `CWF-PROJECT-SPEC.md` and `.cwf/scripts/cwf-manage` for `closure waiver` and
        `closure:` finds no description of the removed waiver.
- [ ] AC4 (FR5): tests show three things:
      - The Task 327 subtest (`t/cwf-manage-section-refs-guard.t`), whose fixture
        already holds a `workflow.closure` block, now expects the retired-block report
        and still no gate note.
      - A `workflow` that is a scalar, and one that is an array, give no crash and no
        report.
      - A scalar `workflow.closure` (e.g. `{"workflow":{"closure":true}}`) is reported
        as retired.
      - Validate's verdict is unchanged in every case.
- [ ] AC5 (FR7): `git diff` for the task shows no change to `cwf-claude-settings-merge`.
- [ ] AC6 (NFR4, NFR5): `prove -rQ t/` and `cwf-manage validate` pass.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
FR1–FR5 and AC1–AC5 met (g- records the checks). Three rounds; agent close at the limit, its three fixes reviewed by d-.

## Lessons Learned
Grep-shaped ACs (AC2a) need a judgement read beside them (AC2b): the grep was clean while five stale passages outside its patterns remained.
