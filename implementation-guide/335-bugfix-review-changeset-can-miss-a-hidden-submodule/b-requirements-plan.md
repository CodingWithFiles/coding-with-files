# Review changeset can miss a hidden submodule - Requirements
**Task**: 335 (bugfix)

## Task Reference
- **Tracker ID**: internal-335
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/335-review-changeset-can-miss-a-hidden-submodule
- **Template Version**: 2.2

## Goal
Define what the review changeset and the closure gate must see of a submodule, whatever git is
told to ignore.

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
FR1 gives up some of a submodule user's convenience (Useful, a little) for a gate that no
setting can blind (Correct, much more). Someone who set `ignore = all` or `dirty` because a
submodule always has local edits will find a phase refuses to close until those edits are
committed in the submodule or put away. That is what a user with no such setting gets today.

The alternative is to count only moved submodules, for everyone. It is simpler, spares those
users the refusal and never makes git look inside a submodule. It loses because it would also
stop refusing an edited submodule where the gate refuses one today: tests may have passed only
because of those edits. Loosening a gate is not this task's to do.

## Definitions
- **Ignore setting**: `ignore` in `.gitmodules` (tracked), `submodule.<name>.ignore` or
  `diff.ignoreSubmodules` in git config. Its values are `none`, `untracked`, `dirty` and `all`.
- **Moved**: the submodule was added, removed, or points at another commit than the one it is
  compared with, in a commit, the index or the working tree.
- **Edited**: not moved, but a tracked file inside the submodule has changed.
- **Untracked-only**: neither, but the submodule holds an untracked file.

## Measured Baseline
Throwaway-repository probes on git 2.43.0 only. With `all` set, in each of the three places:
- A moved submodule is missing from `git diff` (working tree, index, two commits, `--raw`,
  `--numstat`), `git log --name-only` and `git status`. `diff-tree` and `diff-index` miss it
  for the first two places only. An added one and a removed one are missing as well (probed for
  `.gitmodules`).
- `git log -- <path>`, which only chooses commits, still finds it.
- `git add -u` stages it. A newer git does not: its release notes say `git add` now honours
  `submodule.<name>.ignore` set to `all` unless it is given `-f` and the path.

With no setting, `git diff` lists a moved and an edited submodule and not an untracked-only one;
plain `git status` lists all three. `git diff --ignore-submodules=untracked` gives those same
`git diff` answers whatever is set, in each of the three places.

Comparing with the working tree makes git look inside each submodule, which runs a clean filter
or `core.fsmonitor` program set in the submodule's own config. `all` and `dirty` prevent that
today. Comparing the index or two commits never does it.

The helpers themselves have not been run yet; FR4 covers that.

## Functional Requirements
### Core Features
- **FR1**: An ignore setting has no effect on what review sees. For any state of a submodule,
  each of these is the same with any value of the setting, in any of the three places, as with
  no setting at all:
  - the changeset the reviewers read, its list of files, and its size count
  - the refusal of uncommitted work before a round opens
  - the closure gate's answer, both from the helpers and in the commit hook
  - the check of what a seal commit changed, and of what a squash holds
  - whether `cwf-seal work` finds something to commit
- **FR2**: Without an ignore setting, every one of those answers stays as it is today, for
  repositories with and without submodules. An answer is what is listed, counted or refused and
  the paths it names; the advice that follows a refusal is not part of it.
- **FR3**: The design accounts for every git call in CwF's shipped code whose output or exit
  status depends on a diff, or that stages files (`diff` with or without `--quiet`, `diff-tree`,
  `diff-index`, `log` with files or a patch, `status`, `add`). A call that feeds a review, seal,
  gate or refusal gets its own decision; the others get one line per file.
- **FR4**: Tests that run the real helpers show the defect on the code as it is now, and pass
  after the fix.
- **FR5**: On every version of git, a moved submodule that git would not stage is never passed
  over in silence:
  - `cwf-seal work` stops and names it, when it is among the paths that phase commits. It does
    not say there is nothing to commit, and does not commit the rest.
  - a v2.2 review round refuses it as uncommitted work, which FR1 makes the existing check do;
    a review exclusion rule makes no difference there, as today
  - a v2.1 review round, which has no such check, stops and names it, unless a review exclusion
    rule sets it aside

  An edited submodule never causes either of the two new stops.

### User Stories
- **As an** owner of a repository with submodules **I want** a submodule bump to be reviewed
  like any other change **so that** a line in `.gitmodules` cannot carry new code past review.

## Non-Functional Requirements
### Performance (NFR1)
- The fix changes existing calls. FR5 may add one git call to `cwf-seal work` and to a v2.1
  round; closing a phase and `validate` get none.

