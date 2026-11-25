# Exec size checked against stated trade-offs - Implementation Plan
**Task**: 312.4 (feature)

## Task Reference
- **Tracker ID**: internal-312.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.4-exec-size-checked-against-stated-trade-offs
- **Template Version**: 2.2
- **Review Anchor**: 28842c34805cf86a979e168bc37231d4e1ce4e23
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Build c- DD2–DD5: the read-only `--measure` mode, the `cwf-exec-size` helper, and
the g-/j- slots with their two phase-doc paragraphs.

## Trade-offs
<!-- Hand-made: this task's d- predates the 312.1 slot. -->
- **Spends / buys**: spends Simple (a rule-assembly refactor inside
  `security-review-changeset`, one new helper) to buy Useful (d-'s estimate is read
  back) and Correct (one counting basis).
- **Expected size**: 400
- **Existing code (from a-)**: see c-

## Workflow
Tests first → refactor green → add mode → helper → prose → hashes.

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/security-review-changeset` — extract the exclusion-rule
  assembly into one sub; add `--measure` (c- DD2). About 200 edit-lines, most of them
  the moved block.
- `.cwf/scripts/command-helpers/cwf-exec-size` — new, about 150 lines (c- DD3).

### Supporting Changes
- `.cwf/templates/pool/g-testing-exec.md.template` — `### Size against plan` (c- DD4).
- `.cwf/templates/pool/j-retrospective.md.template` — `### Overrides` (c- DD5).
- `.cwf/docs/workflow/phases/testing-execution.md` — `**Size against plan**` paragraph.
- `.cwf/docs/workflow/phases/retrospective.md` — `**Overrides**` paragraph.
- `.cwf/security/script-hashes.json` — refresh the changeset helper and the two phase
  docs; add `cwf-exec-size` at `0500`.
- `t/exec-size.t` — new (cap-excluded).

## Implementation Steps
### Step 0: Baseline
- [ ] `prove t/security-review-changeset.t t/security-review-changeset-adapters.t`
  green, and `cwf-manage validate` clean, before any edit.

### Step 1: Tests first (`t/exec-size.t`)
- [ ] A fixture built from `CWFTest::Fixtures` (`t/lib/CWFTest/Fixtures.pm`: `create_git_repo`,
  `write_file`, `isolate_git`, `commit_all`), following `v22_repo` in
  `t/v22-rounds.t`. A v2.2 task with d-, f- and g- files; d- carries
  `## Trade-offs` with a given `**Expected size**`. Commits, by `commit_all`'s returned
  shas: d- checkpoint (records f-'s Review Anchor), two f- code commits each touching
  f-'s file (two rounds), the last committing f- as Finished. The window also holds a
  path a declared `.review` rule excludes. `install_cwf` gives a copy whose
  `security-review-changeset` a stub replaces, for the `helper error` cases.
- [ ] `--measure` cases: the count equals the numstat sum over the whole window,
  excluded paths and task markdown left out; the shas printed are the start and the
  newest f- commit; the `.review`-excluded path is not counted; `anchor missing` (no
  field; f- file never committed, so the end lookup is empty); `anchor rejected` (a
  later-commit anchor; a `-`-leading value; an end equal to the start); a window over
  `--max-lines` still prints `measured` with exit 0; live index, `git status` and
  `refs/cwf/` unchanged; no file written under the task scratch directory.
- [ ] `cwf-exec-size` cases: `within` at exactly 1.5×, `over` one line above it,
  expected 0 with measured > 0 is `over`; each `no comparison` token (`d- unknown`,
  `d- missing`, `d- duplicate`, `d- not an integer` for the template placeholder,
  `f- not closed`, including f- Finished on disk but not committed and f-'s file
  never committed, the measure's two failure lines, `helper error` for a stub measure
  that exits 1, prints junk, or prints a valid `measured` line followed by a second
  line); a stub that writes to stderr gives `helper error` when
  it exits 1 and the normal comparison when it exits 0 with a valid `measured` line,
  its stderr text absent from the output in both; an `over` block holds
  the literal reason slot; a bad `--task-num` and an unknown option each exit 1
  without echoing the value; no output line carries d-'s reason text.
- [ ] Run: red for every case.

### Step 2: Refactor (green before the new mode)
- [ ] `rule_matches($anchor, $r, $end)` gains an optional `$end`. When it is defined,
  the diff is two-tree (`diff --name-only -z $anchor $end -- :(top,glob)<rule>`), which
  reads no index, so the measure needs none. When it is undef, the current
  working-tree form runs unchanged, so the normal run's match sets (untracked paths
  and `%masked` paths included) stay byte-identical. Only `$end` is new; `-z` and the
  NUL split stay.
- [ ] Move into `sub assemble_rules($anchor, $end_tree, $match_end, \@untracked)` the
  `CWF::Upstream::classify` call (`end => $end`) and the block that builds `@rules`,
  `@cap_only_rules`, the floor and `@body_specs`/`@cap_specs`, returning the kept
  rules, `$upstream` and both spec lists. `classify` takes `end => $end_tree`: the
  pre-exclusion `write_tree()` in the normal flow, as now, and f-'s end commit in the
  measure. `$match_end` goes to `rule_matches`: f-'s end commit from the measure,
  undef from the normal flow.
- [ ] Re-run the two existing changeset test files: green, no test edited.

