# validate recurses into subtask directories - Design
**Task**: 288 (bugfix)

## Task Reference
- **Tracker ID**: internal-288
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/288-validate-recurses-into-subtask-directories
- **Template Version**: 2.1
- **Review Anchor**: a3a2ace45bf97463111c41e23f08cf074c5e3319
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for validate recurses into subtask directories.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### D1 — One shared task-tree walker in `CWF::TaskPath`, with Workflow as its first caller
- **Decision**:
  - Add `walk_task_tree($start, select => $code, on_unreadable => $code)` to
    `CWF::TaskPath`, built on the existing one-level primitive `_list_dir`.
  - `CWF::Validate::Workflow` uses it for the subtask Status check and for reporting
    unreadable task directories (FR1–FR3, FR5).
  - No other walker is migrated here. Each migration is a subtask of the BACKLOG
    follow-up.
- **Rationale**:
  - This is the owner's decision after the walker-parity audit (`b-` Scope Decision 2).
    The audit found five live bugs, each a fix that reached one walker but not its
    siblings.
  - A walker private to `Workflow.pm` would be a fifth partial copy of the same rules.
  - `perl.md` § Directory enumeration still holds. The name rule stays the caller's
    (`select`); only traversal, containment and error policy are shared. The convention
    text is updated to name the new enumerator (Constraints).
- **Trade-offs**:
  - `TaskPath.pm` gains a public function with two required arguments. There are no
    defaults, so each call states its own question (FR5 g), and there is no option to
    follow symlinks (FR5 b).
  - Rejected: a private walker, which would be another copy.
  - Rejected: migrating every walker here, which the owner has sequenced into the
    follow-up.

### D2 — `walk_task_tree` contract (FR5)
- **Arguments**:
  - `select` and `on_unreadable` are both required. A missing one croaks and names the
    argument (FR5 g).
  - `select->($name, $full)` returns true to admit a directory. It takes the same
    arguments as `_list_dir`'s selector, but it is **not** passed to `_list_dir`:
    - The walker always lists with an admit-all selector, `sub { 1 }`, then classifies
      each entry with `lstat`.
    - It calls the caller's `select` only for entries that are real directories, and
      outside the trap.
    - Passing `select` straight through would filter phase files out before
      classification. Every subtask check would then pass silently.
  - `on_unreadable->($rel)` receives the unreadable directory's path relative to
    `$start`.
- **Start** (FR5 d). The start never produces a silent empty walk, and every start
  error carries the one prefix the existing traps already test for:
  - `lstat $start` first. If the result is `ENOENT`, return an empty list.
  - If `$start` is a symlink, croak with `$UNREADABLE_PREFIX: refusing symlinked start`.
  - Otherwise list it through `_list_dir`, which croaks with `$UNREADABLE_PREFIX` when
    it cannot read it.
  - If an entry's `lstat` fails with anything other than `ENOENT`, the start can be
    listed but not searched, and that croaks with `$UNREADABLE_PREFIX` too.
- **Below the start** (FR5 a–c). Each entry of a listed directory is `lstat`ed once:
  - A real directory that `select` admits is descended into. A rejected one is neither
    yielded nor descended.
  - A regular file that is not a symlink goes into the node's `files`.
  - Symlinks are never yielded, descended into or listed.
- **An admitted directory is unreadable** when `_list_dir` croaks on it, or when an
  entry `lstat` inside it fails with anything other than `ENOENT`. In either case the
  walker:
  - calls `on_unreadable->($rel)`;
  - does **not** yield the directory, so there is no half-filled record;
  - skips its subtree and continues with its siblings.
- **Error trap discipline** (robustness finding):
  - Inside the walker, only a croak whose message carries `$UNREADABLE_PREFIX` is
    treated as unreadable. Anything else is rethrown, the same rule as
    `Consistency.pm:114-121`.
  - `select` and `on_unreadable` are called **outside** that trap. A bug in a caller's
    callback propagates; it is never relabelled "cannot read".
  - A walker unit test has `select` die and asserts that the error propagates and
    `on_unreadable` is not called.
