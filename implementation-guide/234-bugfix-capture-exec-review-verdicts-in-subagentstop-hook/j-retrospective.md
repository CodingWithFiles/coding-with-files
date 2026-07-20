# Capture exec review verdicts in SubagentStop hook - Retrospective
**Task**: 234 (bugfix)

## Task Reference
- **Task ID**: internal-234
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/234-capture-exec-review-verdicts-in-subagentstop-hook
- **Template Version**: 2.1
- **Retrospective Date**: 2026-07-20

## Executive Summary
- **Duration**: bugfix phases a,c,d,e,f,g,j across several sessions and one compaction;
  1–2 day effort estimate, in band (wall-clock spanned session boundaries, not slippage).
- **Scope**: Delivered as planned — a PostToolUse changeset-review interceptor plus a
  shared classifier module move verdict capture off the parent's shell (goal 1,
  prompt-free) and redact the parent-visible result to `disposition:` + `report:` path
  (goal 2, flood suppression). One load-bearing verification (the live redaction spike)
  is deferred to a fresh session by an unavoidable session-cache constraint.
- **Outcome**: Success. Goal 1 (zero permission prompts) demonstrated this session via the
  documented `--dir` fallback; goal 2's mechanism is built, hash-refreshed, and unit/
  integration-tested, but its live end-to-end confirmation awaits a fresh session. The
  `--dir` fallback backstops with no regression if the harness does not honour the redaction.

## Variance Analysis
### Time and Effort
- **Estimated**: 1–2 days effort; Medium-High complexity, flagged in the a-plan as
  hinging on an *unverified* harness hook capability.
- **Actual**: Effort within band. No requirements phase (bugfix step set a,c,d,e,f,g,j).
  Design front-loaded the risk (the mechanism spike ran first, as planned); exec was a
  single pass; the only overrun was calendar, from session boundaries and a compaction.
- **Variance**: On target for effort. The one thing the estimate could not compress is the
  session-cache verification lag — a hook/settings change is not live until the next
  session, so the final live confirmation is structurally a separate session's work.

### Scope Changes
- **Additions**: None to the goal. One deliberate implementation deviation: the hook
  matcher is `Agent|Task`, not the design's bare `Agent` — the subagent-launcher tool is
  named `Agent` in this dev env but `Task` in stock Claude Code, where CwF ships. The
  alternation fires under either name; the hook's internal `subagent_type` gate remains the
  sole behavioural filter, so the extra token is inert. Documented in f-exec.
- **Removals / deferrals**: The live exec spike (TC-S1–S5) is deferred to a fresh session —
  not descoped. It is the one test the authoring session physically cannot run (session-
  cached definitions). The `--dir` retirement (open decision D2) is likewise deferred,
  gated on the spike's outcome.
- **Impact**: No timeline or quality impact — the fallback path was proven prompt-free this
  session, so the user-visible friction (permission prompts) is removed now; only the
  token-flood-suppression half waits on the spike, and it fails safe.

### Quality Metrics
- **Test Coverage**: Two new test files — `t/security-review-module.t` (TC-M1–M5, 10
  subtests) and `t/posttooluse-changeset-review-capture.t` (TC-H1–H10, 56 subtests) — plus
  integration TC-I1–I4. Every `classify_message` outcome and every hook exit path (happy
  redact ×5, `undef`→error, all six passthrough branches) covered. Full suite: 80 files,
  **1143 tests, all pass**; `cwf-manage validate` OK.
- **Defect Rate**: Zero test failures. Two advisory best-practice findings (io.md #129
  unchecked-write), one new + one pre-existing extracted; neither a correctness defect,
  neither weakens the security model (the security reviewer cleared the change independently).
- **Performance**: N/A (guidance/plumbing change; no runtime-perf target).

## What Went Well
- **Spike-first design ordering paid off.** The a-plan named "mechanism may not exist" as
  the top risk and mitigated it by resolving the transport (PostToolUse `updatedToolOutput`)
  and the documented fallback *before* any SKILL edit. Because the fallback is prompt-free
  and was demonstrated this session, goal 1 lands regardless of the spike's outcome — a
  partial harness capability still delivers the headline value.
- **Shared-module extraction removed duplication cleanly.** `CWF::SecurityReview` folds the
  guard hook's inline `run_classifier` and the new capture hook onto one classifier
  (single parse authority preserved), behaviour-preserving, and tightened the pipe from
  `:utf8` to validating `:encoding(UTF-8)` in passing.
- **Fail-safe direction held under review.** Every failure path resolves to `error` or
  passthrough — no path yields a silent `no findings` (D5), asserted across TC-M2/M3 and
  TC-H3–H7. The security reviewer independently cleared the change.
