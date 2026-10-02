# fix the f- review findings - Requirements
**Task**: 289.5 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.5-fix-the-f-review-findings
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define functional and non-functional specifications for fix the f- review findings
(parent review items 2–9; a-task-plan.md § Goal holds the list and the owner's ruling on
item 1).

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
Each FR is one parent review item (number in brackets).

- **FR1 [2]** — `task-workflow delete` reports an unreadable directory met while it
  resolves the task as one line: the detail, then "— refusing to delete". The line holds
  no Perl source location, whatever characters the checkout path contains (whitespace
  included). Both of delete's unreadable-directory handlers pass a broken-tree error on
  unchanged. They never classify one as "unreadable", even when the walker's
  broken-tree trap is set. They treat an error as unreadable only when the error
  *starts* with the unreadable prefix, which every such croak does. So an error that
  merely carries a filesystem name containing the prefix text is passed on, not
  relabelled.
- **FR2 [3]** — The phase-set history violations name a task path that fails the clamp
  the same way the other task-tree validators do: withheld, but carrying the task numbers
  that parse. So two different withheld paths give two different violations.
  - This holds because the tree is sound. An unreadable subtree's path is made of task
    directories only, and the tree invariant (parent 289 FR3) gives no two of them the
    same number at one level. So two different paths always carry different number
    sequences.
  - A tree where that fails is a broken tree, and it exits 65 before any violation is
    built.
- **FR3 [4]** — Listing a task directory's workflow files tells "this file does not
  exist" apart from "this file could not be checked":
  - Only ENOENT means absent. Any other `lstat` failure (EACCES, ELOOP, ENAMETOOLONG,
    EIO, …) means it could not be checked.
  - A task directory that cannot be searched is reported as unreadable, never as a task
    with no workflow files. It is reported for that task, and the caller's other tasks
    are still processed, as the walker already does for an unreadable subtree.
  - The callers are `status-aggregator-v2.0` (`calculate_progress`,
    `get_workflow_status`).
- **FR4 [5]** — `enumerate_tasks`'s documented order matches the order it returns.
  Today's behaviour stays: the top level in name order (the order enumeration has always
  given, parent 289 FR8), then each task's descendants depth-first in number order.
- **FR5 [6]** — When `record-phase-sets` cannot read the task root itself, its exit
  status is distinct from "partial: part of the tree was unreadable, the rest ran" (3).
  - A readable root whose task directories are all unreadable is still partial: the
    walk ran and reported each one.
  - The pattern to follow is the status view's existing split: "cannot read the task
    root" against `EX_UNREADABLE` (`StatusAggregator/Core.pm`). The pairing comment
    there stays true.
  - Both meanings are documented in the script's `EXIT STATUS` POD section and beside
    its exit-code constants.
- **FR6 [7]** — The hook trap-line check ignores a trap line that sits in any of these:
  - POD, whether closed by `=cut` or running to end of file;
  - a full-line comment;
  - anything after `__END__` or `__DATA__`.

  A copy inside a heredoc or string literal is outside what the check can see (it is a
  heuristic, not a Perl parser). That residue is accepted and out of scope.

  Any hook file that cannot be read, of any language, is a violation, because its
  language cannot be determined. A hook directory that cannot be searched is a
  violation too, never "no hooks". If the stripper the check reuses is shared, the same
  exclusions apply to the module's other source rules. That is intended: text there
  never runs.
- **FR7 [8]** — The task-number grammar declares ASCII-only matching itself (`/aa`),
  rather than relying on how its digits happen to be written. This is hardening, and
  the owner named the mechanism: no input matches differently today.
- **FR8 [9]** — A Consistency `**Task**` violation for a directory that fails the clamp
  identifies the directory one way only, in both its label and its fix text.

### User Stories
- **As an** operator **I want** an unreadable directory reported as unreadable **so that**
  I fix permissions rather than trust an empty or partial answer.
- **As a** maintainer **I want** every withheld path in a violation to be distinguishable
  **so that** I can find each one without the tool echoing unsafe names.

## Non-Functional Requirements
### Performance (NFR1)
- No fix adds a filesystem traversal or a per-file loop. Checked at design. No timing
  run is needed.

### Usability (NFR2)
- Each new or changed message names what could not be read and what to do, in the
  wording its neighbours already use (`unreadable_detail`, `report_label`,
  `skipped_subtree_text`).

