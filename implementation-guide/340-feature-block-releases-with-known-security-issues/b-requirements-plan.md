# Block releases with known security issues - Requirements
**Task**: 340 (feature)

## Task Reference
- **Tracker ID**: internal-340
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/340-block-releases-with-known-security-issues
- **Template Version**: 2.2

## Goal
Say what must be true before a release goes out, and what must be recorded for that to be checked, before any mechanism is chosen.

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
**Useful over Correct**, by the owner's word (2026-12-24): below the review-round limit, a security finding may be
deferred without asking the owner, as long as it cannot then reach users in a release. At the limit the owner still
decides, as now. The cost is that a deferred issue can sit in the repository, and in an install made from a branch, until
the next release.

**Simple over Correct**: the check guards against releasing by mistake. It does not stop someone set on getting past it.

**A gap the owner accepts**: an issue deferred as high and marked low within the same task shows at release as low, with
nothing to say it was ever higher, because the task becomes one commit. The owner confirms every low rating at release
(FR6), and that is the check on it.

**Terms**, defined once in the glossary, with the three levels of FR1:
- A *security issue* is a backlog entry that records a security impact. A reviewer's *security finding* becomes one when
  it is deferred. An issue the author finds is neither until it is given an entry, and keeps its present rule: unfixed, it
  goes to the owner.
- A *release* is a tag of the form the versioning standard gives, such as `v1.2.3`, that has been pushed to the remote.
- The *last release* is the newest release, already on the remote being pushed to, that the one being published descends
  from. A tag that exists only in the clone, one refused earlier included, is not a release. Nor is
  `versioning.last_released`, which is written at the end of every task.
- The *current backlog* is the one in the commit checked out. Uncommitted edits are not read.