- **Vanished entries**:
  - An entry whose `lstat` returns `ENOENT` is skipped.
  - The returned list is a **snapshot**. A directory removed while the walk is running
    can appear with empty `files`, just as any node can go stale once the walk returns.
  - No re-check is made, because no caller can rely on the difference (design-review
    improvements finding, superseding the previous round's re-`lstat` branch).
- **Yield** (FR5 e, f):
  - A list, depth-first pre-order, sorted at each level (the `_list_dir` order).
  - Each node is `{ full_path, rel, num, files }`. `full_path` matches the key every
    `CWF::TaskPath` task hashref already uses. `rel` is relative to `$start`, and is the
    task-path when `$start` is the task root.
  - `num` comes from `my ($num) = parse_dirname($name)`, taken in list context and then
    stored.
    - `parse_dirname` returns an **empty list** for a name that does not parse.
    - Put inline into the hash, that empty list would shift every later pair.
    - A unit test asserts that an unparseable admitted directory yields `num => undef`
      with its other fields intact.
  - `$start` itself is not yielded.
- **Why a list rather than a callback**: every known caller (Workflow now; Consistency,
  `find_children` and the aggregators in the follow-up) consumes the whole walk. A list
  is the simpler interface, and the tree is small (NFR1).

### D3 — Workflow's use of the walker: one walk from the task root (FR1–FR3, FR6)
- **The top-level loop is unchanged.** It keeps `/^\d/`, `-d`, its own `-f` files,
  `_collect_off_set` and `$SCAN`. That includes `$SCAN{unchecked}` for a top-level
  directory it cannot open, which FR4 requires.
- **After the loop**, `validate()` makes **one** walk:
  `walk_task_tree($ig_dir, select => sub { $_[0] =~ /^\d/ }, on_unreadable => ...)`.
  This follows the design-review improvements finding. A walk per top-level directory
  would have needed a `-l` pre-skip, a trap per directory and a second label form.
- **Status-checking**: for each node whose `rel` contains a `/` (depth 2 or deeper, so
  a subtask), each name in `files` that `_is_workflow_file` accepts goes to
  `_check_file`.
  - Depth-1 nodes are skipped for Status: the top-level loop has already checked them,
    with its documented `-f` behaviour.
  - `files` excludes symlinks, so a symlinked phase file in a subtask is never read.
- **Name rule**: `select` applies the top-level rule at every depth, with no
  `parse_dirname` gate (FR2). A rejected name such as `plan-reviews` is never entered.
  A symlinked top-level task directory is not yielded, so its subtasks are not walked
  and it is not reported (FR6).
- **Unreadable directories**: `on_unreadable` pushes a D5 violation for `$rel` at
  **every depth**, top level included (FR3, Scope Decision 3).
  - An unreadable top-level directory is therefore both a `$SCAN{unchecked}` entry
    (unchanged) and a `WORKFLOW` violation (new).
  - An unparseable one no longer hides its subtree. That retires the BACKLOG entry
    "Unreadable unparseable top-level task directory hides its subtree from validate".
  - A parseable one may also get Consistency's line. That is the same accepted
    duplicate as for subtasks.
- **FR6: no early return may bypass the walk.**
  - `return () unless -d $ig_dir` (`Workflow.pm:83`) is **replaced** with the walker's
    own absent rule: `lstat $ig_dir`, returning early only on `$!{ENOENT}`.
    - `-d` follows links, and it is also false on `EACCES`, which is what `perl.md`
      § Directory enumeration forbids.
    - As a result, a dangling root link, or one whose target is behind an unsearchable
      directory, now reaches the `abs_path` branch and becomes a D5 violation instead
      of a silent green (design-review security, misalignment and robustness findings).
    - Absent still stays green (FR6).
  - `opendir … or return ()` (`Workflow.pm:85`) changes. On failure, the top-level loop
    is skipped (`$SCAN{listed}` stays 0, as today, per FR4), and control still reaches
    the walk, which then croaks and is trapped. A listable-but-unsearchable root already
    reaches the walk today: its loop finds no `-d` entries, and the walker's entry
    `lstat` then fails.
  - **Symlinked root.** If `$ig_dir` is a symlink, the walk starts from
    `Cwd::abs_path($ig_dir)`. That is Perl core, and it resolves the one root link the
    project configured. An `undef` result (a dangling or unreadable link) becomes a D5
    violation labelled `implementation-guide`.
    - This is the only place a link is resolved.
    - The walker is still given a real directory, and still refuses any symlink at or
      below it.
    - A comment at the call records why: the root is configuration, not tree content.
  - **The trap.** The single walk sits inside `eval`. A croak carrying
    `$UNREADABLE_PREFIX` becomes a D5 violation labelled `implementation-guide`. Any
    other error is rethrown, because it is a bug, not a filesystem state.

### D4 — Top-level reports are untouched (FR4)
- The walk runs after the top-level loop. It never touches `@OFF_SET`, `%SCAN`,
  `$UNRECORDED` or `$MALFORMED_HEADERS`.
- Subtasks are therefore invisible to `off_set_files()`, `off_set_scan()`,
  `unrecorded_count()` and `malformed_type_headers()`, and so to `CWF::PhaseBaseline`
  and `update-phase-baseline`. AC6 asserts this.
- AC4 asserts that an unreadable top-level directory is still in
  `off_set_scan()->{unchecked}`.

### D5 — Violation text for an unreadable directory
Consistency's wording, apart from the label:

| Field | Value |
|---|---|
| `file` | `"<label>/"` |
| `field` | `**Readable**` |
| `actual` | `unreadable` |
| `expected` | `readable` |
| `fix` | `"Cannot read task directory <label> — its subtree was NOT validated. Fix the directory's permissions or remove it, then re-run."` |

- **`<label>`**:
  - For a directory the walk reaches, it is `clamp_task_path($rel)`, the task-path.
  - For a start error, it is `implementation-guide`.
  - When the clamp fails, the label is built by D6's `_label` rule: the existing
    `(unprintable task path)` placeholder plus the task numbers that parse. This is the
    one idiom FR3 and FR7 share.
- `$@` is never interpolated, because it carries a filesystem-derived path
  (`Consistency.pm:128-130`).

### D6 — One Status-value clamp, and clamped violation labels (FR7)
- **`CWF::TaskLayout::clamp_status_value($v)`** (new, exported):
  - It returns `$v` if `$v` matches `\A[A-Za-z0-9][A-Za-z0-9 -]{0,31}\z`, and `undef`
    otherwise.
  - That is an allowlist: letters, digits, space and hyphen, a leading alphanumeric,
    and at most 32 characters.
  - It sits beside `clamp_name` and `clamp_task_path` under the same contract: the
    value or `undef`, never a repaired rendering, and the caller supplies the
    placeholder.
  - Every value in `cwf-project.json`'s `status-values` passes (`In Progress`,
    `Finished`, …). A bidi override, ESC, over-length text or punctuation-bearing text
    does not.
  - Rejected: the `[[:print:]]` withhold idiom from `cwf-manage:884`. It passes
    arbitrary printable text of any length (misalignment finding, overruled by the
    security and robustness findings; recorded in `b-` FR7).
