# Show reviewers every changed line of text - Requirements
**Task**: 345 (bugfix)

## Task Reference
- **Tracker ID**: internal-345
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/345-show-reviewers-every-changed-line-of-text
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Show reviewers every changed line of text.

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
`Correct` outranks `Efficient` here by the usual 3–30×: an extra git call per round is accepted if it
keeps a change in view. No task-specific weighting.

Owner's strikes: none

## Functional Requirements
A **text file** is one that git calls text when no attribute and no size limit is set (neither side of the
change has a NUL byte near its start), or that an attribute explicitly marks as text for diffs.
A **changed line** is a line that the diff between the two sides adds or removes.
The **changeset** is the file that `security-review-changeset` writes for the reviewers of a round.

### Core Features
- **FR1**: The changeset shows every changed line of every text file between the round's start and its end
  tree, as git's stored objects hold those two, whatever attributes, size limit or replacement objects the
  repository, its git directory or git's configuration sets. A file that CwF's own exclusion rules set aside
  stays set aside, as today.
  - *Dropped — purpose*: everything; one committed attribute line hides a file from review. *Task*: the
    second deliverable the owner named. Security.
- **FR2**: The line count that the cap is judged on counts those same lines, so a file counts the same with
  a hiding attribute as without it.
  - *Dropped — purpose*: an over-cap change could still be reviewed in one pass, too large to review well,
    but nothing would be hidden. *Task*: half of the attribute fix; the backlog entries name the count.
- **FR3**: No round opens while a conversion that git applies to the file on disk, a configured filter or a
  built-in one (line endings, `ident`, encoding), keeps all or part of a change committed since the round's
  start out of the end tree. The refusal names the file. A committed change that the working tree really
  undoes is not refused, nor is an ordinary checkout with converted line endings or encoding.
  Two refusals that hide nothing are accepted, as the simple and safe side, for a file that a commit since the
  start touched and that differs from HEAD in the end tree: one that has a configured filter, as a listed file
  is refused today; and one whose committed bytes a built-in conversion would change anyway.
  The `clean-filter-configured` refusal of a listed file stays as it is. Under a seal the `uncommitted`
  refusal already meets this requirement.
  - *Dropped — purpose*: a committed change could be missing with nothing said, but only in a round not
    under a seal, which today means a task in the deprecated v2.1 format. *Task*: the first deliverable the
    owner named. Security.
- **FR4**: A changed file that is not a text file shows as one line saying that it differs, its bytes stay
  out of the changeset, and the changeset tells its reviewers, naming the file, that its content was not
  shown to them.
  - *Dropped — purpose*: reviewers would lose the text among raw bytes, and a script with a NUL byte in a
    comment, which still runs, could pass as read. *Task*: a limit on how FR1 is met. The naming is security.
- **FR5**: The plan source history that `plan-round-resolve` gives plan reviewers, and its plan change input
  (v2.1 tasks only), meet FR1 and the first two parts of FR4, within the byte bound they have today and with a cut
  still disclosed. A file is judged commit by commit.
  - *Dropped — purpose*: little; the changeset of a v2.2 plan round already shows the plan's change once
    FR1 is met, and what is lost is only the history of the cited files. *Task*: a limit that the code
    records as accepted because "no flag closes" it, which is now known to be wrong.

### User Stories
- **As a** maintainer relying on sealed reviews **I want** the reviewers to have seen what was committed
  **so that** a clean round means the change was read.

## Non-Functional Requirements
None of its own. FR1, FR3 and the naming in FR4 are the security requirements.

## Constraints
- Core Perl, and no git option newer than git 2.31, which the helper already needs (`rev-parse
  --path-format=absolute`).
- One rule for what counts as text serves both helpers.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

## Acceptance Criteria
None of the rounds in AC3 is under a seal.
- [ ] AC1 (FR1, FR2): a changed text file hidden by each distinct route shows its changed lines and gives the same
  count as the same change not hidden. The routes: an attribute (`-diff`, `binary`, a configured driver) from
  a committed attributes file, from the git directory's own and from the file that `core.attributesFile`
  names; the size limit; a replacement object. One case is over the cap only because the file is
  counted, and is refused as over the cap. The design shows why no other setting reaches the diff or the count
- [ ] AC2 (FR4): a changed file with a NUL byte near its start shows as one line, none of its bytes are in
  the changeset, and the changeset names it as not shown; one that an attribute marks as text is shown
  and counted, as today
- [ ] AC3 (FR3): each of these is refused with the file named and the live index unchanged: a committed change
  whose filter prints the old content; one that `ident` hides; one that a line-ending conversion hides; and a
  file with one visible committed change and one that `ident` hides. The round still opens when the
  working tree really undoes a committed change, when a checkout has converted line endings and an edit, when a file
  with a `working-tree-encoding` has a committed change and an edit, and when a configured filter applies only to a file with
  no change in the window
- [ ] AC4 (FR5): a cited source file marked `-diff` shows its earlier changes in the history artefact, one
  with a NUL byte shows one line for each commit that has it and none of its bytes; a plan file marked
  `-diff` does the same in a v2.1 task
- [ ] AC5: the tests for hidden content in AC1, AC3 and AC4 and for the naming in AC2 fail on the code before this
  task, and the existing tests pass

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All acceptance criteria are met. The owner struck nothing.

## Lessons Learned
Hidden content and a hidden file needed separate requirements: the first is about how git compares, the second about how it adds.
