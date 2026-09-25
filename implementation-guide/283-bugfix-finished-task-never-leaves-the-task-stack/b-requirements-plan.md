# finished task never leaves the task stack - Requirements
**Task**: 283 (bugfix)

## Task Reference
- **Tracker ID**: internal-283
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/283-finished-task-never-leaves-the-task-stack
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for finished task never leaves the task stack.

Carried from `a-task-plan.md` § Goal (owner direction and decisions): the task stack
behaves like a CPU call stack, is always exact, and records **intent**: it changes
only on deliberate acts (create, end, delete, a branch switch, manual surgery), never
on git's internal HEAD moves. Corruption is reported, never skipped. The stack guides
the agent without hamstringing it: repair by hand stays possible. Git hooks run
through a dispatcher shipped to every CwF project. Subtasks: **283.1** (dispatcher,
FR8–FR9) and **283.2** (stack rule, FR1–FR7). FR10 is shared.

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
### Core Features
**Definitions.**
- A stack line names a task by its dirname exactly (`{task-num}-{task-type}-{task-slug}`),
  the glossary's task-path element, resolved against the task tree. It is never reduced
  to its number. The one other permitted line is the `DETACHED` sentinel, and only as
  the last line.
- A task has **ended** when it is terminal by the existing child-terminality rule
  (`CWF::SubtaskGate`: every expected wf file present, parseable and terminal —
  Finished, Skipped or Cancelled). A status that cannot be read is not terminal, so
  the task has not ended. "Ended" and the gate that blocks a parent are one judgement.
- A missing stack file, an empty one and one holding only a newline are all the
  **empty** stack.
- **The stack rule.** The first line is the bottom and the last line is the top.
  Setting aside a `DETACHED` top, a stack is **valid** when it is empty, or when its
  lines, in file order, equal the task-path elements of the top's task from the
  top-level task down, and the top has not ended. One derive-and-compare decides it.
  Every other stack is **corrupt**.
- The stack is **out of step** when it is valid but disagrees with HEAD: its top's task
  is not the checked-out branch's task, or `DETACHED` is on top while HEAD is attached,
  or HEAD is detached with no `DETACHED` on top.

**283.2 — the stack rule**
- **FR1 — Operations check the stack before acting.** Create (FR2), end (FR4), delete
  (FR5), manual push, peek and size (FR6), and inference (FR7) check the rule first.
  - A corrupt stack: refuse before changing anything, name the offending line and the
    repair. No operation skips, reorders or drops an entry.
  - An out-of-step stack: warn, naming the stack's top and the branch, and carry on.
    One case is a clean return, not a warning: `DETACHED` on top while HEAD is attached
    to the branch of the frame beneath (what `git rebase --abort` leaves, since it fires
    no hook). The operation drops the sentinel and carries on.
  - Manual pop, clear and list are exempt. They are how a stack is inspected and
    repaired; list shows it and reports what is wrong.
  - *Acceptance*: one case per corruption class: a top that does not resolve; an ended
    top; a missing ancestor; an extra line below the chain; a duplicate line; a blank
    line; trailing whitespace; a CRLF line ending; `DETACHED` below the top. Each gives
    a non-zero result, an unchanged stack, no other side effect, and a message naming
    the line. An out-of-step stack gives a warning and the operation proceeds. The
    clean-return case drops the sentinel silently.
- **FR2 — Creation follows the rule.** A top-level task is created only onto an empty
  stack, and a subtask only when its parent is the top. Otherwise creation refuses
  before anything is created (no directory, no branch). The creation's branch checkout
  then puts the new task on top (FR3).
  - *Acceptance*: top-level onto empty → created, on top; top-level onto non-empty →
    refused; subtask of the top → created, on top; subtask of a task that is not the
    top, or a grandchild without its child → refused, nothing created.
