# Staging leak, validate containment, num collisions - Design
**Task**: 295 (bugfix)

## Task Reference
- **Tracker ID**: internal-295
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/295-staging-leak-validate-containment-num-collisions
- **Template Version**: 2.1
- **Review Anchor**: 332791c7558358095f5c7f8b9207768e5b0e6f63
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Design the three fixes specified in `b-requirements-plan.md`: FR1 (the live index is
never changed by `security-review-changeset`), FR2–FR3 (validator containment in
`cwf-manage validate`), FR4–FR8 (task-identifier collisions refused at creation).

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### D1 — A private index for `security-review-changeset` (FR1)
- **Decision**: at the start of every run, before its first index-reading git call,
  copy the live index to a private file in the task scratch directory and export
  `GIT_INDEX_FILE` (absolute path) for the rest of the process. Every git child
  (`capture_git`, `capture_git_soft`, `git_check`) inherits it, so the existing
  `git add -N` and every diff run against the copy. The live index is only ever read,
  once, by the copy.
- **Why from the start, not only around `add -N`**: measured in a throwaway repo
  (scratch probe `optlock-probe.sh`): `git diff --quiet HEAD`, `git diff --name-only` and
  `git diff --numstat` each **rewrite** the live index when a tracked file is
  stat-dirty (the opportunistic stat refresh). `GIT_OPTIONAL_LOCKS=0` does **not** stop
  this for `diff`; it stops it only for `status`. So the pre-`add -N` calls
  (`list_changed_files`, the dirty probe) would break FR1's byte-for-byte promise unless
  they also use the copy (robustness finding 1).
- **Rationale**: removes the undo and its failure modes (lock contention, SIGKILL)
  instead of managing them. The diff and numstat code paths are unchanged, so the
  reported changeset is unchanged.
- **Details**:
  - The live index path comes from `capture_git('rev-parse', '--path-format=absolute',
    '--git-path', 'index')`, the form `CWF/GitHooks.pm:273` already uses. It honours
    linked worktrees and a caller's own `GIT_INDEX_FILE`.
  - The private index is `<scratch>/security-review-changeset-<wf-step>.index`. It is
    **unlinked first, unconditionally**, then the copy is made only if the live index
    exists (a repo with no index yet). So a leftover from an earlier run is never reused
    (robustness finding 3).
  - The copy is `File::Copy::copy` (core). Git replaces the index by rename, so the copy
    sees one whole version.
  - **A failed copy is fatal**: `warn` naming both paths and `$!`, then `exit 1`, the
    same convention as the `scratch_dir` failure (best-practice finding, robustness
    finding 2). `GIT_INDEX_FILE` is exported only after a successful copy or a confirmed
    absent live index. No git call that reads the index runs before that point.
  - `scratch_dir` resolution moves to before the first index-reading call. Its failure
    path (`warn` + `exit 1`) is unchanged; it simply happens earlier.
  - **No exit-time cleanup** (improvements finding 1). The private index stays in the 0700
    per-task scratch directory beside the per-step `.out` files, and the next run of that
    step replaces it. The END block, `$MAIN_PID`, `@UNTRACKED_TO_RESET`, the INT/TERM
    handlers and the guard comment in `git_check` all go. No `File::Temp`: there is
    nothing to clean up.
  - `CWF::Common`'s git env scrub deliberately keeps `GIT_INDEX_FILE`
    (`Common.pm:299-301`), so no change is needed there.
  - **Concurrency, stated not solved** (security finding 3): the scratch namespace is
    derived from the main tree, so two overlapping runs of the same task and step,
    for example from two linked worktrees, share the private-index name. The second
    run's unlink-and-copy would change the index the first is diffing. This joins the
    script's existing last-run-wins limitation (run marker and `.out` files,
    `security-review-changeset:491-492`): CwF runs one exec phase per checkout at a time.
    The limitation comment is extended to name the private index.
- **Trade-offs**: one `rev-parse` call and one file copy on every run. **This relaxes
  NFR1** ("no added git invocation on the normal path") to one added call per run. The
  alternative was to leave the pre-copy diffs on the live index, which breaks FR1. Put to
  the owner with the plans. Side benefit: the script no longer contends for the live
  `index.lock` with the user's own git at all.
