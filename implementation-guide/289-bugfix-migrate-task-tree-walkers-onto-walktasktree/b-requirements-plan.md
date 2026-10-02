# migrate task-tree walkers onto walk_task_tree - Requirements
**Task**: 289 (bugfix)

## Task Reference
- **Tracker ID**: internal-289
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/289-migrate-task-tree-walkers-onto-walktasktree
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define functional and non-functional specifications for migrate task-tree walkers onto walk_task_tree.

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

## Scope (owner decisions, 2026-09-30)
- **Audit, then decide**: every site marked LIVE GAP in the [Audit record](#audit-record)
  is in, each assigned to one subtask below. `template-copier-v2.1` is out (no new gap).
- **Broken tree dies** (a- scope widening): a misnumbered or duplicate-numbered task
  directory makes every walk die, "loud and immediate".
- **Re-hierarchy**: the three task 1s move under `1-chore-rollup/` as 1.1 feature,
  1.2 bugfix, 1.3 chore, in chronological order. This runs **first** (289.1), so the
  repository's own tree is valid before the die lands.
- `delete`'s leaf check is the first code change (it loses data today).
- `status-aggregator-v2.0` is migrated alongside v2.1, not retired.
- `Backlog.pm`'s task-dir scan and `cwf-checkpoint-commit`'s phase-file listing are
  folded into the last subtask.

This revision replaces the first requirements round (reports kept under
`plan-reviews/requirements/7d7d6d2847b8-1790762555/`). That round's FR3 ("every child
counts", with directory containment winning over the number for decisions) is
**withdrawn**: a tree where the two disagree is now broken and dies (FR3 below).
With FR3 in place, number and position always agree, so keying on the number is
correct again. The audit's same-number and misnumbered gaps (`find_children`,
`SubtaskGate`, `delete`, `TaskContextInference`'s duplicate collapse) are closed by the
check running first. They need no separate rewrite to path keys.

## Functional Requirements
Terms: a **task directory** is a real (non-symlink) directory whose name parses as a
task (`<num>-<type>-<slug>`). A **walker** is any code that lists task directories or
the phase files in one. The **task tree** is `implementation-guide/` and the task
directories nested directly inside task directories.

### Core Features
- **FR1 — Symlinks are never followed or read.** No walker follows a symlinked
  directory or reads a symlinked file as a phase file. (A symlink *named like a task*
  is a broken tree: FR3.)
- **FR2 — One strict task-directory name rule (owner decision).** A task directory's
  name is `<num>-<type>-<slug>`, where `<num>` is dot-separated positive integers with
  **no leading zero** (`[1-9][0-9]*`) and `<type>` is **`[a-z]+`**, the rule
  `task_type_of` already documents as canonical. Every walker uses this one rule, and
  the task-number check every helper applies to its arguments uses the same number
  rule, as does parsing a task branch name. A
  site whose grammar is *deliberately* different and is not about task directories
  (e.g. `TaskContextInference`'s phase-file matcher) may keep it, with the reason at
  the site.
- **FR3 — A broken task tree dies, loudly and at once.**
  - **What is broken.** The tree is broken when, at any level, there is:
    - an entry that is *task-shaped* (digits and dots, a hyphen, a word, a hyphen,
      anything) but breaks FR2, e.g. `5.1-Feature-x`, `01-…`, `5.01-…`;
    - a task directory whose number is not its parent task's number plus one level (at
      the top level: a number with no dot), e.g. `5-…/6.1-…`, `5-…/5.1.1-…`, or a
      top-level `5.1-…`;
    - two sibling task directories with the same number;
    - a symlink whose name is task-shaped.
  - **Where it is checked.** Every walk of the task tree: resolution, enumeration, the
    gate, `delete`, allocation, the status view, `validate` and task inference.
  - **How it fails.** On the first broken level it finds, the command stops at once.
    It prints no partial result and exits with **one fixed exit code**, which the
    design picks from codes no walker already uses and which is asserted in tests.
    Nothing turns the failure into a warning or a violation.
  - **The message** is unmistakable. It says the task tree is broken, names every
    offending entry at that level (rendered per FR6) and the rule it breaks, and gives
    the manual fix. That is a `git mv`, plus, where the task's number changes, the
    `**Task**:` fields and `cwf-manage update-phase-baseline` (FR9 is the worked
    example). None of these needs a CwF command that walks the tree.
  - **Two owner-decided exceptions**, both keeping the signal loud:
    - **`cwf-manage validate`** still prints its integrity section (sha256 and
      permissions) first, and then dies as above. No task-tree check output is shown.
    - **Hooks keep their posture.** No hook (Claude Code or git) ever exits with the
      broken-tree code. A hook that denies on failure denies. The planning-write
      guard denies with a distinct broken-tree reason. A hook that is fail-open
      stays fail-open and logs the banner where it already logs failures. A hook
      never lets a broken tree turn a denial into an allow. *(Corrected at design
      review: the first wording named hooks that reach no walk and missed three that
      do.)*
  - **A command that changes anything** runs its walks before its first change. Any
    walk after a change is trapped and reported as that command's partial failure
    (`delete`'s final re-check is the one case).
  - **Root.** A symlinked `implementation-guide/` is resolved once and is not a broken
    tree. Containment and FR3 apply below it, and `delete` re-verifies its target
    (FR4).
- **FR4 — `delete` never removes a task that has anything beneath it.**
  - It refuses, and removes nothing, when anywhere beneath the target there is a task
    directory, a symlink (to a file or a directory), or an entry it cannot read.
    Ordinary non-task subdirectories (`plan-reviews/`, `changeset-reviews/`) are
    removed with the task, as today.
  - It refuses when the target itself is a symlink, unreadable or unsearchable.
  - Immediately before removing, it re-verifies that the target is the same real
    directory it checked and still meets the rules above; any mismatch stops it with
    nothing further removed. The re-verify is reachable from a test, so the swap
    case (AC4) is deterministic. The window after the re-verify is stated and
    accepted: removal itself does not follow links.
- **FR5 — Unreadable means reported, not empty.** A directory that cannot be listed,
  or listed but not searched (mode `r--`), is never treated as empty or absent:
  - a decision (gate, `delete`) fails closed and names the directory;
  - a report names it, carries on with the rest of the tree (losing only that
    subtree) and exits non-zero: `/cwf-status` (text and JSON), `cwf-manage validate`
    (a violation, exit 1), the phase-set history check (a violation), and
    `record-phase-sets`.
- **FR6 — Nothing unsafe reaches output.** No walker prints a directory name, slug,
  task path, file name or Status value unsafely. Two existing policies apply, and no
  third is added:
  - **report and violation text** (status view, `validate`, the gate, inference, the
    BACKLOG scan) uses the clamp rules: the value is clamped or withheld;
  - **diagnostics that must name a path** (a refusal, the FR3 die, a croak) use the
    existing diagnostic rendering, which replaces control bytes
    (`TaskPath.pm:106-112`).
- **FR7 — Missing and unreadable are told apart.** Wherever a check for a directory's
  existence can see "permission denied", the message says unreadable, not missing. A
  remaining existence pre-check that cannot tell them apart carries a stated reason.
- **FR8 — One unreadable-directory violation.** One `cwf-manage validate` run reports
  an unreadable task directory once, in one wording and one label shape.
- **FR9 — The task 1s are re-hierarchied.**
  - `1-feature-cig-commands-implementation`, `1-bugfix-cig-command-permissions` and
    `1-chore-documentation-updates-project-status` become 1.1, 1.2 and 1.3 inside a new
    `1-chore-rollup/` (chronological, by first commit).
  - Their contents are unchanged except where a field must match the task's new
    position for `validate` to pass (e.g. a `**Task**:` number). Each such change is
    listed in 289.1's `f-`.
  - Each moved file's history stays traceable (`git log --follow`).
  - `1-chore-rollup/` is itself a valid, Finished task under `validate` and
    `/cwf-status`, and says in its own files that it is an administrative rollup.
  - Every **live** record keyed on the old paths is updated: the committed
    phase-warning baseline (`implementation-guide/phase-baseline.json`, 5 entries),
    and anything else 289.1 finds. Historical task documents that mention the old
    paths are left as they are: they record what was true then.
- **FR10 — Valid trees are unchanged.** On a valid tree with no symlinks, no
  unreadable directories and no unsafe names:
  - `/cwf-status` output (text and JSON) is byte-identical, order included;
  - `cwf-manage validate --verbose` is byte-identical;
  - task resolution, the gate, `delete` and task inference give the same answers.

### Subtask mapping
| Subtask | Sites | FRs |
|---|---|---|
| 289.1 | The re-hierarchy of the three task 1s; `phase-baseline.json` (owner-run refresh); any other live record found | FR9 |
| 289.2 | `delete` (first): leaf check, pre-removal re-check, `-d` gate at `delete:461`; the FR2 rule and FR3 check in the walker and every one-level task listing; `list_task_dirs`/`list_md_files`; `resolve_num`, `find_children`, `find_descendants`, `enumerate_tasks`; allocation; `SubtaskGate` incl. its Status clamp; `PhaseSetHistory` and `record-phase-sets` (partial-result gap); the hooks' FR3 posture; code that only handles duplicates, now unreachable, deleted | FR1–FR6, FR10 |
| 289.3 | `status-aggregator-v2.1` and `-v2.0` `build_tree`, `get_task_timestamps`, `WorkflowFiles::list` | FR1–FR3, FR5, FR6, FR10 |
| 289.4 | Consistency `_build_node` and its violations; `Workflow`'s top-level loop; shared unreadable violation; `-d` pre-gates (`PhaseSetHistory.pm:108,151`, `TaskLayout.pm:451`, `TaskContextInference.pm:500,526,540`, `record-phase-sets:71`); `TaskContextInference`'s phase-file walker and unclamped output; `Backlog.pm` task-dir scan; `cwf-checkpoint-commit` phase-file listing | FR1, FR3, FR5–FR8, FR10 |

### User Stories
- **As a** CwF user **I want** a broken task tree to stop everything with a clear
  message **so that** no command acts on a guess about which task is which.
- **As a** CwF user **I want** the subtask gate to see every open subtask **so that** a
  parent cannot close over unfinished work.
- **As a** CwF user **I want** `delete` to refuse whenever a task has anything beneath
  it **so that** it never deletes work I did not name.
- **As a** CwF user **I want** `/cwf-status` to finish on an unreadable directory and
  tell me what it could not read **so that** one bad permission does not hide the rest.

## Non-Functional Requirements
### Performance (NFR1)
- No numeric gate: checking a level's names adds no filesystem reads. g- records
  before/after wall time for `/cwf-status` and `validate` on the same tree, and any
  noticeable slowdown is explained.

### Usability (NFR2)
- Every new message names the directory (rendered per FR6) and says what to do. The
  unreadable case uses the wording `validate` already has; the FR3 die has its own
  wording and cannot be mistaken for an ordinary error.

### Maintainability (NFR3)
- After the task, code in `.cwf/` that recurses into task directories does so through
  `walk_task_tree`, and the FR2 rule and FR3 check each have one implementation.
- Documents whose statements FR2/FR3 change are **amended, not added to**:
  - `docs/conventions/perl.md`: "the walker leaves the name rule to the caller's
    `select`" no longer holds;
  - `.cwf/docs/abstractions/decimal-hierarchical-numbering.md`: the invariant is now
    enforced, and the `01`/`1` leak is gone;
  - `.cwf/docs/glossary.md` `task-path`: top-level uniqueness is now enforced at every
    walk;
  - the `task_type_of` comment on the unresolved strict/loose disagreement.
- BACKLOG entries this closes are retired at the parent's `j-`:
  - "A malformed subtask type makes the child invisible to the subtask gate";
  - "validate does not flag a misnumbered subtask directory";
  - the collision entry "Task creation does not detect task-identifier collisions" is
    closed only as far as walks go (creation-time detection is noted as remaining).

### Security (NFR4)
- The requirements are FR1, FR3, FR4 and FR6. One surface is named and left out: task
  names, file names and Status values also reach **agent context** (through `delete`'s
  refusal, `/cwf-status`, task inference and the FR3 message). The clamps make them
  terminal-safe, not inert to a model. They stay data, not instructions, under
  `.cwf/docs/skills/cwf-agent-shared-rules.md`; this task adds no further defence.

### Reliability (NFR5)
- Covered by FR3, FR4 and FR5.

## Constraints
- Core Perl only; POSIX; `use utf8;` in every Perl file.
- `walk_task_tree` never follows symlinks and has no option to; it stays read-only.
- Clamping reuses `CWF::TaskLayout`'s `clamp_name`, `clamp_task_path` and
  `clamp_status_value`; `SubtaskGate`'s own weaker Status clamp is replaced, not
  patched.
- Any change to the walker's contract is decided once, in this parent's design, and
  covered by `t/taskpath.t`.
- `update-phase-baseline` is human-only and TTY-guarded: the owner runs it inside
  289.1, on the task branch, not after the merge.
- Every changed hash-tracked file gets its `sha256` refreshed in the same commit.
- Each subtask ends green (`prove -r t/`, `cwf-manage validate`) on its own.
- Subtasks run in order, 289.1 to 289.4; each branches from the previous one's merged
  tip.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes.
- [x] **Risk**: high-risk parts to isolate? Yes: the re-hierarchy; resolution, the
      gate and `delete`.
- [x] **Independence**: separable parts? Yes, per the subtask mapping.

Decomposed into 289.1–289.4.

## Acceptance Criteria
Each AC is proven by a test that fails before the fix and passes after, unless marked
as a guard.
- [ ] **AC1 (FR1)**: a phase file that is a symlink is never read by the gate, the
      status view, `validate` or task inference.
- [ ] **AC2 (FR2, FR3)**: the one check reports each of these as broken, in
      `t/taskpath.t`:
      - `5-…/6.1-…` (misnumbered);
      - `5-…/5.1.1-…` (skips a level);
      - a top-level `5.1-…`;
      - `5.1-bugfix-a` + `5.1-feature-b` siblings;
      - two top-level `7-…`;
      - `5.1-Feature-x`;
      - `01-…`;
      - `5.01-…`;
      - `5-…/5.1-x -> ../9-…` (a link, task-shaped);
      - `5-…/5.1-x -> .` (a self-link).

      Valid names and trees pass (guard).
- [ ] **AC3 (FR3)**: each entry point, given one broken tree, exits with the fixed
      broken-tree code at once, prints the message and no partial result:
      resolution, the gate, `delete`, allocation, the status view, `validate` and
      task inference. Additionally:
      - the status view on the self-link tree ends promptly (no loop);
      - `validate` on a broken tree **with a tampered hashed file** prints the
        integrity violation first, then the broken-tree message;
      - the planning-write guard **denies** on a broken tree, with the broken-tree
        reason;
      - every hook registered in `.claude/settings.json`, and the git post-checkout
        part, run against a broken tree, never exits with the broken-tree code;
      - `delete` meeting a breach at its final re-check reports a partial delete (its
        existing partial exit), not the broken-tree exit.

      A tree broken only below an unreadable directory is reported as unreadable
      (FR5), not as broken: the walker cannot see it.
- [ ] **AC4 (FR4)**: `delete` refuses, with the tree unchanged, on a task holding:
      - only a symlinked file;
      - only an unreadable subdirectory;
      - a task directory nested inside `plan-reviews/`.

      A task holding only phase files and `plan-reviews/` is still deleted (guard).
      It also refuses when the target itself is a symlink, `000` or `r--`. A test that
      swaps the target between the check and the removal ends with the directory
      present and a non-zero exit.
- [ ] **AC5 (FR5)**: with an unreadable (`000`) and an unsearchable (`r--`) subtask:
      - the gate refuses, naming it;
      - `/cwf-status` (text and JSON) lists the rest, names it and exits non-zero;
      - `validate` reports a violation and exits 1;
      - the phase-set history check reports a violation;
      - `record-phase-sets` names it and exits non-zero;
      - a listing primitive given an `r--` directory croaks rather than returning
        an empty list.

      Permission cases skip under root, per the existing fixture pattern.
- [ ] **AC6 (FR6)**: a task directory named with an ESC byte, a phase file
      `a-<ESC>[2J.md` and a Status value with an ESC byte reach no output with the
      ESC byte intact. This covers the status view (text and JSON), `validate`, the
      gate, `delete`, task inference, the BACKLOG scan and the FR3 message. Report
      text is clamped or withheld; diagnostics are rendered per FR6.
- [ ] **AC7 (FR7)**: each named `-d` pre-gate either is gone, or, for a directory with
      `000` ancestor permissions, reports "unreadable" rather than "missing"; any kept
      gate has its reason at the site.
- [ ] **AC8 (FR8)**: one `validate` run over an unreadable subtask prints exactly one
      unreadable-directory violation for it.
- [ ] **AC9 (FR9)**: after 289.1, this repository's tree passes the FR3 rules; the
      three tasks sit at `1-chore-rollup/1.1-…`, `1.2-…`, `1.3-…`; `git log --follow`
      on each moved phase file reaches its first commit; `cwf-manage validate` is
      `OK`; `/cwf-status` lists `1-chore-rollup` with its three children, Finished;
      `phase-baseline.json` names the new paths and hides the same warnings as before.
- [ ] **AC10 (FR10, guard)**: in a scratch clone at each subtask's merged tip (289.2,
      289.3, 289.4), the `.cwf/` from the 289.1 tip and the `.cwf/` from that tip give
      byte-identical `/cwf-status` (text and `--json`) and `cwf-manage validate
      --verbose` output; `prove -r t/` passes. Only `.cwf/` is swapped. If `validate`
      hashes a changed file outside `.cwf/`, that file is swapped too and named in
      the record.
- [ ] **AC11 (NFR1)**: before/after wall times recorded in g- from the AC10 runs.
- [ ] **AC12 (NFR3)**: a `validate` rule (or a test run by `prove -r t/`) fails if code
      under `.cwf/` drives a task-tree recursion other than through `walk_task_tree`,
      with any one-level exceptions listed and justified at their sites.

## Audit record
Read-only audit, 2026-09-30, against `70c0fefd`. Evidence only; the FRs above are the
decisions. Line numbers are as of that commit.
- **Primitives** `list_task_dirs`/`list_md_files` (`TaskPath.pm:210-233`): classify
  with `-d`/`-f` (follow links); an `r--` directory gives a silent empty list.
- **Resolution**: `resolve_num` final check `[a-z]+` (`:397`) vs `parse_dirname` `\w+`
  (`:908`). `find_children` re-resolves each child by number (`:1033`): drops `\w+`
  types, doubles the first of two same-number siblings, ignores misnumbered children.
  `enumerate_tasks` skips a whole top-level subtree on one unreadable descendant
  (`:510-516`).
- **SubtaskGate** `nonterminal_children` (`:140`): LIVE GAPS for same-number siblings,
  `\w+` type, symlinked child. `_clamp_status` (`:314`) lets ESC through.
- **delete** (`task-workflow.d/delete:160`, `:143`, `:466`): LIVE GAP, a child hidden
  per the above makes the task a "leaf" and `remove_tree` deletes it; raw paths in
  errors (`:128-131`, `:471`).
- **Status** v2.1 `build_tree` (`:364-455`; live by default via `VersionRouter.pm:60`)
  and v2.0 (`:221-297`): follow links (ELOOP on `5.1-x -> .`), no trap, `[a-z]+` drops
  subtrees, unclamped slug/Status/path (`:205`, `:440`, `:585`, `:600`).
- **Consistency** `_build_node` (`:54-79`): reads symlinked `.md` via `-f`; `r--` gives
  an empty node; raw `$file`/`$fnum`/`$dir_name` (`:67-69`), `path`/`branch`
  (`:172-174`). (`cwf-manage:681` echoes its croak with control characters replaced:
  that is the diagnostic policy of FR6, not a gap.)
- **Other enumerate_tasks callers**: `PhaseSetHistory.pm:117` and `record-phase-sets:87`
  lose an unreadable subtree with only a warning (the latter exits 0);
  `TaskContextInference` collapses duplicates (`:395`, `:440`), re-resolves by number,
  and prints the slug and phase file name unclamped (`:263-266`, `:591`).
- **`-d` pre-gates**: all read sites; none is an allocation site like `next_task_num`.
- **Other walkers**: `Validate/Workflow.pm:92-110` top-level loop uses `-d`/`-f`;
  `Backlog.pm:859-887` prints names raw, dies on unreadable; `cwf-checkpoint-commit:294-300`
  returns `()` silently when it cannot open the task directory.
- **Unreadable wording**: Consistency (`:131-136`) labels per name, Workflow
  (`:157-180`) per task path; same text otherwise.
- **This repository's tree** (scan, 2026-09-30): the only FR3 break is the three
  top-level task 1s. No branch or test names them; the one live record keyed on their
  paths is `phase-baseline.json` (5 entries). Other mentions are in historical task
  documents, `CHANGELOG.md` and BACKLOG-era plans.

## Plan Review — requirements

Plan revision reviewed: `f8841a334fabf5d6dd2342c79c0fd0c32c619646`
Run key: `f8841a334fab-1790777858`

### Security Review

**State**: findings

Summary: making validate die on a malformed task tree with no partial output suppresses the sha256/permission integrity report, reversing validate's deliberate trap; and the symlinked task-tree-root decision was dropped without a reason

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/plan-reviews/requirements/f8841a334fab-1790777858/security.md`

### Best-Practice Review

**State**: no findings

### Improvements Review

**State**: findings

Summary: the new die-on-broken-tree rule already fixes the duplicate and misnumbered-sibling gaps, yet those fixes, duplicate-handling code and a path-keying rewrite are still planned as separate work; the die test is a 49-case cross-product where 14 suffice

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/plan-reviews/requirements/f8841a334fab-1790777858/improvements.md`

### Robustness Review

**State**: findings

Summary: broken-tree die would make the eval-wrapped planning write guard fail open if hooks are not carved out; die exit code not distinct from validate's 1; no upgrade path for installs already holding duplicate task numbers; leading-zero number equality undefined; delete swap test needs an injection seam and the byte-identity guard runs only at the end

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/plan-reviews/requirements/f8841a334fab-1790777858/robustness.md`

### Misalignment Review

**State**: findings

Summary: the one-name-rule requirement never picks between the strict [a-z]+ type rule and the loose \w+ rule; making the tree die on misnumbered or duplicate tasks leaves the numbering abstraction doc, the glossary uniqueness note and the collision backlog entry stale, with the leading-zero case undecided; perl.md's "the name rule is the caller's" contract is amended but the plan treats the doc change as an addition

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/plan-reviews/requirements/f8841a334fab-1790777858/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
AC1–AC12 PASS, each traced to a named case in its owning subtask (g-).

## Lessons Learned
See j-retrospective.md § Key Learnings.