- **FR3 — A deliberate branch switch updates the stack.** After a checkout that
  switches branch (post-checkout flag 1), with no rebase, bisect or sequencer operation
  in progress and not made by a CwF stack operation itself:
  - onto a task branch: the stack becomes that task's task-path, cut after the deepest
    task that has not ended;
  - onto any other branch, or onto a task branch whose task does not resolve in this
    checkout: the stack becomes empty, with a warning in the second case;
  - onto a detached HEAD: `DETACHED` is pushed over the stack, which is otherwise kept.
  - A file checkout (flag 0) changes nothing.
  - Re-attachment removes a `DETACHED` top: a branch checkout as above; or, when HEAD
    is re-attached without a checkout (the end of a rebase, or `--abort`), the next
    checking operation's clean return (FR1). Owner decision at design review: one
    mechanism for both, no post-rewrite hook.
  - A new worktree has its own stack, built by the checkout that creates it.
  - When the stack changes and uncommitted changes remain, a warning names the old and
    new top and the uncommitted files.
  - *Acceptance*: checkout of a task branch, a subtask branch, a branch whose task has
    ended, main, and a detached HEAD, each gives the stack above; `git worktree add` of
    a task branch builds that worktree's stack; a rebase leaves the stack as it found
    it once finished; a conflicted rebase stopped mid-way shows `DETACHED` on top;
    `--abort` and a finished rebase then give the clean return (FR1); bisect start then
    reset leaves the
    stack as it was; a file checkout changes nothing; a stack change with a dirty tree
    warns, naming the files; no change, or a clean tree, gives no warning.
- **FR4 — Ending a task pops it.** The status change that makes a task ended removes it
  from the stack. The task must be the top; otherwise the status change is refused and
  nothing changes. A rerun of an interrupted end completes it: a status change on a top
  that has already ended pops it.
  - *Acceptance*: ending the top → popped, its parent on top; ending a task that is not
    the top, or is absent → refused, status unchanged; status written but pop
    interrupted → the rerun pops.
- **FR5 — Deleting a task pops it.** Deleting a task requires it to be the top, and pops
  it. The delete's own HEAD detach does not change the stack through FR3. A delete
  interrupted part-way completes when rerun, even though its stack entry is already
  gone.
  - *Acceptance*: deleting the top from its own branch → popped, parent on top, nothing
    left of the task; deleting a task that is not the top, or is absent at the start →
    refused, nothing deleted; a delete interrupted after the pop → a rerun completes it.
- **FR6 — Manual commands obey the rule.** A manual push is accepted only where FR2
  would place the task. Peek and size check the rule (FR1). Pop and clear stay available
  on a corrupt stack as its repair. A manual sync applies FR3's branch-switch update for
  the current HEAD, so the stack stays correct when the checkout hook did not run (a
  hook manager owns the hooks path, the dispatcher is not installed yet, or
  `core.hooksPath` is overridden). Creating a task runs it after the branch checkout
  (owner decision at design review); when the hook already ran it changes nothing.
  - *Acceptance*: pushing an unrelated task onto a non-empty stack → refused; pop and
    clear succeed on a corrupt stack; list shows a corrupt stack and reports it; with no
    hook installed, creating a task still leaves it on top; sync after the hook ran →
    no change.
- **FR7 — Inference takes the top.** On a valid stack, the `state` signal is the top
  task alone; on an empty stack, or with `DETACHED` on top, it is null. On a corrupt
  stack, inference returns no current task, reports `confidence: error`, and names the
  offending line and the repair.
  - *Acceptance*: a valid stack whose top is the branch's task → conclusive on it; this
    repo's stack as it was at planning (259, 275.1, 275.2) → `confidence: error`, naming
    the first offending line.

**283.1 — the git-hook dispatcher**
- **FR8 — One dispatcher runs each hook's parts in order.** For a git hook, the
  dispatcher runs the parts in `.githooks/<hook>.d/` in name order. A part is a regular,
  executable file whose name is two digits, a hyphen and a name made only of letters,
  digits, `_` and `-`, as `run-parts` names are. Anything else is not run (so `~`,
  `.orig` and similar leftovers are ignored). A file with a part's name that is not
  executable, or is not a regular file, is a failure. Each part receives the hook's
  arguments and its own copy of the hook's standard input. Every part runs; the hook
  fails if any part failed, naming each one. Slots follow `dh_installgsettings`'s
  10/20/50/90. CwF's parts are `1[0-9]-cwf-<slug>`.
  - *Acceptance*: parts run in name order; `10-cwf-x~` and `50-repo-default.orig` are
    not run; a non-executable part and a symlinked part are failures; a part sees the
    arguments and standard input; a failing part fails the hook, is named, and later
    parts still run; no parts → the hook succeeds.