### Usability (NFR2)
- No new option or configuration. A refusal caused by a submodule names its path and gives a
  next step that works: for an edited one, commit or put away the changes inside it; for one
  git would not stage, how to stage it. "Commit it with `cwf-seal work`" is not enough, as it
  can do neither. This wording may change for users with no ignore setting too.

### Maintainability (NFR3)
- The rule is written once for each git wrapper, so a later call through that wrapper gets it
  without asking. A call that goes round a wrapper carries it itself.
- No new source scanner. If a static check is ever wanted, it extends
  `CWF::Validate::PerlConventions`.

### Security (NFR4)
- Fail closed: no call falls back to the unprotected form when git refuses the option.
- FR1 makes git look inside submodules that `all` or `dirty` kept it out of, so programs named
  in a submodule's own config can now run there, as they do today for everyone without the
  setting. The design limits this where that is cheap, or accepts it with a reason.

### Reliability (NFR5)
- Phases already closed in this repository still read as closed, and `cwf-manage validate`
  gives the same result.

## Constraints
- `-c diff.ignoreSubmodules=none` is not enough: the probe shows `.gitmodules` and
  `submodule.<name>.ignore` still win over it.
- `--ignore-submodules=none`, which Task 332 used in the privacy scanner, is not right for a
  comparison with the working tree: there it lists untracked-only submodules and breaks FR2.
  The scanner reads only the index and commits, where that cannot happen.
- The value for the diff calls is `untracked`, which is what `git diff` does by default since
  git 2.31. CwF already needs 2.31 (`rev-parse --path-format`). A `git status` call that needs
  the rule gets the value matching its own default, which differs.
- Core Perl only. Hash-tracked files get their hash refreshed in the same commit.
- Net production lines: a goal of 40.
- Out of scope: the two entries named in a-'s constraints, index flags such as
  `assume-unchanged`, and what is inside a submodule (its commits are its own repository's).

## Settled Here
- **Edits inside a submodule that has not moved** count exactly as they do with no setting: an
  edited one is uncommitted work, an untracked-only one is not. This includes a user who set
  `none` to have untracked files listed: review no longer lists them, and a commit could not
  hold them anyway.
- **Seals already made**: nothing is rewritten. Where a closed phase is judged again, a
  submodule move that was hidden after its last seal now shows, and the phase reads as open;
  that is the correct answer. A move hidden inside a sealed range is not found by CwF
  afterwards. The changelog entry says so, says who is affected (a repository that has had an
  ignore setting), and gives a tested command that lists the submodule moves in its history.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no
- [ ] **Risk**: no
- [ ] **Independence**: no

No signals, so no subtasks.

## Acceptance Criteria
- [ ] AC1 (FR1): for a submodule added, removed and pointed at another commit, committed and
      not, each answer listed in FR1 is the same with `all` set in each of the three places as
      with no setting, and a refusal names the submodule's path
- [ ] AC2 (FR1): an edited submodule is refused as uncommitted work and by the closure gate, with
      `all`, with `dirty` and with no setting; an untracked-only one is not listed and not
      refused, with `all`, with `none` and with no setting. Following the refusal's advice for
      an edited one clears it
- [ ] AC3 (FR2): the no-setting answers in AC1 and AC2 are recorded from the helpers before the
      fix and are the same after it, and the existing suite passes with no expectation changed
- [ ] AC4 (FR3, NFR4): the design holds the list FR3 asks for, says for each call that feeds a
      review, seal, gate or refusal what happens when git fails, and records the decision on
      programs named in a submodule's config
- [ ] AC5 (FR4): each FR1 answer that is wrong today has a test recorded failing before the fix;
      cases that already pass are kept as regression guards
- [ ] AC6 (NFR3): removing the rule from a wrapper or a call that needs it makes a test fail
- [ ] AC7 (FR5): with staging that skips the submodule, as a newer git does, `cwf-seal work` and
      a v2.1 round stop with their own message, a v2.2 round gives the uncommitted refusal, and
      following the advice, with the ignore setting still on, clears each. None of these stops:
      `cwf-seal work` committing other work beside an edited submodule, `cwf-seal work` in a
      planning phase beside a moved one, and a v2.1 round with one that an exclusion rule sets
      aside
- [ ] AC8 (NFR5): `cwf-manage validate` prints the same result before and after
- [ ] AC9: a closed phase with a hidden submodule move after its last seal reads as open; the
      changelog's command, run in a test repository, lists a hidden move

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All requirements are met. The size goal was missed: net 57 lines against 40.

## Lessons Learned
Reading the release notes of a newer git than the one at hand found the staging gap before a user did.
