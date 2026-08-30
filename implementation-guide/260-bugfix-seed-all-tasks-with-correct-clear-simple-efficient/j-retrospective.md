# Seed all tasks with correct/clear/simple/efficient - Retrospective
**Task**: 260 (bugfix)

## Task Reference
- **Task ID**: internal-260
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/260-seed-all-tasks-with-correct-clear-simple-efficient
- **Template Version**: 2.1
- **Retrospective Date**: 2026-08-30

## Executive Summary
- **Duration**: 2 days (2026-08-29 → 2026-08-30), estimated `<1 day` — variance ≈ +100%
- **Scope**: The four standing requirements now reach every task by construction. Final
  scope is wider than planned in one structural way the plan did not foresee: three task
  types (`bugfix`, `chore`, `hotfix`) gained a `b-requirements-plan.md` phase they did
  not have, because the design's chosen home for the four is the requirements file.
- **Outcome**: Success. All five success criteria met. 95 files changed
  (+8963 / −196) across 19 checkpoint commits; suite 1513 → **1556** tests, all
  successful; `cwf-manage validate` OK with every recorded file at its captured mode.
  One qualification, carried deliberately: **this task's own code review is recorded
  `deferred`, not passed** (see Quality Metrics).

## Variance Analysis

### Time and Effort
- **Estimated** (a-task-plan): `<1 day` total, "Low (edit volume) / Medium (placement
  decision)". No per-phase estimate was given — the plan treated the work as a template
  edit plus a lens reconciliation.
- **Actual**: two days, 19 checkpoint commits.
  - Planning / requirements / design: day 1, including **two design revisions** — the
    four were first placed in `a-task-plan.md`, then moved to the requirements file
    (`c-design-plan` rev 2), which is what forced the b-phase widening.
  - Implementation / testing plan: day 1 into day 2 (both re-committed after the design
    move).
  - Implementation exec: day 2, nine planned edits plus four review-driven fixes.
  - Testing exec: day 2, 16 cases against a planned 14.
- **Variance and its cause**: the estimate priced the *edit*, not the *decision*. The
  plan's own risk register named the placement question as the Medium-complexity half
  and then estimated as though the Low half dominated. Everything over budget descends
  from one decision — where the four live — and that decision was re-taken once after
  the first design was written.

### Scope Changes
- **Additions**
  1. **`b-requirements-plan.md` for `bugfix`, `chore` and `hotfix`.** Not in the plan.
     Once the four live in the requirements file, the three types without that phase
     cannot carry them. Three symlinks, three `%WORKFLOW_FILES` entries, and a
     `SubtaskGate` carve-out so a *finished legacy* subtask directory that predates the
     new phase does not become permanently blocking.
  2. **A drift gate between the two encodings of the per-type step set.** The symlinks
     say what lands on disk; `%WORKFLOW_FILES` says what consumers see. Nothing had ever
     reconciled them. Adding a phase to three types made that gap load-bearing, so the
     task added an assertion that fails when the two disagree.
  3. **Four fixes to code this task had just written**, from the `f-` changeset review
     (see Quality Metrics).
  4. **A root-cause fix to both exec SKILLs' verdict-recording contract**, from the `g-`
     security review — outside the task's subject, but it is the cause of this task's
     own degraded review state.
- **Removals**: none. No requirement was descoped.
- **Impact**: roughly doubled the change surface and is the whole of the schedule
  variance. It also produced the task's most durable artefact — the drift gate — which
  was not asked for and would not exist had the placement decision gone the other way.

### Quality Metrics
- **Test coverage**: 1513 → **1556** assertions (+43) across five files, one new
  (`t/template-copier-standing-requirements.t`). Every behavioural edit has direct
  tests; both data edits have assertions that fail on their absence. Branch coverage is
  not measured — `Devel::Cover` is non-core and out of reach for this project — so the
  table counts assertions and says so.
- **Defect rate**: **twelve** problems surfaced during the task.
  - 4 by the planned tests — three of which were defects in the *plan's* assertions
    about `cwf-markdown-reader`, not in shipped code.
  - 2 by pointing the new check at this task's own requirements file on its first live
    run: a real defect in that file, and a latent encoding defect in
    `atomic_write_text`'s bytes-vs-text contract (latent in **eight** other callers,
    recorded as a backlog entry rather than swept in).
  - 4 by the `f-` changeset review, **every one of them in code this task wrote and
    every planned test had passed over**: no encoding layer on either file handle, an
    empty template anchor carrying `undef` line numbers into a mid-copy abort, an
    unguarded `find_git_root()` in a script that supports non-git trees, and a mutated
    process-global STDERR whose restore path could silence all later diagnostics.
  - 1 by a review-driven test on its first run: `check_perl5opt`'s own warning contained
    an em-dash, so the diagnostic about missing UTF-8 support emitted "Wide character in
    warn" into its own middle.
  - 1 by the `g-` security review — a record defect in this task's own files (below).
