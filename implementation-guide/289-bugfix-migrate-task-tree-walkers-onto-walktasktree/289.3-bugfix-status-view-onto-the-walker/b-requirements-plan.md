# status view onto the walker - Requirements
**Task**: 289.3 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.3-status-view-onto-the-walker
- **Template Version**: 2.1
- **Reviewers launched**: security,improvements,robustness,misalignment,best-practice

## Goal
Define functional and non-functional specifications for status view onto the walker.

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

## Inherited from the parent
The parent's `b-` (FR1–FR3, FR5, FR6, FR10) and its `c-` D8 (the status view's
design) are binding. The FRs below restate those parent FRs for this subtask's
sites; they add nothing to them. The parent's prohibitions are restated in full
under Constraints.

**Sites**:
- `status-aggregator-v2.1` and `status-aggregator-v2.0`: the tree build and the
  timestamp read;
- `CWF::WorkflowFiles::list`, which only the v2.0 aggregator calls.

## Baseline at the 289.2 tip (probed 2026-10-01)
Probed against temp repositories (`<scratch>/task-289.3/probe.pl`, `probe-root.pl`):

| Case | v2.1 | v2.0 |
|---|---|---|
| Unreadable (`000`) or unsearchable (`r--`) subtask | Dies with exit 13 (errno) and **no stdout at all**, text and JSON | The same, plus three Perl "uninitialized" warnings |
| Unreadable or unsearchable task root | Dies with exit 13 (errno), no stdout | The same |
| Self-link or another broken tree | Exit 65, the banner, no stdout | The same |
| ESC in a slug or Status value | Raw in text; `\u001b` in JSON; raw in the stderr `Unknown status` warning (value and path) | Raw in text |
| Symlinked phase file | Not read (`Missing`, `not-a-regular-file`) | **Read**: `--workflow` lists the target's Status |
| Natural order (`1`, `2`, `10`) | Kept | Kept |

So the broken-tree and v2.1 linked-file cases are **guards** here: 289.2's shared
primitives already closed them. The rest are live gaps.

