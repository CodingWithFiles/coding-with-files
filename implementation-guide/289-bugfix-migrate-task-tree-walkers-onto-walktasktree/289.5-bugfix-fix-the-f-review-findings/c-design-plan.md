# fix the f- review findings - Design
**Task**: 289.5 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.5
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.5-fix-the-f-review-findings
- **Template Version**: 2.1
- **Review Anchor**: f83751ade809eed914ce4c5fe88e1675dafb4ded
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define architecture and design decisions for fix the f- review findings.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Architecture Choice
- **Decision**: eight local fixes, each at the site that owns the defect, reusing the
  helpers already there. No new module, no new abstraction, and no new traversal (NFR1).
- **Rationale**: every finding is a local contract slip. A wrapper for the repeated
  unreadable idiom is BACKLOG `3ed5a306`'s job, and starting it here would widen this
  subtask past the owner's list.
- **Trade-offs**:
  - Two sites now use the idiom with a start-anchored match (`index(...) == 0`):
    delete's two handlers and `record-phase-sets`' new trap (D5). About ten others keep
    the substring match (`>= 0`).
  - The reason for anchoring (a filesystem name can carry the prefix text) holds at
    every site. So the anchored rule is recorded in BACKLOG `3ed5a306`, as the rule its
    single classifier and guard row adopt, together with the new site.
  - Anchoring every site here would widen this subtask past the owner's list.

### Requirements amendments (from the design review)
- **FR3**: an unsearchable task directory now makes the run fail. Before, the failure
  was to be "reported for that task, and the other tasks still processed".
  - Only two cases reach `WorkflowFiles::list`'s failure: a mode change between the walk
    and the listing, and an empty unsearchable directory, whose listing is truly empty.
    The walker's `read_task_level` catches every other unsearchable task directory and
    reports it per task already.
  - The only caller is the deprecated `status-aggregator-v2.0` (`CWF::VersionRouter`).
  - Per-task recovery there would need a per-task eval, a new key on the shared scope,
    and a second report list kept in step. That is more code than the race warrants.
  - Item 4's defect, a task that looks empty, is still fixed: the listing fails closed,
    and nothing exits 0 with an empty answer.
- **FR5**: "distinct from partial" is met with exit 1, the status view's own code for
  "cannot read the task root", rather than with a new code.
- **AC1(c)**: see D1.

### Per-requirement decisions

**D1 (FR1): delete's two handlers.** Each becomes the same three lines, in this order:
`rethrow_if_broken`, then pass on any error that does not *start* with the prefix
(`index(...) == 0`), then act. The resolve handler's message is
`unreadable_detail($err) . " — refusing to delete"`, which removes the `\S+` strip. Check 5
still swallows the unreadable case, because Call 1 names it.
- **Finding against b- AC1(c).** Neither handler runs under the broken-tree trap. Only
  Call 2 sets it, around `_verify_target`. So a broken tree never reaches these handlers:
  the walker prints its banner and exits 65 first. The `rethrow_if_broken` call is
  defence against a future caller setting the trap.
- AC1(c) is therefore tested the only way it is reachable: `CWFTestShim::BrokenTreeAt` on
  the resolver gives exit 65, a *regression* case. "With the trap set" cannot be driven
  through `delete` and is not claimed.
- **AC1(d)** needs an error that carries the prefix text but does not start with it.
  `CWFTestShim::BrokenTreeAt` gains one optional variable, `CWF_TEST_DIE_MSG`. When it is
  set, the replaced function dies with that text instead of throwing a broken tree. No
  sibling shim is added.

**D2 (FR2): PhaseSetHistory labels.** Both `clamp_task_path(...) // '(unprintable task
path)'` sites (`violations`, for the repo-wide row and for the per-task rows) call
`CWF::TaskLayout::report_label`. The repo-wide row keeps its existing
`implementation-guide/<label>/` shape. The per-task fix text offers
`` `cwf-manage approve-phase-set <task>` `` only when the path passed the clamp. A
withheld path gets the same advice, but tells the reader to name the task by the numbers
in its label, so no placeholder lands inside a command to paste. The `report_label`
comment says "the label a task-tree violation carries", with no count of callers.

**D3 (FR3, as amended): `WorkflowFiles::list`.** On a failed `lstat`:
- ENOENT moves on to the next name, as today.
- Any other errno croaks with
  `"$CWF::TaskPath::UNREADABLE_PREFIX: cannot search " . CWF::TaskPath::diag_path($dir) . ": $!"`.
  That is the walker's own wording, clamp and channel, so no new error kind.