- **Review state — not clean, and recorded that way**: five `**State**:` lines written
  into `f-` were malformed (`findings — \`path\`` on the token line; `TaskState.pm:882`
  captures to end-of-line). A fully reviewed phase therefore read as *unreviewed*, the
  review anchor never advanced, this phase's changeset was measured from the task
  baseline at 1121 production lines against a 1000 cap, and **the code portion of the
  `g-` review is recorded `deferred`**. The docs were reviewed; the code was not. All
  five lines are corrected and the contract is fixed in both SKILLs, but the deferral
  stands as recorded — a deferred review is not a passed one.
- **Record accuracy**: `g-testing-exec.md` states the suite at **1551 (+38)**. It was
  written before TC-M and TC-R12 landed; the true figure is **1556 (+43)**. Surfaced
  here rather than corrected in place — `g-` is a Finished phase file owned by
  `/cwf-testing-exec`, and this phase does not edit around the skill that owns it.

## What Went Well
- **The gate was observed gating.** The `%WORKFLOW_FILES` ↔ symlink assertion was
  watched green before the symlinks landed and red the moment they led. An assertion
  never seen green proves nothing when it later goes red; this one earned its place.
- **The mechanism was used in anger against its own author on day one.** Pointing
  `plan-mechanical-check` at this task's own `b-` file found a defect in that file *and*
  a shipped encoding defect underneath it. That is the single strongest piece of
  evidence the task produced, and it cost one command.
- **Empirical claims were tested, not reasoned to.** Three plan assertions about the
  markdown reader were disproved by three-line probes. Where a plan asserted behaviour
  the tree does not have, the test was rewritten to pin the behaviour that holds — and
  the stale comment that had been written into `CWF::Common` on the strength of the
  wrong assertion was corrected too, after it misled a plan reviewer into a finding.
- **A regression test was verified to fail against the reverted fix before being kept**,
  and asserts on stderr rather than file content — a mangled write reads back correctly
  through a decoding layer, so a content assertion would have proved nothing.
- **Review findings were fixed at the class, not the instance.** The STDERR redirect was
  deleted rather than guarded; the empty-section disposition was fixed in `md_section`
  rather than at the callsite; the malformed verdict lines produced a SKILL contract fix
  rather than five corrections.
- **Two findings were recorded as backlog entries rather than swept into scope** — the
  `atomic_write_text` caller audit and the shared-rules pointer fix for eight other
  agents. Both are real; neither is this task's subject.

## What Could Be Improved
- **The estimate priced the edit and ignored the decision.** The plan's own risk
  register identified the placement question as the hard part, then estimated `<1 day`
  as though the template edit dominated. When a plan names a decision as the
  Medium-complexity half, the estimate must be the decision's, not the edit's.
- **The design was written before the placement was settled, and had to be rewritten.**
  `c-design-plan` rev 2 moved the four from `a-` to `b-`, which invalidated the
  implementation and testing plans and forced both to be re-committed. Placement was an
  explicit Open Decision in `a-`; carrying it unresolved into a full design cost a whole
  design cycle.
- **Every test in the plan was green through four real defects.** Each of the four is a
  failure of the *environment or the boundary* — a missing encoding layer, a
  permitted-but-unexercised branch, an absent repo, a global handle — and test fixtures
  normalise exactly those. The suite could not have found them; only a reviewer reading
  the code against its environment could.
- **A record defect degraded the task's own quality gate.** Five malformed lines cost
  this task its code review. The failure was silent in both directions: nothing warned
  when the lines were written, and the only symptom was a phase quietly reading as
  unreviewed.
- **Both exec SKILLs had been stating this contract loosely for their whole life**
  ("followed by the report path as a pointer"), and it took a review of an unrelated
  task to notice. A contract whose violation is silent needs its shape stated
  literally, not described.

## Key Learnings

### Technical Insights
- **A double encoding of the same fact is invisible until something forces the two
  copies apart.** The symlink sets and `%WORKFLOW_FILES` had disagreed harmlessly for as
  long as no type's step set changed. Adding a phase to three types was the first event
  that could break them, and it is what made the gate worth writing.
- **`atomic_write_text` declares `binmode ':raw'`, so its contract is bytes and the
  caller owns the encoding.** The em-dash in a new finding string was the first
  non-ASCII character ever to reach it from this script. Eight other callers share the
  gap.
- **A warning about missing Unicode support must not require Unicode support.** A
  diagnostic's own text is part of its failure path.
- **A byte-identical comparison passes on a symmetrically mangled pair.** TC-3's `diff`
  could not see the encoding defect; only pinning the codepoint after decoding could.