- **Label for a Status violation**: `_label($rel_dir, $file)`, private to
  `Workflow.pm`:
  - It returns `clamp_task_path($rel_dir) . "/$file"` when the clamp passes.
  - Otherwise it returns `"(unprintable task path)"`, followed by ` [n1/n2/…]` when any
    segment's `parse_dirname` gives a number, then `"/$file"`. The numbers are
    collected in list context (`map { my ($n) = parse_dirname($_); defined $n ? $n : () }`),
    never put inline into a hash.
  - **Placeholders** (design-review misalignment finding):
    - `(unprintable task path)` is what the codebase pairs with `clamp_task_path`
      (`cwf-manage:943`, `:1018`, `:1124`; `PhaseSetHistory.pm:516`).
    - `(withheld)` is what the codebase pairs with value clamps. It is used for the
      Status value only.
    - The off-set report's own `(unprintable task directory)` (`Workflow.pm:158`) is
      **left unchanged**, because FR4 requires the off-set output to be identical.
      That is why the strings differ.
  - `$file` is always safe: `_is_workflow_file` restricts it to
    `^[a-j]-[A-Za-z0-9-]+\.md$` or the v1 names. Parsed numbers are digits and dots.
  - Two withheld violations in different tasks therefore still differ, and the
    operator can find them.
  - The same helper builds D5's unreadable-directory label. The file part is omitted
    there.
- **`_check_file($file_abs, $rel_dir, $file)`** takes the directory's path relative
  to `implementation-guide/`, never a finished label. It builds the label **itself**
  through `_label`, so no caller can skip the clamp (design-review security finding).
  - The top-level loop passes `$task_dir`, which is a raw name that has only passed the
    `/^\d/` filter.
  - The walk passes the node's `rel`.
  - `file` becomes the label. This is a deliberate change from today's absolute path to
    a path relative to `implementation-guide/`.
  - `actual` becomes `clamp_status_value($status) // '(withheld)'`. The missing-Status
    case keeps `(missing)`.
  - `fix` is built from the same clamped label and value only. Nothing raw is
    interpolated anywhere.
