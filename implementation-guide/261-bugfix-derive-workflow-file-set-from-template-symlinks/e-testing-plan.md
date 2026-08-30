# Derive workflow file set from template symlinks - Testing Plan
**Task**: 261 (bugfix)

## Task Reference
- **Task ID**: internal-261
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/261-derive-workflow-file-set-from-template-symlinks
- **Template Version**: 2.1
- **Review Anchor**: b0cee43d3d14ec3be5f1c0424f76c06f0b7f5c2b

## Goal
Define test strategy and validation approach for Derive workflow file set from template symlinks.

## Test Strategy

### What is actually at risk
This is a refactor of where one fact lives, so the *behaviour-preserving* claim (FR2) and the
*new reporting paths* (FR4, FR4a) carry the whole risk. Two properties dominate:

1. **Silence is the enemy.** Every failure this task introduces must be observable. A test that
   passes because a list "looks right" is not evidence — the negative cases are the load-bearing
   ones, so rejections are asserted, never inferred from an output that happens to be correct.
2. **No test may mutate `.cwf/templates/`.** Every derivation test builds a temporary tree via
   the new `t/lib/CWFTest/Fixtures.pm` builder and passes it as `$templates_dir`.

### Test Levels
- **Unit** (`t/workflowfiles-v21.t`, plus new cases): `phase_entry_name`,
  `template_phase_entries`, `get_workflow_files`, `supported_types` against temp trees.
- **Integration** (`t/validate-templates.t`, `t/subtask-gate.t`, `t/checkpoint-anchor.t`):
  the D5a violation categories, and the consumers that read the derived list.
- **System**: `cwf-status` over the real tree, and `workflow-manager status <n> --workflow` —
  the second is required because the plain run does not exercise the enrichment path where the
  new exception can also surface.
- **One-shot migration check** (not a landed test): the FR2 before/after comparison.

### Coverage Targets
- **Every failure branch of `template_phase_entries` has a test**: bad type (six inputs),
  missing directory, directory with no accepted entry. This is the 100%-required set; nothing
  else in the change has branches that can fail silently.
- **The warning itself is asserted, not just the empty return.** This is the single most
  important discipline in the plan: with FR4 warning rather than throwing, an implementation
  that silently returns `[]` passes every test that checks only the return value — and that
  silent `[]` is precisely the defect this task exists to remove. Capture warnings and assert
  their content.
- **D5a's shape violation** fires and is asserted by category, not by message text.
- **Regression**: `prove -r t/` green with **no test skipped, weakened or deleted** to
  accommodate the change. A test that had to be edited is a finding, not a chore — the one
  exception is the deliberate retirement of Assertion 3b (TC-13).

## Test Cases

### Functional

- **TC-1 — the five sets are unchanged (FR2/AC2).**
  - **Given**: the baseline literal recovered by
    `git show 4928fff7:.cwf/lib/CWF/WorkflowFiles/V21.pm`.
  - **When**: `get_workflow_files` is called for each of the five types.
  - **Then**: `is_deeply` against the baseline, **order included**, for all five. Run once,
    output recorded in `f-implementation-exec.md`; not landed as a fixture.

- **TC-2 — a symlink change moves the enumeration (FR9/AC3).**
  - **Given**: a temp templates tree with a known type directory.
  - **When**: a phase entry is added, then removed, with no other file edited.
  - **Then**: the returned list gains and loses that phase. No cache reset is needed between
    the two reads — the owner decision to drop the memo makes re-reading the same mutated tree
    the trivial case.

- **TC-3 — regular file, not a symlink (FR3/AC5).**
  - **Given**: a temp tree where one entry is a regular file rather than a symlink.
  - **When**: derived, and separately validated.
  - **Then**: the list is **unchanged**, and `CWF::Validate::Templates` still reports the
    violation. Derivation does not become a second, quieter validator.

- **TC-4 — missing directory (FR4/AC4).**
  - **Given**: a temp tree with no directory for the requested known type.
  - **When**: derived.
  - **Then**: **a warning naming the directory is emitted**, and an empty list is returned.
    Capture the warning with a `$SIG{__WARN__}` handler and assert its content — asserting only
    the empty return would pass against a silent implementation, which is the whole defect.

