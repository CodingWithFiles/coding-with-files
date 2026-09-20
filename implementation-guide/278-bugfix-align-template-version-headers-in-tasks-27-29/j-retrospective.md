# Align template-version headers in tasks 27-29 - Retrospective
**Task**: 278 (bugfix)

## Task Reference
- **Task ID**: internal-278
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/278-align-template-version-headers-in-tasks-27-29
- **Template Version**: 2.1
- **Retrospective Date**: 2026-09-20
- **Review Anchor**: 8273781711815a283eb46af4efd3515d8ca587f7

## Executive Summary
- **Duration**: one session, 12:06–15:12 (3h06 from the `a-` checkpoint to the `g-`
  checkpoint) against an estimate of `<1 day`. Inside the estimate, but the estimate
  was for the edit; roughly half the elapsed time went on a review round that had to
  be run twice.
- **Scope**: the owner asked for "the `a-`…`e-` files of those three directories
  (13 lines)". Delivered: **18** header lines, because the inventory found task 28 also
  carries `h-` and `i-` files — the widening the plan's Open Decisions predicted and
  put to the owner rather than resolving silently. One further file changed
  (`t/task-reference-template-version.t`, `+56 −13`), which AC3/AC7 required and which
  is the only code in the changeset.
- **Outcome**: success. The three version-mismatch blocks are gone; the detector that
  produced them is unmodified and now has test coverage in both directions.
  `prove -r t/` → `Files=114, Tests=2281, Result: PASS`; `cwf-manage validate: OK`.

## Variance Analysis
### Time and Effort
- **Estimated**: `<1 day`, complexity Low, no dependencies. No per-phase estimate was
  recorded — at this size the plan treated the whole task as one unit.
- **Actual** (checkpoint commit to checkpoint commit):
  - Planning (`a-`): to 12:06
  - Requirements (`b-`): 12m; plus a 15m amendment at 12:54 taking three corrections
    the design round surfaced
  - Design (`c-`): 21m
  - Implementation plan (`d-`): 8m
  - Testing plan (`e-`): 1m
  - **Re-review round (`b-`…`e-` again): 13:03 → 14:37, 1h34** — see below
  - Implementation exec (`f-`): 26m
  - Testing exec (`g-`): 9m
  - Rollout: not applicable to this task type (no `h-`/`i-` files)
- **Variance**: the edit itself was minutes. The task's cost was review, and the
  re-review round is the whole overrun: 12 of the 15 reviewer reports in the first
  design and implementation rounds were lost to the subagent capture defect (`.md`
  files of 407–625 bytes where a real report is 6–13 KB), so those rounds carried no
  usable record and were re-run in full. Requirements was re-reviewed for a different
  and legitimate reason — the plan had been amended after design.

### Scope Changes
- **Additions**:
  - **Five files beyond the owner's "a-…e-"**: task 28's `h-` and `i-`, and the
    arithmetic of three directories rather than one. 13 lines → 18. Surfaced as a
    decision, not absorbed.
  - **Test coverage of the warning itself** (S7 in
    `t/task-reference-template-version.t`). A bugfix that removes a warning has no
    evidence it removed only the false firing unless something asserts the true
    firing survives. AC3 and AC7 made this a deliverable.
- **Removals**:
  - **A general 2.0→2.1 migrator**, put to the owner and rejected as disproportionate
    to three directories that will not grow.
  - **The two `2.0`-pinned helpers** (`context-manager.d/version`,
    `validate-migration.sh`), which are wrong for every v2.1 task. Out of scope by the
    "quick bugfix" framing; recorded as a backlog entry instead.
  - **Task 30's `d-implementation-plan.md`**, whose Before/After blocks both read
    `2.1` — noticed while reading, recorded, not fixed here.
- **Impact**: the additions are the reason the task is trustworthy rather than merely
  quiet; they cost one test file. The removals keep the changeset at 19 entries, which
  is what made AC3's tree-wide diff a usable assertion.

### Quality Metrics
- **Test coverage**: `t/task-reference-template-version.t` S7 now asserts
  `detect_format`'s return **and** its diagnostic — warning count per case and the
  identity of the first line. All eight planned test cases (TC-1…TC-8) PASS, plus
  TC-6b added during the phase.
- **Defect rate**: no defects escaped to testing-exec. Two defects were caught *by*
  review inside `f-`, both in work written that phase:
  - robustness: deleting S7's `plan tests` removed the guarantee every fixture ran,
    not just the arity coupling — S7 would have gone green on a truncated `@CASES`.
    Fixed with `is($n, scalar @CASES, 'every case ran')`.
  - best-practice: that guard shipped without the teeth check `e-` TC-6 requires of
    every other assertion in S7. Demonstrated failing (`got: '3' expected: '7'`),
    reverted, re-run.
