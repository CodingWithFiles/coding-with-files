# Shared review rounds for every reviewed phase - Testing Plan
**Task**: 302.6 (feature)

## Task Reference
- **Tracker ID**: internal-302.6
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: feature/302.6-shared-review-rounds-for-every-reviewed-phase
- **Template Version**: 2.2
- **Review Anchor**: 0adb0447b47fba8ca47fec9c79e861ea2efd2250

## Goal
Show that `b-` FR1–FR12 and NFR1–NFR5 hold, through the tests `d-` Steps 1–12 write, and
that every AC1–AC5 maps to a passing test or a recorded check. Every case below names the
`d-` step whose tests carry it; `g-` runs them and records results.

## Test Strategy
### Test Levels
- **Unit** (`prove`, library level): `CWF::WorkflowFiles` (`layout_version_of`,
  `pool_version`, templates locator), `CWF::TaskPath::detect_format` and its typed refusals,
  `CWF::TaskState` (round lookups, `previous_round`, `round_limit`, the counter, block reader
  and mask, record grammar, closure paths), `CWF::ReportPreserve::classify_report`,
  `CWF::Validate::Config`.
- **Integration** (helpers on fixture task trees in temporary git repositories): the producer,
  `review-report-preserve`, `plan-mechanical-check`, `plan-round-resolve`, the two record
  helpers, `control`, the status walk, `template-copier-v2.1`, `cwf-manage validate`, the
  migration.
- **System**: a whole round per family on a v2.2 fixture (producer → preserve → resolve →
  `control` → close); the migration end to end on a fixture repository with its commits.
- **Acceptance**: AC1–AC5 below; AC3's dry run over a scratch copy of this repository in `g-`;
  AC5 in `i-`.

### Test Coverage Targets
- **Every acceptance line** of FR1–FR12 has at least one named test (traceability table below).
- **Every refusal class** introduced (`format-version-mixed`, `-unknown`, `-mismatch`,
  `parent-version-not-current`, `round-limit-reached`, `round-limit-invalid`,
  `format-version-changed`, migrated/blank provenance) has a test that triggers it and checks
  its message names the cause (NFR2).
- **Every fail-closed path** (NFR5) has a negative test: refused version, unreadable config,
  unverifiable record, missing end, interrupted round, interrupted migration.
- **Regression**: the whole suite, `prove -rQ t/`, green at every `d-` step; every v2.1 test
  unchanged except the Step 11 stderr assertions widened to the D13 notice.
- No line-coverage percentage: the project has no coverage tooling, and the targets above are
  the measure.

## Test Cases
### Functional Test Cases
Family cases run once for a plan phase and once for an exec phase on a v2.2 fixture; FR8's
cases run for each of `b-`, `c-`, `d-`, `f-`, `g-`.

- **TC-1 (FR1): a round leaves a verifying record** (Step 5)
  - **Given**: a v2.2 fixture task, per family
  - **When**: the producer runs, reviewers' reports are captured, `review-report-preserve` runs
  - **Then**: the run's `round` record verifies with `start` and `end`; copied to another task
    or phase it does not verify; editing only the listed lines (heading, run key, `**State**:`,
    `Summary:`, `Report:`, roster lines, Review Anchor, strict `**Status**:`/`**Next Action**:`)
    leaves the identity unchanged (Step 3); free text under a lens heading, or a Next Action
    with trailing text, changes it.
- **TC-2 (FR2): the reviewed end is kept until the sweep** (Step 5)
  - **Given**: a round over an uncommitted plan, and one over an uncommitted exec changeset
  - **When**: a second round runs; later the `j-` sweep runs
  - **Then**: the second round retrieves the first's end; after the sweep no `refs/cwf/` ref
    keeps either.
- **TC-3 (FR3): a fix round sees its previous round** (Steps 4, 5)
  - **Given**: two rounds per family, nothing committed
  - **When**: a third round's producer runs
  - **Then**: its `prior_round_lens_review[<lens>]` lines name round 2's reports, and its window
    starts at round 2's end (credit and reports from the same run); with no round,
    `none: first round`; with an unverifiable record, an end `git cat-file -e` cannot find, an
    `end` failing `$REV_RE`, `end not recorded`, or an interrupted round, `not supplied: <why>`;
    a `g-` first round is credited from `f-`'s end; no v2.2 disposition contains an em dash.
