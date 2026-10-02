# task tree rules, resolution, gate and delete - Requirements
**Task**: 289.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.2-task-tree-rules-resolution-gate-and-delete
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define functional and non-functional specifications for task tree rules, resolution, gate and delete.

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

## Scope
This subtask owns the parent's 289.2 row: parent `b-` § "Subtask mapping" (FR1–FR6,
FR10 at the 289.2 sites), the 289.2 column of the parent `d-` AC ownership table, and
parent `c-` D1–D7. The parent's terms apply: **task directory**, **walker**, **task
tree** (parent `b-` § "Functional Requirements").

**Numbering.** FR and AC numbers here are this subtask's own and are **not** the
parent's: "parent FR*n*" and "[AC*n*]" always name the parent. Each FR below names its
parent source, an FR or a design decision. None widens it, and none changes a parent
decision.

**Out of scope here** (restated, because an omission reads as permission):
- the status view (289.3);
- `validate`'s own migration, its unreadable violation, the D11 `-d` gates other than
  `delete:461`, inference's phase-file walker and output clamps, the BACKLOG scan and
  `cwf-checkpoint-commit` (289.4). `validate` is touched here **only** for its trap
  (FR3). Parent FR7 (missing vs unreadable at the named `-d` gates) is 289.4's;
- `delete`'s commit-subject echo (`delete:394-398`), which predates this task and is
  outside parent FR6's list. It is recorded in BACKLOG.

## Functional Requirements
### Core Features
- **FR1 — `delete` never removes a task with anything beneath it (parent FR4).**
  - It refuses when anywhere beneath the target there is a task directory (including
    one inside `plan-reviews/` or any other non-task directory), a symlink to anything,
    or an entry it cannot list or search.
  - It refuses when the target itself is a symlink, missing, not a directory,
    unreadable or unsearchable.
  - **A refusal changes nothing in the repository**: the tree, both task branches,
    `HEAD` and the task stack are as they were. So every check, and every walk, runs
    before `delete`'s first change (switching off the task branch).
  - Ordinary non-task content (phase files, `plan-reviews/`, `changeset-reviews/`) is
    removed with the task, as today.
  - Immediately before removing the directory it re-verifies the target is the same
    directory it checked and still meets the rules above. A mismatch, a broken tree
    found at that point included, removes nothing further and is reported as
    `delete`'s existing partial failure (never the broken-tree exit). That message
    says what was already removed (the branches) and what was kept (the directory and
    the stack entry), names the directory, and says to inspect what appeared in it and
    finish by hand. It does **not** advise a rerun, because a rerun would refuse on the
    same condition. The re-verify is reachable from a test.
  - The window after the re-verify is accepted and stated: removal does not follow
    links.
  - Every path `delete` prints, the target's and any entry's beneath it, is rendered
    safely (FR6).
- **FR2 — One strict task-name rule (parent FR2).** A task number is dot-separated
  positive integers with no leading zero; a task type is `[a-z]+`. The same number
  rule applies to:
  - every task-number argument a helper validates: a leading-zero number is refused as
    invalid, as a malformed one is today;
  - task-directory names, wherever they are parsed;
  - task branch names: a branch that breaks the rule is not a task branch (no task is
    inferred from it), and is never a broken tree.

  An identifier that breaks the rule matches no task. BACKLOG task-number checks get
  the rule by delegation, not by their own add-on.