- **Regression**: full suite `Files=114, Tests=2281, PASS`, captured to
  `verify/prove-final.out`. `cwf-manage validate: OK` (the five `WORKFLOW … (reported,
  not a violation)` lines for tasks 1, 5, 7 and 24 are the long-standing baseline
  condition and are unchanged by this task).
- **Review**: seven exec-phase lenses across two phases. **Security: no findings on
  both.** No code review was waived, deferred or halted — the status walk printed no
  `code review:` line for any phase.

## What Went Well
- **The anchor chain did what it was built for.** `implementation-exec` reviewed 39
  files / 758 lines against anchor `d5864a7` instead of 44 files / 3654 lines against
  the task baseline; `testing-exec` reviewed **1 file / 213 lines** against
  `5e1ec40`. Each checkpoint advanced the anchor correctly with no manual help.
- **Capture health improved sharply once the exec phases started**: 1 lens lost of 5
  in `f-`, 0 of 2 in `g-`, against 12 of 15 in the first plan rounds.
- **Review found real defects in new work**, not just prose. The two findings above
  are the second one catching the fix for the first — the sequence only works because
  the phase re-reviewed after applying.
- **A reviewer claim was checked rather than accepted.** Best-practice inferred from
  the unchanged `Tests=2281` that the closing run predated the guard and demanded
  2282. `prove`'s `Tests=` counts top-level results, so an assertion added inside a
  subtest does not move it — measured with a two-file `prove` run (`Tests=24` against
  38 actual assertions). Its adjacent point *was* right: the number had been quoted
  rather than captured, and there is now a real capture behind it.
- **Absence was proved positively.** TC-5 diffed each helper's stdout against its
  pre-change baseline and asserted the sole differing line is `Format:`, rather than
  grepping for the absence of a warning — an absence check passes on a truncated
  capture, a diff does not.
- **Scope widening was surfaced, not absorbed.** The 13→18 discrepancy was named in
  `a-`'s Open Decisions before anything was edited, so the inventory settled it
  instead of the author's reading of the request.

