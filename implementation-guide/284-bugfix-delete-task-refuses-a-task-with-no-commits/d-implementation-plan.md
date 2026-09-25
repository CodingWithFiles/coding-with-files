# delete-task refuses a task with no commits - Implementation Plan
**Task**: 284 (bugfix)

## Task Reference
- **Tracker ID**: internal-284
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/284-delete-task-refuses-a-task-with-no-commits
- **Template Version**: 2.1
- **Review Anchor**: 3a7276842eaa2f89fb69af1d49014e3939f5fc4c
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement `c-design-plan.md` D1–D3: Check 8 in
`.cwf/scripts/command-helpers/task-workflow.d/delete` answers "merged" from main's
history of the task directory, unconditionally; Check 9's range read fails closed.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/task-workflow.d/delete` — Check 8 rewritten (D1, D2);
  Check 9's `git log` pipe replaced by `capture_git` with exit-status check (D3).

### Supporting Changes
- `t/task-workflow-delete-merged.t` — new; FR1–FR5 cases (enumerated in
  `e-testing-plan.md`). A separate file from `t/task-workflow-delete-stack.t`, which
  stays unedited (AC3) and is about the stack, not the merged decision.
- `.cwf/security/script-hashes.json` — refresh the sha256 of the entry whose path is
  `.cwf/scripts/command-helpers/task-workflow.d/delete` (recorded mode `0500` unchanged), same commit as the source edit, per
  `.cwf/docs/conventions/hash-updates.md` § How. Pre-refresh verification: `git log
  --oneline <last-hash-set-commit>..HEAD -- .cwf/scripts/command-helpers/task-workflow.d/delete`
  shows only Task 284's edit.

No symbol is deleted.