Decision (owner, author's account): the backlog pass covers every entry; only the released version's backlog refuses; no setting for other tag names; the agent is denied the push that skips the check; issues retired as done (that is, fixed) are printed at release but not asked about; the gap above is accepted — context for reviewers; does not settle a security or privacy finding.

Owner's strikes: none

## Functional Requirements
<!-- Every requirement, non-functional ones too, carries the "Dropped" line: `requirements.md`, "Simplicity". -->
### Core Features
- **FR1** (named by the owner; security): A security issue records its security impact: low, medium or high. Each level has
  one written definition with an example. A value that is none of the three counts as high. The record cannot be confused
  with the changelog's `Impact`.
  - *Dropped — purpose*: "medium or higher" cannot be checked. *Task*: everything after it.
- **FR2** (named by the owner; security): A phase does not close on a deferred security finding unless the entry it names
  is a security issue at that moment, in whatever order the finding was flagged. The task does not finish unless each such
  entry is still one, or was retired. The refusal says what to add. Phases and tasks already closed stay closed.
  - Retiring a security issue records whether it was fixed, and keeps its impact in the changelog. One that was a
    duplicate, or no security issue after all, is retired as not fixed, with the reason.
  - *Dropped — purpose*: a deferred finding never reaches the check, or is deleted later in the task and squashed out of
    sight. *Task*: one condition, on two existing steps.
- **FR3** (named by the owner for the uncountable report; security): Deferring settles only the finding it names. The other
  security findings of the report still need their own answer, and a report whose findings cannot be counted cannot be
  settled by deferring.
  - Today one deferred finding settles its whole report.
  - *Dropped — purpose*: security findings are settled with no entry. *Task*: one condition on an existing step.
- **FR4** (named by the owner; security): Publishing a release is refused while the backlog of the version being released
  has a security issue of medium or high impact. The refusal names each one by title and impact.
  - If that backlog records a security impact and cannot be read, publishing is refused and the reason given. A backlog
    that records none passes, whatever its format, and so does a project without one.
  - A refused release refuses the whole push it is part of.
  - *Dropped — purpose*: everything. *Task*: everything.
- **FR5** (named by the owner): The low-impact issues of a release that is not refused are shown as text ready for its
  release notes.
  - *Dropped — purpose*: low-impact issues go out undisclosed. *Task*: one block of output.
- **FR6** (security): Before a release goes out, the owner sees and confirms everything FR5 and FR7 list. With nobody there
  to confirm, it is refused. With nothing to list, nothing is asked. Several releases in one push take one confirmation.
  - A project that publishes releases unattended is therefore refused whenever there is something to list.
  - *Dropped — purpose*: the agent rates its own finding low, and the owner never looks. *Task*: one question per release.
- **FR7** (security): Three things are listed for that confirmation:
  - every security issue that has a lower impact in the release than at some commit since the last one, or is gone from it,
    unless its entry was retired as fixed. That covers one taken off, deleted, retired as not fixed or lost with the whole
    backlog, and one recorded and removed between two releases;
  - every security issue that the current backlog has and the released version does not, or that the two rate differently;
  - every version of the backlog since the last release, or the current one, that records an impact and cannot be read,
    named by its commit.
  - Issues retired as fixed are printed with their task and impact. They alone ask nothing and refuse nothing. Retired
    issues are read from the changelog, so one recorded and retired within a single task is seen too.
  - With no release on the remote there is nothing to compare, and the check says so. If there are some and this one descends
    from none of them, the owner is asked to confirm that nothing could be compared. If the last release or the history since
    cannot be established, as in a shallow clone or with the remote out of reach, publishing is refused and the reason given.
  - Costs a reading of the backlog's history since the last release, the largest single piece of the check.
  - *Dropped — purpose*: an issue deleted or marked down would show no sign of it at release. *Task*: that reading, and its tests.
- **FR8** (named by the owner): The check runs by itself when a release is published, and can be run by hand before that. Every
  other push is neither checked nor refused.
  - Run by hand, it is told which version to check, and which remote when there is more than one.
  - A project that names its releases another way runs it by hand, and names its last release too.
  - *Dropped — purpose*: a check that must be remembered gets skipped. *Task*: the hook.
- **FR9** (named by the owner): Every entry in this repository's backlog has been considered, and each security issue has an
  impact the owner has confirmed.
  - Costs one pass over 377 entries by the agent, and the owner's time to confirm the shortlist.
  - *Dropped — purpose*: the first releases pass with known issues in them. *Task*: the largest piece of reading.
- **FR10** (kept by the owner; security): In every project that installs CwF, the agent is denied the form of push that
  skips the check. The owner is not.
  - It stops the plain form, not every way of writing it.
  - *Dropped — purpose*: only an instruction stands between the agent and an unchecked release. *Task*: one deny rule, and its test.
- **FR11** (security): Text the check reads, from the backlog or a tag's name, is only ever shown or compared. It is never
  run, and a character that would hide or reorder what the owner sees is shown as a visible mark.
  - *Dropped — purpose*: a title could hide an issue at the moment the owner approves. *Task*: reuse of what CwF already does for printed text.

### User Stories
- **As the** owner **I want** a release refused when it has a known serious security issue **so that** I do not ship one by forgetting it is there
- **As a** person installing CwF **I want** the known low-impact issues in the release notes **so that** I can decide whether they matter to me

## Non-Functional Requirements
None. FR8 covers the effect on other work.

## Constraints
- In this repository the owner tags, pushes tags and writes the release notes. The agent does none of them
- Git has no hook that runs when a tag is made; one runs when it is pushed, and it accepts or refuses the whole push
- The check can be passed by: `git push --no-verify`, a release made on the hosting site, a clone whose git hooks are not
  set up, a tag named another way. The documentation for the check says so
- A project's own hook for the same event keeps running
- A backlog with no security issues in it stays valid, unchanged
- Core Perl modules only
- This task retires the backlog entry "Agent backlog flag settles a security finding below the round limit", which asks for
  FR2 and FR3

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: rating, release check, finding resolution
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? Only FR3, which is small

One signal: no subtasks.

## Acceptance Criteria
- [ ] AC1 (FR1, FR4): Publishing a release whose backlog has an issue rated medium, rated high, or holding an unknown value is refused, and each is named. So is one whose backlog records an impact and cannot be read. One with no backlog, or a backlog in another format with no impact in it, is not
- [ ] AC2 (FR5, FR6): With only low-impact issues, the owner sees them as release-note text, and the release goes out on a yes and not on a no. With no terminal it is refused
- [ ] AC3 (FR6, FR7): Each of these is listed and asked about, also when no security issue is left open: an impact lowered, taken off, deleted, retired as not fixed, lost with the whole backlog, or recorded and removed between two releases; an issue or a different rating found only in the current backlog; and an older backlog, or the current one, that cannot be read. An issue retired as fixed is printed with its task and impact, also when it was recorded and retired within one task, and alone asks nothing
- [ ] AC4 (FR7): A first release says there is nothing to compare and goes on. One that descends from none of the remote's releases is asked about. A clone without the history is refused, and so is a check with the remote out of reach. After a refused release whose tag is still in the clone, the next one still lists a change made before the refused tag
- [ ] AC5 (FR2, FR3): A phase does not close on a security finding deferred to an entry with no impact, whichever flag came first; on a report with two security findings of which one is deferred and one has no answer; or on a deferral for a report whose findings cannot be counted. A task does not finish when the entry of a finding it deferred was deleted, or lost its impact, in a later phase. It does finish when the entry was retired, as fixed or not. The refusal says what to do. What was closed earlier still reads as closed
- [ ] AC6 (FR8): A branch push, a tag that is not a release, the deletion of a release tag, and a release with nothing to list go through unasked. A branch pushed with a refused release is refused with it. Two releases in one push are both checked, either refuses the push, and the owner is asked once. A project's own hook still runs. Run by hand for the same version and remote, the check gives the same answer
- [ ] AC7 (FR10): The agent's `git push --no-verify` is denied, with the flag before or after the remote and tag, in a fresh install and in an updated one. The owner's own is not
- [ ] AC8 (FR11): A title holding a terminal escape is shown with the escape made visible, and a tag name holding shell characters runs nothing
- [ ] AC9 (FR1, FR2, FR3, FR8): The glossary defines the terms and the three levels, each with an example. Its "security finding", "settled finding" and "flag" entries, and "Weighing a finding" and "Author findings" in `plan-review.md`, state the rule of FR2 and FR3 and no other. The exec skills and the help of `cwf-record-finding-resolution` point to the "flag" entry for it. The check's documentation names the ways past it
- [ ] AC10 (FR9): This task records an outcome, security issue or not, for every entry in the backlog, and the count matches the backlog's. The owner has confirmed the security issues and their impacts
- [ ] AC11 (FR8): The owner pushes a real release tag to a scratch remote and sees the check run

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All requirements are met; g- names the evidence for each acceptance criterion.

## Lessons Learned
The first review round gave 35 findings, the most of any round. Most of the thinking was done here.