## What Could Be Improved
- **The capture defect cost more than the task.** Losing 12 of 15 reports forced a
  complete re-review round, which is the single largest line item in this task's
  elapsed time. It has now been observed across seven tasks. The workaround
  (recovering a report from the agent's own transcript) works, but it is manual, it
  is only available while the transcript is in reach, and it puts the author in the
  position of reconstructing a document whose whole value is that the author did not
  write it. Mitigation held here: the restored misalignment report was handed back to
  `security-review-classify` for the verdict rather than self-certified, and both the
  discovery-mode `error` and the restored-file `findings` are recorded in `f-`.
- **Two review rounds for the same plan is not free and is not visible in the file.**
  The `b-`…`e-` files record their final state; only `git log` shows there were two
  passes and why. A reader of the task directory cannot see the cost.
- **My own gap needed a reviewer to find it.** The `every case ran` guard was written
  in response to a finding and shipped without the demonstration the test plan
  requires of every assertion in that subtest. The rule existed, was written down in
  `e-`, and was still skipped for the one assertion added late.
- **A wrong rationale sat in BACKLOG until a reviewer contradicted it.** The
  `warnings_from` entry claimed lifting the helper would "rewire two unrelated test
  files"; that is the cost of full convergence, not of the minimal move, and the file
  the copy came from already imports the shared module. Corrected in place.

## Key Learnings
### Technical Insights
- **`prove`'s `Tests=N` counts top-level results only.** An assertion added inside a
  subtest leaves the suite total unchanged. Any argument of the form "the total did
  not move, therefore the run predates the change" is unsound, and this one was made
  confidently by a reviewer.
- **`detect_format` emits five `warn` calls per mismatch, memoised once per path** by
  `!$warned_mismatch{$full_path}++`. S7's per-case warning counts are only correct
  because it builds a fresh directory per case; consolidating the fixtures would
  silently drop every expectation to zero. That is recorded at the fixture table, not
  left to be rediscovered.
- **Deleting `plan tests` costs two properties, not one.** It is usually removed for
  the arity coupling, but it is also the only thing asserting the loop ran to
  completion. Where the loop is over fixtures, replace it with an iteration count.
- **Raising a version header is a behavioural change, not a comment change.** The
  header is authoritative in `detect_format`, so the plan's medium risk was right to
  require establishing what dispatches on the answer before editing.

### Process Learnings
- **The estimate was for the edit; the cost was the review.** For a task whose diff is
  eighteen identical one-line changes, effort estimation should be anchored on the
  number of review rounds, not the size of the change.
- **A false-firing warning is a security-adjacent defect.** The "surface signals,
  never smooth them" position runs in both directions: a check that has fired on every
  invocation for months is a check nobody reads, so the next true firing arrives
  pre-ignored. The fix is to remove the false firing and leave the check alone — which
  is exactly what was done, and what the new test now holds in place.
- **Review is most valuable on code written this phase.** Both load-bearing findings
  were on lines added in `f-`; nothing of value came from the re-reading of the
  eighteen header edits, which were mechanical and already covered by AC3's tree-wide
  diff.

### Risk Mitigation Strategies
- **"Demonstrated, not assumed" as an acceptance criterion worked.** AC7 required S7
  be seen to fail before it was trusted; that requirement is what produced TC-6b and
  what caught the untested guard.
- **Pinning the changeset by count** (AC3: exactly 19 tree-wide entries) turned "the
  edit touches nothing else" from an intention into a check, and it is also what made
  the `warnings_from` decline defensible: lifting the helper to a shared module makes
  it 20, and an exec phase does not move its own acceptance criterion.
- **The risk the plan named first — "an edit that reaches past the version header
  falsifies history" — did not materialise**, and the reason it did not is that the
  mitigation was a mechanical diff rather than care.

## Recommendations
### Process Improvements
- **Treat a round with a majority of lenses lost as not having happened**, and re-run
  it, as was done here. The alternative — proceeding on three of fifteen reports — is
  how a phase records a review it did not get.
- **Apply the teeth check to assertions added late in a phase.** The rule was already
  written; what failed was applying it to work that arrived after the test plan was
  closed. Any assertion added in response to a review finding needs the same
  demonstration as the ones planned up front.
- **Record the reason for a re-review round in the phase file**, not only in the
  commit message. A reader of `b-`…`e-` cannot currently see that there were two
  passes or why.

### Tool and Technique Recommendations
- **Positive controls over absence checks** wherever a test asserts something stopped
  happening: diff the whole stream against a captured baseline and assert what
  differs. An absence check is satisfied by a truncated capture.
- **Hand a recovered artefact back to the classifier.** Where a lost report is
  restored from a transcript, the verdict must come from
  `security-review-classify` on the restored file, and both that verdict and the
  original `error` belong in the phase file. Self-certifying the restored report is
  the failure mode this avoids.

### Future Work
- **The class this task fixed by hand survives.** Nothing stops the next task that
  straddles a template-version change from finishing half-versioned; these three were
  corrected individually and a migrator was rejected as disproportionate. Recorded as
  a backlog entry so the condition is named — not as a proposal to build the rejected
  tool.
- **Two helpers remain pinned to template version 2.0** and are wrong for every v2.1
  task (backlog, Medium — out of scope here by the owner's framing).
- **Task 30's `d-implementation-plan.md`** has its Before/After blocks both reading
  `2.1` (backlog, Medium).
- **`warnings_from` is now copied privately into a third test file** (backlog, Low).
- **`detect_format`'s warn-once memo is documented in three places and asserted
  nowhere** (backlog, Low).
- **The capture defect itself** remains carried by its existing entry; this task is
  its seventh observation and the first where a re-review round was the remedy.

## Status
**Status**: Finished
**Next Action**: Task complete — merge suggested to the owner
**Blockers**: None identified
**Completion Date**: 2026-09-20
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md` … `e-testing-plan.md` (two review rounds; see
  `git log --format='%h %s' 3baff304..HEAD`)
- Plan reviews: `plan-reviews/{requirements,design,implementation}/<run>/` — round one
  under `a43fb011f3f3`, `881b677298f5`, `47c72bd1d33f`, `578f696d7825`; round two under
  `64955085a212`, `c3a6626cd92d`, `84b20df4fd85`
- Changeset reviews: `changeset-reviews/implementation-exec/d5864a7ffa38-1789916073/`
  (four lenses; security had no findings) and
  `changeset-reviews/testing-exec/5e1ec4014723-1789916726/`
- Checkpoints: `b3ee5023` (a) … `82737817` (g); exec phases `5e1ec401` and `82737817`
- Test evidence: `verify/prove-final.out` in the task scratch leaf, and the stdout
  baselines it was diffed against
- Code: `t/task-reference-template-version.t`, plus the eighteen header lines in
  `implementation-guide/{27,28,29}-*/`
