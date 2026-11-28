# upgrade path fixes for the last 2.0 release - Requirements
**Task**: 313 (bugfix)

## Task Reference
- **Tracker ID**: internal-313
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/313-upgrade-path-fixes-for-the-last-20-release
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for upgrade path fixes for the last 2.0 release.

The work is split into 313.1 (upgrade docs), 313.3 (`cwf-manage update`) and 313.2
(the v2.2 migration), each with its own requirements and reviews. This file holds
only what no subtask can own: that the three together make one upgrade path.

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
Useful over Efficient: FR2 rehearses the upgrade in two legs, at the cost of two
scratch runs. The automated coverage stops short of this.
`t/cwf-manage-update-end-to-end.t` drives the new `update` against a staged
release, and `t/migrate-v21-to-v22.t` drives the migration. But no test follows
`INSTALL.md` as written, and none runs a released install's own old `update`
(which is what an adopter runs). Simple over Correct is not traded: where FR3
finds two parts disagreeing, the fix is to one text, not a reconciling layer.

## Functional Requirements
### Core Features
- **FR1 Every success criterion has its evidence.** Each of a-'s five success
  criteria is named against the subtask that meets it and the passing case or
  rehearsal step that shows it, on the final combined tree. The evidence for
  criterion 1 names the start states FR2 covered and those it did not. A
  criterion with no evidence is reported, not marked met.
- **FR2 The upgrade works end to end, in two legs.** Each leg follows
  `INSTALL.md` § "Upgrading an existing install" in order, by hand, on an install
  holding task files built to contain the cases named below. Every stop on the way is one the docs or a printed
  message names, and its remedy works as written. Before `update` runs, each
  leg's install holds the runtime files the runbook's step 2 lists: a non-empty
  task stack, a tool-check `settings.local.json` and at least one log. The record
  shows the task stack before and after.
  - **Leg A (old updater):** a read-tree install of `v2.0.308` whose task tree is
    v2.1 and holds the cases 313.2 fixed: a phase needing a closure waiver, a
    committed migration record, and reviewed rounds carrying per-lens detail. It
    is upgraded to this branch by 308's own `update`, then migrated to v2.2. If
    308's updater refuses over the runtime files, the record says whether the
    runbook names that case for pre-fix updaters; if it does not, that is a
    docs defect. It ends with `validate` passing after the migration.
  - **Leg B (new updater):** an install at 313.3's commit (`687cfb17`, the first
    with the new updater), with v2.2 task files, upgraded by its own `update` to
    the branch tip, which already changes hashed CwF files; no commit is made up.
    It ends with `validate` passing after `update` and `fix-security`. The
    updater's own behaviour is already tested (`t/cwf-manage-update-end-to-end.t`
    Task 313.3 TC-4/TC-7 and TC-5); this leg shows the runbook works as written
    when that updater runs.
  - **Rehearsal deviations,** each marked as such in the record, not as a runbook
    step: the source is a scratch clone of this branch with a local tag at the
    target commit, since the runbook wants a released tag; Leg A runs the
    migration in the same scratch install straight after the upgrade, where the
    runbook's step 7 puts it in a task of its own; and step 4 (restart Claude
    Code) is skipped, since no session runs in the scratch install.
  - **Not covered:** a v1.1.x start, and the file-copy method (owner decision:
    recorded as not rehearsed).
- **FR3 The three parts agree.** The `update` ↔ `INSTALL.md` agreement,
  including the order of the printed steps, is already tested
  (`t/cwf-manage-update-steps.t` D5 and D6; `t/cwf-manage-update-end-to-end.t`
  Task 313.3 TC-5). FR3 checks the rest:
  - every step a migration remedy names appears in the runbook's list;
  - no remedy tells the owner to do something a listed step says not to do.

### User Stories
- **As an** adopter on 2.0.308 with v2.1 task files **I want** one written
  upgrade sequence that works as written **so that** I do not work it out afresh.

## Non-Functional Requirements
### Performance (NFR1)
- Not applicable: no new code.

### Usability (NFR2)
- FR2 is run as an adopter would: every step in the record names the runbook
  step or the printed message it came from. A step with no named source is an
  FR2 failure.