### Maintainability (NFR3)
- Reuse the existing helpers (`unreadable_detail`, `rethrow_if_broken`, `report_label`,
  the module's own POD/comment stripper). No new per-site message parsing, so BACKLOG
  `3ed5a306` does not gain a site.
- Net production SLOC change is small (target ≤ +40), measured with the parent's counter.

### Security (NFR4)
- No change lets a filesystem-supplied name reach output unclamped.
- No check becomes looser (FR1 and FR6 state what each one tightens).

### Reliability (NFR5)
- Every fix fails closed: anything that could not be read is reported, never treated
  as absent, empty or passing.

## Constraints
- Fix forward on the 289.5 branch. The parent's decisions D1–D12 stand.
- The edited `.cwf/` files get their sha256 entries refreshed in the same commit.
- The status view's output stays as it is (parent AC10). This task does not touch it.
- Perl core modules only.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? Eight, each local and small
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? Yes; not worth separate subtasks

## Acceptance Criteria
Each AC is shown failing before its fix (except AC4, which is documentation, and the
sub-cases marked *regression*, which already hold and are kept as guards).

- [ ] **AC1 (FR1)**, one case per handler:
      - (a) **The resolve handler.** Under a checkout path containing a space, a
        directory that resolving the task must read is made unreadable. `delete` prints
        exactly one line holding the detail and "refusing to delete", with no
        ` at … line N` in it, and exits with its refusal code.
      - (b) **The Check 5 handler.** An unreadable directory under the target is not
        reported by Check 5. Call 1 names it, as today (*regression*).
      - (c) **Either handler, broken tree.** A broken-tree error reaching it with the
        trap set is passed on, and the command exits 65.
      - (d) **Either handler, prefix not at the start.** An error that carries the
        prefix text but does not start with it is passed on, not reported as unreadable.
- [ ] **AC2 (FR2)**: two unreadable subtrees whose paths both fail the clamp produce two
      phase-set history violations with different `file` values, each holding the
      numbers that parse.
- [ ] **AC3 (FR3)**: a task directory that is readable but not searchable is reported as
      unreadable by `status-aggregator-v2.0` (both call sites), never as a task with no
      files, and the other tasks are still shown. A task with a missing phase file is
      still listed without it (*regression*).
- [ ] **AC4 (FR4)**: `enumerate_tasks`'s doc states the order its tests already assert
      (checked by reading; existing order tests unchanged and passing).
- [ ] **AC5 (FR5)**: an unreadable task root and a partly unreadable tree give two
      different exit statuses, and the `EXIT STATUS` POD section names both.
- [ ] **AC6 (FR6)**: each of the following is a violation:
      - a Perl hook whose only trap line is inside POD (closed, or running to end of
        file) or after `__END__`;
      - a hook file that cannot be read;
      - a hook directory that cannot be searched.

      A Perl hook whose only trap line is in a full-line comment is a violation
      (*regression*). Every hook in this repo still passes.
- [ ] **AC7 (FR7)**: the compiled task-number pattern carries the `aa` modifier, and it
      rejects non-ASCII digits (e.g. U+0661) at `validate` and `parse_dirname`
      (*regression*).
- [ ] **AC8 (FR8)**: a `**Task**` mismatch in a directory whose path fails the clamp
      names that directory with one rendering in label and fix text.
- [ ] **AC9**: `prove -r t/` passes and `cwf-manage validate` is OK at the subtask tip.

## Plan Review — requirements

Plan revision reviewed: `d06670b1f491a31f624b2e25495bf44b5af921b4`
Run key: `d06670b1f491-1790927379`

### Security Review

**State**: findings

Summary: delete's unreadable-prefix match is unanchored so a crafted directory name can still relabel non-broken-tree errors, contrary to the stated security claim; the hook check still skips an unreadable hook directory despite the fail-closed requirement; and the trap-line requirement claims more than a POD/comment stripper can verify

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/plan-reviews/requirements/d06670b1f491-1790927379/security.md`

### Best-Practice Review

**State**: no findings

Summary: requirements match the Perl best-practice guidance: ASCII-only digit matching, unreadable input reported rather than treated as empty, unrecognised errors passed on, and no parsing of error text

### Improvements Review

**State**: findings

Summary: the task-number pattern already uses explicit ASCII ranges, so adding /aa changes no behaviour and its acceptance test cannot fail before the fix; also a timing measurement that cannot catch anything, and two security bullets that repeat functional requirements

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/plan-reviews/requirements/d06670b1f491-1790927379/improvements.md`

### Robustness Review

**State**: findings

Summary: several acceptance criteria are untestable or overclaim — withheld-path labels can still collide, the ASCII-digit fix has no red-before test, an unreadable hook cannot be classed as Perl, and the not-found vs could-not-check errno split and failure scope are undefined

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/plan-reviews/requirements/d06670b1f491-1790927379/robustness.md`

### Misalignment Review

**State**: findings

Summary: reused helpers fall short of the stated guarantees — report_label only separates withheld paths whose parsed task numbers differ, and the POD/comment stripper ignores __END__ and POD with no closing =cut; record-phase-sets' new exit code ignores the status view's existing root-unreadable/partial split

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/plan-reviews/requirements/d06670b1f491-1790927379/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR8 met; FR3 and FR5 amended at c- (fail closed in `list`; exit 1 for an unreadable root). NFR3 SLOC target missed (+56 vs ≤ +40), see g-.

## Lessons Learned
See j-retrospective.md § Key Learnings.
