<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 334
     Window start: 23f493a8bdd30d58d69337b1796ed902884b751d   Run key: 23f493a8bdd3-1797952600
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; D8, first row; the exit codes for a missing file and a missing scope were measured (Correct)
- robustness-2: applied — minor; D8 states the rule per function, and D4 points to it (Correct)
- robustness-3: applied — minor; Data Flow step 3 says a stored listing means the checks passed, and D8 makes an unusable check a failure (Correct)
- robustness-4: applied — minor; the config is reused only when its text is the same, so file times no longer matter (Correct)

I reviewed `./implementation-guide/334-bugfix-speed-up-phase-close-and-test-runs/c-design-plan.md` for robustness, plus the two late edits to `b-requirements-plan.md`. I checked them against:
- the code the design changes: `CWF::Seal`, `CWF::PhaseSetHistory`, `CWF::TaskState`, `CWF::Validate::Workflow`, `CWF::WorkflowFiles` and `CWF::Common`
- `capture_cmd` in `CWF::IO`
- the process-wide variables under `.cwf/lib/CWF/`

I ran no tests, `validate` or timings. I did not recompute the call counts in Constraints, and I did not read the supplied source histories. No conclusion here depends on either.

**What holds up**
- The lifetime of `reads` (one `validate` call, dropped on return, never passed to the close's gates) is sound.
- So are D1's key, D1's refusal to keep the `--show-toplevel` fallback, and the rule that only `start => 0` contexts are shared.
- I found no process-wide git answer missing from D4.

**The b- edits**
- The Baseline text settles my previous finding. `git diff` shows `.cwf` and `.githooks` are identical at `172d042a` and `09afcf2e`, as it says.
- The reworded FR2 and NFR4 acceptances can be tested.

The weak point is failed git calls. The design's Data Model says "Each function stores only on success", but several of these functions turn a git failure into an ordinary-looking answer. That answer would then be stored.

## Findings

1. **A failed `git config` would be stored as "signing not required" for the whole `validate`**
   - **Where:** Data Model (`level`), D2, and the sentence that a failure "dies or returns before the store".
   - **What is wrong:** `Seal::level` reads config through `_cfg` (`Seal.pm:190`), which returns undef for any non-zero exit. "Not set" (exit 1), "could not run" (-1 or 127) and "killed" (-2) all look the same.
     - If the one global read of `cwf.reviewSigning` fails, `level` returns `'default'` normally. The design would store that as a success.
     - `records` then skips `verify` for every seal, because it checks signatures only when the level is `required`.
     - Today each phase file asks again, so one failure affects one answer. With `reads` it turns signature checking off for the rest of the run, silently. That breaks NFR4.
     - The `local`/`worktree --list` read has the same fault: `// ''` hides a repo-local signing override.
   - **Fix:** Add to the design that `level` accepts only exit 0 and the "not set" exit as answers, and dies on anything else before storing. Check which exits git gives for a missing config file or scope, so a normal machine is not refused. Add the NFR4 fail-once test for `level` with signing required.

   Grade: Correct, important

2. **Other kept answers also hide a git failure, so "stores only on success" is not enough**
   - **Where:** D3, D4's row for `$ctx->{judged}`, Data Model.
   - **What is wrong:** D4 removes stored failures from `%memo` and `%first`, but not from these:
     - **`Seal::records`.** `_round_problem` turns a failed `cat-file` into "the round file cannot be read". A failed j-range read becomes a seal problem. A `verify-commit` that could not run becomes "signature does not verify". Each marks the seal as failing, and the list is kept in `judged`. D4 says this "Stays" with no caveat. Because `reads` now shares the context, one failure reaches every later phase file of that chain, not just one. A waiver seal wrongly marked failing also no longer resets the round count.
     - **`_migration_commit_why`.** The final `show $sha^:…` returns `not-the-migration-commit` for any non-zero exit. D3 would keep that for every record of the tree, reporting tampering where git merely failed.
   - These fail closed, so the harm is false violations with a misleading cause. NFR4 still forbids it.
   - **Fix:** State the rule per function. An exit that means "absent" or "bad signature" is an answer and may be kept. Could-not-run, killed or an unexpected exit is returned but not stored: `records` does not keep a list containing such a seal, and `_migration_commit_why` returns `git-failed`. List both in D4.

   Grade: Correct, minor

3. **The design does not say whether the repository probe is reused**
   - **Where:** D5 rows 1 and 2, Component Overview ("the checks on the repository"), Data Model.
   - **What is wrong:** D5 treats "repository checks" as a reused answer, but `reads` has no entry for them. `origin` runs `_probe_repo` (up to six git calls) before the listing, once per task context.
     - If the probe still runs on a history hit, whole-repository calls grow with the number of tasks, against FR1's doubling test.
     - If a history hit skips it, one probe result covers the run. That probe reads some failures as clean: a failed `--is-shallow-repository`, `--absolute-git-dir` or promisor `config` read falls through as "can be checked".
   - **Fix:** Say that a stored history listing implies a passed probe, so neither is asked again. Make a probe call that gives no usable answer a refusal, so an unknown state is never stored as checkable.

   Grade: Correct, minor

4. **The config file identity needs sub-second times**
   - **Where:** D4, `$_config_cache` row; D5, "A file edited".
   - **What is wrong:** The key is device, inode, size, change time and modification time. Perl's built-in `stat` gives whole seconds. A same-length in-place edit, such as a round limit changed from `3` to `4`, within the same second gives the same key and returns the old config. FR2's edit-then-check test does exactly this in one process, so it could fail intermittently, or be written with a different length and miss the case.
   - **Fix:** Specify `Time::HiRes::stat` (core, and the module is already used in `CWF::IO`), taken before the read. Have the test make a same-length in-place edit.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 4
security: 1
summary: A failed git config read looks like "signing not required" and would now be stored for the whole validate run, silently skipping seal signature checks; other kept answers also hide git failures, repository-probe reuse is unspecified, and whole-second file times can miss a quick config edit
```