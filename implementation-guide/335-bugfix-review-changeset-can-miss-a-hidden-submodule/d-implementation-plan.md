# Review changeset can miss a hidden submodule - Implementation Plan
**Task**: 335 (bugfix)

## Task Reference
- **Tracker ID**: internal-335
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/335-review-changeset-can-miss-a-hidden-submodule
- **Template Version**: 2.2

## Goal
Implement c-'s decisions D1 to D6: the submodule rule in `capture_git`, the check for a submodule
git left unstaged, and advice that works.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends a little Efficient (two small functions, one more git call in
  `cwf-seal work` and a v2.1 round) and buys Correct: no setting can hide a change from review
- **Expected size**: 80
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Common.pm` - `capture_git` adds the option (D1); `status_records` gets
  `--ignore-submodules=none` (D3)
- `.cwf/lib/CWF/Seal.pm` - `unstaged_submodules` and `submodule_advice` (D4, D5); the closure
  gate's "commit it" route uses the advice
- `.cwf/scripts/command-helpers/cwf-seal` - the D4 stop; the staged check through `capture_git`
- `.cwf/scripts/command-helpers/security-review-changeset` - the dirty note through
  `CWF::Common::capture_git`; the advice in the `uncommitted` refusal; the D4 stop in a v2.1 round
- `.cwf/scripts/cwf-manage` - `--ignore-submodules=none` in `dirty_records` (D3)

### Supporting Changes
- `.cwf/security/script-hashes.json` - the five files' hashes, in the same commit
- `docs/conventions/perl.md` - one sentence in "Capturing git"
- `t/hidden-submodule.t` - new: the helpers against each setting
- `t/common.t` - where `capture_git` puts the option

## Implementation Steps
### Step 1: Failing tests first
- [ ] Write `t/hidden-submodule.t` (cases in e-) and run it on today's code. Record in f- which
      cases fail; those are the defect. The no-setting answers it records are AC3's baseline.
- [ ] Save `cwf-manage validate`'s output, for AC8.

### Step 2: The rule (D1, D2, D3)
- [ ] `capture_git`: step over git's own options, then add the option after the command's name.
      The options with a separate value are one pattern: `-c`, `-C`, `--git-dir`, `--work-tree`,
      `--namespace`, `--config-env`, `--attr-source`. The comment says which commands get it, that
      a caller's own value wins, and that a new option with a separate value joins the pattern.
- [ ] `status_records` and `dirty_records`: `--ignore-submodules=none`.
- [ ] `cwf-seal`: the staged check. Its exit code is 0, 1, or a failure that prints a `cwf-seal:`
      message through `git_failed`, says nothing was committed and exits 1.
- [ ] `security-review-changeset`: the dirty note, keeping `@NO_HOOKS` and dropping git's messages.

### Step 3: The check and the advice (D4, D5)
- [ ] `CWF::Seal::unstaged_submodules($root, @specs)` and `submodule_advice($root, @paths)`.
- [ ] `cwf-seal work`: call the check after staging, over the phase's specs and each `--add` path
      as `:(top,literal)<path>`. On a hit, name the paths, add the advice and "then run this
      again", say nothing was committed, exit 1.
- [ ] `security-review-changeset`: after `assemble_rules` and before the exclusions reset
      anything, when the round has no seal chain, call the check over `:(top)` and the active
      rules' specs. The check and the advice take `$wt_top`, the worktree under review. On a hit,
      the same, ending in "run this again", exit 1.
- [ ] Both callers: a check that fails stops too. It prints its error with the helper's prefix,
      says nothing was committed (or no round was opened) and exits 1. The test is the `eval`'s own
      success, `eval { @moved = …; 1 } or …`: an empty list also means "none moved".
- [ ] The `uncommitted` refusal and the closure gate's route put the advice before their own
      `cwf-seal work` step.

### Step 4: Documentation, hashes, checks
- [ ] `docs/conventions/perl.md`: the sentence.
- [ ] Before refreshing a hash, confirm that the last commit to touch each file left it matching
      its recorded hash (`.cwf/docs/conventions/hash-updates.md`). Refresh and restore the
      recorded modes.
- [ ] `t/hidden-submodule.t`, then the full suite in parallel, and `cwf-manage validate`
      compared with Step 1's output.
- [ ] AC6: remove the option from each place that carries it, one at a time in a scratch copy,
      and see a test fail.

## Code Changes
### Before
```perl
sub capture_git {
    my ($opt, @args) = @_;
    return capture_cmd($opt, 'git', @args);
}
```

### After
```perl
my $GIT_VALUE_OPT = qr/\A(?:-[cC]|--(?:git-dir|work-tree|namespace|config-env|attr-source))\z/;
sub capture_git {
    my ($opt, @args) = @_;
    my $i = 0;
    $i += $args[$i] =~ $GIT_VALUE_OPT ? 2 : 1 while $i < @args && $args[$i] =~ /\A-/;
    splice @args, $i + 1, 0, '--ignore-submodules=untracked'
        if $i < @args && $args[$i] =~ /\A(?:diff(?:-tree|-index|-files)?|log|show)\z/;
    return capture_cmd($opt, 'git', @args);
}
```

In `CWF::Seal`:
```perl
sub unstaged_submodules {
    my ($root, @specs) = @_;
    my @f = split /\0/, _git({ index => 1 }, $root, 'diff', '--ignore-submodules=dirty', '--raw', '-z',
                             '--no-renames', '--', @specs);
    my @moved;
    while (my ($meta, $path) = splice @f, 0, 2) {
        my ($old, $new) = $meta =~ /\A:([0-7]{6}) ([0-7]{6}) / or die "git diff --raw output unreadable\n";
        push @moved, $path if $old eq '160000' && $new eq '160000';
    }
    return sort @moved;
}

sub submodule_advice {
    my ($root, @paths) = @_;
    return '' unless List::Util::any { !-l "$root/$_" && -e "$root/$_/.git" } @paths;
    return 'for a submodule, commit or put away the changes inside it, and if git still leaves its new'
         . ' commit unstaged, run git add -f -- <path>; then ';
}
```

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

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All steps done. The two stops became one function, `submodule_refusal`, in the fix round.

## Lessons Learned
A stop written out twice in the plan was still two copies in the code; the plan was the place to see it.
