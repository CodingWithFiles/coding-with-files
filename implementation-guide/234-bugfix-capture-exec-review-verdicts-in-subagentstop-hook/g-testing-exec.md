# Capture exec review verdicts in SubagentStop hook - Testing Execution
**Task**: 234 (bugfix)

## Task Reference
- **Task ID**: internal-234
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/234-capture-exec-review-verdicts-in-subagentstop-hook
- **Template Version**: 2.1

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [ ] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [ ] Verify test environment ready
- [ ] Execute test cases sequentially
- [ ] Record pass/fail for each test
- [ ] Document failures with reproduction steps
- [ ] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

Full suite: `prove -r t/` → **80 files, 1143 tests, all pass**. `cwf-manage validate` → OK.

### Unit — `CWF::SecurityReview::classify_message` (`t/security-review-module.t`, 10 subtests, PASS)

| Test ID | Test Case | Actual | Status |
|---------|-----------|--------|--------|
| TC-M1 | valid `no findings`/`findings`/`error` block → that token | each token returned | PASS |
| TC-M2 | zero / duplicate / non-token / echoed-placeholder → `error` | `error` in all four | PASS |
| TC-M3 | classifier unreachable → `undef` (fail-open sentinel) | `undef` (via `local $CLASSIFIER`) | PASS |
| TC-M4 | resolution independent of caller dir (`__FILE__`, not `$FindBin::Bin`) | token returned from `t/` caller | PASS |
| TC-M5 | multi-byte report classified correctly (`:encoding(UTF-8)` pipe) | `findings` | PASS |

### Unit — PostToolUse hook (`t/posttooluse-changeset-review-capture.t`, 56 subtests, PASS)

| Test ID | Test Case | Actual | Status |
|---------|-----------|--------|--------|
| TC-H1 | happy redact for each of the 5 reviewers → disposition+path, verbatim `.out` | `.out` == verbatim; result carries only disposition+path | PASS |
| TC-H2 | phase from `wf_step`, not the over-cap `-docs` basename | bare-phase `.out`, no `-docs` | PASS |
| TC-H3 | report written but classifier unreachable → `disposition: error` + path | `error`, `.out` present | PASS |
| TC-H4 | non-CWF subagent (`Explore`) → passthrough | empty stdout | PASS |
| TC-H5 | `async_launched` (no content) → passthrough | empty stdout | PASS |
| TC-H6 | missing `changeset_file` / no `/task-<num>/` / malformed JSON → passthrough | empty stdout (all 3) | PASS |
| TC-H7 | `scratch_dir` failure (seeded file at leaf → `mkdir_failed`) → passthrough, no write | empty stdout; seed untouched | PASS |
| TC-H8 | write target from `tool_input` only; traversal text is content only | path from input; nasty text only in `.out` | PASS |
| TC-H9 | UTF-8 round-trip | `.out` decodes identically | PASS |
| TC-H10 | every case exits 0 (fail-open) | exit 0 throughout | PASS |

### Integration

| Test ID | Test Case | Actual | Status |
|---------|-----------|--------|--------|
| TC-I1 | settings-merge registers PostToolUse/`Agent|Task`; idempotent | one group added; re-run adds 0 | PASS |
| TC-I2 | `CWF::Validate::Hooks` accepts the new registration | clean (also `t/validate-hooks.t` green) | PASS |
| TC-I3 | guard test green after `run_classifier`→module refactor | `t/subagentstop-security-verdict-guard.t` green | PASS |
| TC-I4 | no stray `run_classifier` in source | grep of `.cwf/`,`.claude/`,`t/` → none | PASS |

### System / manual — exec spike (TC-S1–S5): **PENDING — requires a fresh session**

Hook and `.claude/settings.json` changes are **session-cached** (loaded at session start), so the
live end-to-end behaviour — does the harness fire PostToolUse for the subagent launcher and
honour a schema-matching `updatedToolOutput`? — **cannot** be observed in the session that
authored them (confirmed by the reference memory on agent/settings session-caching). This is the
one load-bearing unknown the design flagged (c-design "Open Decisions"; e-testing-plan TC-S).