- **Failure paths were made hermetically testable.** `our $CLASSIFIER` (mirroring the
  established `CWF::Common::$SCRATCH_BASE` seam) let TC-M3 exercise the fail-open `undef`
  without a live harness; chmod-strip/restore (TC-H3) and file-at-leaf (TC-H7) forced the
  classifier-unreachable and `mkdir_failed` branches deterministically.

## What Could Be Improved
- **The load-bearing behaviour cannot be self-verified.** Whether the harness fires
  PostToolUse for the launcher tool and honours a schema-matching `updatedToolOutput` is
  session-cached, so it is unobservable in the session that authored the hook — the same
  constraint that shaped Tasks 206 and 230. It was correctly made an explicit testing step,
  but it remains PENDING and is the one open risk carried out of the task.
- **A design deviation shipped without a round-trip through review.** The `Agent|Task`
  matcher is a sound, documented superset, but it diverges from the reviewed design's bare
  `Agent`; a design that had anticipated the dev-vs-stock tool-name split would have avoided
  the deviation. Minor, but worth naming.

## Key Learnings
### Technical Insights
- **`updatedToolOutput` must be schema-matching.** It has to emit an `Agent`-shaped object
  (`{status, content:[{type,text}]}`); a plain string is silently ignored. The redaction
  half of the design hinges on this.
- **PostToolUse matches on the tool name, and that name is environment-dependent.** The
  subagent launcher is `Agent` here but `Task` in stock Claude Code — so the portable
  registration is the `Agent|Task` alternation, with the real filtering done by the hook's
  internal `subagent_type` gate.

### Process Learnings
- **Session-cached definitions impose an inherent one-session verification lag.** Design the
  fallback so the user-visible win (prompt-free, goal 1) lands immediately and only the
  optimisation (flood suppression, goal 2) waits on the fresh-session spike. This de-risks
  the whole change: a missing harness capability degrades to "no worse than today," never
  to a regression.
- **Bake the failure-path test seam in at design time.** The `our $CLASSIFIER` /
  chmod-strip / file-at-leaf devices are what let the fail-safe direction be *proven*
  rather than asserted; retrofitting them later is harder.

### Risk Mitigation Strategies
- Running the capability question as the *first* design step, plus shipping a documented
  fallback contract, meant the top "mechanism may not exist" risk could not sink the task —
  the fallback removes the permission prompts even if the flood-suppression half is never
  honoured. This is the mitigation the a-plan promised, delivered.

## Recommendations
### Process Improvements
- For any hook/settings/agent change, treat the fresh-session smoke test as a first-class,
  separately-scheduled step from the outset — its one-session lag is structural, not a
  planning miss, and pretending it can run in-session invites a false "verified."

### Tool and Technique Recommendations
- The `our $VAR` package-scalar test seam (here `$CLASSIFIER`, mirroring `$SCRATCH_BASE`) is
  now an established CwF idiom for making subprocess/env-dependent code unit-testable without
  a live dependency — reach for it when a helper shells out or reads the environment.

### Future Work
- **Fresh-session exec spike (TC-S1–S5) + the gated `--dir` decision** — confirm the harness
  honours the redaction; if it does, goal 2 is fully met and the `security-review-classify
  --dir` discovery mode (open decision D2) can be retired; if it does not, keep `--dir` as
  the documented fallback. Added to BACKLOG.
- **Write-outcome checks at the two exec-review-capture write sites** (io.md #129) — the
  recommended `or return` on the hook's `.out` `print` (new code) and the pre-existing
  unchecked `print`/`close` on the classifier pipe write-end in `CWF::SecurityReview.pm`.
  Both advisory; owner accepted-and-recorded rather than fix-in-phase (testing-exec is not
  the fix step). Added to BACKLOG (Low).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-07-20
**Sign-off**: CwF maintainer (with Claude Opus 4.8)

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning/design/exec: `a-task-plan.md`, `c-design-plan.md`, `d-implementation-plan.md`,
  `e-testing-plan.md`, `f-implementation-exec.md`, `g-testing-exec.md` (this directory).
- Checkpoints: f = `ca470cc`, g = `944b3dc` (squash + checkpoints branch created at rollout).
- Production artefacts: `.cwf/lib/CWF/SecurityReview.pm`,
  `.cwf/scripts/hooks/posttooluse-changeset-review-capture`,
  `.cwf/scripts/hooks/subagentstop-security-verdict-guard` (refactored).
- Tests: `t/security-review-module.t`, `t/posttooluse-changeset-review-capture.t`.
