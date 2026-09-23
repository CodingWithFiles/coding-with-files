# Hours-based estimation and active-hours measure - Implementation Plan
**Task**: 280 (feature)

## Task Reference
- **Task ID**: internal-280
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/280-hours-based-estimation-and-active-hours
- **Template Version**: 2.1
- **Review Anchor**: 1bd267e728153e545ea33cfde76808a3b6091589
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement Hours-based estimation and active-hours measure following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

Executes `c-design-plan.md` (D-A … D-E, Component Overview, Interface Design). Design
rationale is not repeated here; each step names the design section it realises.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/ActiveHours.pm` — **new**. The pure library: `encode_project_dir`,
  `list_transcripts`, `read_entries`, `cwd_confined`, `active_intervals`,
  `merge_intervals`, `clip_intervals`, `total_length`, `attribute_phases`, `measure`.
  No git, no environment, no clock.
- `.cwf/scripts/command-helpers/cwf-active-hours` — **new**. Wiring helper; header and
  `--help` carry the advisory-only limit (FR6).
- `.cwf/templates/pool/a-task-plan.md.template` — `**Effort**: X days` → per-phase hours
  block (c- "Template blocks").
- `.cwf/templates/pool/j-retrospective.md.template` — `Duration` line → pointer; `### Time
  and Effort` → hours table with `Measured by:` line.
- `.cwf/docs/glossary.md` — new `## active hours` entry + index line; the launch-ledger
  entry's "rejection of transcript parsing stands" paragraph scoped to run attribution
  and gates, with the carve-out (FR6).
- `.claude/skills/cwf-retrospective/SKILL.md` — Step 7 "calculate variances" bullet names
  `cwf-active-hours <num>` and the glossary entry (FR5).
- `.cwf/docs/workflow/workflow-steps/retrospective.md` — variance bullets name the command
  and the glossary entry (FR5).
- `.cwf/lib/CWF/TaskState.pm` — **new `baseline_get($a_plan_path)`**, modelled on
  `anchor_get`: `find_field_line` with `$REF_SECTION_RE` and a strict
  `^- \*\*Baseline Commit\*\*:\s*([0-9a-f]{40})\s*$` key regex; returns the sha, or
  `(undef, 'absent' | 'malformed')`. The POD note at `:610-612` is updated to say the
  field now has one definition and three callers still parse it inline (backlog entry).

### Supporting Changes
- `.cwf/security/script-hashes.json` — **hashed paths touched**: new entries for
  `cwf-active-hours` (`permissions` `0500`, owner-only per `hash-updates.md`) and
  `CWF::ActiveHours` (no `permissions` key, like every `.pm`); `sha256` refresh for
  `.cwf/docs/glossary.md` (recorded `0400`) and `.cwf/lib/CWF/TaskState.pm` (no
  `permissions` key). Grep-verified at d-plan: neither template, nor `SKILL.md`, nor
  `retrospective.md` is recorded.
- `t/active-hours.t` — **new**. Library tests on fixture transcripts built in a tempdir.
- `t/cwf-active-hours.t` — **new**. Helper end-to-end, built on
  `CWFTest::Fixtures::create_git_repo` / `create_task_dir` (adding only checkpoint commits
  with `GIT_AUTHOR_DATE` and an a-plan `Baseline Commit` line) and a fixture config root
  via `CLAUDE_CONFIG_DIR`.
- A `baseline_get` test beside the existing `anchor_get` tests (`t/checkpoint-anchor.t`
  or its sibling; exact file fixed in `e-`).
- One template assertion in an existing test that copies the real pool into a tempdir (the
  `t/template-copier-standing-requirements.t` pattern): the new `a-`/`j-` files carry the
  hours blocks and no `days` effort or duration prompt (FR1/FR2 ACs, repeatable). Which
  file holds it is fixed in `e-`.
- `BACKLOG.md` — entry: move the three inline `Baseline Commit` parsers
  (`alignment-resolve:636`, `task-workflow.d/delete:196`,
  `security-review-changeset:1556-1558`) onto `TaskState::baseline_get`. Recorded now,
  committed with this phase.

Nothing is deleted.

## Implementation Steps
Order: tests first for each unit, then the unit, then green before moving on.

### Step 0: Setup and baseline
- [ ] Scratch leaf exists, derived through `CWF::Common::scratch_dir(280)` (not a literal
      path; `.cwf/docs/conventions/tmp-paths.md`).