- **FR9 — Every CwF project gets the dispatcher, and keeps its own hooks.** Installing
  or updating CwF puts the dispatcher and CwF's parts in `.githooks/`, which is tracked.
  A hook the project already had (other than a git `.sample`) is moved to
  `.githooks/<hook>.d/50-repo-default` and still runs exactly once per event. The
  install reports the move, so the user reviews it before committing. It records any
  previous hooks path. It does not take over a hooks path owned by a hook manager
  (husky, the `pre-commit` framework) or one outside the repository: it warns and says
  how to call CwF's parts from there. Running the install again changes nothing.
  - *Acceptance*: no hooks → dispatcher in place, CwF parts run; an existing hook → at
    slot 50, runs once per event, move reported; a symlinked hook → its target's
    content copied to slot 50 (owner decision at plan review); a dangling link → no
    change, warning; `.sample` files → not moved; a
    configured hooks path inside the repo → its hooks moved the same way; a hook
    manager's path, or a path outside the repo → not taken over, warning; a second
    install → no change.

**Shared**
- **FR10 — Documentation matches.** Every place that describes the stack names
  `.cwf/task-stack`, its dirname format, its order and the `DETACHED` frame, and states
  the rule or points to the one place that does. The places are
  `.cwf/docs/context/state-tracking.md`, the inference module's documentation, the
  `/cwf-current-task`, `/cwf-new-task`, `/cwf-new-subtask` and `/cwf-delete-task`
  skills, `COMMANDS.md`, `.cwf/docs/system-metaphors/task-nesting.md` (its `restore` row
  and "Returns are not guaranteed") and
  `.cwf/docs/abstractions/decimal-hierarchical-numbering.md`. The dispatcher, its slots,
  verification and the move to slot 50 are documented where install is.
  - *Acceptance*: none of them shows `.cwf/current-task`, a bare-number example, or a
    description that contradicts the rule.

### User Stories
- **As a** CwF user **I want** the stack to follow my work without my managing it **so
  that** skills invoked without a task number resolve my current task.
- **As a** user who breaks a task into subtasks **I want** ending a subtask to hand
  control back to its parent **so that** I resume the parent without naming it.
- **As a** user or agent whose HEAD moved without my meaning it to **I want** to be
  warned **so that** I notice before acting on the wrong task.
- **As a** project with its own git hooks **I want** them to keep running after CwF is
  installed **so that** my checks are not lost.

## Non-Functional Requirements
### Performance (NFR1)
- Checking the rule is one resolution of the top, one derivation of its task-path, one
  line-by-line compare and one terminality read. A checkout adds one derivation.

### Usability (NFR2)
- No new command; the stack helper gains one subcommand (sync, FR6). Every refusal and
  warning names what is wrong and the repair. A task
  created before this change is brought onto the stack by checking out its branch
  (FR3); messages about an absent task say so.

### Maintainability (NFR3)
- The rule has one implementation, used by every operation in FR1–FR7, the check in
  delete today included. "Ended" reuses the existing terminality rule rather than
  adding a predicate.

### Security (NFR4)
- The stack's content is untrusted: its protection is advisory (CLAUDE.md § "File
  Protection (Advisory)"). A line reaches the filesystem only through the task
  resolver, never as a joined path. Every write puts in the resolver's canonical
  dirname (or the sentinel), never a caller's argument.
- Every message is safe to show: a stack line that fails to resolve is named by its line
  number, with at most a truncated form whose control characters are escaped; the
  uncommitted-file list is read NUL-separated and escaped the same way; a branch's task
  is resolved before it is printed. This applies to every output, pop's included.
- CwF's parts (`1[0-9]-cwf-<slug>`) are verified against `script-hashes.json` before
  they run, and one whose hash does not match is refused, not run. Project parts are
  tracked but not verified: running a branch's own project hooks on checkout is a
  stated, accepted limit.
- The dispatcher runs only regular files matching the part rule in the hook's own `.d`
  directory, and follows no path taken from outside it.

### Reliability (NFR5)
- The rule check and the change it permits happen under one exclusive lock hold.
- A refused operation leaves the stack and the task tree unchanged.
- An operation that changes the stack and other state completes when rerun after a
  failure part-way.

## Constraints
- Core Perl only. Edited hashed files get `script-hashes.json` updates with recorded
  permissions restored.