- **Rejected**:
  - (a) Bounded retry plus a loud failure (the first requirements draft): more code, and
    still leaks on SIGKILL.
  - (b) `GIT_INDEX_FILE` + `read-tree HEAD`: loses paths staged in the live index but
    absent from HEAD.
  - (c) `GIT_OPTIONAL_LOCKS=0` for the pre-copy calls: measured not to stop `git diff`'s
    index refresh.

### D2 — One containment wrapper in `cwf-manage` (FR2–FR3, NFR4)
- **Decision**: a single sub `_run_validator($name, $code, %opt)` runs one validator.
  `$code` loads the module (`require`) and calls it. The sub returns the violations,
  or, on failure, one `internal-error` violation. Every validator call in `cmd_validate`
  and `_validate_tree` goes through it: the Security pair, Config, Consistency, Workflow,
  PerlConventions, Templates, TemplateRefs, SectionRefs, Agents and Hooks.
- **Catching** uses the `eval { ...; 1 }` form, with the error copied at once:
  - it catches a die whose value is false or empty (eval returns false whatever `$@`
    holds);
  - an empty `$@` (cleared by a destructor, or `die ''`) becomes `unknown`;
  - `_error_line` already stringifies a reference through its match and maps undef to
    `unknown`, then takes the first line and replaces control bytes (FR2). The wrapper
    adds nothing beyond the empty-string case.
- **The phase-set history check stays on its own containment** (misalignment finding
  1), and the reason is recorded in a comment there. It is not a validator returning a
  list. It returns a report object (`$h`) that the phase baseline and `_phase_set_lines`
  consume. Its failure must also reset `@phase_set_lines` and `@phase_set_stderr`, and its
  closure is reused by the report-line pass (`cwf-manage:970-975`). Folding it into
  `_run_validator` would need those three behaviours as options, which costs more than the
  closure it replaces.
- **Validator modules are not hash-gated before loading** (security finding 1),
  stated deliberately. Today all ten are loaded at compile time, before any check runs.
  `cwf-manage` itself, `CWF::Common` and `CWF::TaskPath` are loaded unverified too, so the
  trust boundary is the loaded Perl, unchanged by this task. The reader gate exists
  because the reader is an external executable among the checked artefacts, which a
  library module is not. Gating module loads would be a new control, for a separate task.
- **Broken tree** (FR3): the wrapper calls `CWF::TaskPath::rethrow_if_broken($err)`
  first, so a broken-tree error is never contained, wherever it is raised. The Security
  pair runs before the trap is set and does not walk the task tree. Its contained
  failures land in `@security`, which the exit-65 path already prints.
- **Load failures** (FR2): the ten `use CWF::Validate::*` lines (`cwf-manage:31-44`)
  become runtime `require`s inside each validator's `$code`, so one module that will not
  compile costs only its own validator.
  - Callers outside `validate` that need a module `require` it themselves:
    `fix-security` and `_manifest_records`, both of which use `Security`.
  - `_run_validator` records each validator's outcome in a `%validator_ok` hash.
- **Advisory notes** (improvements finding 2): one sibling sub, `_run_note($label,
  $code)`. It runs one note block under the same `eval` form, rethrows a broken tree,
  and on any other failure prints one `[CWF] validate: <label> note skipped: <error
  line>` to stderr, the phase-baseline precedent (`cwf-manage:954-959`). It never adds a
  violation. A note block runs only when its module's `%validator_ok` entry is true. The
  note blocks are `Workflow` off-set, unrecorded and malformed-header; `Config` obsolete
  keys; `Security` under-permissive; the `SectionRefs` counts.
- **Phase baseline input** (robustness finding 6): `PhaseBaseline::report` takes
  `Workflow::off_set_files()` and `off_set_scan()`. When `%validator_ok{Workflow}` is
  false, the baseline is not run and takes its existing "not applied (internal-error)"
  path, so it never computes coverage from a partially run Workflow.
- **Violation shape**: the phase-set row's field names (`cwf-manage:912-920`), with one
  deliberate difference (misalignment finding 2):
  - The phase-set row puts `actual => 'internal-error'` and the detail on stderr. This one
    carries the detail in `actual` as `internal-error: <error line>`, because FR2 requires
    the error line in the violation itself.
  - Existing tests match `Actual:\s+internal-error` as a prefix, so they are unaffected.
  - `category` is the validator's own report category, from a fixed table beside
    `_run_validator`. `file`: the module name. `field`: `validator`.
  - `expected`: `the <name> validator to run`. `fix`: names the validator, says its
    checks did not run, and says to re-run after fixing.
