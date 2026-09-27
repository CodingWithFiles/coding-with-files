# Add cwf-manage update-phase-baseline - Implementation Plan
**Task**: 287 (feature)

## Task Reference
- **Tracker ID**: internal-287
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/287-add-cwf-manage-update-phase-baseline
- **Template Version**: 2.1
- **Review Anchor**: b45594358e5812de911e9a8ead116137ab36dca7
- **Reviewers launched**: security,improvements,misalignment,robustness,best-practice

## Goal
Implement Add cwf-manage update-phase-baseline following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Common.pm`: add `pinned_git` beside `capture_git`, and export it
  (c- D1).
- `.cwf/lib/CWF/CommittedStore.pm` (new): `load` and `load_worktree` (c- D1, D7).
- `.cwf/lib/CWF/WarningBaseline.pm` (new): `key`, `parse`, `compute`, `apply` and
  `diff` (c- D2–D4).
- `.cwf/lib/CWF/PhaseBaseline.pm` (new): `baselinable_kinds`, `store_file`, `records`,
  `report` and `update` (c- D5, D6, D8, D9).
- `.cwf/lib/CWF/PhaseSetHistory.pm`:
  - `_git`'s body moves to `pinned_git`. `_git` stays as a one-line wrapper, because
    `t/phase-set-history.t` overrides `CWF::PhaseSetHistory::_git` to inject git
    failures (TC-16, TC-17).
  - `load_approvals` and `write_approval` call `CommittedStore`.
  - Behaviour is unchanged.
- `.cwf/lib/CWF/Validate/Workflow.pm`: `off_set_scan()`, plus a `path` field on off-set
  rows (c- D6).
- `.cwf/scripts/cwf-manage`:
  - `cmd_validate` runs its steps in a new order;
  - the covered filter goes into the off-set loop and `_phase_set_lines`;
  - the new lines;
  - the `update-phase-baseline` dispatch and help (c- D5, D7, D8, D10).

### Supporting Changes
- `.cwf/docs/glossary.md`: a "phase baseline" entry (c- D10).
- `.cwf/docs/conventions/hash-updates.md` § "What NOT to build": one added paragraph
  (c- D10).
- `.cwf/security/script-hashes.json`:
  - refresh the six edited entries;
  - register `CWF::CommittedStore`, `CWF::WarningBaseline` and `CWF::PhaseBaseline` in
    the same shape as `CWF::PhaseSetHistory` (`path` + `sha256`, no `permissions`).
- New tests:
  - `t/committed-store.t`;
  - `t/warning-baseline.t`;
  - `t/phase-baseline.t`;
  - `t/cwf-manage-phase-baseline.t`.
- Added cases (existing cases unchanged): `t/validate-workflow.t` and `t/common.t`.
- These must pass **unchanged**:
  - `t/phase-set-history.t`, including TC-26 `write_approval`;
  - `t/cwf-manage-phase-set-history.t`;
  - `t/phase-set-status-no-git.t`.
- `implementation-guide/287-.../h-rollout.md`: the owner action (Step 7).

**This repository's `implementation-guide/phase-baseline.json` is never created or
edited by the agent.** Every case that needs a store runs in a fixture or a throwaway
clone (security findings 1, 3).

## Implementation Steps
Each step ends green (`prove -r t/`), with the hash of every hash-tracked file it edits
refreshed in the same step. Edited scripts are chmodded to their recorded mode, and lib
`.pm` files stay 0600.

### Step 0: Baseline measurements
- [ ] Record the `prove -r t/` totals, and save the plain and `--verbose` output of
      `cwf-manage validate` in the task scratch directory. The green-run byte-identity
      check in Step 6 compares against these files.

### Step 1: `pinned_git` into `CWF::Common`
- [ ] Move `_git`'s body unchanged into `CWF::Common::pinned_git($git_root, @args)`,
      comment included, and add it to `@EXPORT_OK`.
- [ ] In `PhaseSetHistory`, import it. `_git` becomes `sub _git { return pinned_git(@_) }`,
      and its callers are untouched.
- [ ] `t/common.t`: one case, checking that a caller's `GIT_SHALLOW_FILE` is restored
      after `pinned_git`. The removal itself is already covered by TC-18 (improvements
      finding 3).

### Step 2: `CWF::CommittedStore`
- [ ] `load($git_root, $rel, $parser)` is the body of `load_approvals`, with the file
      and the parser passed in. It calls `pinned_git`. `$parser` returns `($entries)` or
      `(undef, $reason)`, and `$reason` becomes `why`.
  - **The `none` rule is narrow** (security finding 2, robustness finding 5): only when
    `pinned_git(rev-parse --verify -q HEAD)` fails (an unborn HEAD) **and** there is no
    worktree file is the result `none`.
  - Any other `ls-tree` failure stays `unreadable`, as it is today, so approvals
    behaviour is genuinely unchanged.
- [ ] `load_worktree($path, $parser)` returns the parsed entries, `[]` when the file is
      absent. Otherwise it dies with `[CWF] ERROR: <basename> does not parse; fix or
      remove it first` or `... cannot be read (<why>)`, using `read_regular` with a
      1 MiB cap.
- [ ] Refactor `load_approvals` to call `load` with `\&_parse_approvals` behind a
      one-line adapter, returning the same hash. Refactor `write_approval` to call
      `load_worktree`, then `atomic_write_json(..., mode => 'preserve')` as now.
      **Approvals tests are not edited.**
- [ ] `t/committed-store.t`, using fixture repositories and a trivial parser:
  - `none` when absent;
  - `ok` when committed;
  - `uncommitted` for a worktree diff and for a worktree-only file;
  - `unreadable` for a non-blob mode, a parse failure (`why` carried), and an `ls-tree`
    failure on a repository **with** commits (forced through an override);
  - `none` on an unborn HEAD with no file, and `uncommitted` with one;
  - `load_worktree`: success, absent, parse failure, over the cap, and a symlink.

### Step 3: `CWF::WarningBaseline`
- [ ] A header contract: generic records; the caller declares kinds; never declare an
      integrity, security or approvals kind.
- [ ] `key($r)`: `join "\0", kind, task, item // ''`.
- [ ] `parse($octets, \%kinds)` implements the D4 rules. Its reasons are `not JSON`,
      `unknown key`, `undeclared kind`, `bad task`, `bad item` and `duplicate entry`.
      Store text is never echoed.