- Moving `SubtaskGate::_clamp_status` onto `clamp_status_value` is recorded in the
  follow-up BACKLOG entry (subtask 1), not done here.

### D7 — Deterministic recency ranking (FR8)
In `CWF::TaskContextInference::_get_recency_signal`, the change touches only the sort
and filter lines (`:411-413`):
- Keep each candidate's raw mtime alongside its score.
- Filter with `grep { $_->{score} > 0 }`, mirroring the progress signal at `:449`.
- Sort by `score` descending, then `mtime` descending, then task number ascending
  through `CWF::TaskPath::version_compare`, the existing numeric-aware comparator.
  This adds one import.
- If nothing is left after the filter, return the existing null shape.

- Keep the existing top-5 `splice` after the filter.
- **Progress signal** (owner decision, widening FR8): `_get_progress_signal`'s sort at
  `:448` gains the same `|| version_compare(...)` tie-break. It has no mtime, so ties
  go straight to task number.

Nothing else in task inference changes.

### Technology Stack
- Perl, core modules only:
  - `lstat`, with the `-l _` / `-d _` / `-f _` tests on its buffer;
  - `%!` for `ENOENT` (the `_list_dir` idiom);
  - `Carp::croak`, which `TaskPath` already imports;
  - `Cwd::abs_path` in `Workflow.pm`, for the root link only.
- No new CwF module.

## System Design
### Component Overview
- **`CWF::TaskPath::walk_task_tree`** (new, exported): the shared walker (D2).
- **`CWF::Validate::Workflow::validate`** (changed): the top-level loop is unchanged,
  followed by one walk from `implementation-guide/`. That walk Status-checks the phase
  files of subtasks and reports unreadable task directories at every depth (D3).
- **`CWF::TaskLayout::clamp_status_value`** (new, exported): the shared allowlist clamp
  for Status values (D6).
- **`CWF::TaskContextInference::_get_recency_signal`** (changed): zero-filter plus a
  deterministic tie-break (D7).
- **Consistency, the aggregators and `SubtaskGate`** (unchanged here): they move onto
  the walker in the follow-up's subtasks.
- **`cwf-manage validate`** (unchanged): the new violations arrive through the existing
  `@workflow` term.

### Data Flow
1. `cwf-manage validate` calls `Workflow::validate($git_root)`. It returns early only
   when `lstat` on `implementation-guide/` fails with `ENOENT`.
2. If the root can be opened, the top-level loop runs exactly as today: phase files,
   then `_collect_off_set`, then `$SCAN`. If it cannot, the loop is skipped.
3. `eval { walk_task_tree($walk_root, …) }` runs, where `$walk_root` is `$ig_dir`, or
   its resolved real path when it is a symlink:
   - it lists each level through `_list_dir` and `lstat`s every entry;
   - it returns the admitted real directories with their regular files;
   - it reports unreadable ones through `on_unreadable`.
4. For each returned node at depth 2 or more, its phase-shaped `files` go to
   `_check_file`. Each `on_unreadable` call pushes a D5 violation, and so does a
   trapped start error.
5. Violations return through `@workflow` into `@all_violations` and so into the exit
   code.

## Interface Design
### Module interface
- **New exports**:
  - `CWF::TaskPath::walk_task_tree($start, select => ..., on_unreadable => ...)`,
    per D2;
  - `CWF::TaskLayout::clamp_status_value($v)`, per D6.
- `CWF::Validate::Workflow`: no exported interface change. `off_set_*`,
  `unrecorded_count` and `malformed_type_headers` are unchanged (D4).

### Data Models
- Walker node: `{ full_path, rel, num, files }` (D2).
- The unreadable-directory violation uses Workflow's existing `_violation` shape, with
  the D5 values.

## Constraints
- `TaskPath.pm`, `Workflow.pm`, `PerlConventions.pm`, `TaskLayout.pm` and
  `TaskContextInference.pm` are hash-tracked. Update `script-hashes.json` per
  `hash-updates.md`.