- **Reader gate** (NFR4): `$reader_verified` additionally requires that neither Security
  validator failed and that `_manifest_records` succeeded. A contained Security failure
  therefore means SectionRefs is skipped with the existing "checker skipped" violation.
- **Exit code**: an internal-error violation is a violation, so the existing
  "violations → exit 1" path applies. No exit code is lowered.
- **Rejected**: wrapping only the final list (misses the Security pair, Consistency and
  Workflow); per-validator hand-written evals (ten copies of the same eight lines); one
  `eval` around all notes (one faulty note would drop every note after it).

### D3 — Collision check in the task creator (FR4–FR8)
- **Decision**: a new sub `refuse_identifier_collision(\%params)` in
  `template-copier-v2.1`, called in `main` straight after `settle_destination` and before
  the stack rule, the template copy and any write. It makes one
  `CWF::TaskPath::enumerate_tasks` walk with an `on_unreadable` that records the path.
- **Unreadable root** (robustness finding 5): `enumerate_tasks` calls `on_unreadable`
  only for descendants. An unreadable task root dies with `CWF::TaskPath::Unreadable`. The
  walk is wrapped in `eval`, and an error for which `CWF::TaskPath::is_unreadable` is
  true takes the FR6 refusal. A broken tree is not caught here: it exits 65 as everywhere
  else. Any other error propagates unchanged. An absent task root (the first task) is not
  an error: enumeration returns nothing and there is no collision.
- **Per-record rules**: an unreadable path from the walk refuses first (FR6). Then, for
  each record:
  - a record whose task-num **and** dirname both equal the requested ones is this task
    itself (a re-run). That record is skipped and the others are still checked (FR7;
    robustness finding 4a);
  - a record sharing the task-num refuses (FR4);
  - a record sharing the slug refuses (FR5).
- **Identity, not path** (robustness finding 4b): the re-run test compares task-num and
  dirname, never paths. A task-num is a position in the tree, so equal num plus equal
  dirname is the same task wherever the tree is anchored. That holds for a relative
  path, a symlinked component or a linked worktree.
  - An explicit `--destination` outside the tree, naming an in-tree task's dirname, reads
    as that task's re-run and is not refused. The new-task skill never passes
    `--destination`, so this is recorded and not guarded.
- **Refusal output** (security finding 2): `[CWF] ERROR:`, then every path in each of
  the three refusals rendered through `diag_path`, then `exit 2` (the copier's existing
  refusal code). Nothing has been written (FR8).
- **Why here**: `settle_destination` has already validated num, type and slug, and both
  callers reach it: the auto-numbered path and the explicit `<num>` path. A task-num is
  hierarchical, so equality over the whole tree is the same as equality at the level.
- **A broken tree** (two siblings already sharing a number) is caught by `enumerate_tasks`'
  own `check_task_level` and exits 65, as every other helper does today.
- **One consumer**, so the sub lives in the copier, not `CWF::TaskPath` (rule of three).
- **Rejected**: a branch-name check (dropped at requirements review), and a check in
  `cwf-manage validate` (an existing shared number already exits 65 everywhere).

### D4 — Documentation (owner decision pending)
- `.claude/skills/cwf-new-task/SKILL.md:47`: "a number freed by deleting a task must
  not be handed out again" → state that `/cwf-delete-task` removes only an unmerged most
  recent task, so its number never reached history and may be reissued. Applied only if
  the owner accepts (b-requirements Open-Decision Resolutions).
- The skill gains no instruction for the collision refusal: the copier's message is
  self-explanatory, and the skill already says to stop and report on a non-zero exit.

## System Design
### Component Overview
- **`security-review-changeset`**: owns the private index (unlink, copy, export).
- **`cwf-manage`**: owns `_run_validator`; `cmd_validate` and `_validate_tree` call it.
- **`template-copier-v2.1`**: owns `refuse_identifier_collision`; uses `enumerate_tasks`,
  `diag_path`.
- **`.cwf/security/script-hashes.json`**: entries for the three hashed scripts refreshed
  in the same commit.

