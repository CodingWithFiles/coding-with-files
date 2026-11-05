# Namespace reviewer captures per run - Retrospective
**Task**: 277 (bugfix)

## Task Reference
- **Task ID**: internal-277
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/277-namespace-reviewer-captures-per-run
- **Template Version**: 2.2
- **Retrospective Date**: 2026-09-19
- **Review Anchor**: bb4b199de14243fba15d589351cfac5bd01393d6

## Executive Summary
- **Duration**: 1 day (estimated: 1 day, variance: 0%)
- **Scope**: The title proposed namespacing captures under a per-run directory. The
  design chose the opposite: delete the sweep and keep the flat path, because Task 273's
  run marker already carries an epoch and Task 274 already preserves each round under a
  run-keyed directory in git. Namespacing the *scratch* path would have added a third
  place where run identity is spelled to solve a problem the dating already solves. That
  narrowing was surfaced as a decision, and the discarded half is backlogged.
- **Outcome**: Success. The three-incident loss class (Tasks 253, 260, 276) is closed —
  the boundary no longer deletes anything. Both backlog entries retire. The change is a
  net subtraction: one deleter removed, one comparison hardened at the single site that
  already made it, one invocation reordered. No new component, flag, cause token or
  run-identity scheme.

## Variance Analysis
### Time and Effort
- **Estimated**: 1 day total (a-task-plan.md gave no per-phase split)
- **Actual**: all eight phases on 2026-09-19; the bulk of the elapsed time was the two
  exec review rounds, not the code
- **Variance**: on estimate. The estimate held because the plan's premise held — the
  boundary was already one function (`CWF::ArtefactHelpers::begin_review_run`) and the
  report filename already had one speller (`CWF::Common::review_report_path`). Where the
  time actually went was not where the estimate assumed: the implementation was small,
  and the review rounds (26 findings across five lenses at `f`, two lenses at `g`) did
  the design work.

### Scope Changes
- **Additions**:
  - **FR8 — preservation must not depend on an advisory prose step.** Added mid-
    requirements after the plan review, then only partially met: the *ordering* was
    fixed, but preservation is still a step a session can skip. The `Stop`-hook backstop
    that would close it is backlogged rather than built.
  - **`CWF::SecurityReview::overwrite_licensed`.** Not planned. Extracted during the `f`
    review round because the capture hook's arm licensing a destructive overwrite was
    unreachable in-process and so had no test that fails when inverted.
  - **`t/checkpoint-commit-staging.t`.** Not planned. Added at `g` after best-practice
    and security independently showed the motivating defect was verified only by a
    one-off look at this task's own commit.
  - **Preservation moved before the classify.** The decisive change of the task, and
    unforeseen at plan time — see Key Learnings.
- **Removals**:
  - **Per-run scratch namespacing**, the change the task is named for. Deferred with a
    backlog entry; the dating supersedes the need.
  - **The `Stop`-hook backstop for FR8/AC7**, deferred to its own entry.
- **Impact**: the removals shrank the change and the additions hardened it. Neither moved
  the date.

### Quality Metrics
- **Test Coverage**: `prove -r t/` — 114 files, 2281 tests, PASS. `cwf-manage validate`
  OK. Test count moved 2242 → 2281 over the task. TC-1/TC-2 were demonstrated failing on
  the pre-change code before the fix landed.
- **Defect Rate**: no defect escaped a phase. Two defects were found *by* the reviews and
  fixed in-round: `cwf-checkpoint-commit` staging untracked strays (narrowed to `git add
  -u` and made fail-closed), and the preservation/classify ordering.
- **Performance**: not a performance task; no target set, none measured.

## What Went Well
- **The review rounds earned their cost, measurably.** Robustness finding 1 at `f` found
  a defect in the *plan*, not the code: ordering preservation after the classify made a
  round unrecoverable whenever the classify refused — the reports would sit complete in
  scratch, uncommitted, and the instructed re-run would overwrite them at the new
  boundary. The security lens reached the same ordering from the opposite direction. That
  is two independent lenses converging on a fault that six phases of planning had missed.
- **Reviewer suggestions were taken as given where they were right.** `overwrite_licensed`
  came from the security lens verbatim, and closed a coverage gap *and* a maintenance
  hazard (a later unification of the two staleness predicates is now visibly wrong rather
  than merely commented against).
- **Deleting beat adding.** Every alternative considered at design time added a
  mechanism. The chosen fix removes one.
- **The asymmetry was made explicit rather than tidied.** Two predicates now answer "is
  this report stale?" with deliberately opposite directions — `<=` in `classify_dir`
  (a wrong "stale" costs a loud `missing:` line) and strict `<` at the capture hook (a
  wrong "stale" destroys a real report). Both are named, tested and cross-cited.
- **Limitations were recorded rather than smoothed.** TC-19 is four-sixths and says so,
  with the detection chain that actually carries it; whether the harness surfaces an
  exit-0 hook's STDERR is recorded as unverified.

## What Could Be Improved
- **The task's own title encoded a solution.** "Namespace reviewer captures per run" named
  a mechanism, and the design phase had to spend effort arguing its way out of it. A
  backlog entry that states the loss and leaves the fix open would have cost less.
