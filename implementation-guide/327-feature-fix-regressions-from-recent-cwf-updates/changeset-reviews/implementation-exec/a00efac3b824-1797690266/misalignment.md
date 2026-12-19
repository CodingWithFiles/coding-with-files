<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 327
     Window start: a00efac3b824fa7ac63b3ed6290536691dea956a   Run key: a00efac3b824-1797690266
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: no — the remaining findings are one-line polish on round-2 fixes; security, robustness and privacy are clean; reversal: none
- misalignment-1: applied — minor; at the round limit: the read-back failure uses `CWF::Common::git_failed`; made after the checkpoint commit as g-'s work, which g- reviews (Correct)

## Misalignment review: Task 327, implementation-exec (round after aade6e6a16c4-1797689810)

**Degradation in the alignment set.** The header shows `defects: 1`. The `applies-when` for `central-template-pool` was cut short; `dropped: 0`. That entry covers phase sets and templates. This changeset touches neither, so the cut-short condition does not affect this review.

**Prior round.** I read the preserved report, and its marker names the misalignment lens. Its one finding was that `_closed_by_squash` read the j- status with its own regex. That is fixed: `Seal.pm:739` now calls `CWF::TaskState::status_of_lines`, the same at-commit reader `cwf-exec-size:136` and the v2.1-to-v2.2 migration use.

**Checks that found nothing:**
- **Hash entries** (`.cwf/docs/conventions/hash-updates.md`): all three edited files tracked in `script-hashes.json` have refreshed entries in the same diff.
- **`Seal.pm`, `_closed_by_squash`:** `List::Util::any` is already imported and used at lines 68 and 850. `CWF::TaskState` is already called throughout the module. `split /^/m` matches `cwf-checkpoint-commit:265`. It brings in no new dependency or idiom.
- **`ActiveHours.pm`:** replacing the `// (... ? ... : next)` form with a statement-modifier `//=` and `next unless defined` breaks nothing in `docs/conventions/perl.md`.
- **`cwf-checkpoint-commit`:**
  - The subject is now built once with `CWF::TaskLayout::checkpoint_subject` and reused for the read-back comparison. That removes the second copy the previous round had.
  - Dropping `$stem // $letter` is safe: `$wf_file` comes from `of_phase`, and `phase_closed` at line 111 already depends on the same name resolving.
- **Other entries:** `git-path-output.md` does not apply, because `log -1 --format=%s` emits no paths. Nothing else in the set applies to these lines.

## Findings

1. **The read-back failure message formats the `capture_git` code by hand instead of using `CWF::Common::git_failed`**
   `cwf-checkpoint-commit:243-246` (the new block in the diff) takes `($head_subject, $log_code)` from `CWF::Common::capture_git`. It then prints `git log exit $log_code` and drops the third return value, the detail.

   The project already has a helper for exactly this: `CWF::Common::git_failed` (`Common.pm:313-319`), "the cause of a failed capture_git, from its three return values". Around 20 call sites use it, including `PhaseSetHistory.pm:500` for `log`, `cwf-manage` and `task-workflow.d/delete`.

   It also handles the two codes this message gets wrong:
   - `-1` (git could not be run) reads as "could not run git (<detail>)", not "exit -1".
   - `-2` (killed by a signal) names the signal.

   Fix: take the third return value and write `... could not be read back (" . CWF::Common::git_failed('log', $log_code, $log_detail) . ")`.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the checkpoint helper's new subject read-back reports a git failure as a raw exit code instead of using the shared git_failed formatter, misreporting fork failure and signals
```