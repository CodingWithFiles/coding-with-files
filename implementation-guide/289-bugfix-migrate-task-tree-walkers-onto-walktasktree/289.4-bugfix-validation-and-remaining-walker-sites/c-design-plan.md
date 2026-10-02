# validation and remaining walker sites - Design
**Task**: 289.4 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.4-validation-and-remaining-walker-sites
- **Template Version**: 2.1
- **Review Anchor**: 01d32047df93d055943bcdc71d04d9feb42700db
- **Reviewers launched**: security,robustness,improvements,misalignment,best-practice

## Goal
Define architecture and design decisions for validation and remaining walker sites.

Workflow walks once and is the only unreadable reporter; Consistency walks once and
stays silent on unreadable; the remaining sites open first and branch on the errno;
one call-shaped row guards the primitives.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Inherited from the parent
Parent `c-` D10 (one unreadable reporter: Workflow; Consistency on the walker, skipping
unreadable subtrees), D11 (open first, branch on the errno) and D12 (a call-shaped
`PerlConventions` row) are binding, together with D1 (the strict name rule), D5 (one
root resolver) and the walker contract (D4). The decisions below apply them to this
subtask's sites. Where one refines a parent decision, it says so.

## Key Decisions
### S1 — One public root resolver for a supplied path
- **Decision**: `CWF::TaskPath` exports `resolve_task_root($path)`, the function
  `find_base_dir` and `_base` already use (`_resolve_root`), under a public name. It
  returns the real path, `undef` when the path is absent or not a directory, and
  croaks with `$UNREADABLE_PREFIX` on a dangling link or an unreadable ancestor.
- **Rationale**: both validators take `$git_root` as an argument (tests pass a temp
  directory), so `find_base_dir`, which resolves from the current repository, cannot
  serve them. Workflow's inline `Cwd::abs_path` copy (`:126-131`) is the second
  resolver D5 rules out; this replaces it rather than adding a third.
- **Refines D10**: D10 said "replaced by `find_base_dir`". The resolver is the same
  one; only its entry point takes the path.
- **A root that is there but is not a directory** (a file, or a link to one): the
  resolver answers `undef`, but `validate` must not read that as "nothing to check".
  Today it is red (the walk croaks ENOTDIR). Workflow tells the two apart with the
  `lstat` it already makes: `lstat` ENOENT → no task tree, no violation; `lstat`
  succeeds but the resolver answers `undef` → the root's one unreadable violation
  (S2). Consistency skips both.

### S2 — `Validate::Workflow`: one walk, two passes
- **Decision**:
  - the top-level `opendir` loop (`:92-110`) is deleted;
  - one `walk_task_tree($root, select => /^\d/, on_unreadable => …)` from the resolved
    root (S1) feeds everything;
  - **pass 1**, over depth-1 nodes in walk order: the Status checks of the node's
    workflow files, `%SCAN{dirs}`, and `_collect_off_set` (off-set, unrecorded,
    malformed headers);
  - **pass 2**, over deeper nodes: the Status checks, as `_walk_subtasks` does today;
  - an unreadable directory goes to `on_unreadable`, which collects its violation
    (`_unreadable(task_label($rel))`). A depth-1 one is also entered in
    `%SCAN{dirs}` (the `off_set_scan` contract is "every task directory listed") and
    `%SCAN{unchecked}`;
  - `%SCAN{listed}` is 1 once the walk returned.
- **The root**: the walk is inside the trap `_walk_subtasks` has today.
  `rethrow_if_broken` first; a non-prefixed error propagates; a prefixed croak (a
  `000` or `r--` root, which S1 resolves and the walk's start then refuses) gives the
  root's one violation, `%SCAN{listed}` stays 0, and nothing else is reported. The
  S1 non-directory case gives the same violation.
- **Order of output**: pass 1's violations, then the collected unreadable
  violations, then pass 2's. That is today's order: the loop's violations first, then
  `_walk_subtasks`' (its `on_unreadable` pushes during the walk, before its file
  checks).