- **FR3 — A broken task tree dies, loudly and at once (parent FR3).**
  - **Broken** is exactly the parent's four shapes: a task-shaped entry failing FR2; a
    task directory whose number is not its parent's plus one level (a dotted number at
    the top); two sibling task directories with one number; a task-shaped symlink.
  - **Checked** on every walk and every one-level task listing, so that resolution,
    enumeration, the gate, `delete`, allocation, task inference and `validate` all stop
    on it. A breach below an unreadable directory cannot be seen, and is reported as
    unreadable (FR5), not as a pass.
  - **Fails** with exit **65**, a banner naming every offending entry at that level,
    the rule each breaks, and the manual fix, with no partial result first.
  - **The manual fix works**: applying it (`git mv` to a valid name, and the
    `**Task**:` field where the number changes) leaves a tree every walk accepts. No
    step of it needs a CwF command that walks the tree.
  - **A command that changes anything runs its walks before its first change**; any
    walk after a change is trapped and reported as that command's partial failure
    (`delete`'s re-verify is the one case, FR1).
  - **`validate`** prints its integrity section first, then the banner, then exits 65.
  - **Hooks keep their posture**: none, Claude Code or git, exits 65 or 255 on a broken
    tree, and **none lets a broken tree turn a denial into an allow**. The
    planning-write guard denies with one fixed broken-tree token; the banner goes only
    to the hook's existing log, never into the deny reason. A fail-open hook stays
    fail-open and logs the banner where it logs failures today.
  - Code whose only job was coping with duplicate or misnumbered tasks, now
    unreachable, is deleted. A shared slug across different numbers is **not** a
    duplicate and is still refused as ambiguous.
- **FR4 — Symlinks are never followed or read (parent FR1).** The gate and task
  inference never read a symlinked phase file. A symlinked child that is not
  task-shaped never counts as a subtask for the gate; a task-shaped one is a broken
  tree (FR3).
- **FR5 — Unreadable means reported, not empty (parent FR5).**
  - A listing primitive given a directory it cannot list or search fails, never
    returning an empty list.
  - The gate fails closed and names the directory.
  - The phase-set history check reports a violation and `record-phase-sets` names the
    directory and exits non-zero, each carrying on with the rest of the tree.
  - Resolving a task elsewhere in the tree survives one unreadable subtask. Resolving
    a task at or below the unreadable directory reports it unreadable, never "not
    found".
- **FR6 — Nothing unsafe reaches output (parent FR6).** The gate's Status values and
  names use `CWF::TaskLayout`'s clamps. `delete`'s messages and the FR3 banner use the
  diagnostic rendering `CWF::TaskPath::_diag_path` (control bytes replaced), which
  becomes public so they can share it. `cwf-apply-artefacts`' drifted copy (`_safe`)
  uses the shared one (owner decision).
- **FR7 — The task root is resolved once (parent FR3 "Root", D5).** A symlinked
  `implementation-guide/` is followed once and is not a broken tree. A dangling one
  fails through each command's existing unreadable-directory error, naming it
  unreadable, never "not a CwF repository" and never the broken-tree exit. A
  caller-supplied base (fixtures, `delete`) gets the same answer.
- **FR8 — Valid trees are unchanged (parent FR10).** On a valid tree, task resolution,
  the gate, `delete`, allocation and inference give the same answers, and `/cwf-status`
  and `cwf-manage validate --verbose` are byte-identical (parent AC10).

### User Stories
- **As a** CwF user **I want** `delete` to refuse whenever a task has anything beneath
  it **so that** it never deletes work I did not name.
- **As a** CwF user **I want** a broken task tree to stop every command with one clear
  message **so that** nothing acts on a guess about which task is which.
- **As a** CwF user **I want** the subtask gate to see every open subtask **so that** a
  parent cannot close over unfinished work.

## Non-Functional Requirements
### Performance (NFR1)
- The check adds no filesystem reads beyond the listing it checks. AC12's before/after
  wall times are recorded in `g-`; a noticeable slowdown is explained.

### Usability (NFR2)
- The banner starts with a fixed, unmistakable header and says what to do. Refusal and
  unreadable messages name the directory and keep the existing wording where one
  exists.

### Maintainability (NFR3)
- The FR2 rule and the FR3 check each have one implementation.
- Documents whose statements this changes are **amended, not added to**:
  `docs/conventions/perl.md` (the name rule is no longer the caller's; every caller may
  resolve the root), `.cwf/docs/abstractions/decimal-hierarchical-numbering.md` (the
  invariant is enforced; the `01`/`1` leak is gone), `.cwf/docs/glossary.md` (the
  `task-path` uniqueness note; new entries for task level, task-shaped, broken task
  tree), and the `task_type_of` comment.
- A `validate` rule fails if a hook script, Claude Code or git, lacks the broken-tree
  trap (parent AC12, hooks row).

### Security (NFR4)
- FR1, FR3, FR4 and FR6. The agent-context surface is named and left out, as in the
  parent (`b-` NFR4): clamped names are terminal-safe, not inert to a model. The
  write guard's deny reason carries no filesystem name (FR3).

### Reliability (NFR5)
- Covered by FR1, FR3 and FR5.

## Constraints
- Core Perl only; POSIX; `use utf8;` in every Perl file.
- The walker never follows symlinks, has no option to, and stays read-only.
- `sha256` refreshed in the same commit as every tracked file it changes.
- Each checkpoint is green: `prove -r t/` and `cwf-manage validate`.
- The parent branch takes no commits until this subtask merges back (ff-only).
- No parent decision changes here; a needed change goes back to the parent's `c-`.
- **Lockout guard (parent `d-` Step 2)**: the check is proven to find no breach in this
  repository's live tree before it is wired into the walker and the listings, and the
  wiring is its own commit. A false positive is recovered by reverting that commit,
  never by renaming directories.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes.
- [x] **Risk**: high-risk parts to isolate? Yes: `delete`, and the check's wiring.
- [ ] **Independence**: separable parts? No: all build on the same `TaskPath` rules in
      a fixed order.

No further split (see `a-`): the risky parts are isolated by commit and by the lockout
guard.

## Acceptance Criteria
Each AC fails before its fix and passes after, unless marked as a guard. The parent AC
each proves is in brackets. Fixture names are the parent `e-` § "Shared fixture tree".
- [ ] **AC1 [AC4], first**: `delete` refuses on a task holding only a symlinked file;
      only a symlinked directory; only an unreadable (`000`) subdirectory; only an
      unsearchable (`r--`) subdirectory; a task directory nested inside
      `plan-reviews/`; and on a target that is a symlink, `000`, `r--`, missing or not
      a directory. After every refusal the tree, both branches, `HEAD` and the task
      stack are unchanged. A task holding only phase files and `plan-reviews/` is
      still deleted (guard). A test that swaps the target between the check and the
      removal ends with the directory present, `delete`'s partial exit, and a message
      that names what was removed and kept and does not advise a rerun.
- [ ] **AC2 [AC2]**: the check reports every broken-tree fixture with the rule it
      breaks, and passes `valid` and `nondefault-base` (guard).
- [ ] **AC3 [AC3]**: with `dup-siblings`, each of resolution, the gate, `delete`,
      `next-num`, task inference and `validate` exits 65 with the banner and no partial
      output. Also:
      - `validate` with a tampered hashed file prints the integrity violation first;
      - `delete` meeting a broken tree at its re-verify exits with its partial code,
        not 65;
      - the planning-write guard denies with the fixed broken-tree token, and its
        deny reason contains no filesystem name;
      - every file under `.cwf/scripts/hooks/` and the git post-checkout part exits
        with the codes its existing tests assert, never 65 or 255, and prints no "used
        only once" warning; a hook that denies a payload on a valid tree still denies
        it on `dup-siblings`;
      - a breach below an unreadable directory is reported as unreadable, not passed.
- [ ] **AC4 [AC1]**: a symlinked phase file is not read by the gate or by task
      inference. A non-task-shaped symlinked child does not count for the gate; a
      task-shaped one makes the gate exit 65.
- [ ] **AC5 [AC5]**: with `unreadable` and `unsearchable` subtasks: a listing primitive
      croaks on `r--`; the gate refuses, naming it; the phase-set history check reports
      a violation; `record-phase-sets` names it and exits non-zero; resolving a task
      elsewhere succeeds; resolving a task below it reports unreadable. Permission
      cases skip under root.
- [ ] **AC6 [AC6]**: `esc-status` at the gate; `esc-name` in the banner; and an
      ESC-named entry beneath a `delete` target, in `delete`'s refusal, reach no output
      with the ESC byte intact.
- [ ] **AC7 [AC7]**: `delete`'s `-d` gate at `delete:461` is gone, and its containment
      check is kept.
- [ ] **AC8 (FR7)**: `linked-root` resolves and walks; `dangling-root` reports
      unreadable, not "not a CwF repository", and does not exit 65.
- [ ] **AC9 (FR2)**: a leading-zero task-number argument is refused as invalid; a
      branch named `feature/01-x` infers no task and does not exit 65.
      `shared-slug` is still refused as ambiguous (guard).
- [ ] **AC10 (lockout guard, guard)**: the check over this repository's live tree
      finds no breach.
- [ ] **AC11 [AC12]**: the `PerlConventions` hooks row flags a Claude Code hook and a
      git hook part that lack the trap, and passes this repository.
- [ ] **AC12 [AC10, AC11]**: parent TC-P1/TC-P2 at this subtask's merged tip:
      byte-identical outputs under the 289.1 and 289.2 `.cwf/`, with wall times
      recorded; `prove -r t/` passes.
- [ ] **AC13 (FR3, the manual fix)**: `zero-top` (`01-feature-x`) exits 65; after the
      banner's fix (`git mv` to `1-feature-x`, `**Task**:` field updated) resolution and
      `validate` no longer exit 65.

## Plan Review — requirements

Plan revision reviewed: `563129d8f89b84945e75b03d533d92ed545c7866`
Run key: `563129d8f89b-1790805950`

### Security Review

**State**: findings

Summary: hook "never turn deny into allow" and "walk before first mutation" parent rules dropped; planning-write deny reason not pinned to a fixed token; delete ACs miss r-- subdirectory (partial rm) and ESC-named entries beneath target

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/plan-reviews/requirements/563129d8f89b-1790805950/security.md`

### Best-Practice Review

**State**: no findings

Summary: Requirements match the applicable Perl error-handling and Claude Code hook/security guidance (fail rather than return empty, hooks keep their fail-open or deny behaviour, untrusted agent-context surface named); Go and Postgres sources don't apply

### Improvements Review

**State**: findings

Summary: requirements are lean and parent-traceable; minor trims only — the commit-order guard for the tree check is written as a requirement that cannot be tested after merge (belongs in Constraints), and one reliability line duplicates delete's "changes nothing"

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/plan-reviews/requirements/563129d8f89b-1790805950/improvements.md`

### Robustness Review

**State**: findings

Summary: a delete refusal found at the final re-check fires after both branches are already deleted and tells the user to rerun, but the rerun refuses forever; refusal tests don't assert branches, HEAD and stack are unchanged; symlinked-child test conflicts with the broken-tree rule; unreadable-directory resolution, dangling-root and invalid-name outcomes are undefined; the broken-tree banner's manual fix is never tested

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/plan-reviews/requirements/563129d8f89b-1790805950/robustness.md`

### Misalignment Review

**State**: findings

Summary: subtask adds two requirements (task-root resolution, lockout guard) not traced to any parent FR despite claiming every FR narrows one, and reuses parent FR7/FR8 numbers for different meanings, overlapping 289.4's missing-vs-unreadable scope

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/plan-reviews/requirements/563129d8f89b-1790805950/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every AC has a named passing case in `g-`. One consequence was not stated: under the
strict rule, `0` and `10.0` are no longer canonical task numbers.

## Lessons Learned
A strict rule changes every caller's accepted inputs; list the newly refused values as
part of the requirement.