- The stack stays uncommitted (owner: it does not always reflect a commit).
- Out of scope: the known status defect where absent phases are left out of the
  percentage (a-task-plan Risk 3). "Ended" uses the terminality rule, which checks for
  missing files itself.
- Existing stacks are not migrated. A corrupt stack is reported (FR1), and is repaired
  by checking out the task's branch (FR3), or by pop, clear and push (FR6).
- Stated limits: removing the dispatcher is by hand (restore the recorded hooks path);
  a `--no-checkout` worktree has no stack until its first checkout; on a commit that
  predates the install, `.githooks/` is absent, so no hooks run there, the project's
  own included, until that branch contains it (owner decision at design review).

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: dispatcher, install,
      stack rule
- [x] **Risk**: Are there high-risk components that need isolation? Yes: the install
      rewrites existing git hooks
- [x] **Independence**: Can parts be worked on separately? Yes: 283.1, then 283.2

Decomposed as a-task-plan records: 283.1 (FR8, FR9), 283.2 (FR1–FR7), both FR10.

## Acceptance Criteria
- [ ] AC1: FR1–FR9's acceptance cases pass as automated tests, and so do NFR4's
      (control characters and an overlong line, through a checking operation and
      through pop; a CwF part with a wrong hash is refused) and NFR5's (a refused
      operation changes nothing; each rerun case). Each case that describes behaviour
      new in this task is shown to **fail against the unfixed code** first. FR8 and
      FR9 are new code, so their tests are written before it.
- [ ] AC2: The existing tests pass, updated only where they assert behaviour this task
      changes on purpose (for example deleting a task absent from the stack).
- [ ] AC3: The FR10 doc check holds, and `cwf-manage validate` is OK.
- One-off, recorded at testing-exec: this repo's stack, corrupt at planning, is reported
  as corrupt; checking out this task's branch then makes it exactly this task's chain,
  and inference on the branch is conclusive.

## Plan Review — requirements

Plan revision reviewed: `f07bb256cb298a3c8892e7a015d0f5754d0fe7be`
Run key: `f07bb256cb29-1790319365`

### Improvements Review

**State**: findings

Summary: with the checkout hook the stack is fully derivable from the checked-out branch plus retrospective statuses, so storing it creates the corruption, locking and push/pop points the plan must then police — owner decision on deriving at read time; failing that, drop create's push, which the creation skills' own branch checkout already performs via the hook

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/plan-reviews/requirements/f07bb256cb29-1790319365/improvements.md`

### Misalignment Review

**State**: findings

Summary: the stack's "ended" (retrospective Finished/Cancelled only) diverges from SubtaskGate's existing task-terminality predicate, so a popped child can still gate its parent and a Skipped retrospective never pops; CwF hook parts get a new home outside .cwf/scripts/hooks

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/plan-reviews/requirements/f07bb256cb29-1790319365/misalignment.md`

### Robustness Review

**State**: findings

Summary: the checkout hook fires inside delete's detach (deadlock or empty-stack pop) and after every rebase (empty stack on a task branch, read as valid); an interrupted end-task cannot be re-run; the hook-part glob runs backup files twice; corrupt-stack cases are not enumerated

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/plan-reviews/requirements/f07bb256cb29-1790319365/robustness.md`

### Security Review

**State**: findings

Summary: git-hook dispatcher adds unaddressed exec surface — if the hook-parts directory is tracked, checking out any branch runs that branch's code; part hashes are only checked by manual validate; moved local hooks may get committed; checkout warning prints unescaped file names

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/plan-reviews/requirements/f07bb256cb29-1790319365/security.md`

### Best-Practice Review

**State**: findings

Summary: the checkout hook is the only thing keeping the stack in step with the branch, and a skipped hook leaves a stale stack that the chain check still passes; installing the dispatcher can collide with an existing hook manager like husky or pre-commit that owns the hooks path; the escaping, locking and per-class corruption cases carry no test obligation

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/plan-reviews/requirements/f07bb256cb29-1790319365/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All requirements met, through the subtasks. FR11–FR13 were added by the owner in 283.2. FR11's "the session is told" was first met by telling only the model. The parent's Pass 2 now shows the note to the user.

## Lessons Learned
A requirement for a message should name who reads it and where they see it.
