<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 334
     Window start: 1f7211facad5147b73e01f3187d19e79fb6114a3   Run key: 1f7211facad5-1797954036
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; `config_unset` is gone. For this read, which covers all scopes, `CWF::Upstream`'s rule is the right one, as improvements-1 measured, and `_probe_repo` now follows it (Correct)
- misalignment-2: applied — minor; `pinned_git` is not changed, as c- says (Simple)

I checked the plan against its design (c-), the alignment set and the code it names: `Common.pm`, `Seal.pm`, `PhaseSetHistory.pm`, `WorkflowFiles.pm`, `IO.pm`, `CommittedStore.pm`, `Upstream.pm`, and the test fixtures.

**Alignment set.** The header shows `defects: 1`: the `applies-when` of `.cwf/docs/abstractions/central-template-pool.md` is truncated. The visible part does not apply to this plan, as no template or phase set changes. Nothing was dropped.

**Conventions that apply**
- `.cwf/docs/conventions/hash-updates.md`: followed. Each step refreshes hashes in its own commit, after the pre-refresh check.
- `.cwf/docs/conventions/shell-hygiene.md`: followed.
- `docs/conventions/perl.md`: followed. The JSON decode stays in `CWF::IO`.
- `docs/conventions/git-path-output.md`: no conflict. The new config read lists keys, not paths.

**Reuse**
- `reads` follows the existing memo-by-argument pattern, and `limit_decision` already takes named options.
- `config_unset` has several callers in the plan, so it is not a single-callsite abstraction.
- `ScrubFixtures.pm` duplicates nothing in `CWFTest::Fixtures` that I could find.
- `--show-scope` (git 2.26) sets no new minimum version: `find_git_root` already uses `--path-format`, which as far as I recall needs a later git. I did not check that against git's release notes.

**Coverage.** I read the source files as they stand now and did not open the seven source-history artefacts. No finding here depends on history. I ran no tests, as instructed.

## Findings

1. **"The one test for not set" leaves out an identical read in `CWF::Upstream`**
   - Where: Files to Modify, `Common.pm` (`config_unset`); Step 1, `_probe_repo`.
   - What: `./.cwf/lib/CWF/Upstream.pm:168-174` runs the same partial-clone `git config --get-regexp` with the same pattern as `_probe_repo`, and has its own rule: any exit 1 means "not set". That is the reading Step 1 calls wrong, because git also exits 1 for a config file it cannot open. After this task the same question would have two rules in two modules, and the plan's description of `config_unset` would be untrue.
   - Do: make `Upstream.pm` use `config_unset` too. Its `_git` wrapper would have to pass the stderr option through. Better, move the partial-clone question into one sub in `Common.pm` that both modules call. If it is left out on purpose because nothing keeps that answer, say so and drop "the one test".

   Grade: Correct, minor

2. **`pinned_git` changes here, but the approved design says it stays as it is**
   - Where: Files to Modify, `Common.pm`.
   - What: c- "Existing code" says `capture_git` and `pinned_git` "stay as they are". The plan gives `pinned_git` a new optional leading hash and does not mention the difference. It models the hash on `Seal::_git`, whose keys (`loud`, `status`, `xdg`, `index`) are private to that module. `pinned_git` is documented as following `capture_git`'s contract, and `capture_git` already has the key needed, `stderr => 'capture'`.
   - Do: state the departure from c- in the plan. Name `stderr` as the only accepted key, spelt as in `capture_git`, so no third option vocabulary appears. Update the comment above `pinned_git`, which says stderr is discarded.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: The plan's single "git config not set" test skips an identical partial-clone read in the Upstream module that keeps the faulty rule, and it changes the shared pinned git helper although the design says that helper stays as it is; both minor.
```