- [ ] `compute(\@records, \%kinds)`: declared kinds only, and a defined task. The result
      is sorted and deduplicated.
- [ ] `apply(\@records, \@entries, $is_stale_candidate)` →
      `{ covered => [records], stale_candidates => [entries] }`. A record whose task is
      undef is never covered.
- [ ] `diff(\@old, \@new)` → `{ added, dropped }`.
- [ ] `t/warning-baseline.t`:
  - every parse rule and its reason;
  - exact-key matching;
  - an undef task is never covered or computed;
  - the predicate gates stale candidates;
  - `diff`;
  - a made-up `example-kind` goes through the whole cycle (AC13).

### Step 4: `CWF::Validate::Workflow`
- [ ] Add `my %SCAN`, reset at the top of `validate()` next to `@OFF_SET`.
      `off_set_scan()` returns a copy of
      `{ listed => 0|1, dirs => { <dir> => 1 }, unchecked => { <dir> => 1 } }`
      (robustness finding 3):
  - `listed` is 0 when the top-level `opendir` fails;
  - `dirs` is every task directory listed;
  - a directory goes into `unchecked` when its own `opendir` fails, or when its
    `compare` is not `determined`.
- [ ] Off-set rows gain `path`: the raw directory name when `clamp_name` succeeds, and
      undef otherwise.
- [ ] `t/validate-workflow.t`, new cases (best-practice finding 2):
  - `listed` = 0 when the top-level `opendir` fails;
  - `unchecked` gains the directory when its `opendir` fails (chmod 000), and when its
    compare is undetermined (unreadable template pool);
  - `dirs` lists each directory;
  - `path` is undef when the name is withheld;
  - the state is reset between two runs.

### Step 5: `CWF::PhaseBaseline`
- [ ] `my %KINDS = ('off-set' => 'item', 'no-templates' => 'none', 'root-commit' => 'none')`,
      with the P1 never-list in its comment.
  - `baselinable_kinds()` returns a copy.
  - `my $FILE = 'phase-baseline.json'`, with `store_file()`.
  - Exports are `@EXPORT_OK` only.
- [ ] `records(off_set => \@rows, history => $h)`:
  - one record per printable name, for rows whose `path` is defined;
  - one record per `unverifiable` history row whose token is `no-templates` or
    `root-commit`.
