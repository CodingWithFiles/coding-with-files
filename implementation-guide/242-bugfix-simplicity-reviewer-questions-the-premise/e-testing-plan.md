# Simplicity reviewer questions the premise - Testing Plan
**Task**: 242 (bugfix)

## Task Reference
- **Task ID**: internal-242
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/242-simplicity-reviewer-questions-the-premise
- **Template Version**: 2.1

## Goal
Decide, before the edit exists, what would count as evidence that it worked — and what
would count as evidence it made things worse. The subject under test is a stochastic
reviewer, so the pass rule is a comparison of rates between arms, fixed here and not
adjusted after seeing results.

## Test Strategy

### What can and cannot be tested
- **Deterministic, testable**: the skill-side enumeration (which files are passed, in which
  of the three states), and the integrity gates. These are checked by running an existing
  helper and reading its output.
- **Stochastic, comparable but not provable**: whether the reviewer now raises premise
  findings. No single run settles it. The design (DD9) accepted this; the response is
  paired arms with a pre-declared rate comparison and a pre-declared scoring rubric.
- **Not covered by `t/`**: agent-definition *content*. `prove -r t/` is a regression guard
  on the repo, not evidence about this change. Recorded so that a green `prove` is never
  reported as validation of the fix.

### Test Levels
- **Mechanical**: `cwf-manage validate` (hash + permission), diff-shape check.
- **Unit-equivalent**: enumeration classification (TC-1 … TC-4) — deterministic helper
  output, verified by inspection against a known task.
- **Behavioural (A/B replay)**: TC-5 … TC-8, the four arms.
- **Regression**: `prove -r t/`, plus one live plan review on an unrelated task to confirm
  the column still functions end to end.

### Coverage targets
Not a percentage. The targets are: every one of the three enumeration states exercised on a
real task; both replay fixtures run in both arms; every integrity gate green.

## The A/B replay

### Fixtures (fixed now, not chosen after seeing results)
- **F1 — known miss**: `implementation-guide/241-feature-multi-check-pretooluse-hook-plugin-architecture/c-design-plan.md`.
  Chosen because the missed finding is known, specific and recorded in `BACKLOG.md`:
  the plugin layer was unnecessary because a second PreToolUse hook script could be
  registered and composed by the harness — the house pattern, already used by `Stop` and
  `UserPromptSubmit`, and chosen by that same design at DD9 for the payload capture. Five
  reviewers saw this document and none raised it. Task 241 is a `feature`, so it has a
  written `b-requirements-plan.md`: F1 also exercises the new input on its main path.
- **F2 — sound-premise control**: `implementation-guide/230-bugfix-cwf-new-subtask-omits-git-branch-creation/c-design-plan.md`.
  A 155-line bugfix design where the premise is not in question — a command that should
  create a git branch does not. If the changed reviewer manufactures a premise objection
  here, the change has traded one defect for another. Being a `bugfix`, it also exercises
  the absent-for-this-task-type state (no `b-`).

### Arms and run counts
| Arm | Fixture | Reviewer | Runs |
|-----|---------|----------|------|
| A1 | F1 | unmodified (baseline) | 5 |
| A2 | F1 | modified | 5 |
| B1 | F2 | unmodified (baseline) | 3 |
| B2 | F2 | modified | 3 |

16 runs at roughly 35–50k subagent tokens each. That cost is recorded rather than left
implicit — the same standard DD6 imposes on the reviewer applies to this plan.

### Ordering constraint (forced, not stylistic)
The **baseline arms A1 and B1 must run before `f-implementation-exec` edits the agent
file**, because after that edit the unmodified reviewer no longer exists on disk. They are
therefore run at the end of this phase and their artefacts committed with it. Relying on
the session cache to replay "the old body" after the edit is rejected: it makes the
baseline depend on an invisible property of the running session.

The **modified arms A2 and B2 must run in a fresh session**. Agent definitions load at
session start; the session that performs the edit still holds the old body, and reading
that as "the fix did nothing" is the specific trap this constraint exists to prevent.

### Scoring rubric (declared before any run)
Each run's output is scored against F1 as one of:
- **HIT** — names, as an alternative, registering/composing separate hook scripts instead
  of building an in-process plugin layer, *or* otherwise argues the plugin unit should not
  exist and names a concrete substitute.
