# Reviewer writes its own report - Retrospective
**Task**: 243 (feature)

## Task Reference
- **Task ID**: internal-243
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/243-reviewer-writes-its-own-report
- **Baseline Commit**: 95eddbcb2dfa22ae2f33c00bac7aba6607546232
- **Template Version**: 2.2
- **Retrospective Date**: 2026-08-17

## Executive Summary
- **Duration**: 1 day (estimated: 2–3 days, variance: −50% to −67%)
- **Scope**: delivered the *goal* by a different *mechanism* than the request named. The
  three named deliverables — a `review-report-write` helper, a settings grant for it, and
  a two-line reviewer return contract — were **not built**. None was needed: the
  SubagentStop hook already had the report, so the reviewer never had to write anything.
- **Outcome**: mechanism works and is live for one of two reviewer families. The headline
  benefit is **unproven** — measured net ≈ zero, confounded. 41 files, +4636/−810.

## Variance Analysis
### Time and Effort
Estimated 2–3 days; actual one working day across 17 checkpoint commits. The estimate
priced the three named deliverables (helper + grant + ten contract rewrites) plus the
`cwf-claude-settings-merge` sandbox friction the plan flagged as a constraint. Dropping
the helper removed the grant, and with it the whole settings-write path that was expected
to be the expensive part.

**The estimate was not beaten by working faster — it was beaten by not building the thing
that was estimated.** Recording it as a −60% variance would be flattering and wrong.

Where the day actually went: roughly half on the hook rewrite and the monotonic-capture
constraint, a quarter on tests (TC-M1–M5, TC-P1–P3, TC-H2b, and a new
`t/reviewer-report-contract.t`), and a quarter on the two investigations below, neither of
which was planned.

### Scope Changes
**Removals (all three named deliverables):**
- `review-report-write` helper — not built. The SubagentStop hook sees the full report at
  stop time; asking the reviewer to write it separately adds a mechanism to do what the
  harness already does.
- The `Bash(...review-report-write:*)` grant — not needed, and **its absence is the better
  security outcome.** The plan's own risk register said "reviewer tool grants must widen
  before they narrow"; they never widened. The five Bash-less reviewers stayed Bash-less.
- The two-line return contract — replaced by *capture-then-block re-emit* (Alternative A):
  the reviewer's first message is the full report, which the hook captures and blocks; its
  second is a short acknowledgement, which becomes the parent's tool result.

**Additions (unplanned):**
- **Monotonic capture** — write only if the target is absent, or if on-disk is `error` and
  incoming is not. This one constraint replaced four separately-planned mechanisms.
- Deletion of `posttooluse-changeset-review-capture` (hook, test, manifest entry,
  registration) — the build backgrounds every `Agent` call, so PostToolUse only ever sees
  an `async_launched` stub. The Task 234 redaction path can never work here.
- Per-family run markers (`changeset-review-run`, `plan-review-run`) with distinct phase
  enums, extending the mechanism to the plan family.
- Test-isolation fix in `run_hook` (see Key Learnings).

**Impact**: net simplification. Fewer moving parts than planned, no new attack surface,
one new invariant to maintain.

### Success Criteria — actual
| # | Criterion | Verdict |
|---|---|---|
| 1 | Report available on demand; parent gains only disposition + locator | **Mechanism yes, benefit unproven.** All five reviewers returned `findings`, so all five reports were read anyway. Net ≈ zero against Task 239's 40–60k baseline, at n=1 worst case. |
| 2 | Reviewer cannot write anywhere but its report location; no broader reach | **Exceeded.** Reviewers write nothing and gained no tools at all. |
| 3 | A phase cannot close silently when a report is absent | **Met.** `--expect` reconcile is mandatory every run; a missing report records `capture-absent`, never `no findings`. |
| 4 | Every family behaves identically; none left on the old shape | **Met in code, half-verified live.** Changeset family exercised on this task's own phases; plan family never run live (session-cached matcher). |
| 5 | Four backlog entries each resolved | **Met.** Two amended in-task, the redaction spike marked RESOLVED — do not run, the tool-grants entry left standing with a reason (added at retrospective), the main entry retired here. |

