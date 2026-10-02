# task tree rules, resolution, gate and delete - Implementation Plan
**Task**: 289.2 (bugfix)

## Task Reference
- **Tracker ID**: internal-289.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 289
- **Branch**: bugfix/289.2-task-tree-rules-resolution-gate-and-delete
- **Template Version**: 2.1
- **Review Anchor**: cb42fb3b6ff91e433de36f2d4f367b58feb16fa3
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Implement task tree rules, resolution, gate and delete following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

Each step below is **one commit** on this branch, and each commit:
- has its failing test written first, and runs it red against the previous commit;
  the red run is recorded in `f-`;
- ends with `prove -r t/` and `cwf-manage validate` both green;
- refreshes the `sha256` of every hash-tracked file it changes, in that same commit.
  The value is `sha256sum <file>`, edited into its `.cwf/security/script-hashes.json`
  entry. `permissions` values are never raised.
- uses the kernel-style trailer `Co-developed-by: Claude Opus 5.5 claude-opus-5-5`.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/TaskPath.pm`:
  - `$TASK_NUM_RE`, a strict `validate`, a strict `parse_dirname` and `parse_branch`
    (D1);
  - `is_task_shaped`, `check_task_level`, `broken_tree`, the `CWF::TaskPath::BrokenTree`
    package, `rethrow_if_broken`, and `our $TRAP_BROKEN_TREE;` with no initialiser
    (D2, D3, S1);
  - `read_task_level` made public, with `links`; `links` on walker nodes (D4);
  - `list_task_dirs` and `list_md_files` re-expressed on `read_task_level`,
    `$saw_dirs_ref` removed, and the check run (D2, D4);
  - `find_base_dir` resolves the root in both branches (D5);
  - `delete_blockers` (S6);
  - `_task_record`, used by `resolve_num`, `find_children`, `find_siblings`,
    `find_descendants` and `enumerate_tasks` (D7, S9);
  - `enumerate_tasks` as one walk, with an optional `on_unreadable` (D7, S8);
  - `resolve_any`: its same-number compensation deleted (`:579-581`, `:613-624`), and
    the skipped-subtree reason added (S8);
  - `next_task_num` and `find_first_free`: dead filters deleted (`:1273-1278`,
    `:1359`) (D6);
  - `_diag_path` renamed to a public, exported `diag_path`;
  - the `task_type_of` comment and the `resolve_num_first` comment (`:693-697`, which
    rests on shared numbers) are corrected.
- `.cwf/scripts/command-helpers/task-workflow.d/delete`:
  - `_verify_target`, called twice; it replaces Check 3 (`:134-137`) and the `-d`
    gate at `:461` (S6);
  - messages rendered through `diag_path` (`:128-130`, `:469-474`), plus the step-E
    partial message (S7).
- `.cwf/lib/CWF/SubtaskGate.pm`: children through `find_children`, now built from
  the listing; `clamp_status_value(...) // '(withheld)'` (the
  `Validate/Workflow.pm:278` rendering); `_clamp_status` deleted.
- `.cwf/lib/CWF/TaskContextInference.pm`:
  - `rethrow_if_broken` at `:46` and `:356` (S4);
  - `_infer_workflow_step` reads each phase file through `CWF::Common::read_regular`
    (`Common.pm:1097`), which opens with `O_NOFOLLOW|O_NONBLOCK` and tests `-f` on the
    handle. It matches `**Status**:` in the returned octets, and takes the mtime from
    the returned `$st->[9]` (the owner-default conflict fix). No new `sysopen` is
    written.
- `.cwf/scripts/hooks/pretooluse-planning-write-guard` and
  `.cwf/lib/CWF/PlanningGuard.pm`: the `tree:broken` token (S5).
- `.cwf/scripts/cwf-manage` (`cmd_validate`):
  - the trap `eval` (S3);
  - `rethrow_if_broken` at `:679`, `:718`, `:737` and `:764`.