- **Why two passes**: today's output lists every top-level violation before any
  subtask violation. One pass over the pre-order list would interleave them and break
  FR11.
- **Order**: the walker sorts each level by name, the same `sort` the loop used, so
  pass 1's order is unchanged.
- **The select stays `/^\d/`** (FR3). TC-V3's `9x-junk` and TC-V4's `8x-junk` keep
  being checked. **Refines D10**, which had both validators select the D1 rule: that
  would drop them, which b- FR3 makes an owner decision. Workflow is the wider of the
  two, so every directory Consistency skips is reported by Workflow (S3).
- **FR2 follows from the walker**: node `files` are regular files only, and links are
  never descended, at depth 1 as below it.
- `_collect_off_set` takes the node's real path and the resolved root as `base`, so
  `record_candidate` checks components below the real root.

### S3 — `Validate::Consistency`: on the walker, silent on unreadable
- **Decision**:
  - `_collect_nodes`' recursion is deleted. One `walk_task_tree($root, select =>
    parse_dirname, on_unreadable => sub {})` from the resolved root (S1) yields the
    nodes. The D1 select keeps today's admitted set (`list_task_dirs` used the same
    rule).
  - `_build_node` takes the walker node and reads its `*.md` entries from the node's
    `files`, so there is no second listing.
  - An unreadable directory, the root included, is **skipped**: the walk drops its
    subtree, and an unreadable root (a prefixed croak from S1 or the walk) yields no
    nodes. Workflow reports both (S2). The hand-copied wording (`:133-138`) and the
    root croak (`:158-162`) are deleted.
  - Anything else (a broken tree, a bug) propagates as today.
  - **The pairing is recorded where a caller will see it**: Consistency's header
    comment and POD say that an unreadable tree yields no violations from it, that
    `Validate::Workflow` is the one reporter, and that a caller must run both. e-
    pins it with an unreadable-root case in which Workflow alone turns `validate`
    red.
- **`cwf-manage`**: the trap around Consistency and its synthetic CONSISTENCY
  `**Readable**` violation (`cwf-manage:706-729`) are deleted. They existed only
  because Consistency died on an unreadable root, which it no longer does. Leaving them
  would be a second reporter for the case FR1 says is reported once.

### S4 — Consistency's violation text
- **Decision**: one label function, `CWF::TaskLayout::task_label($rel, $file)`, moved
  from `Validate::Workflow::_label` unchanged. Both validators call it. It clamps the
  task path and the file name, and withholds them with the parsed numbers as today.
  - `file`: `task_label($rel, $file)` for a `**Task**` violation; `task_label($rel)`
    and a trailing `/` for the branch and completeness violations. No absolute path.
  - the `**Task**` fix text names the file by the same `task_label($rel, $file)`, so
    no raw path survives in `fix` either.
  - `**Task**` value: `clamp_name // '(withheld)'`, in `actual` and `fix`.
  - branch values (recorded and current): `clamp_task_path // '(withheld)'`. A branch
    is slash-separated, so `clamp_name` would withhold every branch.
  - `$dir_name` in the fix text: the node's basename, `clamp_name // '(withheld)'`.
  - task numbers: from `parse_dirname`, digits and dots only; printed as they are.
- **Why `TaskLayout`**: it already owns the clamps. The second consumer of a label is
  the point at which leaving it private would mean a second copy.
- **FR11 is read with FR5**: on a tree carrying a Consistency violation, the
  violation's `file` and `fix` change from absolute paths to task paths. FR5 requires
  it, so FR11's byte identity holds everywhere except those lines; AC11's literals
  say so. This repository has no Consistency violation, so parent AC10 is unaffected.