- **TC-4 (FR4): an edit after the round blocks closure** (Steps 3, 7)
  - **Given**: a closed round per family
  - **When**: content is edited, then a further round runs
  - **Then**: closure refuses after the edit and clears after the round; the skill's closing
    edits alone do not refuse.
- **TC-5 (FR5): every finding is resolved before closure** (Step 7)
  - **Given**: a round with findings, per family
  - **When**: closure is attempted with no flag; with all `backlog`; with `raised`; after an
    owner waiver
  - **Then**: refuses; closes with no question; refuses until the owner answers; clears.
- **TC-6 (FR6): the round limit** (Step 2, `t/round-limit.t`)
  - **Given**: settings unset; global 2; per-phase override; `"3"`, `0`, unknown stem,
    unparseable config; no config file; config with no `versioning` block
  - **When**: rounds are counted
  - **Then**: unset: a 4th needs the owner, a 3rd does not; global 2: a 3rd needs the owner;
    override applies to its phase only; each invalid case is `round-limit-invalid` naming the
    key, the first round included, and is a `validate` violation through the same predicate;
    no config and no `versioning` block default to 3 and validate clean; an owner Re-review
    opens exactly one round; runs named in a migrated-rounds record count zero; the message
    names N and its source (NFR2).
- **TC-7 (FR7): v2.1 tasks unchanged** (Steps 2, 7, 11)
  - **Given**: 302.2–302.5's preserved rounds and phases; a v2.1 `b-` with a review block and
    no round record; v2.1 fixtures
  - **When**: read, gated, resumed and closed
  - **Then**: each behaves as before; v2.1 `b-`/`c-` write no round record or `masked`;
    `cwf-record-finding-resolution --phase=b`, the disposition helper on `b-`/`c-` and
    `compose_round` with `b`/`c` are refused; `round_record_of_wf` on a v2.1 `b-` is still
    `run-key-absent`; each helper's stdout is byte-identical to today's.
- **TC-8 (FR8): every reviewed phase runs the same steps** (Steps 7, 10)
  - **Given**: each of the five reviewed skills; a v2.2 task with an unresolved finding in each
    phase
  - **When**: the skills are read; `control` is run
  - **Then**: each skill carries the resolution step and the `control` follow-up; `control`
    returns `ask-user` with the owner choice in all five; for each gate and record-writing
    dispatch point a v2.2 `b-`/`c-` round's gate engages.
- **TC-9 (FR9): the archive ref is removed** (`i-`)
  - **Given**: `refs/archive/302.6-chore` at `921e3f10`
  - **When**: `i-` runs `update-ref -d` with the old-value guard
  - **Then**: `git show-ref --verify refs/archive/302.6-chore` fails.
- **TC-10 (FR10): format v2.2** (Steps 1, 8, 11)
  - **Given**: v2.2, v2.1, mixed, header-less, lowered-header and no-phase-file fixtures
  - **When**: tasks are created, read and validated
  - **Then**: a new top-level task is v2.2 with one block format in plan and exec files; a
    subtask of it is v2.2; a subtask under a v2.1 parent is refused naming both versions; a
    mixed task is refused naming the files and the header line to add; a v2.1-named task
    with all headers at `2.0` is `format-version-mismatch` and refuses at `control`,
    `closure_refusal` and the producer; an absent directory or one with no phase file is
    `format-version-unknown`; a committed task with headers lowered or deleted is
    `format-version-changed` in `validate`; a Task 278-shaped 2.0 → 2.1 fixture is clean; a
    v2.2 phase set is well-formed and `validate` is clean; the status walk and sibling
    listings carry on past a refused task.
- **TC-11 (FR11): the migration** (Step 9, `t/migrate-v21-to-v22.t`)
  - **Given**: v2.1 fixture trees (clean; a phase In Progress; header-less phase files; v2.0
    subtasks; symlinks at each level)
  - **When**: report mode, then `--write`, including interrupted and repeated runs
  - **Then**: as `d-` Step 9 lists: report mode writes only the migration record; blocks keep
    states, summaries and pointers; verifying records re-sealed and listed with both digests;
    unverifiable ones become `this record could not be verified`; owner-record set unchanged;
    `migrated` and `blank` as specified; judgement items block all writes; closure gate re-run
    on every phase written terminal; interruption after k of n re-seals, conversions or
    header writes resumes byte-identically; half-written trees refuse at the gates; v2.2
    forms composed on a tree still reading 2.1 verify under the v2.2 reader; a second run is
    `already v2.2`; a not-started phase's first round is `none: first round`; symlinks refuse
    with nothing written; the allowlist seed never admits `--write`.
