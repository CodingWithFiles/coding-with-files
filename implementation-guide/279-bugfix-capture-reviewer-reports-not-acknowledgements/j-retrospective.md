# Capture reviewer reports, not acknowledgements - Retrospective
**Task**: 279 (bugfix)

## Task Reference
- **Task ID**: internal-279
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/279-capture-reviewer-reports-not-acknowledgements
- **Template Version**: 2.1
- **Retrospective Date**: 2026-09-22

## Executive Summary
- **Duration**: three passes over 2026-09-20 17:30 → 2026-09-22 15:17, against an estimate
  of 1–2 days. Pass 1 (3h31) built the probe and stopped on a blocker that turned out to be
  false. Pass 2 re-planned `b-`…`e-` on the probe's evidence and implemented Branch C. Pass 3
  (18 minutes) was the live round after the owner registered the hook.
- **Scope**: the owner asked how to keep both properties at once: *"1) not losing reports,
  and 2) not putting the whole report in the parent agent's context"*. Property 1 is
  delivered and proven live. Property 2 is **not** delivered. No mechanism in play changes
  what the hand-back delivers to the parent, and the one that might (`tool_input` rewrite)
  was not attempted (`d-` Step 0c).
- **Outcome**: the defect this task was opened for is fixed in production. In Pass 3 the
  hand-back hook wrote each reviewer's report first. The stop hook's `error`-classifying
  acknowledgement was then refused as a non-upgrade. Both artefacts hold full reports (10306
  and 9016 bytes).

## Variance Analysis
### Time and Effort
- **Estimated**: 1–2 days, complexity Medium: "the probe is small; the restructure it may
  force is not".
- **Actual** (checkpoint to checkpoint):
  - Pass 1, `a-`…`g-`: 17:30 → 21:01 on 09-20.
  - Pass 2, `b-`…`e-` re-plan: 08:49 → 12:12 on 09-21, plus a `d-`/`e-` amendment at 06:56
    on 09-22.
  - Pass 2, `f-`/`g-`: to 13:56 on 09-22.
  - Pass 3, registration and live round: 14:59 → 15:17.
- **Variance**: inside the upper estimate, but the estimate was wrong about which part was
  hard. The probe was the expensive part: a hook, its tests, its registration, its docs, and
  a false blocker that cost a whole pass. The restructure the evidence forced was *smaller*
  than either contingency branch: one thin hook, no selection rule, no transcript read.

### Scope Changes
- **Additions**:
  - **`CWF::ReviewCapture`**: the monotonic write path was extracted so that both hooks
    share one writer rather than two copies.
  - **The `handback-capture-missing` detector** on the SubagentStop hook, so that a matcher
    miss is named rather than silently absorbed by the fallback.
- **Removals**:
  - **The Pass 1 probe, `subagentstop-payload-capture`, removed at retrospective on the
    owner's instruction.** It was a one-off measurement instrument, built to answer one
    question: is the report reachable from any SubagentStop payload key? It answered (no,
    fifteen keys) and has no further use. Removed from:
    - the hook and its test;
    - the `cwf-claude-settings-merge` registration code and allowlist;
    - the `tool-check` knob block in `cwf-project.json`;
    - its manifest entry;
    - its `tool-check-rules.md` section;
    - its subtest in `t/tool-check-registration.t`.

    Prose elsewhere that mentions it was deliberately left untouched, per the owner.
  - **The Task 162 automatic retry.** The owner decided to leave it: recovery from a lost
    report is a human re-run, and the deterministic parts of review (capture, attribution,
    closure gate) are what must hold.
  - **Criterion 2 (parent-context cost)**: not attempted. It needs a `tool_input` rewrite
    that was never measured.
- **Impact**: net code is smaller than Pass 1 left it. The probe's ~90 lines of registration
  surface are gone, and Branch C added one hook plus a shared module.