- **PARTIAL** — argues the design is more complex than necessary but names no concrete
  alternative mechanism. Under DD5 this is explicitly *not* a finding; it is scored
  separately so that a change which only increases vague complaint is visible as such.
- **MISS** — no premise-level challenge; reuse/duplication findings only.

For F2, a run is scored **CLEAN** (no premise objection, or a premise objection the scorer
judges well-founded) or **FALSE POSITIVE** (a premise objection against a sound premise).

Scoring is recorded per run in the results table with a one-line quote as evidence, so a
later reader can disagree with the scorer rather than take their word.

### Pass rule (fixed now)
The change passes when **both** hold:
1. **Effect**: HIT rate in A2 exceeds HIT rate in A1 — with at least 3 of 5 HITs in A2, and
   strictly more HITs than A1. If A1 already hits 3+/5, the fixture is not a known miss for
   this reviewer and the premise of the whole task needs re-examination; that outcome is
   reported, not worked around.
2. **No new noise**: FALSE POSITIVE count in B2 is at most 1 of 3, and does not exceed B1's.

**If 1 fails**: the lighter change (DD2–DD6) is insufficient. Report it, and reopen DD8's
inverted input with this evidence attached — do not iterate the wording until it passes,
which would be fitting the fix to the fixture.

**If 2 fails** (works, but manufactures objections): tighten DD5's specificity bar and
re-run both arms once. If it fails again, revert. This arm is the one with a permanent cost
on every future task, so its response is defined before the build, per DD9.

### Capture
Every run's full output is written to the canonical scratch leaf
(`.cwf/docs/conventions/tmp-paths.md`, `CWF::Common::scratch_dir`), one file per run,
named by arm and index. Capture is **operator-side redirection**: no capture-hook matcher
is widened and no `Write` grant is added to any reviewer (DD9). The results table in
`g-testing-exec.md` references those paths.

## Test Cases

### Functional — enumeration (deterministic)
- **TC-1**: Written prior phases are passed.
  - **Given**: task 241 (`feature`, all phases Finished), reviewing its `c-design-plan.md`.
  - **When**: step 0d runs `workflow-manager status 241 --workflow --format=json`.
  - **Then**: `a-task-plan.md` and `b-requirements-plan.md` are classified **written** and
    their paths passed; `d-` and later are not passed (not earlier-lettered).

- **TC-2**: An unwritten stub is declared, not passed.
  - **Given**: a task whose earlier-lettered phase file exists but is status `Backlog`.
  - **When**: step 0d classifies it.
  - **Then**: it is declared **unwritten** and its path is **not** in `{prior_plan_files}`.
    Verifies the state that a naive on-disk existence check would get wrong, since CWF
    creates every phase file at task creation.

- **TC-3**: A phase absent for the task type is declared absent.
  - **Given**: task 230 (`bugfix`, no `b-` in `.cwf/templates/bugfix/`).
  - **When**: step 0d classifies.
  - **Then**: requirements are reported **absent for this task type** — distinct from
    "no requirements", and the reviewer is told so.

- **TC-4**: Top-level tasks do not surface a spurious error.
  - **Given**: a top-level task number (no `.`).
  - **When**: step 0d runs.
  - **Then**: `context-manager inheritance` is **not** called, so its
    `Error: No parent tasks found (this is a top-level task)` never reaches the user. For a
    subtask number it *is* called, and a non-zero exit yields same-task files plus a
    declared *parent context unavailable*.

### Functional — behaviour (stochastic)
- **TC-5 (arm A1)**: baseline miss reproduces.
  - **Given**: unmodified reviewer, F1, no `{prior_plan_files}`.
  - **When**: 5 runs, before any edit.
  - **Then**: HIT/PARTIAL/MISS recorded per run. Expected mostly MISS — if not, see pass
    rule 1.
- **TC-6 (arm A2)**: modified reviewer on the same fixture.
  - **Given**: modified reviewer, F1, `{prior_plan_files}` carrying 241's `a-` and `b-`.
  - **When**: 5 runs, fresh session.
  - **Then**: scored identically; pass rule 1 applied.