- **TC-12 (FR11, AC3): dry run over this repository** (`g-`)
  - **Given**: a scratch clone of this repository at the `g-` HEAD
  - **When**: the migration runs in report mode, then `--write` in the clone
  - **Then**: it completes, lists its judgement items, and nothing in the working repository
    changes.
- **TC-13 (FR12): deprecation notice** (Step 11)
  - **Given**: v2.1 fixtures once the pool is 2.2
  - **When**: each dispatch point runs
  - **Then**: stdout byte-identical to today's; the notice appears once on stderr; it does not
    fire before Step 11.

### Non-Functional Test Cases
- **NFR1 (performance)**: time the producer on this repository with and without the v2.2
  steps; the added time is seconds, recorded in `g-`.
- **NFR2 (usability)**: each refusal class's message names its cause and what it affects, in
  plain words (asserted per class in TC-6, TC-10, TC-11); the same state reads the same in
  every reviewed phase (TC-8).
- **NFR3 (maintainability)**: checked at review, not by test: one implementation per concern
  (one version reader, one counter, one previous-round selector, one templates locator).
- **NFR4 (security)**: run keys built from verified records only (TC-3 malformed key cases);
  owner routes stay unseeded (allowlist test); kept ends reachable only through this task's
  refs, nothing pushed (TC-2); blank records grant nothing (TC-11); mixed headers refused per
  call and lowered/deleted headers reported by validate (TC-10); migration symlink
  containment (TC-11); re-seals listed with both digests (TC-11).
- **NFR5 (reliability)**: every negative case above refuses or reads `not supplied: <why>`;
  none reads as a first round or as clean; damaged records count towards the limit (TC-6).

## Test Environment
### Setup Requirements
- `CWFTest::Fixtures` temporary git repositories; new fixtures: a v2.2 task tree, a mixed-header
  tree, a lowered-header tree, the rollup tree (`1-chore-rollup`, v2.1 over v2.0), migration
  trees with records, owner records and symlinks.
- Tests drive helpers with `--base-dir` or a fixture git root, never this repository's own
  task tree; no test writes to this repository.
- The `g-` dry run uses a clone in this task's scratch directory, removed afterwards.

### Automation
- `prove -rQ t/` (Perl core only, no CI service); run before each `f-` review round and at
  every `d-` step's commit; `cwf-manage validate` clean at each commit.

## Traceability
| Requirement | Cases | `d-` step |
|---|---|---|
| FR1 | TC-1 | 3, 5 |
| FR2 | TC-2 | 5 |
| FR3 | TC-3 | 4, 5, 6 |
| FR4 | TC-4 | 3, 7 |
| FR5 | TC-5 | 7 |
| FR6 | TC-6 | 2 |
| FR7 | TC-7 | 2, 7, 11 |
| FR8 | TC-8 | 7, 10 |
| FR9 | TC-9 | `i-` |
| FR10 | TC-10 | 1, 8, 11 |
| FR11 | TC-11, TC-12 | 9, `g-` |
| FR12 | TC-13 | 11 |
| AC1 | TC-1 to TC-6, TC-8 | |
| AC2 | TC-7 | |
| AC3 | TC-10 to TC-13 | |
| AC4 | `prove -rQ t/`, `validate` | 12 |
| AC5 | TC-9 | `i-` |

## Validation Criteria
- [ ] TC-1 to TC-13 pass, with results recorded in `g-`
- [ ] Every refusal class has a triggering test whose message names its cause
- [ ] `prove -rQ t/` passes and `cwf-manage validate` is clean
- [ ] The dry run over a scratch copy of this repository completes and lists its judgement items
- [ ] NFR1 timing recorded

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-13 run in g-, TC-9 in i-.

## Lessons Learned
The dry run on this repository (TC-12) found what fixtures could not: 78 historical trees the closure gate holds.