- **TC-5 — withdrawn.** It asserted the unreadable-directory case, and its honest outcome was a
  `skip`: a chmod-0000 directory is still readable by root, so under a root or container run it
  either asserts nothing or skips. A test whose likely result is "skipped" is not evidence.
  TC-4 and TC-6 cover the same warn-and-return-empty branch by routes that always fire.

- **TC-6 — directory with no accepted entry (FR4).**
  - **Given**: a temp type directory containing only `README` and a dotfile.
  - **When**: derived.
  - **Then**: warns naming the directory, returns empty. Same assertion discipline as TC-4.

- **TC-6a — the warning fires once per process, not once per call (FR4).**
  - **Given**: the same broken directory.
  - **When**: derived three times.
  - **Then**: one warning. Without the warned-set a 260-task sweep emits hundreds, which is how
    a real signal is learned as noise.

- **TC-7 — malformed task types are rejected before any path is formed (FR4a/AC4a).**
  - **Given**: each of `..`, `../pool`, `/etc`, `a/b`, `''`, `undef`.
  - **When**: passed to `template_phase_entries` and to `get_workflow_files`.
  - **Then**: croaks, from the **caller's** line. Assert the rejection itself, not that the
    result looks wrong. Include the empty-string case explicitly: it must not list the templates
    directory itself, whose listing is non-empty and would look plausible.

- **TC-8 — `pool` and `install` are not phase sets (FR4a, D1).**
  - **Given**: the real `.cwf/templates/` layout reproduced in a temp tree, including a `pool`
    directory holding a full `a-`–`j-` set.
  - **When**: `template_phase_entries($dir, 'pool')` is called **directly**, not through the
    wrapper.
  - **Then**: it resolves to the `feature` set, not to `pool`'s contents. This is the regression
    the implementation review caught; it needs a standing test because the defect was invisible
    through the wrapper.

- **TC-9 — unknown type still yields the feature list (FR4b/AC4b).**
  - **Given**: an intact tree.
  - **When**: `get_workflow_files('nonexistent')`.
  - **Then**: the feature list. **`t/workflowfiles-v21.t` lines 62-67 must pass unmodified** —
    if that subtest needed an edit, FR4b was not preserved.

- **TC-10 — `supported_types()` is exactly the five (AC6).**
  - **Given**: the real tree.
  - **When**: called.
  - **Then**: exactly the five current task types.
  - *The stray-directory half is withdrawn with FR5. `@SUPPORTED_TYPES` is a closed literal that
    reads no directories, so "a stray directory does not widen the list" asserts that a literal
    is a literal — a case with no failure mode.*

- **TC-11 — withdrawn with D5a's missing-type-directory category.** That category is the
  successor backlog item's, so the test belongs with it. `t/validate-templates.t` gains only
  TC-12's shape case.

- **TC-12 — D5a: entry-name shape is a violation, and the fix string is not a command
  (NFR4/AC6a).**
  - **Given**: a temp type directory seeded with `a-task_plan.md.template` (underscore, and
    correctly symlinked so it passes every existing check), a dotfile, a traversal-shaped name,
    and a name containing a quote and a `;`.
  - **When**: validated, and separately derived.
  - **Then**: each is reported as a shape violation; the derived list is the unchanged phase
    set; **and the emitted `fix` text for this category contains no `ln -sfn` and does not
    interpolate the offending name into a shell command.** Assert the absence explicitly — that
    is the finding this case exists for.

- **TC-13 — Assertion 3b retired, 3a intact (FR7/AC9).**
  - **Given**: `t/task-type-inference-rubric.t`.
  - **Then**: 3b is gone with its reason recorded in the file; 3a still compares the rubric
    table to the directories via its own independent reader and passes.

### Non-Functional

- **TC-14 — withdrawn.** It tested the memo's staleness; the owner dropped the memo (D10
  reversed), so there is no cache to go stale. TC-2 already reads a mutated tree twice, which
  is the property this case was protecting. Recorded rather than deleted so the numbering below
  stays stable against the reviews that cite it.