- [ ] `report($git_root, base_rel => ..., off_set => ..., scan => ..., history => $h|undef)`.
      There is no `verbose` parameter (improvements finding 2). It returns:
  - `is_covered => sub { my ($kind, $task, $item) = @_; ... }`, a closure over the
    covered keys, so `cwf-manage` never calls `WarningBaseline` (misalignment finding
    1);
  - `covered_list`;
  - `stale => { named => [{kind, task}], withheld => n }`;
  - `store`.

  Stale entries use the D6 predicate. Off-set entries are checked against `scan` (for
  `listed`, `dirs` and `unchecked`), and history entries against `$h->{tasks}`. A named
  task-path is passed through `clamp_task_path`.
- [ ] `update($git_root, $out)` follows D8 steps 2–5, and the whole body sits in one
      eval (robustness finding 6).
  - Every failure, whether a refusal or an error thrown by Workflow, `check`,
    `load_worktree` or the write, prints `[CWF] ERROR: update-phase-baseline: <first
    line>` and returns 1.
  - On success it returns 0.
  - The write is `atomic_write_json("$base/$FILE", { baseline => [sorted] }, mode => 'preserve')`.
- [ ] `t/phase-baseline.t`:
  - records built from rows, with withheld names excluded;
  - D6 completeness in a shallow repository, with an unreadable template pool, with a
    chmod 000 directory, and after a deleted task;
  - naming: a known task is named, and an unknown one is counted. The fixture includes
    an instruction-shaped entry, both stale and **dropped** (security finding 4).
  - `update`:
    - adds and drops;
    - a dropped item is never printed;
    - a second run leaves the store unchanged;
    - every refusal;
    - a failed write leaves the previous file in place (AC12);
  - the copy of the allowlist cannot be mutated (AC7).

### Step 6: `cwf-manage`
- [ ] **`cmd_validate` order** (robustness findings 1 and 2). Violation order and every
      existing line stay as they are today.
  1. Security, as today.
  2. Consistency, as today.
  3. **`my @workflow = CWF::Validate::Workflow::validate($git_root)`**, hoisted out of
     the `@all_violations` list so the off-set rows and the scan exist before the
     baseline runs. `@workflow` goes back into the list at its original position.
  4. The history eval now does only `check` and `violations`. `$h` is hoisted out of it
     and stays undef when the eval failed.
  5. The baseline eval:
     `eval { require CWF::PhaseBaseline; $pb = CWF::PhaseBaseline::report(...); 1 }`,
     passing `history => $h`. If it fails, `$pb` is undef, the line
     `validate: WORKFLOW - phase baseline not applied (internal-error); every warning is shown`
     is printed, and the detail goes to stderr.
  6. The phase-set lines eval: `_phase_set_lines($h, $verbose, ..., $is_covered)`, run
     only when `$h` is defined. If it dies, `@phase_set_lines` is cleared, the stderr
     line is set, and `@phase_set` is **replaced with today's internal-error
     violation**. That is still before `@all_violations` is assembled, so the exit
     still goes red.
  7. `@all_violations` is assembled as today.
- [ ] `$is_covered` is `($pb && !$verbose) ? $pb->{is_covered} : sub { 0 }`. There are
      no module calls in `cwf-manage`, so a failed `require` leaves today's output
      exactly (best-practice finding 1, misalignment finding 1).
- [ ] Off-set loop: drop names that `$is_covered->('off-set', $r->{path}, $name)`
      reports as covered, and only when `path` is defined. Skip the row only when no
      names and no `hidden` remain.
- [ ] `_phase_set_lines`: the `@PS_UNVERIFIABLE_REPORTED` grep gains
      `&& !$is_covered->($tok, $_->{task})`. Nothing else in it changes.
- [ ] New lines, after the history lines, with the wording verbatim from c- D5 and D6:
  - the plain-run count line, when `covered_list` is non-empty;
  - the verbose listing;
  - the stale lines;
  - the store lines.
- [ ] `cmd_update_phase_baseline`:
  - any argument is a usage error, exit 2;
  - the TTY guard exits 1;
  - otherwise `exit CWF::PhaseBaseline::update(...)`;
  - it carries a friction-not-control comment.
- [ ] Add the dispatch entry and two help lines.
- [ ] `t/cwf-manage-phase-baseline.t`, run via `do $cm` with fixture repositories that
      have a committed store:
  - AC1: an off-set line **and** a history line are suppressed, and the count line
    prints;
  - AC2, AC3, AC4, AC5 and AC8;
  - the fallback when `report` dies;
  - the fallback when **`require CWF::PhaseBaseline` fails**, using an `@INC` hook,
    with every line printed and the same exit status (robustness finding 6);
  - a die inside `_phase_set_lines` still exits 1;
  - with no store, the output is byte-identical to Step 0's.