- WorkflowFiles gains `use CWF::TaskPath ();`. TaskPath already loads WorkflowFiles, so
  this makes a load cycle. Each module only uses the other at run time, after both have
  loaded, so the cycle is accepted and is noted at the `use` line.
- `status-aggregator-v2.0` is unchanged. A croak ends its run non-zero, with the
  diagnostic on stderr, never a 0% row.
- The contract comment on `list` states the new failure mode.
- Test, at the unit level: `list` on a task directory that holds a phase file and is
  `chmod 0400` croaks with the prefix at the start, where today it returns `[]`.

**D3a (b- AC3, as amended):** the AC is met at the unit level above. The status view
already reports a non-empty unsearchable task directory as unreadable (walker → skipped
→ exit 3), and that case stays as a *regression*.

**D4 (FR4): `enumerate_tasks` doc.** The `Returns:` line says: top level in name order
(as enumeration always has, parent FR8), each task followed by its descendants
depth-first, each level below the top in number order. No code change.

**D5 (FR5, as amended): `record-phase-sets` exit codes.**
- "Cannot read the task root" exits `EX_USAGE` (1), as an absent root already does
  there. This mirrors the status view, where 1 means "usage error, or the task root is
  absent or unreadable". 3 stays "partial".
- No new constant is added. The pairing comment in
  `.cwf/lib/CWF/StatusAggregator/Core.pm` stays true as written. The stderr line tells a
  usage error from an unreadable root.
- Two sites map to 1:
  - **The resolve trap** (line 84) changes from `EX_UNREADABLE` to `EX_USAGE`.
  - **A new trap around `enumerate_tasks`** (line 107). It is the common case, not a
    race. The design review measured a mode-0000 root exiting 13 (the errno) with a raw
    croak: `resolve_task_root` succeeds on the root itself, because it needs search
    permission only on the root's parent.
- The new trap has D1's three lines, in D1's order. On an unreadable croak it prints
  `record-phase-sets: cannot read the task root (<unreadable_detail>)` and exits 1.
- The POD `EXIT STATUS` section and the constants' comment state both meanings.
- Tests: a mode-0000 root and a mode-0300 root exit 1, alongside today's
  unreadable-ancestor case, whose expected code moves from 3 to 1. An unreadable
  subtask still exits 3 (*regression*).

**D6 (FR6): hook trap check.**
- The shared `_strip_pod_and_comments` stays as it is, so `_check_file`'s source rules
  see exactly what they see today. This answers the review: a heredoc holding a bare
  `__END__` or `=word` line, read with the stricter rules, would hide live code from
  those rules and loosen them.
- The trap check alone gets the stricter view. `_hook_code($src)`:
  - runs `_strip_pod_and_comments` first;
  - then removes any POD block left unterminated at end of file;
  - then truncates at the first line that is exactly `__END__` or `__DATA__`.

  Removing POD before truncating means an `__END__` inside a POD example cannot truncate
  early. The order only matters for the trap check, where hiding more text can only make
  the check fail. That is the closed direction.
- `_check_hook_trap` matches the trap line against `_hook_code`'s output. It keeps the raw
  text for the shebang test.
- **A file `_slurp` cannot read** is a `hook_unreadable` violation, whatever its language.
- **Hook roots.** Each `@HOOK_ROOTS` entry is `stat`-ed in place of the bare `-d`. On a
  failed `stat`:
  - ENOENT skips the root;
  - any other errno is `hook_unreadable`, for example an unsearchable parent.

  A root, or a directory found inside it, that is not both readable and searchable is
  `hook_unreadable` too.
- **Warnings.** File::Find's own "Can't opendir" warning is filtered by a
  `local $SIG{__WARN__}` around the `@HOOK_ROOTS` `find` call alone. The filter drops
  only that message and passes every other warning on.
- **Paths in violations** are repo-relative (`abs2rel`, as today) and go through
  `_violation` as every other row does.

**D7 (FR7):** `$TASK_NUM_RE = qr/…/aa`. The test reads the flags with
`re::regexp_pattern` (core).

**D8 (FR8): Consistency.** The fix text drops the separate `$dir_name` (basename,
`(withheld)` on failure). It identifies the directory only through the label it already
carries: "… in <label> to match its directory (task <num>)". So one rendering appears.