- [ ] `prove -r t/` green on the branch before any change; record the count.
- [ ] Pre-refresh verification for the glossary (`hash-updates.md` § "Pre-refresh
      verification"): `git log --oneline <last-hash-set-commit>..HEAD -- .cwf/docs/glossary.md`
      shows only known changes.

### Step 1: Fixture builder (in `t/active-hours.t`)
- [ ] A test-local function writes a fixture projects tree under a tempdir: main
      `<uuid>.jsonl` files and `<uuid>/subagents/agent-<hex>.jsonl`, each line built from
      a Perl hash (`timestamp`, `type`, `subtype`, `gitBranch`, `cwd`, `message`,
      `isMeta`) and encoded with `JSON::PP`. No live transcript is read by any test
      (NFR3).

### Step 2: Interval algebra — tests, then code
- [ ] Tests: `merge_intervals` (empty list, single interval, zero-length interval,
      disjoint, touching, overlapping, contained, unsorted input); `clip_intervals`
      (inside, straddling, outside a window); `total_length` (empty, single).
- [ ] Implement the three functions in `CWF::ActiveHours`.

### Step 3: Entry reading and shape check (D-D reading, D-E) — tests, then code
- [ ] Tests: each used kind with all required keys parses; an ignored kind with no
      `timestamp` is skipped silently; renamed / moved / retyped required key on each used
      kind dies `shape change: <key> on <kind> (<file> line <n>)`; a non-JSON line is
      counted `malformed`; valid JSON that is not an object (`3`, `[]`) is counted
      `malformed`; `message` of the wrong type (a string) is a shape change, checked
      before `message.content` is read; a non-ASCII-digit timestamp is a shape change; a
      regex-valid impossible date (month 13, day 40) is a shape change (the `timegm`
      croak is caught and converted); a content marker string in `message.content`, in
      `gitBranch` and in a malformed line never appears in any `die` text (NFR4 AC — this
      matters because JSON::PP puts input text in `$@`, so decode errors are counted,
      never echoed). The listing name in a shape-change message goes through
      `CWF::TaskLayout::clamp_name`.
- [ ] "No recognised entry kinds" is **global**, not per file: tested with all files
      holding only ignored kinds (refusal), and with one such file among normal files
      (run succeeds).
- [ ] Tests for `cwd_confined`: equal to root; under root; sibling with shared prefix
      (`/r/abc-old` vs `/r/abc`); relative; containing `.` or `..` segments.
- [ ] Implement `read_entries` (`sysopen` `O_RDONLY|O_NOFOLLOW|O_NONBLOCK`, `-f $fh`,
      `:raw`, per-line `JSON::PP->new->utf8->decode` in `eval` with `$@` copied at once,
      ASCII timestamp regex with `/a`, `Time::Local::timegm` → epoch with fractional
      seconds kept) and `cwd_confined`.

### Step 4: Active intervals (D-A) — tests, then code
- [ ] Tests on hand-computed fixtures: turn end closes a turn; human prompt opens one;
      gap > `GAP_CAP` is wait; a gap of exactly `GAP_CAP` is active; gap < `GAP_CAP`
      inside a turn is active; interrupted turn (no turn end, next human prompt) ends
      correctly; out-of-order entries are sorted first with markers kept; a turn end and
      a prompt with equal timestamps keep file order; subagent `end_turn` closes a
      subagent span; the earlier entry's branch tags a mixed-branch gap.
- [ ] Implement `active_intervals` with `use constant GAP_CAP => 15 * 60`, sorting on the
      explicit key `(t, line index)` (not relying on `sort` stability).

### Step 5: Phase attribution and `measure` (D-B, D-C) — tests, then code
- [ ] Tests: two tasks interleaved in one file attribute only their own time; a renamed
      branch (`chore/280-…` then `feature/280-…`) and a detached-`HEAD` span inside the
      window are task time and unattributed respectively; `280.1` and `2800` branches do
      not count; parallel subagents give the merged span, not the sum; boundaries split
      time at the boundary; an amended checkpoint (same author time) gives the same split;
      activity before the first boundary goes to that boundary's phase; open phase is the
      first non-terminal phase at or after the last boundary's phase and ends at last
      activity; all-terminal → post-boundary time is unattributed; a finished phase with
      no activity is `unmeasured`; a `Skipped` phase is `n/a`; **zero boundaries** (task
      before its first checkpoint): all task time goes to the first non-terminal phase in
      phase-set order, as open; a symlinked `<uuid>/` directory, a symlinked
      `<uuid>/subagents/` pointing outside the tree at a valid `agent-<hex>.jsonl`, and a
      FIFO named `agent-<hex>.jsonl` are not read; a file removed between listing and read
      counts `unreadable`; mtime and `/<num>-` pre-filters skip files that could not hold
      task activity; an absent baseline (`undef`) disables only the mtime pre-filter; an
      empty projects tree and a task with no transcripts report every checkpointed phase
      `unmeasured` (not `0`); two runs give identical reports; file names are processed
      in sorted order (the first shape change reported does not depend on `readdir`
      order).
- [ ] Boundary parsing tests (pure function over `log` lines): `… phase` subjects map via
      `index_of`; the retrospective subject `Complete retrospective — …` maps; a
      cherry-picked duplicate `(letter, time)` is counted once; an unknown stem is counted
      in `unknown_stems`; `Task 28:` and `Task 2800:` subjects do not match task 280.
- [ ] Implement `list_transcripts` (names sorted), `encode_project_dir`,
      `parse_boundaries`, `attribute_phases`, `measure`.
      `measure` takes everything as arguments (projects root, repo root, task number,
      phase list with states, boundary list `[epoch, phase]`, baseline epoch) and returns
      the report hashref (c- "Report data model").

### Step 6: Helper `cwf-active-hours` — tests, then code
- [ ] Tests (`t/cwf-active-hours.t`): fixture git repo with a task directory and
      checkpoint commits (`GIT_AUTHOR_DATE` set so boundaries are known), a fixture config
      root passed as `CLAUDE_CONFIG_DIR`; exit 0 with the expected report text; exit 1 for
      an invalid number, an unknown task, a relative, `..`-bearing or empty
      `CLAUDE_CONFIG_DIR`, a relative or missing `HOME` with `CLAUDE_CONFIG_DIR` unset, a
      `<config root>/projects/` that is missing or cannot be opened, and a shape change
      (message has the `shape change:` prefix); a non-shape `die` inside the library is
      re-thrown, not reported as a refusal; exit 2 on usage; no fixture marker string
      appears on stdout or stderr; `--help` states advisory-only; an a-plan with **no**
      `Baseline Commit`, one with a **malformed** or `-`-prefixed value, and one whose sha
      is **unreachable** all run with the mtime pre-filter off and say so on the
      diagnostics line (no refusal, no git call with the bad value).
- [ ] `baseline_get` tests: present, absent, malformed, inside a fenced block (ignored),
      outside `## Task Reference` (ignored).
- [ ] Implement `TaskState::baseline_get` first, then the helper: `CWF::TaskPath::validate`/`resolve_num`,
      `CWF::TaskLayout::resolve`, statuses via `CWF::TaskState::status_get`/
      `status_is_terminal`, baseline via `baseline_get` → committer epoch with
      `capture_git({stderr => 'discard'}, 'show', '-s', '--format=%ct', "$sha^{commit}")`
      (a 40-hex value only; failure → no mtime pre-filter), boundaries from
      `capture_git({}, 'log', '--all', '--format=%at%x09%s')` filtered in Perl
      (`quotemeta` task number), stems via `TaskLayout::index_of` and
      `WorkflowFiles::phase_letter_of`; config root from `CLAUDE_CONFIG_DIR` / `HOME`;
      print the report (c- "CLI"). Shebang `#!/usr/bin/env perl`, `use utf8;`.
- [ ] `chmod 0500`.

### Step 7: Templates (FR1, FR2)
- [ ] Edit `a-task-plan.md.template` `## Original Estimate` per c- "Template blocks";
      heading unchanged.
- [ ] Edit `j-retrospective.md.template` Executive Summary and `### Time and Effort`.
- [ ] Add the template assertion (Supporting Changes) and run it red before the edit,
      green after.

### Step 8: Glossary (FR6)
- [ ] Add `## active hours` (definition: merged wall-clock, human-wait excluded; the D-A
      rule; the undetectable cases from D-A; advisory only, never a gate or run/reviewer
      attribution; the command that measures it) and its index line.
- [ ] Reword the launch-ledger paragraph so the rejection is scoped to run/reviewer
      attribution and gates, and state the carve-out and its reason (D7 stops early on a
      format change, so it cannot break silently).
- [ ] `sha256sum` the glossary; update its entry in `script-hashes.json`.

### Step 9: Retrospective guidance (FR5)
- [ ] `SKILL.md` Step 7: replace "calculate variances" with running
      `.cwf/scripts/command-helpers/cwf-active-hours <num>`, copying its figures into the
      Time and Effort table, filling `Measured by:`, and pointing to the glossary entry.
- [ ] `retrospective.md`: same pointer in the variance-analysis bullets.
- [ ] Both sites state the refusal rule: on exit 1, put the helper's diagnostic in
      `Measured by:`, leave Actual as `–`, and **do not substitute estimated figures**.

### Step 10: Registration and gates
- [ ] `sha256sum` the helper and the module; add both entries to `script-hashes.json`;
      refresh `TaskState.pm`'s entry (pre-refresh verification as for the glossary).
- [ ] `cwf-manage validate` clean (fix permission drift on sight; surface any sha256
      mismatch).
- [ ] `prove -r t/` green, count ≥ Step 0 count + new tests.

### Step 11: Live sanity run (not a test)
- [ ] `cwf-active-hours 280` on this repository. Expect: no shape change; phases a–c
      measured; d open; the deleted chore-280 time counted to its phases (its checkpoint
      commits are unreachable, so its a/b time lands in the feature's earliest boundary
      phase or unattributed — record which, and why, in f-). Record the output in
      `f-implementation-exec.md`; it is evidence, not an assertion.

## Code Changes
### Before (`a-task-plan.md.template`)
```
## Original Estimate
**Effort**: X days
**Complexity**: Low|Medium|High
```

### After
```
## Original Estimate
**Effort** (active hours — see the glossary's "active hours"; n/a for phases this task
type lacks):
- a Planning: X h · b Requirements: X h · c Design: X h · d Implementation plan: X h
- e Testing plan: X h · f Implementation: X h · g Testing: X h · h Rollout: X h
- i Maintenance: X h · j Retrospective: X h · **Total**: X h
**Complexity**: Low|Medium|High
```

### Before (`j-retrospective.md.template`)
```
- **Duration**: X days (estimated: Y days, variance: ±Z%)
...
### Time and Effort
- **Estimated**: Original time estimates by phase
  - Planning: X days
  ...
```

### After
```
- **Duration**: see Time and Effort
...
### Time and Effort
Measured by: `cwf-active-hours <num>` on YYYY-MM-DD (advisory; see the glossary's "active hours")

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | | | |
| … (b–j) | | | |
| Unattributed | – | | |
| Total | | | |

- **Variance**: Analysis of over/under estimates with reasons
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

## Decomposition Check
- [ ] Time >1 week: No. [ ] People >2: No. [ ] 3+ concerns: No (measure; templates and
  guidance). [ ] High-risk isolation: No (read-only). [x] Independence: yes; owner kept
  one task (D8).

Production code is well under the 2000-line review cap (`t/**` is excluded from it).

## Plan Review — implementation

Plan revision reviewed: `c1dfc529fd16ab781435e9dbec9b6fc2c97e09a4`
Run key: `c1dfc529fd16-1790107204`

### Security Review

**State**: findings

Summary: the Baseline Commit string read from the task file is passed to git with no stated 40-hex check or end-of-options guard, so a leading dash could inject a git option; the symlinked-directory fixture covers the session directory but not the subagents directory

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/implementation/c1dfc529fd16-1790107204/security.md`

### Best-Practice Review

**State**: findings

Summary: retrospective guidance never says what to do when cwf-active-hours refuses (invites hand-estimated figures); tests omit empty-list, exact-gap-cap and no-transcript boundary cases

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/implementation/c1dfc529fd16-1790107204/best-practice.md`

### Improvements Review

**State**: findings

Summary: the helper would add a fourth hand-written Baseline Commit regex where the existing section-scoped field reader already serves; helper tests should reuse the shared fixture repo and task-dir builders; the template-copier test entry has nothing to extend and a manual grep stands in for a repeatable acceptance test

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/implementation/c1dfc529fd16-1790107204/improvements.md`

### Robustness Review

**State**: findings

Summary: tasks with no recorded baseline commit (101 of 252) have no defined baseline; non-object JSON lines and impossible dates crash as bugs instead of being counted or flagged as shape changes; the tie-break in the sort and the transcript read order are unpinned, so determinism rests on luck; the no-recognised-kinds check is per-file where the design's is global; zero-boundary, missing-projects-dir and checkpoint-dedup/retrospective-subject cases are untested

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/implementation/c1dfc529fd16-1790107204/robustness.md`

### Misalignment Review

**State**: findings

Summary: helper reads the a-plan Baseline Commit field with no named reader, making a fourth inline regex for a field TaskState already flags as needing one accessor like anchor_get; setup step hand-writes the scratch path instead of deriving it via scratch_dir

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/plan-reviews/implementation/c1dfc529fd16-1790107204/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps 0–11 executed; results in `f-implementation-exec.md`.

## Lessons Learned
See `j-retrospective.md` (What Could Be Improved, Key Learnings).
