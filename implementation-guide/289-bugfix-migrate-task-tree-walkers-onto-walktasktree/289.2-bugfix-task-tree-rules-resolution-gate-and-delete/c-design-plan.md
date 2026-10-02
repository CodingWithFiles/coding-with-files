# task tree rules, resolution, gate and delete - Design
**Task**: 289.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.2-task-tree-rules-resolution-gate-and-delete
- **Template Version**: 2.1
- **Review Anchor**: 9a24fb2bfe3a54d0fa52ffd19f8c7ef5207c64c6
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define architecture and design decisions for task tree rules, resolution, gate and delete.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Scope of this document
The architecture is the parent's `c-` D1–D7, and it is **not** re-decided here. In
short:
- **D1**: one number pattern and a strict `parse_dirname`;
- **D2**: `check_task_level` on every task level;
- **D3**: `broken_tree` exits 65 unless a caller sets the trap;
- **D4**: public `read_task_level` and a walker `links` field;
- **D5**: `find_base_dir` resolves the root;
- **D6**: the gate, `delete` and allocation paths;
- **D7**: records built from walker nodes, and duplicate-only code deleted.

This document decides what the parent left to 289.2, labelled **S1–S9**, and settles
the open questions from `a-`. Where a decision refines a parent one, it says which and
why. None changes one.

## Parent-plan conflict (owner decision)
**Who fixes task inference's symlinked-phase-file read?** Parent `d-` gives
`_infer_workflow_step`'s phase-file walker to 289.4 ("reads no symlinked file"). Its
AC ownership table puts AC1's inference case in 289.2's column. The site is live today:
`TaskContextInference.pm:543-552` `readdir`s the task directory and `open`s every
`[a-j]-*.md` without an `lstat`, so a symlinked `a-task-plan.md` is read.
- **Proposed default**: 289.2 takes this one fix, which gives AC1's inference case its
  fail-first here, as the table says. Each phase file is opened with
  `sysopen(O_RDONLY|O_NOFOLLOW|O_NONBLOCK)` and kept only if `-f $fh`. The mtime is
  taken from the handle. This is the `ActiveHours.pm:139` precedent: `-f $path`
  follows links, and an `lstat`-then-`open` leaves a window. A FIFO is refused too, so
  it cannot block the write guard. 289.4 keeps that function's `-d` gates (`:500,526,540`) and its output
  clamps.
- The parent's `d-` 289.4 bullet is corrected by the owner, or at the parent's `f-`.
  This subtask does not edit a Finished parent file.

## Key Decisions