Evidence this session that the fallback path is sound: the Step 8 MAP below ran the five/two
reviewers and, because the hook was not yet live, verdicts were captured via the documented
`--dir` fallback (D2) with **no permission prompt** — so goal (1) (prompt-free classification) is
demonstrated now; only goal (2) (flood suppression via redaction) awaits the fresh-session spike.

**To run the spike (owner action, fresh session on this branch):** start a new session, invoke
`/cwf-implementation-exec` on a task with a non-empty changeset (or re-trigger this task's Step 8),
and confirm: (S1) no blocking prompt and each reviewer's returned result shows only
`disposition:`+`report:`; (S2) the `report:` path holds the full report; (S3) a malformed security
verdict still triggers the SubagentStop re-emit; (S4) a plan-review MAP is unaffected; (S5) if S1's
redaction is **not** honoured, the `--dir` fallback still records verdicts prompt-free and D5
records `error` for any dispositionless reviewer — then surface to the owner. If S1 fails, revert
the SKILL happy-path wording to lead with `--dir` (D2).

## Test Failures

None. All executable cases (TC-M, TC-H, TC-I) pass. TC-S is pending a fresh session (not a
failure — a session-caching constraint documented in the plan).

## Coverage Report

- Critical paths: every `classify_message` outcome (TC-M1–M5) and every hook exit path — happy
  redact ×5, `undef`→error, and all six passthrough branches (TC-H1–H10) — covered.
- Failure-closed: every failure path resolves to `error`/passthrough; no path yields a silent
  `no findings` (asserted across TC-M2/M3, TC-H3–H7).
- Regression: full `t/` suite green (1143 tests); guard, `exec-changeset-reviewers`,
  `security-review-classify`, and `validate-*` unaffected.

## Changeset Reviews (Step 8)

Branch `bugfix/234-…` (not main). Two-reviewer MAP (security + best-practice). Changeset:
exit 0, 464 production lines. bp: 3 matched entries → bp reviewer launched. Verdicts captured
via the `--dir` fallback (interceptor still session-cached). Outputs in
`<scratch>/task-234/<reviewer>-review-output-testing-exec.out`.

### Security Review

**State**: no findings

Path derivation strictly validated (reviewer text never steers the write target — TC-H8);
list-form exec / no shell throughout; JSON::PP-structured stdin; fail-safe classification
direction; the SubagentStop security re-emit gate is preserved (guard refactor is
behaviour-preserving and tightens `:utf8` → `:encoding(UTF-8)`). No actionable concern.

### Best-Practice Review

**State**: findings

Well-aligned to the Perl conventions (three-arg `open` + explicit encoding, `@EXPORT_OK`,
`:encoding(UTF-8)` upgrade, strong negative/UTF-8 test coverage). **Two advisory `io.md` #129
divergences** (surfaced for the owner's decision — testing-exec does not fix code):
1. **Unchecked `print` on the `.out` disk write** — `posttooluse-changeset-review-capture`
   checks `open`/`close` but not the `print { $fh } $text`. A mid-stream write error that still
   lets `close` succeed would leave a silently-truncated report. **New code — a cheap, correct
   hardening I recommend applying** (add `or return` to the `print`, so a failed write becomes a
   passthrough — the parent then keeps the full result and the fallback classifies it).
2. **Unchecked `print`/`close` on the classifier pipe write-end** — `CWF::SecurityReview.pm`.
   Low severity and **pre-existing** (behaviour-preserving extraction of the prior guard-hook
   `run_classifier`), not a regression introduced here.

Neither weakens the security model (the security reviewer independently cleared the change).
Recorded, not blocked; the owner decides fix-and-re-run vs accept — see the phase summary.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
See the Test Results tables above and `j-retrospective.md`. Key point: TC-S (live redaction
spike) is the one case the authoring session cannot run — session-cached definitions.
