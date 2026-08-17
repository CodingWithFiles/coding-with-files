# Reviewer writes its own report - Testing Plan
**Task**: 243 (feature)

## Task Reference
- **Task ID**: internal-243
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/243-reviewer-writes-its-own-report
- **Template Version**: 2.1

## Goal
Define how **round two** — Alternative A, built on monotonic capture — is validated.

**This file was rewritten for round two.** Its previous content planned the D0 probe: an arming
sentinel, a teardown checklist, and controls for an instrument that no longer exists. That plan
was executed and its results recorded in `g-testing-exec.md`; the text survives in git history.
Nothing below refers to the probe.

## Test Strategy

### Levels, and what each one can and cannot prove

- **Hook-level tests (primary for correctness).** `t/subagentstop-changeset-review-capture.t`
  already provides the harness this needs — `run_hook` (stdin → stdout/exit), `payload`,
  `block_text`, and `scratch_tree`, which builds a throwaway git repo so each case derives a
  unique scratch path. Round two **extends that file**; it does not add a parallel one. These
  tests can prove the capture rule, the block gate and the fail-open matrix exhaustively, because
  every input is a JSON document we hand it.
- **Helper tests.** `t/security-review-classify.t` for the read-side hardening.
- **Contract-consistency test (new).** A tracked-file check that no agent definition still
  promises the old contract. This is the only level that can catch a reviewer straddling two
  contracts, and it is mechanical — the alternative is authoring discipline across ten files.
- **Live observation (the only evidence for the feature's actual purpose).** No unit test can
  show that the parent's context no longer carries the report; that is a property of a real MAP
  in a fresh session. Same evidence class as round one, same caveat: true of *this* build.
- **Regression gates.** `prove -r t/` and `cwf-manage validate`. Green means nothing broke, not
  that anything was achieved.

### The one property everything else hangs from

**Capture is monotonic: a write may only improve what is on disk.** Every destructive scenario in
this design — the round-one residual, the sync-path collision, the forged acknowledgement — is a
write that would make the stored report worse. Test the rule exhaustively as a truth table and
those scenarios are covered by construction rather than one by one.

### Coverage targets
- **The capture truth table: 100%.** Four state combinations plus the failure variants. This is
  the safety property; no case may be left to inference.
- **Every failure path allows the stop and exits 0.** Enumerated, not sampled.
- **Both families.** A changeset-family and a plan-family case for every path-forming test —
  D7's second agent-type grammar and D6's per-family marker are exactly where a path can be
  formed for the wrong file.
- **Ten agent definitions**, checked mechanically, not by reading.
- **Net context measurement at the live run** — gross saving is not the claim.

## Test Cases

### Monotonic capture — the truth table

- **TC-1 — Target absent → write.**
  *Given* no report at the derived path. *When* a stop arrives carrying a report with a valid
  verdict. *Then* the file is written, 0600, content byte-identical to the message.

- **TC-2 — On-disk `error`, new valid → write (the upgrade case).**
  *Given* a stored report with no valid `cwf-review` block. *When* a stop arrives carrying one.
  *Then* the stored report is replaced. This is Task 162's correction, preserved.

- **TC-3 — On-disk valid, new short/verdict-less → REFUSE.**
  *Given* a stored report carrying a valid verdict. *When* a stop arrives carrying the
  acknowledgement line, or any message with no valid block. *Then* the file is **unchanged** and
  a diagnostic records the refusal.
  **This is the round-one destructive residual.** It is the single most important case in the
  round; round one recorded it as having no evidence behind it at all.

- **TC-4 — On-disk valid, new valid → REFUSE.**
  *Given* a stored report with a valid verdict. *When* another arrives, also valid. *Then* the
  first stands. Last-stop-wins is deliberately abandoned: a second complete report is not an
  improvement, and allowing it reopens the overwrite window.

- **TC-5 — Capture failure ⇒ no block.**
  *Given* an unwritable target, an absent run marker, or an unusable scratch path. *When* a stop
  arrives. *Then* `capture_report` returns undef, **no block is issued**, the stop is allowed,
  and a diagnostic is written. The hook must never instruct a reviewer to acknowledge a path it
  failed to write.

### Block gate

- **TC-6 — Block once.** *Given* `stop_hook_active` false and a successful capture. *Then* a
  block is emitted. *Given* `stop_hook_active` true. *Then* no block, regardless of content.

- **TC-7 — Conditional reason.** *Given* the captured report has no valid verdict. *Then* the
  reason is the Task-162 correction text. *Given* it has one. *Then* the reason is the
  acknowledgement instruction. In both cases the reason carries the hook-derived path and
  **contains no literal verdict token** that could later be quoted as a gate token.

- **TC-8 — Task-162 correction, end to end.** *Given* a first stop with a verdict-less report.
  *When* the reviewer answers with a corrected report. *Then* TC-2's upgrade fires and the
  corrected report is what the classifier reads. Regression cover for the one behaviour the
  earlier round-two draft would have silently dropped.

- **TC-9 — Forged acknowledgement as the FIRST message.**
  *Given* no stored report. *When* a reviewer's opening message is the acknowledgement line (or
  a `disposition:`-shaped line). *Then* it is captured (target absent), classifies `error`, and
  the parent's reconcile records `error` — **never `no findings`**.
  *Why explicitly*: this was a live hole in the first round-two draft, where capture-skip was
  gated on message shape. The monotonic rule removes the mechanism, and this case pins that.

### Roster, families and paths

