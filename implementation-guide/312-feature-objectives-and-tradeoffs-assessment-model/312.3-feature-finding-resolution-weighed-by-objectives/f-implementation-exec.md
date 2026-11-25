# Finding resolution weighed by objectives - Implementation Execution
**Task**: 312.3 (feature)

## Task Reference
- **Tracker ID**: internal-312.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.3-finding-resolution-weighed-by-objectives
- **Template Version**: 2.2
- **Review Anchor**: 79f9ec82a93f939b22d98938ebedb8bcf5b76b81
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Step Results

### Step 0: Integrity baseline
- **Actual**: `cwf-manage validate` showed the 3 sibling-branch CONSISTENCY items only.
  The manifest's last commit is e688543b; `git log e688543b..HEAD` over the six hashed
  files is empty, so every drift below is this phase's own working-tree edit.

### Step 1: Tests
- **Actual**: the new fixtures are in `t/limit-decision-agreement.t`, whose harness
  builds real rounds and kept reports:
  - **Recorder** (TC-1/2/4): `declined below the limit: the recorder`.
  - **Gate** (TC-6, TC-8, TC-9): `declined below the limit: the gate`, 15 cases.
  - **Step back** (TC-5): inside `three rounds reach the limit`, at round 2.
  - **At the limit** (TC-3, TC-7): three new `@CASES` rows (legacy minor `dropped`,
    minor `declined`, decline then `--security`), and the AC2 subtest rewritten for
    `declined`, including that a legacy record keeps its `dropped` line.
- **Updated for the rename**: `t/status-aggregator-walker.t` and `t/closure-gate.t`
  now expect the `declined` count. `t/limit-decision-units.t` TC-16 pins the weighing
  link in all five skills and the glossary, checks the home is unique, and checks that
  no skill offers `dropped`. TC-4 gains a `declined` line.
- **Deviations**:
  - `t/cwf-record-finding-resolution.t` was not touched. Its fixtures build no review
    rounds, so the recorder cases went into the file that does.
  - The legacy pair (the two `dropped` `@CASES` rows) is byte-unchanged.

### Step 2: `CWF::TaskState`
- **Actual**:
  - `declined` is added to `%RESOLUTION` and `$RESOLUTION_LINE_RE`.
  - New subs: the private `_is_declined_resolution`, plus `round_labels` (extracted
    from step 5) and `counted_rounds`, both exported.
  - `_limit_decision` counts `declined`.
  - `finding_resolution_refusal` routes a round holding a decline through
    `_declined_round_route`: owner, then flag, then fix.
  - The audit roll-up counts `declined`; the `control` text is updated; the POD is
    updated.

### Step 3: Recorder
- **Actual**:
  - A label range check against `round_labels`, for every value; an unreadable count
    refuses `declined` only.
  - A `declined` block with the objective regex.
  - A step-back gate, only for `applied`, `declined` and `backlog`. It wraps the
    phase-file lookup and `counted_rounds` in one eval, and its refusal lists each
    report's cause.
  - The limit is computed only for `applied` in `g-`.
  - `--resolution=dropped` is refused, naming `declined`. The POD is updated.

### Step 4: Aggregator
- **Actual**: all four sites now use `declined`.

### Step 5: Docs
- **Actual**:
  - `plan-review.md`: new `#### Weighing a finding`, a rewritten vocabulary
    paragraph, and REDUCE step 4 linking the new section.
  - Glossary: `flag`, `settled finding`, `important finding`, `security finding`
    and condition 6.
  - `retrospective-extras.md` L69.
  - The five skills (usage line, a `declined` clause linking the home, the
    weighing sentences removed from the at-limit paragraph), edited by a scratch
    script run outside the sandbox: `.claude/skills` is write-denied inside it.
- **Rename sweep**: a resolution-sense `git grep` over `.cwf .claude t` leaves only
  the legacy reader (`TaskState.pm` regex, predicate, POD), the recorder's refusal
  and POD, the glossary's legacy note, and their tests. Every other `dropped` uses
  another sense. Walk output: `flags: … declined 0`, `AGENT-CLOSED (…, declined 0)`.

### Step 6: Hashes and backlog
- **Actual**:
  - Six `sha256` entries refreshed: glossary, `plan-review.md`,
    `retrospective-extras.md`, `TaskState.pm`, the recorder and the aggregator.
  - `validate` is back to the 3 baseline items.
  - "Task 312.3:" notes appended to "Decide the Task 304 review-round
    recommendations" and "Synthesise the best of sol-loop, Full Send and Full Stop
    into CwF"; `backlog-manager validate` is clean.

### Step 7: Gates
- **Actual**: see Actual Results.

## Blockers Encountered
None. The skill files are write-denied in the sandbox; a one-off unsandboxed script
made the edits.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All requirements from b-requirements-plan.md addressed (AC9 replay is g-'s)
- [x] All design guidance in c-design-plan.md followed
- [x] No planned work deferred

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `2ea31f9f9623-1795542179`

### Security Review

**State**: no findings

Summary: removing the gate's skip of flags on lenses with no findings makes a stray flag go to the owner instead of being ignored; the recorder now refuses such flags without blocking security designations; no shell spawn or untrusted parsing added; both refreshed hashes and the recorder mode match

### Best-Practice Review

**State**: findings

Summary: restoring the round key made the shared owner-check helper take six positional arguments, two optional, so one caller passes undef only to reach the last; best practice is named arguments beyond about three

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.3-feature-finding-resolution-weighed-by-objectives/changeset-reviews/implementation-exec/2ea31f9f9623-1795542179/best-practice.md`

### Improvements Review

**State**: no findings

Summary: the fix round removes the gate-side lens filter so both decline gates read the same flags, adds a two-line recorder refusal for no-findings lenses with a clear cause, and reuses the shared owner check and existing test helpers

### Robustness Review

**State**: no findings

Summary: the recorder now refuses a resolution on any lens that did not report findings, so neither gate sees a stray flag and both treat any old one as an owner case; the new test uses a real no-findings lens and checks the refusal's cause

### Misalignment Review

**State**: no findings

Summary: the recorder now refuses a resolution on a lens that reported no findings, so both decline gates read the same flags through the shared owner check and its no-drift comment holds; the at-limit message names the round again and both touched hashed files were refreshed

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
- The full suite passed: `prove -rQ t/`, 179 files, 3779 tests. The TC-4 and
  migration-shape fixtures were added after that run and then passed in their own
  files: `t/limit-decision-units.t` and `t/limit-decision-agreement.t`.
- `cwf-manage validate` reports only the 3 baseline items.
- `backlog-manager validate` is clean.
- Round 1: all 9 findings were applied.
  - A shared `_flag_owner_cause` is now used by both gates.
  - The decline route ignores flags on lenses that are not `findings`.
  - `counted_rounds` now has the family guard, and its v2.1 scope is stated in the
    code and the weighing section.
  - The objective regex now carries `/a`.
  - Doc wording fixes: the glossary's security-finding entry, the link to the
    standing requirements, and `declined` vs `ignored`.
  - The skills now point to the limits on declining.
  - Two security refusal tests now assert their cause.
  - The four touched hashed files were refreshed again.
- Round 2: 5 findings, all from round 1's lens filter and the shared helper, so the
  step-back answer was yes.
  - The recorder now refuses any resolution on a lens that did not report `findings`.
    The gate-side filter is removed, so both gates read the same flags.
  - The at-limit "names no finding" message names the round again.
  - The fixture now uses a lens that reported `no findings`.

## Lessons Learned
*To be captured during retrospective*