- **`run-attribution: ledger-absent` fired on this task's own `f` round and changed
  nothing.** The straggler refusal was silently off for a review round of the very
  subsystem being repaired. It is reported in prose, parsed by nobody, and gated on by
  nothing. Backlogged during the review window.
- **The capture hand-back defect reached its sixth observation** — the security reviewer's
  first capture was a 17-byte stub. Recovery worked (the stub classified `error`, so the
  monotonic gate admitted a re-emit as an upgrade), but six observations is no longer a
  rare event.
- **`fix-security` clamping dropped exec bits three times** on hashed scripts chmod'd for
  editing. Each was caught and corrected, but the edit-a-hashed-script loop still costs a
  manual `chmod` back to the recorded mode every time.
- **A `CORE::GLOBAL::stat` override written in the test body was inert** and the test
  passed while asserting nothing. Two failing assertions revealed it. A test that passes
  for the wrong reason is the failure mode that most resembles success.

## Key Learnings
### Technical Insights
- **Run-epoch dating does not substitute for the straggler refusal.** A straggler's report
  is written *now*, so its mtime is current and `classify_dir` accepts it. This is the
  load-bearing argument for keeping the ledger honest and is why the attribution token
  needs a gate rather than a mention.
- **A `CORE::GLOBAL::*` override only reaches call sites compiled after the override
  exists.** It must be installed in a `BEGIN` block above the `use`, or it is inert
  against an already-loaded module.
- **Extracting a predicate for reachability is a legitimate reason for a single-callsite
  export.** The hook is a subprocess; nothing in-process could fail its `fstat`. Moving
  the predicate into the module made the arm testable and named its direction. The
  function's own header records both reasons, because the improvements lens would
  otherwise flag it correctly.
- **Removing one guard promotes the remaining ones.** The two mtime comparisons were one
  control among several while the sweep existed; deleting the sweep made them the only
  separation between rounds. The same edit that simplifies can raise the stakes on what
  is left.

### Process Learnings
- **Ordering constraints between a refusal and a durability step belong in the design
  phase, and were found in review instead.** The general shape: when step A can refuse and
  step B makes the work durable, B goes first. Nothing in the planning checklists asks
  that question.
- **Two lenses converging from opposite directions is the strongest signal the MAP
  produces.** Both the ordering fix and the `overwrite_licensed` extraction were
  double-sourced; both were applied without argument. Single-lens findings took longer to
  adjudicate and four were recorded rather than applied.
- **Stating a limitation honestly is cheaper than defending a warrant.** The best-practice
  lens attacked TC-19's justification ("they share one emitter") and was right; the
  answer was to change the record to the detection chain that actually holds, not to add
  four fixtures. The reviewer accepted it.

### Risk Mitigation Strategies
- Both high-priority risks from `a-task-plan.md` were mitigated as planned and neither
  materialised: no test invoked a live helper against the real task scratch (the Task 272
  incident did not repeat), and the producer/consumer pair changed together with a test
  reading a report back *through* the consumer path.
- The medium risk "this task's own reviews run on the code being changed" paid off as
  designed: the `f` round exercised the new boundary and surfaced `ledger-absent`, which
  is signal the tests could not have produced.

## Recommendations
### Process Improvements
- **Add an ordering question to the design checklist**: for each step that can refuse,
  name what becomes unrecoverable if it refuses, and put the durability step before it.
- **Backlog entries should state the loss, not the fix.** A title naming a mechanism
  costs the design phase the work of arguing its way out.

### Tool and Technique Recommendations
- `utime`-fabricated fixture times rather than sleeps for every mtime boundary case —
  used throughout this task with no flakiness.
- The `sha256sum` + manual `script-hashes.json` edit loop stays. No `recompute-hashes`
  tool: the friction is the feature.

### Future Work
Three entries are already on the backlog and are the follow-up set for this task:
- **Record `run-attribution` as a parsed field and refuse closure unless it is `ok`**
  (High) — added during this task's review window, with the owner-designed
  `template | in-flight | ok | ledger-absent | ledger-unavailable` vocabulary.
- **Namespace the scratch capture path per run (deferred from Task 277)** — the discarded
  half of this task's title.
- **Stop-hook backstop for reviewer-report preservation (deferred from Task 277)** — what
  would fully meet FR8/AC7.

The capture hand-back defect (six observations) and the plan-family re-emit gap are
carried by their own existing entries; neither is a new item from this task.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-09-19
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning through testing: `a-task-plan.md` … `g-testing-exec.md` in this directory
- Preserved review reports: `changeset-reviews/implementation-exec/7cfe101fbc20-1789827008/`
  (five lenses) and `changeset-reviews/testing-exec/9dd2c1aaa896-1789828812/` (two lenses);
  plan-family reports under `plan-reviews/{requirements,design,implementation}/`
- Checkpoint commits: `2114b374` (a) … `bb4b199d` (g), plus `2b61cdaf` (backlog),
  preserved on the checkpoints branch
- Test results: `prove -r t/` — 114 files, 2281 tests, PASS; `cwf-manage validate` OK