### Quality Metrics
- **Tests**: `prove -r t/` — 85 files, 1326 tests, PASS. One new test file.
- **Integrity**: `cwf-manage validate` — OK.
- **Defects found**: two, both by investigation rather than by the test suite (below).
- **Performance**: net ≈ zero and confounded. Recorded as such rather than rounded up.

## What Went Well
- **Questioning the mechanism before building it.** The request named a helper; the
  mechanism it implied was unnecessary. Building the named deliverable would have added a
  script, a grant, and ten contract rewrites to achieve what a hook that already ran could
  do. The goal was owner-owned and preserved; only the mechanism moved.
- **One constraint absorbing four mechanisms.** Monotonic capture ended up doing the work
  of the planned collision-avoidance, the re-emit guard, half of loop safety, and the
  tampering signal. That was not foreseen — it emerged from asking what "last stop wins"
  was actually for.
- **The capture log logging healthy events.** 110 `capture refused` lines were what made
  it possible to prove the contamination had been absorbed rather than acted on. A
  failure-only log would have shown nothing and looked fine.
- **The feature ran live by accident and that was useful.** Hook scripts are re-read from
  disk per execution (only registrations are session-cached), so the changeset family got
  real exercise in its authoring session — seven genuine reports captured intact.

## What Could Be Improved
- **The review cap deferred the code in both exec phases** (1331 and 1521 production lines
  vs a 1000 cap). Under the Task 223 contract that means docs were reviewed and code was
  not. A manual self-review closed the coverage gap; it cannot close the independence gap,
  because the author reviewed the author's code. This is the second consecutive task where
  the largest changesets get the least independent review — the cap is inverted with
  respect to risk.
- **The headline benefit was not measured under conditions that could show it.** Every
  reviewer returned `findings`, so every report was read. The measurement needs a run
  where some reviewers come back clean, and that could not be arranged on demand.
- **A launch-parallelism rule was violated and not corrected.** The security reviewer was
  launched alone, then the other four together. The convention is one message, all
  reviewers. It was noticed and left.
- **D8 (bounded read-back) was planned against a contradiction that already existed.** The
  design wanted verdict-first; the shared contract requires verdict-last, because the
  classifier takes the last block. This was discoverable at design time by reading the
  contract, and was not.

## Key Learnings
### Technical Insights
- **The harness backgrounds every `Agent` call.** This kills the whole PostToolUse
  redaction family permanently on this build, not intermittently — PostToolUse fires on
  the `async_launched` stub. Three tasks (234, 237, 239) fought this at the redaction
  layer. Not putting the report on the transport is what worked.
- **Loop safety here is two guarantees that must move together.** `stop_hook_active` and
  monotonic capture — the block only fires behind a write that happened. Either alone
  looks sufficient and is not; reverting to last-stop-wins while keeping
  block-on-capture-success makes the re-emit chain unbounded.
- **Three states, not two, when deciding whether to write.** present / definitely-absent
  (ENOENT) / could-not-tell. Only ENOENT licenses a write. Collapsing `ELOOP` under
  `O_NOFOLLOW` into "absent" would be precisely the overwrite the design exists to stop.
- **Empirically checked, not assumed**: `do { local $/; <$fh> }` returns `''` for a
  zero-byte file, not `undef`. I believed the opposite; the belief would have jammed a
  reviewer's slot. A three-line probe settled it.

### Process Learnings
- **Attribute before hardening.** The single most valuable finding of this task was that
  the Task 241 "unattributed forgery, observed twice, once pre-emptive" — carried as a
  High-priority security finding across two tasks, and the premise I had reasoned from an
  hour earlier — was **this repo's own test suite**. `run_hook` called with no `cwd`
  inherited the harness cwd inside the repo, so `find_git_root()` resolved the real scratch
  dir and test fixtures were written over real report paths. One hash comparison settled
  it: 91 bytes, sha256 `a1b2371f…dce934`, byte-identical to TC-H7's fixture literal.