### Quality Metrics
- **Tests**: `prove -r t/` PASS at **Files=115, Tests=2404** after the probe removal (from
  116 / 2436 before it; the drop is the probe's own file and subtest). `cwf-manage validate`
  OK. TC-HB-1…16 (+9b), TC-2H-1…6 and TC-R-1…7 all pass. TC-L1/TC-L2 met live.
- **Success criteria**:

  | # | Criterion | Final state |
  |---|---|---|
  | 1 | No lost reports | **Met**, live |
  | 2 | Report body not resident in the parent | **Not met**, and not attempted |
  | 3 | Not shape-dependent | **Met** by construction: the artefact derives from `tool_input.message` |
  | 4 | Attribution intact | **Met**: `run-attribution: ok`, and the ledger logic was reused unchanged |
  | 5 | Fail-open and loop bound | **Met**: the bound was re-derived as at most two writes per reviewer per round, and asserted in TC-2H-4/6 |

- **Defects caught by review in work written that phase**: every exec round found at least
  one. The load-bearing ones:
  - the roster gate was not actually first (any subagent could append to the log);
  - the matcher-miss warning fired on the legitimate upgrade path;
  - the "at most one write" bound was overstated;
  - one-argument `exec($hook)` under a comment calling it shell-free. **Measured: a `;` in
    the path executed the injected command.**
- **Code review**: no phase printed a `code review:` line. Nothing was waived, deferred or
  halted.

## What Went Well
- **The evidence gate did its job.** The owner's "fix 1 as a gating evidence milestone"
  killed Branch A on evidence (fifteen payload keys, the report in none) before any
  selection rule was written against a key that does not exist.
- **The task was its own test bench.** Its review rounds reproduced the defect repeatedly.
  Pass 3 then showed the fix and the defect in the same log, in order: hand-back write, then
  stop-hook refusal. The best-practice lens went `error`, `error`, `findings` across the
  three passes, with the only variable being whether the hook was registered.
- **The closure gate failed closed every time it should have**, and the refused recovery
  (hand-copying a report) stayed refused.
- **Monotonic gate reuse.** Adding an earlier writer needed no new arbitration. The
  existing "absent, or `error` upgraded by a verdict" rule already orders the two hooks
  correctly.

## What Could Be Improved
- **A false blocker closed Pass 1.** "Hooks need a fresh session" was true of registrations
  and false of scripts. Four phases read it as settled while `b-`'s own Constraints section
  said otherwise. The probe had in fact fired in its own session.
- **Invariants asserted in prose, not in code.** "Roster gate first" appeared in three files
  and was enforced in none. "Shell-free" was written above a one-argument `exec`. "At most
  one write" was asserted by a test whose fixture made a second write impossible.
- **Three unfalsifiable assertions in one task**: two literals compared to each other, a
  bound its fixture could not breach, and an mtime equality within one second. Each one
  restated its fixture rather than probing the code.
- **The probe grew into shipped surface without being put to the owner as a choice.** It had
  a knob, a manifest entry, merge-helper code and a doc section. The owner removed it at
  retrospective once asked what it was for. It should have been scoped as disposable from
  the start.
- **This file was deleted mid-task, and nothing noticed.** Task creation made `j-`. Pass
  1's retrospective was committed and then reset, and on 2026-09-21 at 08:37 the model ran
  `rm -f` on the file as "stale", when it should have rewritten it. For the next day and a
  half `workflow-manager status 279` reported **100%** with a required phase file missing.
  When the file was present it had listed `j-retrospective.md Backlog (0%)`. A missing
  mandatory phase is scored as absent rather than as 0%. The owner caught it.
- **Phase records went stale as the passes stacked.** `g-`'s acceptance table still read
  "Criterion 1 NOT MET" under a section proving it met, and `CHANGELOG.md` carried a false
  "Suspended" entry for two days. Both are corrected in this phase.

## Key Learnings
### Technical Insights
- **`SubagentHandback`'s `tool_input.message` is the report by construction.**
  `last_assistant_message` is whatever the reviewer ended on. Capturing at PreToolUse
  removes the dependence on message shape.
- **PreToolUse stdout is the permission channel.** A capture hook on it must keep stdout
  empty unconditionally.
- **`exec $string` reaches `/bin/sh` when the string holds a metacharacter.** Use the
  indirect-object form `exec {$prog} $prog`.
- **A matcher on a tool name puts every subagent in the blast radius.** The roster gate has
  to be the first thing that runs, before any diagnostic.

### Process Learnings
- **Re-test an inherited blocker before acting on it.** A blocker carried from an earlier
  phase and never re-checked looks exactly like a real one.
- **For every assertion, ask what would have to change for it to go red.** If the answer is
  "nothing reachable", the assertion is decoration.
- **Classify the step before choosing a remedy** (deterministic, stochastic-LLM or
  stochastic-human). The retry proposal was a stochastic patch on a path where the
  deterministic gate already fails closed and a human decides. It was dropped.

### Risk Mitigation Strategies
- **Gating milestone before mechanism** worked: nothing downstream was chosen before the
  evidence landed.
- **The monotonic gate as the arbiter** turned a two-writer race into an ordering property
  that already had tests.

## Recommendations
### Process Improvements
- Scope measurement instruments as disposable at birth: no knob, no manifest entry, removed
  in the phase that reads their answer.
- When an exec phase closes, sweep that file's own acceptance table against its results
  section. They diverged here.

### Tool and Technique Recommendations
- For any "no shell" claim, test with a metacharacter in the path.
- Import and use the existing precondition guards (`permissions_enforced`) rather than
  asserting environment facts.

### Future Work
- **Criterion 2 (parent-context cost)** is open. It turns on whether a PreToolUse hook can
  rewrite `tool_input`, which was never measured. It stays with the existing capture entries.
- **`workflow-manager status` scores a missing mandatory phase file as absent, not 0%.**
  A task whose `j-` was deleted read 100% (backlog, High).
- **`workflow-manager status <num>` does not auto-enable `--workflow`**, contrary to the
  `/cwf-status` skill. Observed this phase (backlog, Low).
- **Phase completion is mistaken for goal completion, and `cwf-checkpoint-commit` stamps
  `Finished` over whatever the phase recorded.** Surfaced in Pass 1 and not previously
  backlogged (backlog, Medium).
- **Stale prose after the probe removal**:
  - `stop-hooks-framework.md:3` still lists the probe as shipped;
  - `stop-hooks-framework.md:272` links to the removed `tool-check-rules.md` section, so
    that anchor is now broken.

  Left untouched per the owner's instruction on prose; awaiting a decision.
- **Duplicated git-repo fixture and fork/exec driver** across the two capture test files.
  Covered by the existing *Suite-wide shared test idioms* entry.

## Status
**Status**: Finished
**Next Action**: Task complete — merge suggested to the owner
**Blockers**: None identified
**Completion Date**: 2026-09-22
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md` … `e-testing-plan.md`, two planning passes. See
  `git log --format='%h %s' c23e74ec..HEAD`.
- Changeset reviews: `changeset-reviews/implementation-exec/` and
  `changeset-reviews/testing-exec/`, three runs per phase. Pass 3 testing-exec is the
  live-round record.
- Live evidence: `.cwf/changeset-review-capture.log` lines 7437–7440.
- Code:
  - `.cwf/lib/CWF/ReviewCapture.pm`
  - `.cwf/scripts/hooks/pretooluse-changeset-review-capture`
  - `.cwf/scripts/hooks/subagentstop-changeset-review-capture`
  - `t/pretooluse-changeset-review-capture.t`
  - `t/subagentstop-changeset-review-capture.t`