### S5 — The `-d` pre-gates (D11, per site)
| Site | Decision |
|---|---|
| `PhaseSetHistory.pm:111` (`-d $base`) | `my $abs_base = resolve_task_root($base)` replaces both the `-d` and the second `abs_path` (`:114`). `$base` itself stays textual, as 289.2's re-rooting needs. `undef` → `no-task-base`; the prefixed croak → `tree-unreadable`, through the existing trap. |
| `PhaseSetHistory.pm:167` (`-d $git_root`) | `stat`, branching: a `stat` failing with ENOENT or ENOTDIR, or succeeding on a non-directory → `git-unavailable`; any other failure → `tree-unreadable`. |
| `TaskLayout.pm:451` (`compare`) | Removed. The `opendir` that follows branches: ENOENT or ENOTDIR → the existing "missing or is not a directory" carp; anything else → the existing "cannot read task directory" carp. The per-name `lstat` (`:477`) likewise: ENOENT → `absent`; any other failure (a listable but unsearchable directory) → the "cannot read" carp and `determined => 0`, not a list of absent files. |
| `TaskContextInference.pm:506` (`_get_dir_max_mtime`) | Removed. `opendir` and each entry's `lstat` branch on the errno (S6). |
| `TaskContextInference.pm:532` (`_calculate_task_progress`) | Removed. `state_achievable` answers `undef` for a directory it cannot read, and `compare` (above) says why. |
| `TaskContextInference.pm:546` (`_infer_workflow_step`) | `-d` removed, `defined` kept. The listing comes from `list_md_files` (S6). |
| `record-phase-sets:74` (`-d $base`) | The base comes from `resolve_task_root` (given `--base-dir`) or `find_base_dir`, inside one trap. Absent → the existing message and `EX_USAGE`; the prefixed croak → "cannot read the task root …" (diagnostic rendering) and `EX_UNREADABLE` (3). The textual `--base-dir` path stays what the write walk uses. |

No `-d` gate is kept, so `perl.md`'s `-d` paragraph (`:91-99`) needs no amendment.

