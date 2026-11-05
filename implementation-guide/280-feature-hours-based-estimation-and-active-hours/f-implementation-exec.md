# Hours-based estimation and active-hours measure - Implementation Execution
**Task**: 280 (feature)

## Task Reference
- **Task ID**: internal-280
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/280-hours-based-estimation-and-active-hours
- **Template Version**: 2.2
- **Review Anchor**: ff5b2db735ddc3d9a86c4e00f659e266d3919521
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)
Steps 0–11 of `d-implementation-plan.md`, with the test placement fixed in `e-`.

## Step Results

### Step 0: Setup and baseline
- **Actual**: scratch leaf confirmed via `CWF::Common::scratch_dir(280)`. Baseline
  `prove -r t/`: 115 files, 2404 tests, PASS. Pre-refresh verification: the recorded
  hashes of `glossary.md` and `TaskState.pm` match the files, last set in `d6d84e5a`
  (Task 279), and `git log d6d84e5a..HEAD` shows no change to either.

### Steps 1–5: `CWF::ActiveHours` and `t/active-hours.t`
- **Actual**: library as designed (D-A to D-E); 21 subtests, including the full
  rename / move / retype matrix per used key and kind, the `GAP_CAP` and `GAP_CAP`+1
  pair, equal timestamps in both file orders, the global no-recognised-kinds rule and
  its counter-case, symlinked session and subagents directories, a FIFO under an
  `alarm` guard, reverse `readdir` order, and prefix-sharing project directories.