### Data Flow
1. `security-review-changeset`: parse args → scratch → unlink old private index → copy
   live index (fatal on failure) → export `GIT_INDEX_FILE` → list changed files → dirty
   probe → list untracked → `add -N` (private) → diff/numstat (private) → exit. The
   private index remains in scratch.
2. `cwf-manage validate`: `_run_validator` for each Security validator → reader gate → trap
   → `_run_validator` for each tree validator → phase-set check (own containment) →
   baseline (only if Workflow ran) → assemble → `_run_note` for each note whose module ran
   → print → exit.
3. `task-workflow create`: parse → validate type → settle destination → collision check →
   stack rule → copy → print `Branch:`.

## Interface Design
### Command-line surface
No new flags, options, environment variables or exit codes.
- `security-review-changeset`: unchanged.
- `cwf-manage validate`: new violation rows only.
- `task-workflow create`: one new refusal message on its existing exit 2.

### Data Models
The contained-failure violation is the existing violation hashref
(`category, file, field, actual, expected, fix`); no new fields.

## Constraints
- Core Perl only (`File::Copy`; no `Try::Tiny`, no native `try`).
- Hash refresh for each edited hashed script in the same commit (`hash-updates.md`).
- `fix-security` unchanged in behaviour (owner decision); only its module loading moves.
- No new surface that silences a validate signal.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes — three files, three fixes.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [x] **Independence**: Can parts be worked on separately? Yes.

Unchanged from planning; one task (owner accepted).

## Validation
- [ ] Design review completed
- [ ] Architecture approved by team
- [ ] Integration points verified

## Plan Review — design

Plan revision reviewed: `b3afdc89966b4c84af575db5185c00a81a15c57c`
Run key: `b3afdc89966b-1791128734`

Mechanical check: one `path-advisory` for `.claude/skills/cwf-new-task/SKILL.md:47`, a
false positive on a `path:line` citation (the file exists; known BACKLOG item
"plan-mechanical-check flags every conforming `path:line` citation as a missing path").

### Security Review

**State**: findings

Summary: validator modules are now loaded after the hash check, but the design does not decide whether a module that failed it still runs; the unreadable path in the collision refusal is not stated to be control-byte scrubbed; and the private index's fixed name lives in a scratch directory shared across worktrees

Report: `implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/plan-reviews/design/b3afdc89966b-1791128734/security.md`

### Best-Practice Review

**State**: findings

Summary: the private-index copy via File::Copy returns false rather than dying; the design gives no failure path, so a failed copy would leave git building an empty index and the security changeset would silently show every tracked file as deleted

Report: `implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/plan-reviews/design/b3afdc89966b-1791128734/best-practice.md`

### Improvements Review

**State**: findings

Summary: the staging-leak fix keeps an exit-time cleanup block, fork guard and comments only to delete a scratch index the design already calls harmless to leave; advisory-note containment is unspecified and risks six hand-copied evals the design rejects for validators

Report: `implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/plan-reviews/design/b3afdc89966b-1791128734/improvements.md`

### Robustness Review

**State**: findings

Summary: private-index design still lets pre-copy git diffs refresh the live index and does not fail closed on copy failure or a stale leftover index; collision re-run match compares uncanonicalised paths and an unreadable task root escapes as an uncaught die; phase baseline consumes Workflow state even when Workflow was contained

Report: `implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/plan-reviews/design/b3afdc89966b-1791128734/robustness.md`

### Misalignment Review

**State**: findings

Summary: the new per-validator containment wrapper in cwf-manage would sit beside the existing phase-set history containment without saying which survives; its violation shape is claimed to match phase-set's but carries the error in Actual instead of stderr; the index-path lookup should use --path-format=absolute as GitHooks.pm does

Report: `implementation-guide/295-bugfix-staging-leak-validate-containment-num-collisions/plan-reviews/design/b3afdc89966b-1791128734/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
D1–D4 implemented as designed. Additions from exec review: lock-file removal and an unreadable-index refusal (D1), module loading inside `_run_validator` and one shared `CWF::TaskPath::error_line` (D2).

## Lessons Learned
A wrapper that loads the module inside its trap contains compile failures for free; a value turned into a `require` path needs its allowlist in the same edit.