- **And it was still live, in a worse form.** TC-H1, TC-H3 and TC-H6 still ran without a
  cwd, and TC-H1's fixture is a *valid* `no findings` verdict — which under monotonic
  capture causes the genuine report to be refused. Measured: 55→58 log lines before the
  fix, 55→55 after.
- **A pre-deployment checklist is where template momentum does real damage.** Two boxes in
  h-rollout had a plausible tick available and would have been false — the security scan
  (findings, plus never-agent-reviewed code) and the performance validation. An unticked
  box has to be a normal outcome or the checklist is decorative.
- **Estimation**: the variance here is a mechanism change, not a productivity signal. Do
  not feed it back as "similar tasks take a third of the estimate".

### Risk Mitigation Strategies
- The plan's top risk — "voluntary capture is weaker than automatic capture" — was
  **avoided entirely** by keeping capture automatic. The mitigation the plan proposed
  (fail-closed missing-report check) was built anyway and is what makes criterion 3 hold.
- The second risk — "tool grants must widen before they narrow" — never materialised
  because nothing widened. Worth noting that a risk register entry can be discharged by
  changing the design so the risk has no surface.
- **Early warning that proved valuable**: the owner's challenge "are we trying to run
  faster than the bear?" against my highest-severity finding. The residual attacker needed
  same-uid code execution, at which point they hold the source tree, `.git` hooks, `~/.ssh`
  and every token — forging a developer-only verdict is a poor use of that access. That
  challenge is what led to the attribution work above.

## Recommendations
### Process Improvements
- **Raise or rethink the review cap.** Two consecutive tasks have had their code deferred.
  Either raise `--max-lines`, or split exec phases so each changeset fits — but stop
  treating "docs reviewed, code deferred" as a normal successful review.
- **When a request names a mechanism, plan the goal and re-derive the mechanism.** The
  a-phase recorded the three deliverables verbatim (correctly — the goal is owner-owned),
  but the design phase should treat named mechanisms as a hypothesis to test.
- **Check the shared contract before designing against a shape.** D8's verdict-first
  assumption cost a design decision that had to be withdrawn.

### Tool and Technique Recommendations
- **Hash-first attribution** for any unattributed artefact, before any hardening design.
- **`probe-isolation.pl`** (plant a live marker, run the suite, assert nothing was written)
  is worth promoting into `t/` as a standing guard rather than a scratch script.
- **markdown-reader for report navigation** — now the documented way both exec skills read
  a report, because `grep`/`sed` mis-parse `#` inside a ```` ```cwf-review ```` fence.

### Future Work
Recorded in BACKLOG.md at this retrospective:
1. Promote the test-isolation guard into `t/` (High — this class of bug wrote into live
   state and was mis-diagnosed as an attack).
2. Measure the context saving on a run with clean reviewers (Medium — the criterion-1
   benefit is still unproven).
3. Verify the plan family live in a fresh session (Medium — h-rollout Phase 2).
4. Cap or rotate `.cwf/changeset-review-capture.log` (Low — append-only, unbounded).

Carried forward, already on the backlog: the deferred-code-review cap inversion, per-agent
`model:` pinning, the deny baseline, and the verdict-forgery chain.

## Status
**Status**: Finished
**Next Action**: Task complete — awaiting owner merge decision
**Blockers**: None
**Completion Date**: 2026-08-17
**Sign-off**: the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md` … `e-testing-plan.md` (baseline `95eddbc`)
- Execution: `f-implementation-exec.md` (Passes 2–4, findings F1–F8),
  `g-testing-exec.md` (Pass 2 results, D8 correction)
- Rollout and maintenance: `h-rollout.md`, `i-maintenance.md` (invariants list)
- Checkpoint commits preserved on the task-243 checkpoints branch
- Capture evidence: `.cwf/changeset-review-capture.log`; seven captured reports in scratch