### S6 — Task inference
- **`_infer_workflow_step`** lists through `list_md_files($task_dir)` filtered by
  `/^[a-j]-/`, the lister that already owns absent-versus-unreadable (`_list_dir`)
  and listable-but-unsearchable (`read_task_level`'s "cannot search"). Absent → empty
  → `'unknown'`, as today. A prefixed croak is trapped → `'unknown'` plus the warning
  below. Output is unchanged otherwise: `read_regular` already skipped links.
- **`_get_dir_max_mtime`** keeps its own `opendir`, because it counts every regular
  file, not only `.md`; narrowing it to `list_md_files` would change the recency
  signal. It opens first and branches: ENOENT → `undef`; any other failure → `undef`
  plus the warning. Each entry is classified by `lstat` and the mtime taken from that
  buffer, so a link is skipped and never followed (FR2). An entry `lstat` failing
  with anything but ENOENT is the listable-but-unsearchable case: `undef` plus the
  warning, not a silent partial answer.
- **The warning**: one per directory per run, through a `%_warned_unreadable` set
  shared by the two functions, worded "[CWF] TaskContextInference: cannot read task
  directory <diag_path>: <errno text>; it is left out of inference". The progress path
  reaches the same directory through `compare`, whose own once-only carp names its
  own consequence (layout comparison skipped). So at most two lines, one per module.
- An unreadable directory is not a normal state; inference stays advisory.
- **Output clamps** (FR6) at the two formatting functions, not in the context hash,
  which other callers consume: `task_slug`, `workflow_step` and each element of
  `task_slugs`/`workflow_steps` through `clamp_name // '(withheld)'`; the verbose
  breakdown likewise. Task numbers come from parsed names and are printed as they are.

### S7 — The BACKLOG title lookup
- **Decision**: `_scan_task_dirs` is deleted. `resolve_task_title_from_dir` calls
  `resolve_num($task_num, $base)` and checks the hit's type with
  `CWF::WorkflowFiles::is_supported_type`, the one membership test (Task 286).
  `_load_supported_types` loses this caller; d- states whether it has others.
  - The lookup gains the strict name rule, the broken-tree check (exit 65, parent FR3)
    and symlink exclusion from the shared resolver.
  - It loses its own `opendir` (a D12 residual shape).
- **Messages**:
  - an unreadable task root: resolve's prefixed croak is caught, and the lookup dies
    "cannot read the task tree" with the path diagnostic-rendered, writing nothing;
  - no match: today's message, unchanged;
  - "multiple directories match": **removed**. Under FR3, two top-level directories
    with one number are a broken tree, which stops before this point. So AC7's
    two-match case becomes a broken-tree guard;
  - the title check's refusal names the directory through `clamp_name //
    '(withheld)'` instead of quoting the derived title.
- **Character set**: unchanged. The open owner decision in b- stands.

### S8 — `cwf-checkpoint-commit`
- **Decision**: `phase_files` is `list_md_files($dir)` filtered by the letter, with
  the prefixed croak trapped. It returns `(\@files)`, or `(undef, $reason)` where
  `$reason` is the trapped croak's text (already diagnostic-rendered, with the errno).
  An absent directory gives an empty list, read as "found 0", as today.
  - pre-commit caller: `warn "$PROG: $reason\n"; exit 1`, before any `status_set` or
    `git add`;
  - `next_wf_file`: `warn "$PROG: $reason; no anchor recorded\n"; return`.
- `phase_files_problem` renders `$dir` through `diag_path`.
- **Visible change**: a symlinked or otherwise non-regular `X-*.md` no longer counts
  as the phase file. Today it counts, and `status_set` then writes through the link.
  After it reads as "found 0" (FR2); e- tests it.
- The `-d` tests on `plan-reviews/` and `changeset-reviews/` (`:121`) are out of scope.
  They gate an optional staging step on review directories, not task directories.

### S9 — The walker guard (D12)
- **Decision**: `@SOURCE_RULES` row 8, `task_tree_listing`:
  - **pattern**: a call to `list_task_dirs` or `read_task_level` (call-shaped, on
    comment- and POD-stripped source, as every row is);
  - **exempt**: `.cwf/lib/CWF/TaskPath.pm` only. There is no allowlist hash until a
    real exception exists. **Refines D12**, which named `SubtaskGate.pm` and
    `task-workflow.d/delete` for the allowlist: neither calls either primitive at
    this tip, and once S3 lands no caller remains outside `TaskPath.pm`;
  - **message**: steers to `walk_task_tree`, `enumerate_tasks`, `resolve_num` or
    `list_md_files`, with no matching call form inside it (row 1's trap);
  - **residuals**, recorded in the row's comment: `opendir`, `File::Find`, `IO::Dir`
    and `bsd_glob` recursion are not caught, nor is a call reached through a code
    reference.
- **Row 6's** `expected` and fix text drop `list_task_dirs` for the same list.
- **`perl.md`**: `:56` names the enumerators per S9's list; `:70-77` names
  `resolve_task_root` beside `find_base_dir` for a caller-supplied path; `:83-84`
  loses the Workflow-loop example (S2 deletes it); and a note records row 8 and its
  residuals.

## System Design
### Component Overview
- **`CWF::TaskPath`**: `resolve_task_root` exported (S1). No walker change.
- **`CWF::TaskLayout`**: `task_label` (S4); `compare`'s errno branch (S5).
- **`CWF::Validate::Workflow`**: the single unreadable reporter; one walk, two passes
  (S2).
- **`CWF::Validate::Consistency`**: on the walker; silent on unreadable; clamped
  violations (S3, S4).
- **`cwf-manage`**: the Consistency trap removed (S3).
- **`CWF::PhaseSetHistory`**, **`record-phase-sets`**: errno-aware root checks (S5).
- **`CWF::TaskContextInference`**: errno-aware reads, no link mtimes, clamped output
  (S6).
- **`CWF::Backlog`**: title lookup through `resolve_num` (S7).
- **`cwf-checkpoint-commit`**: `phase_files` reports unreadable (S8).
- **`CWF::Validate::PerlConventions`**: row 8; row 6's text (S9).

### Data Flow (`validate`)
1. `cwf-manage` passes the git root to Consistency, then Workflow.
2. Each resolves `implementation-guide` once (S1): absent → nothing to check; there
   but not a directory, or a prefixed croak from the resolver or from the walk's start
   (a `000`/`r--` root) → Consistency skips, Workflow reports the root once.
3. Each walks once. An unreadable directory goes to Consistency's no-op callback and
   to Workflow's `_unreadable(task_label(...))`. One violation results.
4. A broken tree croaks from either walk to `cwf-manage`'s outer trap: integrity
   section, banner, exit 65 (unchanged).

## Interface Design
```
CWF::TaskPath::resolve_task_root($path)      -> real dir | undef      # croaks $UNREADABLE_PREFIX
CWF::TaskLayout::task_label($rel, $file?)    -> clamped label (never undef)
phase_files($dir, $letter)                   -> (\@files) | (undef, $reason)   # cwf-checkpoint-commit
```
`walk_task_tree`, the clamps and `diag_path` are unchanged.

## Constraints
- Parent prohibitions (b- Constraints) unchanged: no walker contract change, no third
  output policy, a broken tree never becomes a violation.
- Core Perl, POSIX, `use utf8;`; `sha256` refreshed in-diff for each hashed file.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [x] **Complexity**: 3+ concerns? Yes, as in b-.
- [ ] **Risk**: isolate? No.
- [ ] **Independence**: Not usefully.

No decomposition.

## Validation
- [ ] Design review completed
- [ ] Every caller of `_label`, `_scan_task_dirs` and `phase_files` re-checked in d-
- [ ] Every test asserting the CONSISTENCY `**Readable**` violation, or the
      multiple-match message, found in d- and its change stated

## Plan Review — design

Plan revision reviewed: `5e138a1740b0f5b1aacf69dcaea193d5b24970fd`
Run key: `5e138a1740b0-1790866768`

### Security Review

**State**: findings

Summary: making Consistency silent on unreadable trees leaves it fail-open when called alone, safe only because Workflow always runs next, and the design records that pairing nowhere in code or tests; the Task-mismatch fix text still carries the raw absolute file path the clamped file field drops

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/plan-reviews/design/5e138a1740b0-1790866768/security.md`

### Best-Practice Review

**State**: no findings

Summary: design follows the Perl best-practice sources on throw-vs-sentinel, rethrowing unknown errors, export by request and checking each open's result

### Improvements Review

**State**: findings

Summary: checkpoint-commit's phase-file listing and inference's step lookup each hand-write a new absent-vs-unreadable branch that the existing one-directory md lister already provides; one task-base check resolves the same path twice

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/plan-reviews/design/5e138a1740b0-1790866768/improvements.md`

### Robustness Review

**State**: findings

Summary: a non-directory task root would turn validate green instead of red; an unreadable real-directory root is caught only by the walk trap the validator design leaves unstated; listable-but-unsearchable task dirs still read as empty in inference and layout comparison, untested; inference may warn up to three times per unreadable dir

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/plan-reviews/design/5e138a1740b0-1790866768/robustness.md`

### Misalignment Review

**State**: findings

Summary: inference and checkpoint-commit re-hand-roll the absent/unreadable/regular-file listing that list_md_files already owns; backlog type check keeps a second membership test beside WorkflowFiles::is_supported_type; parent allowlist dropped without a refines note; perl.md not pointed at the new public root resolver

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/plan-reviews/design/5e138a1740b0-1790866768/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Implemented as designed. The review added `unreadable_detail` and `list_files` to
TaskPath in place of per-site parsing and listing.

## Lessons Learned
A resolved root must not replace the configured one where symlink detection depends on
it; the design did not say which root `_collect_off_set` takes.