### S1 — The broken-tree object and its helpers (refines D3)
- `CWF::TaskPath::BrokenTree` holds `breaches`, a list of `{ rule, entry, level }`.
  - `rule` is one of `bad-name`, `misnumbered`, `duplicate`, `task-shaped-link`.
  - `entry` is the offending basename.
  - `level` is the directory holding it.
  - It overloads `""` to the banner (the parent's `TaskState::Refusal` model).
    `entry` and `level` are rendered through `diag_path` in the banner (FR6).
- `broken_tree(\@breaches)` builds the object. If `$TRAP_BROKEN_TREE` is true, it
  dies with it. Otherwise it prints the banner to STDERR and calls `exit 65`.
- `rethrow_if_broken($err)` is a new export. It re-dies when `$err` is a `BrokenTree`
  and returns otherwise. Every catch-all `eval` on a trapped path calls it first
  (S4), so the rule is one line per site.
- **Every `$UNREADABLE_PREFIX` trap calls `rethrow_if_broken` first.** Six traps
  test `index($err, $UNREADABLE_PREFIX) >= 0` to decide whether to downgrade an error
  to "unreadable":
  - `TaskPath.pm:309` (`_descend`);
  - `TaskPath.pm:366` (`resolve_num`);
  - `TaskPath.pm:512` (`enumerate_tasks`);
  - `Validate/Consistency.pm:121`;
  - `Validate/Workflow.pm:143`;
  - `cwf-manage:679`.

  The banner embeds filesystem names, and `diag_path` replaces only control bytes. A
  task-shaped entry named with the prefix text would therefore make a `BrokenTree`
  pass the substring test and be skipped: a fail-open. So the type test comes first,
  at every one of the six. A fixture whose entry name contains the prefix pins it.
- `our $TRAP_BROKEN_TREE;` is declared **without an initialiser**. The post-checkout
  part sets it before a runtime `require CWF::TaskStack`, which loads `TaskPath`. An
  `= 0` initialiser would reset the hook's setting when the module loads.

### S2 — The hook trap statement (settles `a-`'s open decision)
- Every file under `.cwf/scripts/hooks/`, and the git part
  `.cwf/templates/install/githooks/post-checkout.d/10-cwf-task-stack`, carries this line after its `use` lines and
  before its first executable statement:
  `{ no warnings 'once'; $CWF::TaskPath::TRAP_BROKEN_TREE = 1 }`
- **Why not `local`, as the parent's text has it:**
  - the `no warnings 'once'` scope needs a block, and `local` would unwind at the
    block's end;
  - at a script's file scope a plain assignment is equivalent, because the process
    ends with the script.
- **Why not `use CWF::TaskPath ()`:** it would add a module load to hot-path hooks
  that never walk (`pretooluse-bash-tool-check` runs on every Bash call), purely to
  silence a warning.
- The `PerlConventions` hooks row (AC11) matches this line exactly.
- `hook-stub` is a shell dispatcher, not Perl, so the row does not cover it.

### S3 — `validate`'s trap (refines D3)
- `cmd_validate` computes `@security` as today. It then runs the rest of its body
  inside one `eval`, under `local $CWF::TaskPath::TRAP_BROKEN_TREE = 1`.
- On a `BrokenTree` it:
  - prints `@security` through the printer it already uses for violations;
  - prints the banner;
  - exits 65.
- Any other error rethrows to its existing path.
- The catch-all `eval`s inside that body call `rethrow_if_broken` (S4). Otherwise one
  of them would turn a broken tree into an `internal-error` violation, and `validate`
  would carry on.

### S4 — Catch-all `eval`s on a trapped path (settles the parent's list)
A **catch-all** `eval` treats any error as its own failure. A **trapped path** is code
reachable while the trap is set: from a hook, from `validate`'s body, or from
`delete`'s re-verify. Each site below gets `rethrow_if_broken($@)` as its first
statement:

| Site | Reached from | Without it |
|---|---|---|
| `TaskContextInference.pm:46` | write guard | read as `confidence => 'error'`, crown deny, wrong token |
| `TaskContextInference.pm:356` (`_get_state_file_signal`, around `TaskStack::check`, which resolves the stack top) | write guard, on every crown write | a signal `error`, so the same wrong token |
| write guard `infer_contained` (`:119`) | write guard | swallowed; handled by S5 instead of a rethrow |
| `ReportPreserve.pm:115` | capture hooks, `review-report-preserve` | reported as `allocation-failed` |
| `PhaseSetHistory.pm:89` | `validate` | becomes an `internal-error` violation |
| `cwf-manage` history, baseline and history-lines evals (`:718`, `:737`, `:764`) | `validate` | become `internal-error` violations |

- Every hook's own top-level `eval` stays a catch-all **on purpose**: it is the hook's
  existing error path (fail-open log, or deny).
- `ReviewCapture.pm:486` stays a catch-all. It logs the object's text through
  `warn_nonwrite`, which is "logs the banner where it logs failures today".
- `d-` re-greps for any further site before editing. A new one joins this table.

### S5 — The write guard's broken-tree decision (refines D3)
- `infer_contained` returns the error alongside the context.
- A `BrokenTree` error sets the token `tree:broken`, owned by `PlanningGuard` beside
  its other deny tokens, and the decision `deny`. Everything after that is unchanged:
  - `observe` logs the token and permits;
  - `enforce` denies with the token;
  - `off` exits before inference, so it never walks.
- The deny reason is the token alone. The guard's log records only fixed keys, so the
  banner is not written there. The operator sees the banner from any CwF command.
- **No hook turns a broken tree's deny into an allow.** Only the write guard walks on
  a deny path. `pretooluse-bash-tool-check` loads no `TaskPath` walker: its plugins
  (`BashRules`, `AgentScope`) resolve no task. The hooks test (AC3) pins both.

### S6 — `delete`'s blocker scan and its test seam (refines D6)
- **`CWF::TaskPath::delete_blockers($dir)`** is new. It returns the list of blockers
  beneath `$dir` and does not die for an ordinary blocker. It walks `$dir` with
  `select => sub { 1 }`. A blocker is:
  - any `links` entry at any level;
  - any walked directory whose name is task-shaped;
  - any `on_unreadable` directory, or `$dir` itself unreadable or unsearchable.

  It sits in `TaskPath` because it is a walk. `delete` therefore calls no
  `read_task_level` of its own, which drops `delete` from D12's allowlist.
- **`delete`'s `_verify_target($full_path, $want)`**, a script sub. Its problems use
  `delete_blockers`' `{ kind, path }` shape, so no caller matches text. In order:
  1. `lstat` the target. `ENOENT` returns the distinct result `absent`. A symlink, a
     non-directory, or any other `lstat` failure is a problem (`kind => 'target'`).
  2. `delete_blockers`.
  3. **Last**, re-`lstat` and check dev/ino against the step-1 values, and against
     `$want` when given. Then run `check_realpath_contained`. A mismatch is a problem
     (`kind => 'swapped'`).

  It returns `($dev_ino, @problems)`, or `'absent'`. Identity is checked **after**
  the walk, so a swap during the walk is caught. The residual window is only the one
  parent D6 accepts, between this return and `remove_tree`.
- **Call 1** runs before step A, after Check 5 (leaf). `absent` or any problem is
  `die_err` (exit 1), which changes nothing. It replaces Check 3 (`delete:134-137`):
  `check_realpath_contained` runs once, inside it.
- **Call 2** runs at step E, inside an `eval` under
  `local $TRAP_BROKEN_TREE = 1`:
  - `absent` keeps today's skip;
  - a problem, a `BrokenTree`, **or any other error from the `eval`** goes to
    `die_partial` with the S7 message, which carries the error's first line. Nothing
    falls through to `remove_tree`.

  The `-d` gate at `delete:461` goes (AC7).
- **The seam is `delete_blockers`**, replaced from a test through a `PERL5OPT -M`
  shim, the idiom in `t/phase-set-consumers.t`. On its second call the shim swaps the
  target, replacing the whole directory with a clean one, and then calls through.
  Step 3's identity check is what catches that swap. A script sub cannot be replaced
  this way, because the script defines it after the shim loads. The parent's "one
  named function a test can wrap" therefore holds at the module function.
- Check 5 (`find_children`) stays as the fast, specific "has surviving subtasks: N"
  refusal. `delete_blockers` is the complete one.

### S7 — `delete`'s messages
- A refusal names the target and each blocker, as a path rendered with `diag_path`.
- **The step-E partial message** says:
  - the branches (and `HEAD`'s detach) were done;
  - the directory and the stack entry were kept;
  - the rendered directory;
  - "inspect what appeared in it, then remove it and pop the stack by hand".

  It does not advise a rerun (`b-` FR1).
- `die_partial`'s other messages keep their rerun advice. Their causes are transient
  (git, a lock).

### S8 — Resolution below an unreadable directory (settles `b-` FR5)
- `enumerate_tasks($base?, on_unreadable => CODE?)` is exactly the parent's D7
  interface. Without the callback it warns and skips, as today. Its return is
  unchanged: no second export, and no context-dependent return.
- `resolve_any` passes `on_unreadable => sub { $skipped = 1 }` and returns the reason
  `cannot enumerate tasks: part of the task tree is unreadable` when `$skipped` is
  set and either:
  - nothing matches; or
  - every match was by **slug** alone. A same-slug task could be hidden in the
    skipped subtree, so a unique match there is not trustworthy. Number,
    branch-segment and dirname matches carry the number, so they cannot collide
    this way.

  The reason is input-free. `reason_class` maps it to the class it already uses for
  "cannot enumerate".
- `resolve_num` already croaks with the prefix at the failing level. It is unchanged.

### S9 — Smaller settlements
- **`_safe` fold**: `cwf-apply-artefacts:167` and `:960` interpolate `$why` and
  `$err`, which are always defined on those paths. `:1069` already guards itself
  with `// ''`. `d-` checks the remaining calls one by one. Every difference is
  listed in `f-`; none is expected.
- **Gate records** come from `list_task_dirs(<parent full_path>)` through one private
  builder, `_task_record($full)`. It uses `parse_dirname`, `detect_format`,
  `get_depth` and `get_parent`, which gives today's `resolve_num` shape. It is the
  **one** builder of that shape. `resolve_num` returns `_task_record($current_dir)`
  after its level walk, and its inline hash and dirname regex (`:383-418`) go. The
  builder is also used by:
  - `find_children`;
  - `find_siblings`' top-level branch;
  - `find_descendants` (one walk from `resolve_num`'s `full_path`, parent D7);
  - the enumeration.
  - `find_children` of an unresolved number returns `()`. Today it scans the base
    directory instead.
- **Gate Status clamp**: `format_blocked` uses `CWF::TaskLayout::clamp_status_value`.
  `d-` confirms it passes every valid status byte-for-byte, as FR8 requires.
- **A symlinked phase file at the gate** is already refused. `_blocking_phases` takes
  `TaskLayout::compare()`, which classifies on `lstat`. AC4's gate case is therefore a
  **guard**, not fail-first. The symlinked-child case is fail-first: today
  `list_task_dirs`' `-d` follows the link.
- **Allocation**: `next_task_num` keeps both `-d` gates (`:1239`, `:1263`). They are
  the parent's named allocation precedent, and in D11's terms they fail closed.
  - Its listing becomes one `read_task_level` plus `check_task_level`.
  - "Directories seen, none a task" becomes "`dirs` is non-empty, and no entry of it
    parses".
- **`parse_branch`** uses `$TASK_NUM_RE` for the number, anchored `\A…\z` under
  `/aa`. The type stays `\w+`. D1 changes only the number rule here, and a type
  change would widen scope.
- **`resolve_num`'s own dirname regex** (`:397`) delegates to `parse_dirname` (D1).
  Its `^…$` newline comment goes with it.

## System Design
### Component Overview
- **`CWF::TaskPath`**:
  - `$TASK_NUM_RE`, the strict `parse_dirname` and `is_task_shaped` (D1);
  - `check_task_level` (D2);
  - `broken_tree`, `BrokenTree`, `rethrow_if_broken` and `$TRAP_BROKEN_TREE` (D3,
    S1);
  - public `read_task_level`, and `links` on nodes (D4);
  - `find_base_dir` (D5);
  - `delete_blockers` (S6);
  - `enumerate_tasks`' optional `on_unreadable` (D7, S8);
  - `_task_record` (S9);
  - public `diag_path`.
- **`.cwf/scripts/command-helpers/task-workflow.d/delete`**: `_verify_target` twice (S6), and messages through
  `diag_path` (S7).
- **`CWF::SubtaskGate`**: records built from the listing, and `clamp_status_value`.
- **Trapping callers**: every hook (S2), `cmd_validate` (S3), and `delete` step E
  (S6).
- **`CWF::PlanningGuard`** and the write guard: `tree:broken` (S5).
- **`CWF::Validate::PerlConventions`**: the hooks-trap row.
- **Docs**: `perl.md`, the numbering abstraction, and the glossary (NFR3).

### Data Flow
1. A command resolves the task root (`find_base_dir`), then lists or walks.
2. At each task level, `read_task_level` feeds `check_task_level`. A breach calls
   `broken_tree`, which either exits 65 or throws the object when a caller has set the
   trap.
3. A trapped caller catches the object in its own `eval`, after passing it up through
   `rethrow_if_broken`. It then acts on its posture:
   - `validate` prints security, then the banner, and exits 65;
   - the write guard denies with `tree:broken`;
   - a fail-open hook logs and exits 0;
   - `delete` step E reports a partial delete.

## Interface Design
```
$TASK_NUM_RE                               # qr/[1-9][0-9]*(?:\.[1-9][0-9]*)*/
is_task_shaped($name)            -> bool
check_task_level($parent_num, $level) -> () | broken_tree(...)
broken_tree(\@breaches)          -> exit 65 | die BrokenTree (trapped)
rethrow_if_broken($err)          -> dies again if BrokenTree, else returns
read_task_level($dir)            -> { files, dirs, links } | undef   # croaks prefixed
delete_blockers($dir)            -> list of { kind, path }           # kind: link|task|unreadable
_verify_target($dir, $want?)     -> ($dev_ino, @problems) | 'absent' # delete script; + kind target|swapped
enumerate_tasks($base?, on_unreadable => CODE?) -> list of records   # parent D7
diag_path($path)                 -> string
```

## Constraints
- Core Perl, POSIX, `use utf8;`; `sha256` refreshed in the same commit.
- The walker stays read-only and never follows a link.
- No parent decision changes. The one conflict above goes to the owner.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes.
- [x] **Risk**: high-risk parts to isolate? Yes.
- [ ] **Independence**: separable parts? No.

No further split. The risk is isolated by commit order in `d-`: `delete` first, then
the check wired in its own commit.

## Validation
- [ ] Design review completed
- [ ] Owner decision on the parent-plan conflict recorded
- [ ] Integration points verified in `d-` (the S4 re-grep, S9's `_safe` and clamp
      checks)

## Plan Review — design

Plan revision reviewed: `3df530945a040f4e464c9dafa5f36d0a487bedcc`
Run key: `3df530945a04-1790806413`

### Security Review

**State**: findings

Summary: broken-tree banner embeds filesystem names so a name containing the unreadable-prefix text makes the substring-matching traps swallow it (fail-open); symlink phase-file fix unspecified vs -f following links (use O_NOFOLLOW sysopen); delete re-verify treats non-ENOENT/non-dir as vanished and leaves non-BrokenTree eval errors unrouted

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/plan-reviews/design/3df530945a04-1790806413/security.md`

### Best-Practice Review

**State**: findings

Summary: the design's wording suggests enumerate_tasks gains a list-context return, inviting a wantarray branch the Perl best-practice guide advises against; otherwise consistent with it

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/plan-reviews/design/3df530945a04-1790806413/best-practice.md`

### Improvements Review

**State**: findings

Summary: the design adds a second enumeration export returning skipped subtrees although the parent already gave enumerate_tasks an optional unreadable-subtree callback that resolution can use to set a flag — one mechanism, one export fewer

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/plan-reviews/design/3df530945a04-1790806413/improvements.md`

### Robustness Review

**State**: findings

Summary: the task-stack signal's catch-all eval in inference flattens a broken tree into a generic error so the write guard denies with the wrong token; delete's final re-check compares directory identity before walking, so a swap during the walk goes undetected and the planned swap test cannot reach the guard; non-broken-tree errors and a vanished target at the final re-check have no defined handling; slug resolution with an unreadable subtree can silently pick one task when it should be ambiguous

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/plan-reviews/design/3df530945a04-1790806413/robustness.md`

### Misalignment Review

**State**: findings

Summary: adds a new enumerate_tasks_ex export duplicating the parent-decided optional on_unreadable callback, and a shared task-record builder that resolve_num still bypasses with its own inline copy of the same hash

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/plan-reviews/design/3df530945a04-1790806413/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Implemented as designed. One addition: `CWF::TaskPath::reroot`, because resolving the
root (D5) broke three textual-prefix users, one of them a security regression.

## Lessons Learned
Resolving a path is a change for every consumer that compares it textually; the design
should list those consumers.