### Step 7: Documentation and the owner action
- [ ] Glossary: add a "phase baseline" entry. It cross-references "phase-set approval"
      and the off-set report, and says it is unrelated to the Baseline Commit.
- [ ] `hash-updates.md`: one paragraph after the existing text of § "What NOT to build",
      which stays unedited.
- [ ] `h-rollout.md` records the **open owner action**, so it survives this task
      (security finding 3):
  - deny rules for `Bash(.cwf/scripts/cwf-manage update-phase-baseline:*)` and for
    `Edit`/`Write(**/phase-baseline.json)`;
  - the owner's AC1 and AC2 run on this repository: run the command, commit, then
    check the plain and `--verbose` output.

  The agent does not add the rules.

### Step 8: Hashes, validation and timing
- [ ] Refresh `script-hashes.json` and register the three new modules.
- [ ] Run `cwf-manage validate`, then clamp any permission drift with `fix-security`.
- [ ] Run `prove -r t/` and compare the totals with Step 0.
- [ ] **AC15, in a throwaway clone** (security finding 1, improvements finding 1,
      robustness finding 4):
  1. `git clone -q` this repository into the task scratch directory;
  2. time `validate` three times with no store;
  3. write and commit a store there that covers the current warnings;
  4. time three more runs;
  5. compare the slowest run of each set;
  6. delete the clone.

## Code Changes
### Before (`cwf-manage`, `_phase_set_lines`)
```perl
my @n = map { $num->($_->{num}) } grep { ($_->{token} // '') eq $tok
                                         && ($_->{class} // '') eq 'unverifiable' } @tasks;
```

### After
```perl
my @n = map { $num->($_->{num}) } grep { ($_->{token} // '') eq $tok
                                         && ($_->{class} // '') eq 'unverifiable'
                                         && !$is_covered->($tok, $_->{task}) } @tasks;
```

When there is no baseline, when it failed to load, or under `--verbose`,
`$is_covered` is `sub { 0 }`, so the line is exactly today's.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Decomposition Check
No signals are triggered: this is one feature, built in eight sequential steps that each
end green.

## Plan Review — implementation

Plan revision reviewed: `7f647867e57ebfc48191eeb008b5c915ba4e2f3c`
Run key: `7f647867e57e-1790450395`

### Security Review

**State**: findings

Summary: AC15 timing needs a baseline store committed in the live repo, the unguarded agent write the design flags; the shared store loader silently turns an approvals git failure into "no file"; the deny-rule owner action has no step carrying it into rollout

Report: `implementation-guide/287-feature-add-cwf-manage-update-phase-baseline/plan-reviews/implementation/7f647867e57e-1790450395/security.md`

### Best-Practice Review

**State**: findings

Summary: key-lookup in the history-line filter calls a lazily-loaded module even when no baseline applies, so a failed module load erases history lines instead of falling back; new Validate::Workflow scan accessor is tested only indirectly through another module's test file

Report: `implementation-guide/287-feature-add-cwf-manage-update-phase-baseline/plan-reviews/implementation/7f647867e57e-1790450395/best-practice.md`

### Improvements Review

**State**: findings

Summary: the performance timing step applies an uncommitted scratch baseline, which validate never applies, so it measures nothing and has the agent write the store (time both sides in a throwaway clone with the baseline committed); the report function takes a verbose flag only to blank the covered set, which the caller can do; a new pinned_git test duplicates existing shallow-file coverage

Report: `implementation-guide/287-feature-add-cwf-manage-update-phase-baseline/plan-reviews/implementation/7f647867e57e-1790450395/improvements.md`

### Robustness Review

**State**: findings

Summary: the baseline report is placed before the off-set scan that feeds it has run, so no off-set warning would ever be covered; moving the history report lines out of their trap loses the red exit on their failure; the off-set scan exposes no list of task directories, so stale entries cannot be named safely; the performance check times a store that is never applied because it is uncommitted

Report: `implementation-guide/287-feature-add-cwf-manage-update-phase-baseline/plan-reviews/implementation/7f647867e57e-1790450395/robustness.md`

### Misalignment Review

**State**: findings

Summary: validate calls the generic warning-baseline key builder directly instead of going through the phase-baseline module, so if that module fails to load the history lines die rather than falling back to today's output

Report: `implementation-guide/287-feature-add-cwf-manage-update-phase-baseline/plan-reviews/implementation/7f647867e57e-1790450395/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Implemented as planned; three exec passes then fixed review findings (see f- and g-).

## Lessons Learned
None beyond those recorded in f- and g-.