- The six prefix traps and the S4 catch-alls get `rethrow_if_broken` first (S1, S4). The
  re-grep was done at `d-`: every `eval` in `.cwf/lib/CWF/Validate/*.pm` and
  `PhaseBaseline.pm`. It added `Consistency.pm:156`.
  - `Validate/Consistency.pm:121`;
  - `Validate/Consistency.pm:156`: a catch-all that re-croaks `$@` as a string,
    losing the type. A top-level breach thrown at `:95` would reach `cwf-manage` as
    text, so `validate` would exit 255, or downgrade the breach to "unreadable" if the
    name carries the prefix;
  - `Validate/Workflow.pm:143`;
  - `ReportPreserve.pm:115`;
  - `PhaseSetHistory.pm:89`;
  - the three in `TaskPath.pm` itself.

  The other `eval`s found (`Hooks.pm:215,217`, `Security.pm:474`,
  `PerlConventions.pm:539`, `Consistency.pm:106`, which is the `:121` trap's) reach
  no walk, or are already listed.
- Hooks (S2): the trap line in all eleven Perl files under `.cwf/scripts/hooks/` and
  in `.cwf/templates/install/githooks/post-checkout.d/10-cwf-task-stack`.
- `.cwf/lib/CWF/Validate/PerlConventions.pm`: the hooks-trap row.
  - It is a **required-presence** check, not a `@SOURCE_RULES` row: those rows flag a
    forbidden pattern.
  - It covers every Perl script under `.cwf/scripts/hooks/` and under
    `.cwf/templates/install/githooks/`. The latter is outside `@SCAN_ROOTS`, so it is
    listed explicitly.
  - `hook-stub` is shell, so the existing shebang test skips it.
- `.cwf/lib/CWF/PhaseSetHistory.pm`: an `on_unreadable` callback that records a
  `tree-unreadable` repo-wide token naming the directory.
- `.cwf/scripts/migrations/record-phase-sets`: an `on_unreadable` that names the
  directory, and a non-zero exit after the report.
- `.cwf/lib/CWF/Backlog.pm`: `canonical_task_num`'s body becomes
  `CWF::TaskPath::validate($n)`. The name stays, because `backlog-manager:462` and
  `t/backlog-structure.t` call it.
- `.cwf/scripts/command-helpers/cwf-apply-artefacts`: `_safe` (`:966`) is deleted,
  and its 14 calls use `CWF::TaskPath::diag_path`. The comments at `:163` and `:965`
  are updated.

### Supporting Changes
- Docs, amended (NFR3):
  - `docs/conventions/perl.md`;
  - `.cwf/docs/abstractions/decimal-hierarchical-numbering.md`;
  - `.cwf/docs/glossary.md`: the `task-path` note, and new entries for task level,
    task-shaped and broken task tree.
- Tests:
  - new `t/task-workflow-delete-containment.t` (AC1, AC6 `delete`, AC7), with a shim
    `t/lib/CWFTestShim/DeleteSwap.pm` (S6);
  - `t/taskpath.t` (AC2, AC5 primitives and resolution, AC8, AC9, AC10, S1's
    prefix-name fixture);
  - `t/subtask-gate.t` (AC4, AC5, AC6);
  - `t/taskcontextinference.t` (AC4 inference);
  - `t/phase-set-history.t`, `t/record-phase-sets.t` (AC5);
  - `t/planning-guard.t`, `t/pretooluse-planning-write-guard.t` (AC3, including a
    breach reached only through the stack-top resolution);
  - new `t/hooks-broken-tree.t` (AC3 hooks);
  - `t/validate-perl-conventions.t` (AC11);
  - a new `t/broken-tree-entry-points.t` (AC3 entry points, AC13);
  - `t/backlog-structure.t` and `t/cwf-apply-artefacts.t` (run unchanged).
- `.cwf/security/script-hashes.json`: every changed tracked file, per commit.

- **Deletes**: _clamp_status, _safe, _diag_path

## Findings from checking the code (recorded before implementation)
- **Inference's "same-number collapse"**: there is no dedicated code to delete. The
  parent names `TaskContextInference`'s `:395` and `:440`. Those are hashes keyed by
  number (`$task_mtimes{$task->{num}}`, `$task_progress{...}`), which were last-wins
  on a duplicate. Under FR3 numbers are unique, so they are now correct as written.
  Nothing changes there; `f-` states this against parent D7.
- **`_safe` call sites** (S9):
  - `:167` (`$why`) and `:960` (`$err`) are always defined;
  - `:1069` guards itself with `// ''`;
  - the other eleven pass paths or names from `readdir`, `$p` fields, `dirname` or
    `File::Spec`, and none of them was found able to be `undef` on its path.

  So no output change is expected. `f-` re-confirms each call as it is edited. The two `cwf-apply-artefacts` test files must pass unchanged.
- **`clamp_status_value`** (`TaskLayout.pm:116`) returns a valid status unchanged
  (`\A[A-Za-z0-9][A-Za-z0-9 -]{0,31}\z`), and `undef` otherwise. `format_blocked` on a
  valid tree is therefore byte-identical (FR8). A withheld value renders as
  `(withheld)`, as `Validate/Workflow.pm:278` does.
- **The installed git hook copy**: `10-cwf-task-stack` is a template, and its
  installed copy lives outside git. After Step 4, `sessionstart-hooks-check` will
  report the copy as out of date until it is refreshed. This is the owner's step:
  `cwf-manage` re-applies the artefacts, run in their own terminal on this branch.
  `f-` records it. It is not deferred past the merge.

## Implementation Steps
### Step 0: Baseline
- [ ] `prove -r t/` and `cwf-manage validate` green at `cb42fb3b`. Record the test
      count.

### Step 1: `delete` (AC1, AC6-delete, AC7) — commit 1, **first**
- [ ] Write `t/task-workflow-delete-containment.t`. Each case builds a git repo with
      `create_git_repo`, holding one most-recent, unmerged task, and runs
      `task-workflow delete`. The cases:
      - a symlinked file;
      - a symlinked directory;
      - a `000` subdirectory;
      - an `r--` subdirectory;
      - `plan-reviews/5.1-feature-z/`;
      - a target that is a symlink, `000`, `r--`, missing, or not a directory;
      - an ESC-named entry beneath the target;
      - a dot-named symlink, a dot-named `000` directory, and a dot-named directory
        holding a task. `_list_dir` skips dot entries, so these need the explicit
        rule below;
      - the `reviews-only` guard.

      After each refusal, assert exit 1 and that the tree, both branches, `HEAD` and
      the stack are unchanged.
- [ ] The Call-2 cases use the shim through `PERL5OPT -M` (the
      `t/phase-set-consumers.t` idiom). On its second call the shim does one of three
      things, then calls through:
      - replaces the whole target with a clean directory, which the identity check
        catches;
      - adds a symlink or a nested task **inside** the existing target, which only
        `delete_blockers` catches;
      - returns `()`, which the positive-allow rule catches.

      Each expects exit 2, the directory present, and the S7 wording ("kept"; no
      "rerun").
- [ ] Run red. Record which cases fail today.
- [ ] Implement:
      - `diag_path` made public, with the `t/taskpath.t:849,851` comments that name
        `_diag_path` updated;
      - `is_task_shaped`, and `our $TRAP_BROKEN_TREE;` with no initialiser. Both land
        here, because `delete_blockers` and step E use them. Step 3 only uses them;
        there is never a second copy of the name rule;
      - `read_task_level` made public, with `links`, and `links` on walker nodes;
      - `delete_blockers`. It also refuses **any dot-named entry** at the target and
        at every walked level. It finds them through `_list_dir`, with a new internal
        `dotfiles => 1` option that it alone passes, so the shared enumerator
        contract is unchanged. A dot-named directory is itself a blocker, so its
        contents need not be read;
      - in `delete`:
        - `_verify_target`;
        - Call 1, replacing Check 3;
        - Call 2 at step E, with the `-d` gate gone;
        - the messages, including `:474`'s `remove_tree` failure, which now uses
          S7's no-rerun wording.
- [ ] **Positive allow at step E**: capture `$@` into a lexical at once. Call
      `remove_tree` only when the `eval` succeeded **and** the result is exactly one
      defined, non-`absent` dev/ino value. `absent` skips. **Anything else**, an empty
      list or an `undef` included, is `die_partial`.
- [ ] Green, hashes (`TaskPath.pm`, `delete`), commit.

### Step 2: The name rule (D1; AC9, AC2's name cases) — commit 2
- [ ] Tests in `t/taskpath.t`:
      - `validate('01')` is false and `validate('5.01')` false;
      - `parse_dirname` refuses `5.1-Feature-x`;
      - `parse_branch('feature/01-x')` returns `()`;
      - `resolve_num` of a leading-zero number is undef;
      - `shared-slug` is ambiguous (guard).
- [ ] Implement:
      - `$TASK_NUM_RE`, and `validate`, `parse_dirname` and `parse_branch` on it;
      - `_task_record`, with `resolve_num` returning it;
      - `task_type_of` delegating to `parse_dirname`, with its comment replaced;
      - `canonical_task_num` delegating to `validate`.
- [ ] Green, hashes (`TaskPath.pm`, `Backlog.pm`), commit.

### Step 3: The check, **not wired** (D2, D3, S1; AC2, AC10) — commit 3
- [ ] Tests in `t/taskpath.t`:
      - every broken-tree fixture through `check_task_level` gives the right `rule`;
      - `valid` and `nondefault-base` pass;
      - `broken_tree` exits 65 untrapped (in a child process) and dies with a
        `BrokenTree` when trapped;
      - `rethrow_if_broken` recognises the type, not the text;
      - the banner renders ESC through `diag_path`;
      - **TC-P4 / AC10**: walk this repository's live `implementation-guide/`, run
        `check_task_level` on every task level, and require no breach.
- [ ] Implement `check_task_level`, `broken_tree`, the package and
      `rethrow_if_broken`, using Step 1's `is_task_shaped`. Nothing calls
      `check_task_level` yet.
- [ ] Green, hash, commit. **The live-tree guard must pass here before Step 5.**

### Step 4: Postures before wiring (S2–S5; AC11; the hooks half of AC3) — commit 4
- [ ] Tests:
      - `t/validate-perl-conventions.t`: a Claude Code hook and a git part without
        the trap line are flagged, and the repository passes;
      - `t/hooks-broken-tree.t`: every hook, run on `dup-siblings` with a
        representative payload, exits with the codes its own tests assert (never 65
        or 255), and STDERR shows no "used only once";
      - `t/taskpath.t`: `rethrow_if_broken` at each of the six prefix traps, driven
        by a hand-built `BrokenTree` whose banner carries the prefix text.

      The cases that need a **wired** check go into Step 5's commit, not this one:
      - `tree:broken` twice (a phase-file path, and a breach met only by the stack-top
        resolution);
      - the reason holding no name;
      - deny-stays-deny on `dup-siblings`.

      So no commit lands red. Reverting Step 5 reverts those tests with it.
- [ ] Implement:
      - the trap line in the twelve hook files;
      - `rethrow_if_broken` at the S1 and S4 sites;
      - `cmd_validate`'s trap `eval`;
      - `infer_contained` returning the error, and the `tree:broken` mapping;
      - the PerlConventions row.
- [ ] Every `eval` touched here copies `$@` into a lexical at once:
      `my $ok = eval { ...; 1 }; my $err = $@;`. The branch is on `$ok`, and the
      error passed on is `$err`.
- [ ] Green. Hashes (every hook, `cwf-manage`,
      `PlanningGuard.pm`, `PerlConventions.pm`, the four modules, the git part).
      Commit.
- [ ] Owner step: refresh the installed git hook copy (see Findings).

### Step 5: **Wire the check** — commit 5, its own, revertible
- [ ] Re-run the Step-3 live-tree guard. It must still pass.
- [ ] `list_task_dirs`, `list_md_files`, `walk_task_tree` and `next_task_num` call
      `check_task_level`, and `$saw_dirs_ref` goes.
- [ ] Tests (`t/broken-tree-entry-points.t`): on `dup-siblings`, each of these exits
      65 with the banner and prints nothing on STDOUT:
      - `resolve_any`, via `context-manager hierarchy`;
      - the gate (`workflow-manager gate`);
      - `delete` Call 1;
      - `task-workflow next-num`;
      - `task-context-inference`;
      - `cwf-manage validate`.

      Also:
      - `validate` with a tampered hashed file prints the integrity violation, then
        the banner;
      - `delete` meeting a breach only at Call 2 (the shim) exits 2;
      - a breach below an unreadable directory reports unreadable;
      - `cwf-manage validate` on a tree whose breaching entry's name carries the
        unreadable prefix exits 65, not 1 or 255 (`Consistency.pm:156`);
      - the write-guard cases moved here from Step 4;
      - **AC13**: `zero-top` exits 65, and after `git mv 01-feature-x 1-feature-x`
        and the `**Task**:` edit, resolution and `validate` do not.
- [ ] Run red, then green.
- [ ] Hash, commit.
- [ ] **If anything here misfires on this repository**: revert or stash commit 5
      (`.cwf/lib` is not behind the write guard). Never rename directories to fix a
      false positive.

### Step 6: Identity, the gate, history, inference (D6, D7, S8, S9; AC4, AC5) — commit 6
- [ ] Tests:
      - `t/subtask-gate.t`:
        - a non-task-shaped symlinked child does not count, and a task-shaped one
          exits 65;
        - `unreadable` and `unsearchable` children block, named;
        - `esc-status` is withheld;
        - a symlinked phase file blocks (guard);
      - `t/taskpath.t`:
        - `list_task_dirs` croaks on `r--`;
        - resolving elsewhere succeeds with an unreadable subtree;
        - resolving below it reports unreadable;
        - a slug-only match with a skipped subtree reports unreadable;
        - `find_children` of an unknown number is `()`;
        - `linked-root` resolves and `dangling-root` croaks unreadable (AC8);
      - `t/phase-set-history.t`: an unreadable subtask is a violation;
      - `t/record-phase-sets.t`: an unreadable subtask is named, with a non-zero
        exit;
      - `t/taskcontextinference.t`: a symlinked `a-task-plan.md` is not read, and a
        FIFO does not block.
- [ ] Implement:
      - `_task_record` users;
      - `enumerate_tasks` as one walk, with `on_unreadable`;
      - `find_descendants` as one walk;
      - `resolve_any`'s deletion and the new reason;
      - `find_base_dir` (D5);
      - `next_task_num`'s and `find_first_free`'s dead filters;
      - `SubtaskGate`;
      - `PhaseSetHistory` and `record-phase-sets`;
      - `_infer_workflow_step`;
      - the `resolve_num_first` comment.
- [ ] Green, hashes, commit.

### Step 7: `_safe` fold (FR6) — commit 7
- [ ] `t/cwf-apply-artefacts.t` and `t/cwf-apply-artefacts-hooks.t` pass unchanged.
- [ ] Hash, commit.

### Step 8: Docs (NFR3) — commit 8
- [ ] Amend `perl.md`:
      - the name rule is no longer the caller's `select`;
      - every caller may resolve the root.
- [ ] Amend the numbering abstraction:
      - the invariant is enforced;
      - the `01`/`1` leak is gone.
- [ ] Amend the glossary: the `task-path` note, and three entries.
- [ ] Refresh the `sha256` of `.cwf/docs/glossary.md` and
      `.cwf/docs/abstractions/decimal-hierarchical-numbering.md`, both tracked.
      `docs/conventions/perl.md` is not tracked. `validate` green.

### Step 9: Re-check and close
- [ ] Re-grep every caller of `validate`, `parse_dirname`, `parse_branch`,
      `list_task_dirs`, `find_children` and `find_base_dir` for the strict rule, the
      check and the resolved root, and every catch-all `eval` on a trapped path. List
      them in `f-`; any new site is fixed in its own commit.
- [ ] AC12 (parent TC-P1/TC-P2) is run in `g-`, at this branch's tip.

## Code Changes
### Before (`delete:460-463`)
```perl
if (-d $full_path) {
    my ($ok, $err) = check_realpath_contained($full_path, $base_dir);
    die_partial($err) unless $ok;
```
### After
```perl
my @v;
my $ok  = eval { local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
                 @v = _verify_target($full_path, $want); 1 };
my $err = $@;
if ($ok && @v == 1 && defined $v[0] && $v[0] eq 'absent') { }   # vanished: skip
elsif ($ok && @v == 1 && defined $v[0])                    { remove_tree(...) }
else  { die_partial(_step_e_message($full_path, $ok ? \@v : $err)) }
```
(The shape of a positive allow: removal is the one explicit branch, and everything
else fails. The exact code is `f-`'s.)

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
- [x] **Complexity**, [x] **Risk** as in `a-`. No split: eight commits in a fixed order,
      the risky one (Step 5) alone and revertible.

## Plan Review — implementation

Plan revision reviewed: `92a829467744b45d5852061883bfbe30b26e550d`
Run key: `92a829467744-1790806900`

### Security Review

**State**: findings

Summary: delete step-E sketch runs remove_tree for any result that is not 'absent' and not flagged, so an empty or undef re-verify result deletes the directory (use a positive allow); delete's blocker scan needs the task-shaped test in commit 1 but it only lands in commit 3, which invites a duplicate name rule on the removal guard

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/plan-reviews/implementation/92a829467744-1790806900/security.md`

### Best-Practice Review

**State**: findings

Summary: the planned delete step-E catch reads the global $@ repeatedly after a raw eval instead of capturing it into a lexical first, which the Perl best-practice guide warns can be clobbered or missed when falsy; otherwise consistent

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/plan-reviews/implementation/92a829467744-1790806900/best-practice.md`

### Improvements Review

**State**: findings

Summary: the plan's two delete swap-test cases both replace the directory and so prove only the identity check, leaving a blocker added inside the same directory at the final re-check untested; re-aim one case at no extra cost. The docs step also leaves a hash refresh conditional although two of its three docs are known to be hash-tracked

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/plan-reviews/implementation/92a829467744-1790806900/improvements.md`

### Robustness Review

**State**: findings

Summary: one commit lands knowingly red tests against a green-every-commit rule; a validate-path catch-all in the consistency validator stringifies the broken-tree object, so validate exits 255 or downgrades the breach to an unreadable violation; delete's first commit needs the task-shaped test that is only added two commits later; delete's blocker scan skips dot-named entries, so hidden links, unreadable directories or nested tasks reach remove_tree after the branches are gone

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/plan-reviews/implementation/92a829467744-1790806900/robustness.md`

### Misalignment Review

**State**: findings

Summary: phase-file reads in task-context inference hand-roll the O_NOFOLLOW/O_NONBLOCK/-f-on-handle open that CWF::Common::read_regular already provides, mtime included; plus a stale private-name comment in the TaskPath tests and a hedged hash-refresh step

Report: `implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.2-bugfix-task-tree-rules-resolution-gate-and-delete/plan-reviews/implementation/92a829467744-1790806900/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Eight commits in the planned order, plus one for review fixes. Deviations are listed
per step in `f-implementation-exec.md`.

## Lessons Learned
The plan said the installed git hook copy lived outside git; it is tracked. Verify such
claims with `git ls-files`, so an owner step is planned rather than found.