## System Design
### Component Overview
- **`.cwf/scripts/command-helpers/task-workflow.d/delete`**: D1.
- **`CWF::PhaseSetHistory`**: D2.
- **`CWF::TaskLayout`**: comment only (D2).
- **`CWF::WorkflowFiles`**: D3.
- **`CWF::TaskPath`**: D4 (doc); D7.
- **`.cwf/scripts/migrations/record-phase-sets`**: D5.
- **`CWF::Validate::PerlConventions`**: D6.
- **`CWF::Validate::Consistency`**: D8.
- **`t/lib/CWFTestShim/BrokenTreeAt.pm`**: one optional variable (D1).
- **Tests**: one fail-first case per AC, in the existing test file for each site.
- **BACKLOG `3ed5a306`**: gains the anchored-match rule and the new site (Trade-offs).

### Data Flow
Unchanged. The only new paths are failure exits: `list` croaks to its caller, and
`record-phase-sets` traps `enumerate_tasks` and exits 1.

## Interface Design
### API Endpoints
- `WorkflowFiles::list($dir)`: new failure mode, a prefixed croak on a non-ENOENT
  `lstat` failure. Its contract comment says so.
- `record-phase-sets` exit 1 now also means "the task root could not be read".
- PerlConventions violation kinds: gains `hook_unreadable`.

### Data Models
No change.

## Constraints
- Status view output (parent AC10) is unchanged for every readable tree.
- sha256 entries for each edited `.cwf/` file are refreshed in the same commit.
- NFR1: no fix adds a traversal. D6 checks each directory the existing walk visits, and
  `stat`s each root once.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? Eight, each local
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? Yes, but small enough together

## Validation
- [x] Design review completed (plan review below)
- [ ] Architecture approved by team (single maintainer; owner sees it at g-)
- [x] Integration points verified (callers of `list`, `report_label`, the stripper, and
      the tests pinned to changed text: `record-phase-sets.t` root case expects 3, and
      becomes 1)

## Plan Review — design

Plan revision reviewed: `7bf1e385669bc05d359659270bdb5612f4fa323d`
Run key: `7bf1e385669b-1790927760`

Mechanical check: two abbreviated paths (`StatusAggregator/Core.pm`,
`task-workflow.d/delete`) were written out in full.

### Security Review

**State**: findings

Summary: the status-view fix adds an unreadable task only to the raw skipped list, but output and exit code are built from the clamped list and an earlier partial flag, so the task can vanish with exit 0; sharing the new __END__/unterminated-POD stripping with the source rules hides real code after a heredoc-embedded __END__ line, loosening the validator

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/plan-reviews/design/7bf1e385669b-1790927760/security.md`

### Best-Practice Review

**State**: no findings

Summary: design follows the Perl docs on /aa regex flags, throw-on-failure lstat handling and documented exit codes; string-prefix error matching is the existing pattern, deferred to backlog

### Improvements Review

**State**: findings

Summary: the status-aggregator fix for an unsearchable task directory adds a per-task eval and a new key on the shared scope, for a deprecated helper and a case the walker already catches unless the directory is empty or changes mid-run; the new exit code 4 for an unreadable task root departs from the status view's own exit-1 pattern

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/plan-reviews/design/7bf1e385669b-1790927760/improvements.md`

### Robustness Review

**State**: findings

Summary: a status-view task dropped as unreadable exits 3 but is never named because the report list is precomputed; an unreadable task root itself already crashes record-phase-sets with errno 13 rather than being a hypothetical race; a hook root behind an unreadable parent still reads as no hooks; the stripper's new rules can hide live code from the other source rules

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/plan-reviews/design/7bf1e385669b-1790927760/robustness.md`

### Misalignment Review

**State**: findings

Summary: start-anchored unreadable-prefix match is added at three sites while ~10 others keep the substring match, and the new status-aggregator handler adds a copy of the idiom the BACKLOG item is meant to remove without amending that item; WorkflowFiles' new prefixed croak creates an unstated reverse dependency on TaskPath and does not name diag_path for the directory

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.5-bugfix-fix-the-f-review-findings/plan-reviews/design/7bf1e385669b-1790927760/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
D1–D8 implemented as written, plus the f- review additions to D6 (lstat on the root, whole-message warning match, `diag_path` on every hook row).

## Lessons Learned
See j-retrospective.md § Key Learnings.