### Maintainability (NFR3)
- No new code, test or doc beyond what FR2 or FR3 finds wrong; a fix found here
  goes in the file that owns the text.

### Security (NFR4)
- The scratch installs, and Leg B's source clone, live under this task's scratch
  directory, per `.cwf/docs/conventions/tmp-paths.md`: never a branch, worktree,
  ref or commit in this repository.
- The owner runs, in their own terminal, every step the runbook says is the
  owner's: each install that creates a leg's starting state and each `update`
  (the sandbox makes `.claude/` read-only to the agent), and each migration
  `--write` that carries a waiver, where the owner types the confirmation. Every
  owner-run command names the absolute scratch path it acts on, and the record
  states it. The agent never emulates a terminal or pipes in an answer. The
  record names who ran each step. Owner steps happen inside this task's g-.
- No step, in FR2 or on this repository's branch, weakens a recorded permission
  or hash to get past a check. A sha256 violation is reported, never recomputed
  past; a hash changes only for a file this task deliberately edits, per the
  hash-updates convention. Permission drift is clamped with `fix-security`.

### Reliability (NFR5)
- A failure in FR2 is recorded with the step, the message and the state left
  behind, so it can be reproduced.
- AC2 and AC3 come from the final combined tree, after the last fix. A fix to any
  file restarts every leg, already passed or not, from a fresh install. A fix is
  committed before the restart and the source clone is re-taken at that commit;
  AC2 records each leg's target sha, which must equal the branch tip at the end
  of g-.

## Constraints
- The subtasks are finished and fast-forwarded. A defect FR2 or FR3 finds is
  fixed in this task's f-, not by reopening a subtask. A defect that needs a
  design decision (one docs cannot fix, such as a limit of a released updater)
  goes to the owner as a decision.
- The suite and validate gates are the g- phase's, not separate requirements.
- No tag, release or merge to main (human-only).

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? Already decomposed; what remains is one concern, integration.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? No: the remaining work is their combination.

No further decomposition.

## Acceptance Criteria
- [ ] AC1 (FR1): a table maps each a- success criterion to its subtask and evidence.
- [ ] AC2 (FR2): a record of each leg: every step, its source (or that it is a
  named deviation), who ran it, the path it acted on and the message seen,
  ending at that leg's end condition.
- [ ] AC3 (FR3): the two checks above, each with no disagreement left, and the
  tests named as the rest.

## Review: requirements

Run key: `26290522558f-1795819220`

### Improvements Review

**State**: no findings

Summary: this round's additions turn trivially-passing checks into real ones without adding parts; dropping the second leg, using a branch ref, or narrowing re-runs each loses more than it saves

### Misalignment Review

**State**: findings

Summary: the plan cites end-to-end update test cases by bare TC numbers that the test file reuses across several tasks, so the evidence points at the wrong copy-method TC-5 unless qualified as Task 313.3

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/plan-reviews/requirements/26290522558f-1795819220/misalignment.md`

### Robustness Review

**State**: findings

Summary: the second rehearsal's later target commit is never sourced, so a made-up local commit breaks the runbook's source rules and can trip a sha256 refusal; the record does not pin the rehearsed commit, so a stale clone could pass; skipped runbook steps are not named deviations

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/plan-reviews/requirements/26290522558f-1795819220/robustness.md`

### Security Review

**State**: no findings

Summary: rehearsal installs, the upgrade-source clone and its local tag are all confined to the task scratch directory, owner-run commands name that absolute path, and no step may weaken hashes or permissions

### Best-Practice Review

**State**: findings

Summary: the second rehearsal leg's starting and target commits admit two readings, one of which never runs a fixed updater and the other adds an unlisted deviation; "real task history" is undefined

Report: `implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/plan-reviews/requirements/26290522558f-1795819220/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
FR1–FR3 and AC1–AC3 met (g-). NFR4's "the owner runs the installs, the updates" was
replaced in g- by owner decision. NFR5's target wording was replaced by the owner's
"last non-phase-file commit" rule, with a `BACKLOG.md` exemption.

## Lessons Learned
A requirement on who runs a step should say what that step must prove. NFR4 did not,
and so carried a checklist that proved little (j-).
