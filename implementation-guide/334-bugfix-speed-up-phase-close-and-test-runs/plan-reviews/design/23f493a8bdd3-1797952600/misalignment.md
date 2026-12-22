<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 334
     Window start: 23f493a8bdd30d58d69337b1796ed902884b751d   Run key: 23f493a8bdd3-1797952600
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; D2 says how `reads` relates to `seals`, and the Data Flow names `_at_limit` and `_round_count` (Simple)
- misalignment-2: applied — minor; Constraints now covers every `.cwf/` file the task edits (Correct)
- misalignment-3: applied — minor; what names a split file follows the subtests, and only subs with no equal in `CWFTest::Fixtures` move. `t/security-review-changeset.t` is no longer split (Correct)
- misalignment-4: applied — minor; `isolate_git` is the home, and `t/security-review-changeset.t` starts to call it (Simple)

# Misalignment review: design plan, task 334 (first round)

## What I checked

- **Reuse of existing patterns.** The plan's precedents are real: `Seal::records` keeps its answer on the context, and `PhaseSetHistory::_check` hands `%memo` down. `%first` is already passed to `_migration_commit_why`. No existing helper already caches git answers or identifies a file by `stat`, so D1, D2 and D4 do not duplicate one.
- **`cwf-manage`'s own `find_git_root`.** It is a separate copy that keeps nothing, so D1's "only place that keeps it" holds.
- **D4's table.** I listed the process-wide variables under `.cwf/lib/CWF/` and found no kept git answer that the table misses.
- **Plan-time heuristics.** Every `reads` slot has a named writer and reader. There is no knob without an operator and no unused extension point.
- **D7.** It matches the split between `CLAUDE.md` (this project) and the shipped `shell-hygiene.md`.
- **The two edits to `b-requirements-plan.md`** (how to build the baseline; where each answer is tested). They are consistent with the design and with project conventions. No finding.

**Limits of the inputs.**
- The alignment set reports one defect: the `applies-when` of `.cwf/docs/abstractions/central-template-pool.md` is truncated. As far as it can be read, it covers templates and phase sets, which this plan does not change.
- Three source histories were refused for their path shape. My findings do not depend on them; I read the current files.

The architecture is aligned with the code. The four findings below are small gaps in the plan.

## Findings

1. **`limit_decision` already has an option for handed-down answers, and the plan does not mention it**

   Where: D2, "Changed signatures" and "Data Flow" step 2.

   `limit_decision` already accepts `seals => $recs`, and `Seal::_closure` uses it to pass records it has read. The plan adds `reads =>` beside it without saying how the two relate. A reader will find two ways to give one function answers already known.

   Step 2 also says `limit_decision` passes `reads` to `Seal::task_context` and `Seal::level`. Those calls are in `_round_count`, reached through `_at_limit`; both take positional arguments and need the new one too. "Existing code" says five functions change, while "Changed signatures" lists four.

   Fix: add one sentence on why `seals` does not serve here. The likely reason is that the shared history listing sits below it, and that `_round_count` turns an uncommitted task into zero rounds. State that `seals`, when given, means `reads` is not consulted. Name `_at_limit` and `_round_count` in the path.

   Grade: Simple, minor

2. **The hash-tracked list leaves out files this design changes**

   Where: Constraints, last bullet, which names only `CWF::Seal`, `CWF::PhaseSetHistory` and `CWF::TaskState`.

   `.cwf/security/script-hashes.json` also records these files, all changed by the design:
   - `.cwf/lib/CWF/Common.pm` (D1)
   - `.cwf/lib/CWF/WorkflowFiles.pm` (D4)
   - `.cwf/lib/CWF/Validate/Workflow.pm` (D2)
   - `.cwf/docs/conventions/shell-hygiene.md` (D7)

   Under `.cwf/docs/conventions/hash-updates.md`, each needs its hash refreshed in the same commit as its edit. An implementation plan that copies this list would miss four.

   Fix: list all seven, or say "every `.cwf/` file this task edits".

   Grade: Correct, minor

3. **Splitting the test files leaves behind things keyed by file name, and may copy existing fixtures**

   Where: D6 step 2.

   - `t/lib/CWFTest/IOExempt.pm` has two exemptions keyed `t/security-review-changeset.t`, for the signal case's `open(STDOUT…)` and `open(STDERR…)`. If that subtest moves, the entry must move with it. Otherwise `t/test-suite-io.t` reports `exemption_unused` for the old name and unexempted calls in the new file.
   - Comments in `.cwf/lib/CWF/ArtefactHelpers.pm` (line 284) and `.cwf/scripts/command-helpers/security-review-changeset` (line 1804) say a behaviour is pinned by `t/security-review-changeset.t`. They go stale if those cases move, and both files are hash-tracked. `docs/conventions/design-alignment.md` asks for a reference audit when a named artefact is renamed.
   - "Helper subs move to one module each" would promote thin local wrappers into shared modules. `put` only calls `CWFTest::Fixtures::write_file`. `git_in` and `git_out` cover the ground of `git_must` and `git_output`, though not identically: `git_in` returns a status, and `git_out` trims and does not die.

   Fix: add to step 2 that the exemption entry and the two comments follow the subtests. Move only the subs that more than one resulting file needs, and use `CWFTest::Fixtures` where the behaviour is the same.

   Grade: Correct, minor

4. **Turning off git maintenance in test repositories has no named home**

   Where: D6 step 3.

   Dozens of files under `t/` run `git init` themselves, so a per-repository setting would be repeated at each. The suite already has one shared place for git's test environment: `CWFTest::Fixtures::isolate_git`, which gives a test a throwaway `HOME`. A `.gitconfig` written there would reach every repository the test makes, including through `CWF::Common::capture_git`. The `GIT_CONFIG_GLOBAL` and `GIT_CONFIG_COUNT` variables would not, because `capture_git` removes them.

   `t/history-scrub.t` already calls `isolate_git`. `t/security-review-changeset.t` does not, and runs `git init` by hand, so one of the two files being split would gain nothing until it does.

   Fix: name `isolate_git` as the home for the setting. Say that `t/security-review-changeset.t` starts calling it, or that only files already calling it are covered.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 4
summary: Design reuses existing patterns well; small gaps: limit_decision's existing seals option is not related to the new reads option, four edited hash-tracked files are unlisted, splitting tests strands a name-keyed I/O exemption, and the git-maintenance setting should live in the shared isolate_git fixture
```