- **BACKLOG**: this task retires three entries through `backlog-manager retire`:
  - "Unreadable unparseable top-level task directory hides its subtree from validate";
  - "WORKFLOW Status violation prints path and Status value unclamped";
  - "Task inference recency signal ties are hash-random".
- **Tests**:
  - Walker unit tests go in `t/taskpath.t`.
  - Validator tests go in `t/validate-workflow.t`.
  - AC12 goes where `cwf-manage validate` is already driven.
  - Permission tests use `CWFTest::Fixtures::mode_guard` and `permissions_enforced`.
- **Stale text to update** (design-review misalignment finding):
  - `docs/conventions/perl.md:56-67`: name `walk_task_tree` as the enumerator for
    "which task directories are below here". Say that Workflow's `/^\d/` rule is now
    passed as its `select`, not hand-rolled for subtasks. The top-level loop is still
    hand-rolled.
  - `TaskPath.pm:101-102`: "only enumerators" becomes three.
  - `TaskPath.pm:139-142`: `_list_dir` is the shared body of all three.
  - `TaskPath.pm:136`: the `$UNREADABLE_PREFIX` export comment should name its callers
    without a stale count.
  - `Workflow.pm:5-6`: the module summary.
  - `Workflow.pm:53-55`: "this pass walks top-level directories" becomes "the off-set
    and count pass walks top-level directories".
  - `PerlConventions.pm:320-322`, row 6 (`glob_enumeration`): the `expected` and `fix`
    strings name only `list_task_dirs` and `list_md_files`. They should also name
    `walk_task_tree` for recursive walks. The file is hash-tracked.
  - `docs/conventions/perl.md` is not hash-tracked (it lives in `docs/`, not `.cwf/`).
    Confirm this at implementation.
- The `cwf-manage` comment around `:655` ("only Consistency can die") stays true,
  because Workflow traps its own walker errors.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Narrowly, yes:
      - the walker and its first caller;
      - the Status clamp (D6, same module);
      - the recency tie (D7, one rule in another module).
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? No.

1 signal triggered, below the 2-signal threshold.

## Validation
- [ ] Design review completed
- [ ] Integration points verified: the `@workflow` path into the exit status, and the
      `$UNREADABLE_PREFIX` trap contract shared with Consistency and `enumerate_tasks`


## Plan Review — design

Plan revision reviewed: `17bf82a445888f4ebef0381b33d9d17422ac6d68`
Run key: `17bf82a44588-1790522104`

### Security Review

**State**: findings

Summary: the design leaves unstated whether the top-level loop's raw task directory name passes through the new clamped label helper before it becomes the Status violation's file and fix text, so control or bidi bytes in a top-level directory name can still reach validate output; route every caller through the clamp and test a top-level case

Report: `implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/plan-reviews/design/17bf82a44588-1790522104/security.md`

### Best-Practice Review

**State**: no findings

Summary: the design follows the Perl best-practice sources: the new Status-value clamp anchors with \A and \z so a trailing newline cannot pass, the recency sort keeps mtime on each candidate instead of recomputing it per comparison, and last round's fix for parse_dirname's empty-list return is applied

### Improvements Review

**State**: findings

Summary: the new Status clamp and deterministic recency sort are already minimal; only text is left — one BACKLOG retirement is listed twice in Constraints, and the decomposition check still names two concerns where requirements now record three

Report: `implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/plan-reviews/design/17bf82a44588-1790522104/improvements.md`

### Robustness Review

**State**: no findings

Summary: previous round's selector and dangling-root findings are applied; the Status-value allowlist clamp, withheld labels keeping task numbers, and the score-then-mtime-then-task-number recency sort hold against the current code, and unreadable, non-directory or dangling roots now report red instead of silently green

### Misalignment Review

**State**: findings

Summary: the new violation label shows an unprintable task path as "(withheld)", which the codebase pairs with clamp_name, instead of the established "(unprintable task path)" pairing for clamp_task_path, so validate prints two different placeholders for the same unprintable directory (the off-set report uses "(unprintable task directory)")

Report: `implementation-guide/288-bugfix-validate-recurses-into-subtask-directories/plan-reviews/design/17bf82a44588-1790522104/misalignment.md`
## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Implemented as designed. Review added a file-name clamp in `_label` and an
unknown-option croak in `walk_task_tree`.

## Lessons Learned
- Output allowlists must anchor with `\z`; the design did not state it.