- **Deviations**:
  - A string-typed key is checked as a decoded JSON *string* (`B` string flag), not just
    a non-reference, so retyping a key from string to number is a shape change. The
    retype cases in TC-10 need this.
  - `parse_boundaries` iterates the log with `/^…$/mg`, not `split /\n/`: the validator's
    line-model rule flagged the split, and the match needs no exemption entry in a
    hashed validator.
  - A phase that is `Skipped` but has measured time reports hours, not `n/a`, so nothing
    is dropped from the total (TC-8's sum). A phase with no boundary, no time and a
    non-terminal status reads `n/a`, as in the design's example output.

### Step 6: `baseline_get` and the helper
- **Actual**: `TaskState::baseline_get` modelled on `anchor_get` (exported; POD note at
  `anchor_get` updated). Tests in `t/checkpoint-anchor.t`: present, absent, four
  malformed values, fenced, out of section, missing file, and each `%CUT_SHORT` case
  (list form, scalar croak, no line content). Helper `cwf-active-hours` (`0500`);
  `t/cwf-active-hours.t`, 8 subtests / 64 assertions: report text, `--help`, usage
  exits, nine refusals, shape change with no stdout, a non-shape `die` re-thrown (via a
  `PERL5OPT -M` injection that replaces `measure`), marker strings absent from all
  output, absent / malformed / unreachable baseline through a logging `git` wrapper,
  and a before/after snapshot of the projects tree.
- **Deviations**: the helper checks that the projects directory opens before calling
  `measure`, so that refusal is exit 1 rather than a re-thrown library `die`.

### Step 7: Templates
- **Actual**: TC-N added to `t/template-copier-standing-requirements.t` (plan 13 → 14,
  header updated). Run red first (8 of 9 failed), then the `a-`/`j-` pool templates
  edited to the design's blocks; green.

### Step 8: Glossary
- **Actual**: `## active hours` entry and index line; the launch-ledger paragraph now
  scopes the rejection to run/reviewer attribution and gating, with the carve-out and
  its reason. Hash refreshed.

### Step 9: Retrospective guidance
- **Actual**: `cwf-retrospective/SKILL.md` Step 7 and `workflow-steps/retrospective.md`
  name the command, point to the glossary entry and state the refusal rule.

### Step 10: Registration and gates
- **Actual**: `script-hashes.json`: new `cwf-active-hours` (`0500`) and
  `CWF::ActiveHours` (no permissions key); refreshed `glossary.md` and `TaskState.pm`.
  `cwf-manage validate`: OK. BACKLOG entry added: "Move the inline Baseline Commit
  parsers onto TaskState::baseline_get".

### Step 11: Live sanity run (evidence, not an assertion)
`cwf-active-hours 280`, wall 3.9 s, exit 0, no shape change:
```
a-task-plan                0.2
b-requirements-plan        0.1
c-design-plan              0.2
d-implementation-plan      0.1
e-testing-plan             0.0
f-implementation-exec      0.2  open
g-testing-exec … j-retrospective  -  n/a
unattributed               0.0
total                      0.8  (includes an open phase)
read: 21 files, 2812 entries; skipped: 0 unreadable files, 0 malformed lines, 0 cwd-excluded entries, 0 unknown checkpoint stems; mtime pre-filter on
```
- The deleted chore-280 branch's time counts as task time (`parse_branch` gives 280).
  Its checkpoint commits are unreachable, so that time falls before the feature's first
  boundary and goes to `a-task-plan`.
- Cross-checked with a structure-only scratch diagnostic (per-file counts and times, no
  content): 1 main session (47 turn ends, 39 prompts, 2560 s task-active) and 20
  reviewer subagents of about 1–2 min each. The only long gaps today follow a turn end.
  The figures are lower than the calendar span because human waits are excluded, which
  is the intent.

### Changeset review fixes
Applied after the round below. **These changes were not reviewed by any lens.** They
post-date the reviewed changeset (`ff5b2db735dd-1790147867`) and were committed in this
phase's checkpoint, which is g-'s review anchor, so g-'s changeset does not contain them
either. Recorded at g-; the owner decides whether a supplementary round is wanted.
- Duplicate BACKLOG entry (improvements 1, misalignment 1): the d-phase entry already
  existed; the new one was deleted and its Acceptance paragraph folded into the original.
- A run that finds no task activity printed `0.0` (robustness 1). `measure` now returns
  `undef` totals, and the helper prints `-` for total, unattributed and an open phase,
  with the note "no task activity found". Unit and helper tests added.
- Refusal guidance covered only exit 1 (robustness 2): both sites and the glossary now say
  "any non-zero exit".
- A sibling project's odd entry could refuse the run (robustness 3): `cwd` is type-checked
  and confinement applied before the other keys. Test added.
- The helper's `safe_path` duplicated the library check, and less strictly
  (improvements 3, best-practice 2): one `plain_abs_path` predicate in `CWF::ActiveHours`,
  used by both. The environment checks now also refuse a `.` segment.
- `split /^/` replaces the `m//mg` loop in `parse_boundaries` (misalignment 2); it needs
  no exemption. This reverses the earlier deviation.
- The `chmod 0000` test uses `mode_guard` / `permissions_enforced` (misalignment 3).
- The glossary names `GAP_CAP` beside its value, and the code comment points back to it
  (misalignment 4). New references carry the glossary path (misalignment 5).
- The TC-N test uses the file's own reader-based `section_of`, generalised to take a
  title and level, in place of a fence-unaware regex (improvements 2).
- `$b` renamed `$boundary`; the library's own `die` no longer names the helper; test
  writes check `close` (best-practice 1 in part, 3, 4).
- **Not applied**:
  - Best-practice 1, a typed error rather than a message prefix. The `shape change:`
    prefix is the design's contract (c- "CLI"), and tests pin it.
  - Improvements 4, the refusal rule stated in three places. FR5 requires both guidance
    sites to state it.
  - Misalignment 6, the checkpoint subject pattern now in three places. This is
    advisory; it is recorded here, and it is for the owner to decide whether it is
    worth a BACKLOG entry.
- Hashes refreshed again for `ActiveHours.pm`, `cwf-active-hours` and `glossary.md`.
  `cwf-manage validate` is OK. Live rerun: 26 files, 3549 entries, total 0.9 h
  (f- open 0.3), wall 5.0 s, no shape change.

## Review: implementation-exec

### Security Review

**State**: no findings

Summary: transcript-hours helper runs git without a shell, checks the baseline sha before passing it to git, requires the config-dir and HOME variables to be absolute with no dot-dot, never echoes transcript content, refuses symlinked or FIFO transcripts and recorded hashes match

### Best-Practice Review

**State**: findings

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/changeset-reviews/implementation-exec/ff5b2db735dd-1790147867/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/changeset-reviews/implementation-exec/ff5b2db735dd-1790147867/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/changeset-reviews/implementation-exec/ff5b2db735dd-1790147867/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/280-feature-hours-based-estimation-and-active-hours/changeset-reviews/implementation-exec/ff5b2db735dd-1790147867/misalignment.md`

Reconcile: `changeset-context: present`, `run-attribution: ok`.

## Blockers Encountered
None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (AC5/AC6 at j-)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (baseline_get migration, BACKLOG)

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
`CWF::ActiveHours`, `cwf-active-hours`, `TaskState::baseline_get`, the hours-based `a-`/`j-`
templates, the glossary entry and carve-out, and the retrospective guidance are in place.
Two new test files and additions to two others. The full suite and `cwf-manage validate`
are green (counts in g-). Five-lens review round recorded above, and its findings applied
except the three noted.

## Lessons Learned
See `j-retrospective.md` (What Could Be Improved, Key Learnings).