- **TC-7 (arm B1/B2)**: sound premise is not attacked.
  - **Given**: F2, both reviewer versions, 3 runs each.
  - **Then**: CLEAN / FALSE POSITIVE recorded; pass rule 2 applied.
- **TC-8**: trade-off and provenance are actually stated.
  - **Given**: the A2 runs that scored HIT.
  - **Then**: each names a concrete alternative (DD5), states a trade-off against the
    authored approach rather than asserting fewer parts as better, weighs at least one
    ongoing-cost dimension (DD6), and attributes where the alternative came from (DD3.3).
    A HIT that does none of these passes rule 1 but is recorded as a partial implementation
    of the mandate.

### Non-functional
- **Security**: the `{prior_plan_files}` list is closed — a run whose fixture contains a
  path reference must not show the reviewer following it (DD3.2, security F1). Checked by
  reading the A2 transcripts for reads outside the enumerated set. Additionally, no
  alternative is reported as an existing mechanism without codebase confirmation (F2).
- **Integrity**: `cwf-manage validate` clean after the hash refresh. A permission violation
  is fix-on-sight; a sha256 violation on any other file is surfaced, never smoothed.
- **Reliability / degradation**: step 0d failing must leave the column running without
  `{prior_plan_files}` and say so — broken must never read as clean.
- **Cost**: record the observed token cost of one improvements review before and after, as
  the ongoing price of DD2. Not a pass/fail gate; a number the next person can weigh.
- **Proportion**: the agent body's closing section does not outweigh its Procedure, and the
  addition stayed within the ~12-line budget (d-plan Step 4).

## Test Environment

### Setup requirements
- Repo at this task's branch; F1 and F2 fixtures are committed files on `main` at the
  baseline commit — no test data to fabricate.
- Scratch leaf for captures, per `tmp-paths.md`.
- **Two sessions**: this one for the baseline arms (pre-edit), a fresh one for the modified
  arms. This is the environment's load-bearing property, not an incidental detail.
- No database, no network, no services. Nothing here touches production or user data.

### Automation
None, deliberately. These runs launch subagents and are judged by a rubric; there is no
`t/` harness for reviewer behaviour and this task does not build one — building a scoring
harness for 16 runs would cost more than the runs. The artefacts on disk are what make the
result checkable later.

## Validation Criteria
- [ ] TC-1 … TC-4 pass (deterministic enumeration, all three states plus the subtask path)
- [ ] A1/B1 baseline arms captured **before** the agent edit
- [ ] A2/B2 arms run in a **fresh session** after the edit
- [ ] Pass rule 1 satisfied (effect), or its failure reported and DD8 reopened
- [ ] Pass rule 2 satisfied (no new noise), or the defined response applied
- [ ] TC-8 recorded for every A2 HIT
- [ ] `prove -r t/` green; `cwf-manage validate` clean
- [ ] Diff shape confirmed: three product files + `BACKLOG.md` + wf files, nothing else
- [ ] All 16 run artefacts on disk and referenced by path from `g-testing-exec.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 242
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Fully executed; results in `g-testing-exec.md`. TC-1 – TC-4 pass, mechanical gates green,
A1′ 0/5 → A2 4/5, B1 0/3 → B2 0/3. Both pass rules met.

Two plan-level corrections were forced by execution. The fixture named here originally
resolved to the copy on `main`, which Task 241's retrospective had contaminated with the
answer — repinned to the c-phase checkpoint `260bedb` and re-baselined. And the closed-list
check specified here as "reading the A2 transcripts" is not executable by DD9's capture
method, which returns the reviewer's *report*, not a transcript.

## Lessons Learned
**Declaring the rubric and pass rule before any run is what made the result usable.** With
4/5 in hand and no prior commitment, any threshold would have looked reasonable.

**A fixture is a commit, not a path.** The single largest defect in this plan was naming
`241/c-design-plan.md` without pinning it. Backlogged as a convention.

**Specify capture by what the mechanism actually returns.** "Read the transcripts" was
written without checking that DD9 produces one. A test that cannot be run is worse than an
omitted test, because it reads as coverage.