- **Recorded permissions are a ceiling, not a target, and "the recorded value" is not
  "what the siblings have on disk".** The plan conflated the two and would have made the
  new convention the only one in the tree carrying group/other read — legal against the
  manifest, and wrong.

### Process Learnings
- **Estimate the open decision, not the edit it implies.** This is the whole of the
  schedule variance and it was predictable from the plan's own text.
- **Resolve placement-class Open Decisions before writing the design, not inside it.**
  A design that re-takes its own foundational decision invalidates everything downstream
  of it.
- **A green suite is a statement about the logic, not about the environment.** The
  review MAP is not a redundant second opinion — on this task it was the only thing that
  could see four of the defects, and it found three of them through more than one lens.
- **Run a new checker against real content on the day it is written.** Two defects, one
  command, before any of it shipped.
- **A verification record that cannot be distinguished from a weaker one is not yet
  correct.** Three best-practice findings said the record overstated what had been
  verified, and all three were answered with tests rather than with prose.

### Risk Mitigation Strategies
- **"Boilerplate blindness" (the plan's top risk) was mitigated as designed** — the four
  are not merely present, they are compared back by `plan-mechanical-check` at
  requirements review, so they are cited rather than read past.
- **"Two sources of truth" was mitigated by subordination, not replacement.** The
  existing `Testability → Readability → Consistency → Simplicity → Reversibility`
  ordering was reconciled under the four in one place; no list was deleted and no
  competing precedence asserted.
- **"Retrofit ambiguity" held**: scope stayed at newly created tasks, confirmed by
  `git ls-files` showing no existing task file touched.
- **Unforeseen risk that materialised**: a *record-format* failure degrading a quality
  gate. It was caught only because a reviewer read the record rather than the code.
  Nothing in the workflow validates a `**State**:` line at the moment it is written.

## Recommendations

### Process Improvements
- When a plan's risk register names a decision as the complex half, the effort estimate
  must be attached to that decision explicitly, not to the edit volume.
- Treat an unresolved placement-class Open Decision as a gate on the design phase.
- **Validate `**State**:` lines at write time.** The `stop-stale-status-detector` hook
  already inspects status; a verdict line whose token matches no terminal value is the
  same class of defect and is currently silent. Recorded below as future work.

### Tool and Technique Recommendations
- **Point a new checker at the task's own artefacts before the task ends.** Cheap, and
  it found two defects here.
- **Verify a regression test fails against the reverted fix before keeping it**, and
  choose the assertion target by asking what a *partially* broken implementation would
  still pass — stderr, not file content, when a decoding layer sits in between.
- **Prefer deleting a failure class to guarding it** (`run_quiet` over redirect-and-
  restore): ~17 lines removed and a failure path that could not report failure removed
  with them.

### Future Work
- **Open owner decisions, carried forward unresolved:**
  1. **D2's `hotfix` / `Skipped` question** — whether a hotfix should carry the
     requirements phase as `Skipped` rather than as a live phase. Recorded open in `c-`.
  2. **The `{{standingRequirements}}` token alternative** to the anchor-and-splice. Its
     cost is now concrete — it removes the second reader invocation, the range
     re-verification, and the fenced-block boundary case. Blocked only by the stated
     preference for a self-documenting anchor.
  3. **`c-design-plan.md` carries the same record defect** as `f-` did: trailing
     parentheticals on its `Report:` lines, so `TaskState.pm:885` captures nothing. Not
     fixed — `c-` is a Finished phase file owned by `/cwf-design-plan`.
  4. **`g-testing-exec.md`'s suite figure is stale** (1551/+38 against an actual
     1556/+43). Same reasoning: owned by `/cwf-testing-exec`.
- **Backlog entries recorded during this task** (all already in `BACKLOG.md`):
  - Derive `%WORKFLOW_FILES` from the template symlinks, deleting the second encoding
    (chore, High)
  - Namespace reviewer captures per run instead of sweeping them (bugfix, High)
  - Add a `.cwf.local/` override root for shipped artefacts (feature, Medium)
  - Audit `atomic_write_text` callers for the bytes-vs-text contract (bugfix, Medium)
  - Widen the shared-rules pointer fix to the remaining eight agent definitions
    (bugfix, Medium)
- **New entry from this retrospective**: validate `**State**:` verdict lines at write
  time (see Process Improvements).
- **Deferred review to re-run**: the code portion of this task's changeset was never
  reviewed. It should be covered by a review over a smaller changeset.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-08-30
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning artefacts: `a-task-plan.md` … `g-testing-exec.md` in this directory
- Changeset review reports: `changeset-reviews/implementation-exec/` (5 lenses) and
  `changeset-reviews/testing-exec/` (2 lenses), each with an author-response header
- Convention shipped: `.cwf/docs/conventions/standing-requirements.md` — the sole
  definitional home of R1–R4
- Checkpoint commits: preserved on the task's checkpoints branch (see Step 10)