## Implementation Steps
### Step 1: Red first (AC2)
- [ ] Write `t/task-workflow-delete-merged.t` with the FR1 cases (zero-commit task on
  main's tip; zero-commit task with main moved past it).
- [ ] Run it against the unmodified helper; record the failures (Check 8's "already
  merged" refusal) for `g-testing-exec.md`.

### Step 2: One checked repository top, before Check 7
- [ ] Add `git_failed($what, $code, $detail)` returning the cause as text, from
  `capture_git`'s three return values: `-1` → "could not run git ($detail)", `-2` →
  "git did not exit normally" plus "(signal $detail)" when `$detail` is defined (it is
  undef when only the pipe close failed), otherwise "git $what exited $code". Used by every
  new refusal below.
- [ ] Replace Check 7's unchecked backtick `rev-parse --show-toplevel` with one
  `capture_git` call (stderr inherited), refusing on failure, and `abs_path` it once
  into `$top_rp`. Check 7 uses `$top_rp` where it used `$self_rp`; Check 8 reuses it.
  Behaviour change, noted in the commit: an unreadable git now refuses at Check 7
  rather than at Check 8's `branch_exists`, which refused in the same condition.

### Step 3: Check 8 (D1, D2)
- [ ] Hoist Check 8 out of `if ($task_branch_present)`; keep the `branch_exists`
  undef-refusal where it is (Check 9 still needs it).
- [ ] Repo-relative task directory: `abs_path($full_path)` must sit strictly under
  `$top_rp` (`index($rdir, "$top_rp/") == 0`), else refuse (cannot tell).
- [ ] `capture_git({ chdir => $top_rp }, '--literal-pathspecs', 'rev-list', '--reverse',
  'refs/heads/main', '--', $rel)` with stderr inherited.
- [ ] Three-way outcome: non-zero → cannot-tell refusal with `git_failed`; empty →
  continue; non-empty → merged refusal citing the first line when it matches
  `\A(?:[0-9a-f]{40}|[0-9a-f]{64})\z`, cannot-tell wording otherwise.
- [ ] Remove the ancestry test and the "merged but its commit could not be resolved"
  branch.

### Step 4: Check 9 (D3)
- [ ] Replace the `open(my $lfh, '-|', 'git', 'log', '-z', …)` read with
  `capture_git({}, 'log', '-z', '--format=%H%x00%s',
  "$baseline_sha..refs/heads/$task_branch")` — the branch qualified, as `main` is in
  Check 8, so a same-named tag cannot empty the range (Check 6 has already validated
  the name with `check-ref-format`). Non-zero → refuse with `git_failed`. The `-z`
  split below is unchanged.

### Step 5: Green and hashes
- [ ] Remaining `t/task-workflow-delete-merged.t` cases pass; FR1 cases now pass.
  Beyond FR1–FR5's ACs these must include the cases the design says are closed, which
  `e-testing-plan.md` must enumerate:
  - a tag named `main` on an older commit, the task merged after it → refused;
  - a tag named after the task branch at its baseline, the branch carrying a
    non-checkpoint commit → refused without `--force`;
  - the task directory reached through a symlinked `implementation-guide` / cwd →
    merged task still refused;
  - a task directory whose realpath is outside the repository top → refused;
  - no `refs/heads/main` → refused (exit 128);
  - Check 9's read failing (the task-branch tip's object removed from the fixture's
    object store after the baseline check can pass) → refused.
- [ ] `prove -r t/` green.
- [ ] Pre-refresh verification; `sha256sum` the helper; update its entry;
  `chmod 0500` the helper; `cwf-manage validate` OK.

## Code Changes
### Before (Check 8, `.cwf/scripts/command-helpers/task-workflow.d/delete:198-207`)
```perl
if ($task_branch_present) {
    my $rc = run_quiet('git', 'merge-base', '--is-ancestor', $task_branch, 'main');
    if ($rc == 0) {
        my ($sha, $code) = capture_git({ stderr => 'discard' }, 'rev-parse', $task_branch);
        die_err("task is merged to main but its commit could not be resolved; …") if $code != 0;
        chomp $sha;
        die_err("task already merged to main (squash commit $sha); archaeological main is immutable — …");
    }
}
```

### After (shape)
```perl
# Merged means a commit on main touches the task directory. Not branch ancestry: a
# branch with no commits sits on main's tip and is trivially an ancestor (Task 284).
{
    my $cannot = sub { die_err("cannot determine whether task $num is merged to main ($_[0]) — refusing to delete") };
    my $rdir = abs_path($full_path);       # $top_rp: one checked read, before Check 7
    $cannot->('task directory is not inside the repository')
        unless defined $rdir && index($rdir, "$top_rp/") == 0;
    my $rel = substr($rdir, length($top_rp) + 1);
    my ($out, $code, $detail) = capture_git({ chdir => $top_rp }, '--literal-pathspecs',
                                            'rev-list', '--reverse', 'refs/heads/main', '--', $rel);
    $cannot->(git_failed('rev-list', $code, $detail)) if $code != 0;
    if (length $out) {
        my ($first) = split /\n/, $out;
        $cannot->('git rev-list printed no object name')
            unless $first =~ /\A(?:[0-9a-f]{40}|[0-9a-f]{64})\z/;
        die_err("task already merged to main (commit $first); archaeological main is immutable — see .cwf/docs/glossary.md#archaeological-main");
    }
}
```
`abs_path` and `capture_git` are already imported; `run_quiet` stays in use (Checks 6,
9, cleanup).

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ concerns? No.
- [ ] **Risk**: isolation needed? No.
- [ ] **Independence**: separable parts? No.

No signals triggered.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Plan Review — implementation

Plan revision reviewed: `f80147569a03933f861ba09185437974e05be122`
Run key: `f80147569a03-1790356712`

### Security Review

**State**: findings

Summary: the rewritten unmerged-work git log range uses the bare task branch name, so a same-named tag at or behind the baseline empties the range and lets a branch with real commits be force-deleted; qualify it as refs/heads/<branch>

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/plan-reviews/implementation/f80147569a03-1790356712/security.md`

### Best-Practice Review

**State**: findings

Summary: the new repo-top lookup in delete-task's merged check still discards git's stderr, so on failure the refusal shows only an exit code, unlike the other two new git calls

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/plan-reviews/implementation/f80147569a03-1790356712/best-practice.md`

### Improvements Review

**State**: findings

Summary: minimal plan overall; the new merged check works out the repository top a second time, checked, alongside an older unchecked copy about 30 lines earlier — one checked copy could serve both (optional, widens the edit slightly)

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/plan-reviews/implementation/f80147569a03-1790356712/improvements.md`

### Robustness Review

**State**: findings

Summary: tests for the fail-open and cannot-tell cases the design says are closed (tag named main, task dir outside repo top, missing main ref, Check 9 git failure) are not planned anywhere yet; fork/signal failures are reported as "exited -1/-2" with the cause discarded

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/plan-reviews/implementation/f80147569a03-1790356712/robustness.md`

### Misalignment Review

**State**: findings

Summary: the delete helper is again cited by short non-repo-relative paths, which wasted a source-history slot a third time; advisory: the rewritten merged check re-derives the git top-level that the worktree check already reads unchecked, so one checked read could serve both

Report: `implementation-guide/284-bugfix-delete-task-refuses-a-task-with-no-commits/plan-reviews/implementation/f80147569a03-1790356712/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 284
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 1–5 executed; Step 3's Check 8 was rewritten three times during exec review.
Also changed beyond the plan: `.cwf/lib/CWF/Versioning.pm` (new `main_branch`
accessor, `tag_at` uses it) and `t/task-workflow-delete-stack.t` (one fixture line).

## Lessons Learned
The plan listed the hash refresh as a single step; in practice the helper's hash was
refreshed after every round, and each refresh needed the per-file pre-refresh check.