- **TC-10 — Non-roster `agent_type`** → no capture, no block, no diagnostic noise.
- **TC-11 — Plan-family grammar.** `cwf-plan-reviewer-<name>` resolves to the bare reviewer name
  and forms the plan-phase path; `cwf-<name>-reviewer-changeset` still forms the exec path. The
  two grammars are distinct patterns, not a widened suffix.
- **TC-12 — Per-family marker isolation.** *Given* a plan-family run marker present. *When* a
  changeset reviewer stops. *Then* its report is **not** retargeted by the plan marker. A shared
  marker file is a collision, and this is the test that proves the separation holds.

### Read side

- **TC-13 — Symlinked report path → `error`.** Never followed, never read, never `no findings`;
  the sweep records the surviving symlink rather than skipping it silently.
- **TC-14 — Last valid block wins in file mode; stdin mode stays strict.** Including a report
  that quotes a `cwf-review` fence with a literal token.
- **TC-15 — Absent report → `capture-absent`.** With `--expect` naming a reviewer whose report
  was never written. Never inferred as clean.

### Contract

- **TC-16 — No agent definition promises the old contract.** Mechanical check over
  `.claude/agents/`: no definition instructs that the verdict block is the last thing written,
  and none advertises it in `description:`, once S6 lands. Also asserts no tracked doc carries a
  bare literal-token verdict line.

### Fail-open matrix

- **TC-17** — malformed stdin, empty stdin, absent `last_assistant_message`, non-hash JSON,
  absent run marker, unusable scratch, unwritable target. Each: stop allowed, `exit 0`, stdout
  clean, diagnostic where a write was attempted. No subagent is ever trapped.

### Retirement

- **TC-18 — `posttooluse-changeset-review-capture` is gone**: no file, no `script-hashes.json`
  entry, no registration in `.claude/settings.json`, and `t/posttooluse-changeset-review-capture.t`
  removed rather than left asserting a deleted hook.

## Non-Functional Test Cases

- **Security** — the re-emit reason interpolates only hook-derived components (closed-enum
  reviewer, closed-enum phase, marker-validated task number, scratch base). No stdin field
  reaches it; reject a target containing a newline before interpolation. The parent never trusts
  a reviewer-typed verdict: `security-review-classify` over disk is the sole classifier.
- **Reliability** — every failure path allows and exits 0; every refusal and every failure leaves
  a diagnostic line, so a degraded run is observable. A silent reversion to the 40–60k status quo
  must be impossible.
- **Integrity** — `cwf-manage validate` OK and `prove -r t/` green, with `script-hashes.json`
  refreshed **in the same commit** as each edit, and working modes restored to **recorded**
  values, never bumped.
- **Performance (net, not gross)** — the block adds one sampled turn per reviewer inside the
  subagent. Ten reviewers, one block each. The live run must record parent-context saving **net**
  of those turns; the 40–60k figure is the gross number and must not be reported as the result.

## Test Environment

- **A fresh session is mandatory for the live run.** Hook registrations and agent definitions
  load at session start.
- Hook-level tests need no fresh session — they invoke the hook directly with synthetic stdin,
  which is why they carry the correctness load.
- A real changeset for the live MAP, large enough that reviewers produce substantial reports —
  a trivial one would make the saving unmeasurable.
- Pre-flight: no stale run marker at the scratch parent. Round one found a live one from the
  previous task; the sweep should now handle this, and TC-12 covers the case it did not.

### Automation
Everything except the live run is automated in `t/`. That inverts round one deliberately: the
probe was a one-shot instrument with nothing to regress, whereas this round ships behaviour that
must not silently rot. The live run stays manual because it measures a property of the harness,
not of the code.

## Validation Criteria
- [ ] TC-1 – TC-5 (the capture truth table) all pass, TC-3 explicitly
- [ ] TC-6 – TC-9 pass; TC-9 records `error`, never `no findings`
- [ ] TC-10 – TC-12 pass for **both** families
- [ ] TC-13 – TC-15 pass
- [ ] TC-16 passes, and no reviewer straddles two contracts at the commit that lands S6
- [ ] TC-17: every enumerated failure allows and exits 0
- [ ] TC-18: the retired hook leaves nothing behind
- [ ] `prove -r t/` green, `cwf-manage validate` OK, hashes refreshed in the same commit
- [ ] Live run: reviewer results arrive as acknowledgements, and the saving is reported **net**
      of the re-emit turns

## Decomposition Check
- [ ] **Time**: >1 week? No
- [ ] **People**: >2? No
- [x] **Complexity**: 3+ concerns? Capture rule, family extension, contract propagation
- [ ] **Risk**: needs isolation? No — monotonic capture is safe by construction
- [x] **Independence**: separable? The read-side hardening and the contract check are separable

Two signals, matching `d-implementation-plan.md`, and the same answer: the contract must land
atomically across ten definitions, so splitting would leave reviewers straddling two contracts at
a runnable commit.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 243
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Suite green at handover: 85 files, 1326 tests, PASS. Planned cases were executed plus
nine added during implementation (TC-M1–M5 monotonic capture, TC-P1–P3 plan family,
TC-H2b), and a new file `t/reviewer-report-contract.t` (TC-C1–C4).

Two gaps stand:
- **TC-5 (fail-open write-failure branch)** remains unimplemented — already on the backlog.
- **D8 has no test case** because D8 has no implementation (see `c-design-plan.md`).

## Lessons Learned
**The test suite was itself the defect.** `run_hook` accepted an optional `$cwd` and, when
omitted, inherited the harness cwd inside the repo — so the hook resolved the *real*
scratch dir and wrote fixtures over live report paths. That is what Task 241 logged as an
unattributed forgery. A test harness that can reach production state is a test-plan
concern, not an implementation detail, and this plan did not ask the question.


*To be captured during implementation*