## Functional Requirements
### Core Features
- **FR1 — Unreadable is reported, and the view carries on** (parent FR5).
  - On an unreadable or unsearchable task directory anywhere in the tree, the view
    lists every task it can read, as it would without that directory. Only that
    directory's subtree is lost.
  - It reports the unreadable directory in text and in JSON, and exits non-zero.
  - **The report is report text** (FR4's clamp rule), not a diagnostic: in both
    formats, its path is clamped or withheld.
  - **Withholding the name never suppresses the report.** A directory whose path
    fails the clamp is still reported, with the path marked as withheld.
  - **In JSON, the report is not an entry in `tasks[]`.** A consumer reading only
    `tasks[]` sees real tasks and nothing else. Plan-review step 0d builds paths
    from those entries.
  - **The exit code** is distinct from 0, 1 (usage or resolve error), 2 (unresolved
    task-id) and 65 (broken tree). It is fixed, documented at the site and asserted
    by a test. A caller can then tell "listed everything readable" from "listed
    nothing".
  - No Perl warning reaches stderr in this case.
  - **Scope is the whole tree**, not only what `--depth`, `--limit` or a task filter
    displays. The view walks from the resolved root (parent D8), and what it could
    not read, it says.
    - **Accepted consequence**: an unrelated unreadable directory makes `/cwf-status
      <num>` exit non-zero. Plan-review step 0d then treats its enumeration as
      degraded, and so does every other caller that branches on the exit. This
      fails safe, and an unreadable task directory is not a normal state.
  - **An unreadable or unsearchable task root** is an error, not a report: a fixed
    message naming the root (diagnostic rendering), exit 1 (the code the absent-root
    case already uses), and no stdout. Today it dies with errno 13.
- **FR2 — A broken tree stops the view** (parent FR3; a guard here).
  - On any broken tree, at any depth, the view exits 65 with the banner and prints
    nothing on stdout. This holds in both formats, both versions, and whatever
    `--depth`, `--limit` or task filter is given.
- **FR3 — No symlinked phase file is read** (parent FR1).
  - Neither version reads a symlinked phase file: not its content (Status,
    code-review record) and not its metadata (timestamp).
  - v2.0 does not count such a file as present. How it is shown is a design
    decision, but its target never reaches output or ordering.
  - **Accepted window**: the type check and the later open are two steps. A file
    swapped for a link between them could be read once. The view only reads, and
    the swap needs write access to the tree at that moment. This matches the window
    the parent accepts for `delete` (parent FR4).
- **FR4 — Nothing unsafe reaches output** (parent FR6).
  - No value read from the filesystem or from a phase file reaches the view's stdout
    or stderr unclamped. That includes task-directory names, slugs, task paths,
    phase-file names and Status values, and any such field added later.
  - It holds in text and in JSON: a JSON string must not carry a control character,
    escaped or not.
  - A value that fails its clamp is withheld, never repaired or escaped.
  - A diagnostic that must name a path (an error, not a report: the unreadable
    root, the FR2 banner) uses the existing diagnostic rendering.
- **FR5 — Valid trees are unchanged** (parent FR10).
  - On a tree with no symlinks, no unreadable directories and no unsafe names,
    stdout, stderr and the exit code are byte-identical to the 289.1 tip's. This
    holds for both formats and both versions, and with `--workflow`, `--depth`,
    `--limit`, `--sort` (all three modes) and a task filter (number, slug, branch,
    task-path).
  - Order is kept: natural numeric at each level, depth-first. A filter on `1`
    still excludes `10`.

### User Stories
- **As a** CwF user **I want** `/cwf-status` to finish on an unreadable directory and
  tell me which one **so that** one bad permission does not hide every other task.
- **As a** model reading the status JSON **I want** each value either clamped or
  withheld **so that** a crafted directory name or Status line cannot plant control
  bytes in my context.

## Non-Functional Requirements
### Performance (NFR1)
- No numeric gate. g- records the median of 3 wall times for `workflow-manager
  status` (text and JSON) under both `.cwf/` versions (parent AC11). Any noticeable
  slowdown is explained. The default depth-0 view now walks the whole tree (FR1, FR2),
  which is the expected cost.

### Usability (NFR2)
- The unreadable report reuses existing wording, not new phrasing. The candidate is
  the enumeration wording (`CWF::TaskPath`'s skipped-subtree message). `validate`'s
  wording does not fit, because it says the subtree was "NOT validated". The exact
  symbol is named in design, so "no new phrasing" stays testable.

### Maintainability (NFR3)
- Neither aggregator recurses into task directories itself: the tree comes from
  `walk_task_tree` (parent NFR3).
- No third copy of the walk-group-re-sort loop or of the natural-order comparator.
  `CWF::TaskPath` already holds both: `_task_walk` and `version_compare`. Whether
  the aggregators reuse them, or keep `natural_cmp` as D8 says, is a design
  decision, taken in c- under parent D8 and stated there.
- v2.0 keeps its own script (owner decision). A change is made in both scripts
  wherever both carry the code.

### Security (NFR4)
- Covered by FR1 (a report that cannot be suppressed), FR3 and FR4. The view's
  output reaches agent context through `workflow-manager status` and plan-review
  step 0d. The clamps make it terminal-safe; they do not make it inert to a model
  (parent NFR4, unchanged).

### Reliability (NFR5)
- Covered by FR1 and FR2. Whatever the view prints, it either completes over
  everything it could read, or stops at a broken tree or an unreadable root.

## Constraints
- **Parent prohibitions** (restated in full):
  - `walk_task_tree` never follows symlinks, stays read-only, and gains no option or
    contract change for this task. A contract change would be a parent-level
    decision.
  - No third output policy is added. Report text uses `CWF::TaskLayout`'s
    `clamp_name`, `clamp_task_path` and `clamp_status_value`, unchanged. A
    diagnostic that must name a path uses the existing diagnostic rendering.
  - A broken-tree failure is never turned into a warning or a report row.
- Core Perl only; POSIX; `use utf8;`.
- Every changed hash-tracked file gets its `sha256` refreshed in the same commit.
- No commits on the parent branch while 289.3 is open; it merges back ff-only.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No: one view, two versions.
- [ ] **Risk**: high-risk parts to isolate? No: the view is read-only.
- [ ] **Independence**: separable parts? Not usefully; the versions share the
      design and the tests.

No decomposition.

## Acceptance Criteria
Each AC is proven by a test that fails before the fix and passes after, unless it is
marked as a guard. The fixture names are the parent `e-`'s. Permission cases skip
under root.
- [ ] **AC1 (FR1)**: `unreadable` (`000`) and, separately, `unsearchable` (`r--`)
      as a subtask in a three-task tree. Run both versions, text and JSON:
      - every other task is listed;
      - the directory is reported;
      - the exit is the fixed code, asserted by value;
      - stderr carries no Perl warning;
      - the JSON `tasks[]` holds only the readable tasks.

      The same holds when the unreadable directory is outside the display:
      - below the displayed depth (`--depth=0`);
      - beyond `--limit=1`;
      - outside a task filter naming a different task.

      An unreadable directory whose name carries an ESC byte is still reported,
      with the name withheld, and no 0x1B and no `\u00xx` escape appears in text
      or JSON.
- [ ] **AC2 (FR1)**: an unreadable (`000`) and an unsearchable (`r--`) task root,
      both versions: exit 1, a message naming the root, empty stdout.
- [ ] **AC3 (FR2, guard)**: `self-loop` and `dup-siblings`, both versions, text and
      JSON, at `--depth=0` and `--depth=-1`: exit 65, the banner, empty stdout. The
      self-loop run ends promptly.
- [ ] **AC4 (FR3)**: a v2.0 task whose `b-requirements.md` is a symlink to a file
      carrying a marker and an mtime that would reorder the tasks if followed. Run
      with `--workflow`, `--sort=date` and `--sort=modified`:
      - the marker reaches no output;
      - the file is not counted as present;
      - the order matches the order without the link.

      The v2.1 `link-file` case is a guard, run the same way.
- [ ] **AC5 (FR4)**: `esc-name` (ESC in a valid task's slug) and `esc-status`, both
      versions, text and JSON, with `--workflow`: no 0x1B byte in stdout or stderr,
      and no `\u00xx` control escape in the JSON.
- [ ] **AC6 (FR5, guard)**: on the `valid` fixture with tasks `1`, `2` and `10` and
      a subtask, outputs match the 289.1 tip's byte for byte, for the option matrix
      in FR5. This repository's own tree is covered by the parent's AC10 (scratch
      clone, `.cwf/` swapped).
- [ ] **AC7 (NFR3)**: no task-directory recursion remains in either aggregator.
      Shown by the diff in `f-`; the parent's AC12 row (289.4) enforces it from then
      on.

## Plan Review — requirements

Plan revision reviewed: `3fbb780289c4c8da13f9e162897376b67dffa1d1`
Run key: `3fbb780289c4-1790839632`

### Security Review

**State**: findings

Summary: a crafted name on an unreadable directory could suppress its report row; which output rule (clamp-or-withhold vs control-byte replacement) applies to that row is unstated; task path is missing from the clamp list; the symlink-read ban has an unstated check-then-open race

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/plan-reviews/requirements/3fbb780289c4-1790839632/security.md`

### Best-Practice Review

**State**: no findings

Summary: requirements match the Perl testing and error-handling practices and the untrusted-output guidance; golang and postgres sources do not apply

### Improvements Review

**State**: findings

Summary: requirements are minimal and grounded in the parent; only redundancy is the parent prohibitions and design restated in two or three places in this file, which can drift — fold into one Constraints list plus a pointer

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/plan-reviews/requirements/3fbb780289c4-1790839632/improvements.md`

### Robustness Review

**State**: findings

Summary: partial-result exit code may collide with existing 1/2 error exits; JSON "not a task" constraint, unreadable-root behaviour, ESC in an unreadable dir's name, and symlink-followed timestamps are all untested; whole-tree unreadable degrades every filtered status call

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/plan-reviews/requirements/3fbb780289c4-1790839632/robustness.md`

### Misalignment Review

**State**: findings

Summary: status view would keep its own copies of the natural-order comparator and walk/re-sort loop that TaskPath already provides (version_compare, _task_walk); the reused unreadable wording comes from validate and says "NOT validated"

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.3-bugfix-status-view-onto-the-walker/plan-reviews/requirements/3fbb780289c4-1790839632/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
AC1–AC7 all pass (g-). "v2.0 keeps its own script" held; the new logic is shared through
`CWF::StatusAggregator::Core` rather than copied.

## Lessons Learned
An owner constraint on *files* ("keeps its own script") is not a constraint on *code*;
reading it as one let a second copy of the new block through until the f- review.
