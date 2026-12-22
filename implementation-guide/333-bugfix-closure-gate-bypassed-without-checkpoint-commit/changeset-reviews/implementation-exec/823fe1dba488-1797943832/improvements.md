<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 333
     Window start: 823fe1dba488729cd70a80ed0a49b6a6a55cff21   Run key: 823fe1dba488-1797943832
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; the constant is gone, and the unborn-branch tests still pass (Simple)
- improvements-2: applied — minor; HEAD's copy is read once per file (Efficient)
- improvements-3: applied — minor; the index list already held is filtered instead (Efficient)
- improvements-4: declined — minor; c- chose to keep phase_closed for the caller that needs only the commit. One line (Simple)
- improvements-5: declined — minor; each is a second copy, below the rule of three, and sharing them would change a test this task does not touch (Simple)

# Improvements review: Task 333, implementation-exec (first round)

## What I checked
I read the whole changeset, then the code it touches or could reuse:
- `CWF::Seal`, `CWF::Common`, `CWF::TaskPath`, `CWF::TaskLayout`, `CWF::TaskState::keeps_rounds`
- `ArtefactHelpers::git_with_lock_retry`, `cwf-privacy-check`, `cwf-checkpoint-commit`
- the test helpers in `t/lib/CWFTest/`, and the sibling tests

I had no way to run anything, so no finding below was tested by execution.

## Conclusion
Reuse is good where it matters.
- The commit-time check and the closed reading share one function, `commit_closed_refusal`, which goes through the existing `closure`.
- The squash check reuses `verify_squash`. `_checkpoints_branches`, `_untracked` and `_untracked_refusal` were extracted from existing code, not copied.
- `_j_masked_same` was generalised, not duplicated. `first_v22` and `paths_differing_from_head` gained an optional argument instead of a twin.
- `cwf-commit-closure-check` repeats about ten lines of `cwf-privacy-check`'s start-up (`broken`, verify, find the root). That is only the second instance, so I do not propose extracting it.

**Size:** the d- plan expected 310 lines, with about 150 in `CWF::Seal`. The changeset header counts 564 production lines. The commit-judgement section of `Seal.pm` alone is over 200 lines. I found no large block to cut. The findings below are small.

## Findings

1. **The hard-coded empty-tree id is not needed**
`./.cwf/lib/CWF/Seal.pm:952` and `:982-983`. `_commit_refusal` passes `$head // $EMPTY_TREE` to `git diff --cached`. By git's documented behaviour, `diff --cached` with no commit compares against HEAD, and shows every staged change when HEAD is unborn. Dropping the argument and the `$EMPTY_TREE` constant should give the same result, with one less magic SHA-1 value. The unborn-branch cases in `t/commit-closure.t` (TC-22, TC-27) would confirm it.
Grade: Simple, minor

2. **`_format_refusal` reads the same HEAD blob twice for each staged phase file**
`Seal.pm:1101-1102`. It calls `_blob($root, $head, $path)` to test existence, then `_version_at`, which calls `_blob` again on the same path. Each `_blob` is two git processes (`ls-tree`, then `cat-file`), so every staged phase file that exists at HEAD costs four where two would do. This runs on ordinary work commits, which have a 0.2 s budget. Fix: keep the first result (`my $was = _blob(...)`) and pass it to `CWF::WorkflowFiles::template_version_of_text`. `_version_at` (`:1010`) then has one caller left and can be inlined.
Grade: Efficient, minor

3. **`_checkpoint_refusal` lists the index again for paths it already holds**
`Seal.pm:1119` reads the whole index into `@index`. `$unheld->(@specs)` at `:1164` then runs `git ls-files` again, only for the phase file and its review directory. The code already has a plain prefix test for that set, at `:1157`. Filtering `@index` with the same test and `!$held{$_}` saves a git process and states the record set once. The second call, `$unheld->(@work)` at `:1170`, must stay, because its pathspecs carry excludes.
Grade: Efficient, minor

4. **`phase_closed` is now a wrapper with one production caller**
`Seal.pm:722-725`. Its only remaining caller is `./.cwf/scripts/command-helpers/cwf-checkpoint-commit:111`. `control` and `t/phase-closed.t` already call `phase_close_state`. That caller could write `($closed) = CWF::Seal::phase_close_state(...)`, and the wrapper and its comment could go. What it loses: the scalar-returning name, which c- chose to keep, so this reopens a small design decision. Prose elsewhere that names `phase_closed` would need updating.
Grade: Simple, minor

5. **The new test copies two fixtures that already exist**
   - `round()` in `./t/commit-closure.t` is nearly the same as `round()` at `./t/seal-closure.t:51-62`: same key format, directory, `compose_round` arguments and report stubs. The new one only adds the seal call.
   - The install block (copy the helpers, remove and re-lay the dispatcher, copy the rules, hash `.cwf/lib`, the rules and the helpers, then `write_hashes`) repeats `./t/privacy-commit.t:63-86`.

   `./t/lib/CWFTest/GitHooks.pm` already holds `install_dispatcher`, `copy_tree` and `write_hashes`, so a "hash everything `verify_running` reads" helper fits there. Each is only the second close copy, so leaving them is defensible. The hashing block is the better one to share, because both tests must change together if `verify_running` starts reading another directory.
Grade: Simple, minor

```cwf-review
state: findings
findings: 5
summary: Reuse is sound and all five findings are minor: an unneeded hard-coded empty-tree id, a HEAD blob read twice per staged phase file, a repeated index listing, a closed-phase wrapper with one caller left, and test fixtures copied from two sibling tests
```