### Step 3: `--measure`
- [ ] Parse `--measure` beside `--probe`. It sets `$opt{phase_stem} =
  'implementation-exec'` before the mandatory stem check, refuses an explicit
  `--phase-stem` and `--probe` alongside it, needs `--task-num` (the same guard and a
  `$PROBE_USAGE`-style message), and has a usage line.
- [ ] Early branch after task resolution, before the round stop: the start from
  `resolve_anchor_recorded` on f-'s file (stem `implementation-exec`); the end from
  `capture_git('log', '-1', '--format=%H', 'HEAD', '--', ":(top,literal)$phase_file")`;
  the `merge-base --is-ancestor` plus inequality test; then
  `assemble_rules($start, $end, $end, [])` and `count_production_lines($start, $end,
  [@cap_specs, doc_pathspec()])`. Print the one line and exit 0.
- [ ] Map outcomes: `no-phase-file`, `no-recorded-anchor` and an empty end lookup give
  `anchor missing`; `anchor-malformed`, `anchor-not-ancestor`, `anchor-too-new`,
  `anchor-not-a-checkpoint` and a failed strict-ancestor test on the end give
  `anchor rejected`. `anchor-unreadable`, a `merge-base` exit other than 0 or 1, and
  any other git failure exit 1.
- [ ] Header comment and usage: name the mode, its output and that it writes nothing.

### Step 4: `cwf-exec-size`
- [ ] New script per c- DD3: `Getopt::Long` with `no_auto_abbrev` and
  `no_ignore_case` (an unknown option exits 1), as sibling helpers do;
  `CWF::TaskPath::validate` then `resolve_num`; d- via `CWF::MarkdownParser`
  (`fence_map`, `section_bounds`) and a fence-skipping count; f-'s status from the
  committed file, since the measure reads commits: `git cat-file -e HEAD:<rel>` then
  `git cat-file blob HEAD:<rel>` (as `plan-round-resolve` does), through `capture_cmd`
  with the same `unset`, `<rel>` repo-relative from the root `resolve_num` used, into
  `CWF::TaskState::status_of_lines`. `-e` exit 1 or 128 (git gives 128 both for a path
  absent from HEAD and for a bad revision) gives `no comparison: f- not closed`; any
  other `-e` code, or a `cat-file blob` failure after `-e` succeeded, gives
  `measurement failed: helper error`, exit 0; the measure via `CWF::IO::capture_cmd` in list
  context on `"$FindBin::Bin/security-review-changeset"` with `chdir`, `unset =>
  \@CWF::Common::GIT_LOCATION_VARS` and `stderr => 'discard'`, any non-zero code
  (spawn failure and signals included) giving `helper error`; the integer test
  `2*m <= 3*e`; the block printed.
- [ ] `use strict; use warnings; use utf8;`, core modules only, mode `0500`.

### Step 5: Templates and phase docs
- [ ] g- template: `### Size against plan` after `### Non-Functional Tests` (c- DD4).
- [ ] j- template: `### Overrides` last under `## Variance Analysis` (c- DD5).
- [ ] `testing-execution.md`: the `**Size against plan**` paragraph: the 1.5 factor
  (provisional) and the `bought:`/`estimate:` rule.
- [ ] `retrospective.md`: the `**Overrides**` paragraph, with links to
  [Applying the model](../../conventions/standing-requirements.md#applying-the-model)
  and to `retrospective-extras.md` Step 6a.

### Step 6: Hashes and gates
- [ ] Pre-refresh verification (`hash-updates.md`): for each of the three edited
  hashed files, `git log --oneline <last-hash-set-commit>..HEAD -- <path>` shows only
  this task's intended commits.
- [ ] `sha256sum` the three edited hashed files and the new helper; edit
  `.cwf/security/script-hashes.json`; `cwf-manage fix-security` for any mode drift.
- [ ] `prove -rQ t/` green; `cwf-manage validate` no violation.

## Risks
- **The refactor changes the normal run.** Mitigation: Step 2 runs the existing
  suites before the mode exists; no existing test may change.
- **Size over 400.** The moved block dominates; if it alone passes 250, record why in
  f- rather than trimming the refactor.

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
No signal triggered: two helpers and four prose edits, one concern.

## Review: implementation

Run key: `05c61a621bf4-1795610087`

### Improvements Review

**State**: no findings

Summary: last round's point applied, so the normal review run's rule matching is untouched; the two-helper split, the rule-assembly extraction and the committed read of the f- status are the smaller options weighed, and no unneeded step remains

### Misalignment Review

**State**: no findings

Summary: last round's two points applied: the end-tree rule match keeps NUL-separated output and the committed f- status is read with cat-file as the sibling helper does; the hash refresh covers exactly the recorded files edited

### Robustness Review

**State**: findings

Summary: git cat-file -e exits 128 both for a path absent from HEAD and for other failures, so the planned f- not closed versus helper error split must use 1 or 128 as absent; no test covers a valid measure line followed by extra output

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.4-feature-exec-size-checked-against-stated-trade-offs/plan-reviews/implementation/05c61a621bf4-1795610087/robustness.md`

### Security Review

**State**: no findings

Summary: this round's optional end argument takes only a git-computed sha before the pathspec separator and leaves the normal run unchanged; the committed status read is a list-form scrubbed spawn mapping every failure to a fixed token

### Best-Practice Review

**State**: no findings

Summary: the optional end argument keeps the normal review run unchanged and stays within positional-argument norms; the committed status read and stderr cases now specify and test their failure paths, as the Perl testing sources ask

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Steps 0–6 done. Expected 400, measured 455: within.

## Lessons Learned
Counting the block to be moved gave a close estimate.
