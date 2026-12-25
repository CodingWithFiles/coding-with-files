# Stop v2.2 migration running target repo programs - Requirements
**Task**: 343 (bugfix)

## Task Reference
- **Tracker ID**: internal-343
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/343-stop-v22-migration-running-target-repo-programs
- **Template Version**: 2.2

## Goal
Define functional and non-functional specifications for Stop v2.2 migration running target repo programs.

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
`Correct` outranks `Efficient` here by the usual 3–30×: a slower or slightly longer check of
what is uncommitted is accepted if it starts no program. No task-specific weighting.

Owner's strikes: none

## Functional Requirements
A **target program** is a program that git starts because of what the target repository, or
a submodule in it, holds: a command that its own config supplies, or a hook in its hooks
directory. What counts is where the command comes from, not what selects it. A filter
driver that the target's attributes select, but whose command is in the operator's own
user-level or system config, is not a target program; the migration need not run it either.

Decision (owner, author's account): hooks are covered, although the backlog entry says
"config or attributes" — context for reviewers; does not settle a security or privacy finding.

### Core Features
- **FR1**: A run of the v2.1 to v2.2 migration, report or `--write`, starts no target
  program, whatever the target repository holds.
  - *Dropped — purpose*: everything; the operator would have to inspect the target's config
    by hand before each run. *Task*: its goal, which the owner named.
- **FR2**: If a route to a target program cannot be closed, the migration's own help and
  its docs say that `--base-dir` must be trusted, and name the route.
  - *Dropped — purpose*: nothing if FR1 is met in full; otherwise the operator is not told
    of what remains. *Task*: a deliverable the owner named.
- **FR3**: Every **surveyed call** has a recorded verdict against FR1's outcome: safe and
  why, fixed here, or trust required and documented. A surveyed call is a git call made by
  a command that CwF ships and a human runs in their own terminal, against a directory or
  a local repository that an argument, option or environment variable told the command to
  read or work on.
  - *Dropped — purpose*: the same hole could stay open in a sibling command, unknown.
    *Task*: a deliverable the owner named.
- **FR4**: The migration refuses to write to a tree that differs from HEAD, naming each
  path, and accepts one that does not. A `--write` that stopped at the same commit is undone
  first, as today: its own output does not count as a difference, and anything else beside it
  does. This table is the whole rule for the rest:

  | In the tree | Result | Today |
  |---|---|---|
  | a tracked file whose bytes equal HEAD's, filtered or not | accepted | same |
  | a tracked file whose bytes differ from HEAD's | refused | same, unless an index flag hides it outside the phase and review files |
  | a tracked file whose bytes differ only by a filter or a line-ending conversion | refused, with that cause and what the operator can do | accepted outside the phase and review files |
  | a symlink that is neither a phase nor a review file, whose target equals HEAD's | accepted | same |
  | any symlink in place of a phase file or under a review directory | refused before any write | same |
  | a symlink whose target differs, or a tracked path that is missing or has changed type | refused | same, unless an index flag hides it outside the phase and review files |
  | a file or directory that cannot be read | refused | same |
  | a staged change of any kind | refused | same |
  | a file whose executable bit alone changed, not staged | accepted: a write keeps the mode on disk, so no work is lost | refused |
  | an untracked file that is not ignored | refused | same |
  | an ignored file | accepted | same |
  | a submodule, whatever its state | refused: a task's directory has no reason to hold one, and looking inside it can start its programs | accepted when clean, outside the review directories |

  - *Dropped — purpose*: the fix could let `--write` run on a tree with uncommitted work,
    trading one harm for another. *Task*: the rule for filtered files and submodules, which
    FR1 forces a choice on.
- **FR5**: When the migration cannot read an object that it needs from HEAD, whether a tree,
  a file in the tree or the tree's committed migration record, it refuses that tree, says
  that the object is missing from the local repository and what the operator can do, and
  exits with a failure status. It never takes the object as absent from HEAD.
  - *Dropped — purpose*: closing the partial-clone route (FR1) would turn a migration that
    works today into a silent skip with a success status. *Task*: one failure case, which
    exists only because FR1 stops the fetch.

### User Stories
- **As a** maintainer upgrading a repository that others can write to **I want** the
  migration to read it as data **so that** running it does not hand them my account.

## Non-Functional Requirements
None of its own. FR1 is the security requirement, and FR4 the reliability one.

## Constraints
- Core Perl, and git from 2.11, macOS's git included. 2.11 is the oldest git that
  the migration's status call can run on today: its `--porcelain=v1` arrived there. The
  "Git 1.7+" in `README.md`'s Prerequisites is older than that and is not corrected here. A
  mechanism that needs a newer git is an explicit decision, and may not leave a route open
  on an older one without saying so.
- FR1 may not rest on a check of the target's config made before the run, because the
  config can change between the check and the use.
- A command that is run inside the operator's own repository, without being told of another,
  is outside FR3: every git command the operator types there has the same exposure.
- A surveyed command with a different kind of defect, or one whose fix does not follow from
  FR1's, goes to the owner as a scope decision.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

## Acceptance Criteria
- [x] AC1 (FR1): the design lists every route by which each git call the migration makes,
  not only the status call, could start a target program, with the basis for the list. The
  list holds at least the file-system monitor, a content filter in its one-shot and its
  long-running form, a submodule's config, the fetch of a missing object in a partial
  clone, and hooks. Each route is closed, shown unreachable, or passed to FR2. For each
  closed route it gives the oldest git on which the mechanism works and, where that is
  newer than the oldest supported one, what happens below it: another mechanism, a refusal
  with its cause, or FR2
- [x] AC2 (FR1): for each closed route, a target set up to start a marker program through it
  starts nothing under the fixed code, in an ordinary report, in a report on a tree whose
  `--write` stopped at another commit, and in a `--write` run. The same target does start
  the marker under the code before the fix, in at least one of those runs. A hook is
  exempt from that second half if no call before the fix starts one
- [x] AC3 (FR2): every route left open is named in the migration's help and docs, or the
  design shows that none is
- [x] AC4 (FR3): the survey lists each surveyed call with a verdict and its evidence, and
  says how the list was made: which shipped commands were considered, how they were found,
  and which FR3's definition ruled out. A call "fixed here" has a marker test of AC2's kind;
  for a call where trust is required, the command's own help or docs name the route
- [x] AC5 (FR4): the existing dirty-tree and clean-tree tests pass unchanged, and each row
  of FR4's table has a test, new or existing, on a file that is neither a phase nor a review
  file where the row's "Today" makes that distinction
- [x] AC6 (FR5): a `--write` and a report on a partial clone that lacks a phase file's object,
  and on one that lacks a tree object, each refuse that tree with the cause and a failure
  status, and change nothing in it. A `--write` does the same when the committed migration
  record's object is the one missing

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All six acceptance criteria are met; see g-testing-exec.md.

## Lessons Learned
The entry named three routes. Asking which calls can start a program, and not only the status, added the fetch of a missing object.