- **TC-15 — both sweeps still complete.** `cwf-status` over the full tree, and
  `workflow-manager status <n> --workflow`, which reaches the enumeration *after* `build_tree`
  returns and is therefore a separate path. Neither script is edited by this task, but both run
  the new code, so both are smoke-tested in `g-testing-exec` and their output recorded.
  *(This replaces the earlier TC-15/TC-16 pair, which tested the per-caller recovery that FR6a
  specified and the owner deferred.)*
- **TC-16 — withdrawn with FR6a**, merged into TC-15 above.
- **TC-17 — the two fail-open consumers, recorded not tested.** `security-review-changeset` and
  `CWF::SubtaskGate` now receive an empty list and degrade in the direction that looks clean.
  This task does not fix that — it is the successor item's gate half. Confirm by **inspection**
  that the behaviour is as described and record it in `g-testing-exec.md`, so the exec record
  states the known-open case rather than leaving a reader to infer it was tested.
- **TC-18 — no permission or integrity drift.** `cwf-manage validate` OK, every edited script at
  its **recorded** mode, sha256 refreshed for all six hash-recorded files.

## Test Environment

### Setup Requirements
- Perl core only; `prove -r t/` bare (`PERL5OPT` is already in the settings env).
- The temp templates-tree builder in `t/lib/CWFTest/Fixtures.pm` — one home, not five
  hand-rolled copies. It must be able to create: a full type directory, a partial one, an empty
  one, one with a regular file in place of a symlink, and one seeded with adversarial names.
- `File::Temp` cleanup; no writes anywhere under `.cwf/templates/`.

### Automation
- `prove -r t/` is the gate; there is no separate CI.
- The two system checks (TC-15, TC-16) are run by hand in `g-testing-exec` and their output
  recorded there.

## Validation Criteria
- [ ] TC-1 through TC-13 pass, minus the withdrawn TC-5, TC-11 and TC-14; TC-1's output
      recorded in `f-implementation-exec.md`.
- [ ] TC-4, TC-6 and TC-6a assert the **warning**, not merely the empty return.
- [ ] TC-12 asserts the **absence** of a constructed shell command, not just the violation.
- [ ] TC-17's inspection is recorded in `g-testing-exec.md` as a known-open case.
- [ ] `prove -r t/` green with no test skipped, weakened or deleted, apart from TC-13's
      deliberate retirement.
- [ ] `cwf-manage validate` OK (TC-18).
- [ ] Both sweep paths complete (TC-15, TC-16).

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2? No.
- [ ] **Complexity**: 3+ concerns? No — 18 cases over one function and its two gates.
- [ ] **Risk**: Isolation needed? No.
- [ ] **Independence**: Separable? No.

**Result**: 0 of 5 signals triggered. No decomposition.

Note: the testing phase runs no plan-review MAP — `plan-review.md`'s fixed table covers
`requirements`, `design` and `implementation` only. Not a skipped step.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned case executed and passed: 91 files, 1560 tests (up from 1556), `cwf-manage
validate` OK. TC-2/3/4/6/6a/7/8 added to `t/workflowfiles-v21.t`; TC-12 and TC-12a added to
`t/validate-templates.t`, the latter for the hostile symlink *target* path missed by the
first escape attempt. Assertion 3b retired in place with its reason recorded — plan-authorised,
and both g-phase reviewers accepted it as not a weakening.

TC-17's inspection produced the task's most consequential finding by refuting a claim rather
than by failing: `security-review-changeset` over-supplies on an empty phase set, it does not
fail open.

## Lessons Learned
The FR2 migration check had to be a one-shot comparison against git history rather than a
committed fixture — a golden list in `t/` would have re-created the very second encoding this
task deleted. The obvious test was the wrong test.

The reviewer found a passing test that read broader than it was: the case asserting the
`_escape` fix scanned only `entry-name` violations while being named as though it covered
every printed field. A test whose name overstates its scope is worse than a missing test,
because it retires the suspicion that would have found the gap.

**The suite was run only at exec phases.** A regression introduced during planning — a `###`
sub-heading in a BACKLOG entry colliding with the reserved metadata level — went red at
`t/backlog-roundtrip-live.t` and survived five commits, including this one, because planning
checkpoints do not run `prove`. Planning phases that write live project files are not
test-neutral.
