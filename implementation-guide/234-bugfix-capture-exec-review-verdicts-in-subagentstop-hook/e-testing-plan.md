# Capture exec review verdicts in SubagentStop hook - Testing Plan
**Task**: 234 (bugfix)

## Task Reference
- **Task ID**: internal-234
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/234-capture-exec-review-verdicts-in-subagentstop-hook
- **Template Version**: 2.1

## Goal
Validate that the exec-review verdict is captured, classified, and returned to the parent as
`disposition + path` with no permission prompt and no context flood, that all failure paths
fail closed to `error` (never a silent pass), and that the security re-emit gate, plan-review
flow, and docs coverage are unregressed.

## Test Strategy
### Test Levels
- **Unit** (`prove`): `CWF::SecurityReview` and the new hook, driven as subprocesses with
  synthetic JSON on stdin (model: `t/subagentstop-security-verdict-guard.t`'s `run_hook`).
- **Integration** (`prove`): settings-merge registration + `CWF::Validate::Hooks` acceptance;
  guard-hook regression after the refactor.
- **System / manual** (fresh session, run in g): the exec spike — a real exec-phase review
  end-to-end, since hook/settings changes are session-cached and only observable live.
- **Regression**: full `prove -r t/` + `cwf-manage validate`.

### Coverage Targets
- **Critical paths 100%**: every hook exit path (happy redact, `undef`→error, each
  passthrough) and every `classify_message` verdict outcome.
- **Failure-closed**: every failure resolves to `error`/passthrough, never `no findings`.
- **Regression**: existing suite green; no behaviour change to the guard or plan review.

## Test Cases

### Unit — `CWF::SecurityReview::classify_message` (`t/security-review-module.t`)
- **TC-M1 valid tokens**: Given text with exactly one `cwf-review` block of `no findings` /
  `findings` / `error` — When classified — Then returns that token.
- **TC-M2 zero/duplicate/non-token/malformed**: Given no block, two blocks, or a non-token
  `state:` — Then returns `error` (parity with the classifier's "exactly one, else error").
- **TC-M3 classifier unreachable**: Given the `security-review-classify` path missing/non-exec
  — Then returns `undef` (fail-open sentinel), not a token.
- **TC-M4 resolution independence**: Given the module invoked from a caller **not** under
  `.cwf/scripts/hooks/` — Then it still locates the classifier (via `__FILE__`, not caller
  `$FindBin::Bin`).
- **TC-M5 UTF-8**: Given a report containing multi-byte characters — Then classification is
  correct (validating `:encoding(UTF-8)` on the pipe).

### Unit — PostToolUse hook (`t/posttooluse-changeset-review-capture.t`)
- **TC-H1 happy redact (each reviewer)**: Given `PostToolUse`/`Agent`, `status:"completed"`,
  `subagent_type` = each of the five `cwf-*-reviewer-changeset`, prompt carrying `wf_step` +
  `changeset_file` under a `…/task-<num>/…` path, `content:[{text: <report+verdict>}]` — When
  run — Then it writes `<scratch>/<reviewer>-review-output-<phase>.out` verbatim and emits an
  `Agent`-shaped `updatedToolOutput` whose sole content is `disposition: <token>` +
  `report: <abs-path>`; exit 0.
- **TC-H2 phase from `wf_step`, not basename**: Given the over-cap `-docs` changeset
  (`…-changeset-implementation-exec-docs.out`) with `wf_step: implementation-exec` — Then the
  written file is `…-review-output-implementation-exec.out` (bare phase — the `--dir` fallback
  finds it), **not** `…-implementation-exec-docs.out`.
- **TC-H3 classifier undef after a written report**: Given a valid capture but the classifier
  unreachable — Then the `.out` is written **and** `updatedToolOutput` carries
  `disposition: error` + the report path (never an empty disposition).
- **TC-H4 passthrough — non-CWF subagent**: Given `subagent_type:"Explore"` (or any non-
  `cwf-*-reviewer-changeset`) — Then emit nothing, exit 0, no file written (the plan reviewers
  `cwf-plan-reviewer-*` also fall here).
- **TC-H5 passthrough — async**: Given `status:"async_launched"` (no `content`) — Then emit
  nothing, exit 0.
- **TC-H6 passthrough — unparseable / underivable**: Given missing `changeset_file`, a path
  with no `/task-<num>/`, or malformed JSON — Then emit nothing, exit 0, no partial write.
- **TC-H7 passthrough — scratch failure**: Given a `$num` whose `scratch_dir` returns
  `symlink_parent`/`mkdir_failed` — Then emit nothing, exit 0, no write.
- **TC-H8 write-target integrity**: Given reviewer `content` text containing path-like /
  traversal strings — Then the write target is unchanged (derived from `tool_input` only); the
  reviewer text lands only as file **content**.
- **TC-H9 UTF-8 round-trip**: Given multi-byte report text — Then the `.out` bytes decode back
  identically.
- **TC-H10 never traps**: every case asserts exit 0 (fail-open invariant).

### Integration
- **TC-I1 settings-merge accepts PostToolUse**: Given the new hook's directives — When
  `cwf-claude-settings-merge` runs — Then `.claude/settings.json` gains one PostToolUse group
  with matcher `Agent` and the hook command; re-running is idempotent (no duplicate).
- **TC-I2 Validate::Hooks**: Given the regenerated settings — Then `CWF::Validate::Hooks`
  reports no violation for the PostToolUse entry.
- **TC-I3 guard regression**: `t/subagentstop-security-verdict-guard.t` green after the
  `run_classifier`→module refactor (behaviour unchanged; `run_classifier` no longer present).
- **TC-I4 no stray references**: repo grep confirms `run_classifier` is gone except history.

### System / manual — exec spike (fresh session, executed in g)
- **TC-S1 no prompt + redaction**: On a real `cwf-implementation-exec` Step 8 with a non-empty
  changeset — Then no blocking permission prompt fires, and each reviewer's Task result in the
  parent shows only `disposition:` + `report:` (not the full report).
- **TC-S2 report retrievable**: Reading the `report:` path yields the complete verbatim review.
- **TC-S3 security gate intact**: A security reviewer emitting a malformed verdict still
  triggers the SubagentStop re-emit.
- **TC-S4 plan-review untouched**: A plan-review MAP (`cwf-plan-reviewer-*`) in the same
  session behaves exactly as before (no redaction, prose reduce intact).
- **TC-S5 fallback**: If TC-S1's redaction is **not** honoured, confirm the D2 `--dir`
  fallback still records verdicts with no prompt, and D5 records `error` for any reviewer
  lacking a disposition — then surface to the owner.

## Non-Functional
- **Security**: FR4(a)-(e) as designed — verbatim-no-exec of reviewer text; write target from
  `tool_input` only; no new env reads; classifier caps malformed at `error`.
- **Reliability**: fail-open/exit-0 on every path; failure closes to `error`, never a pass.
- **Performance**: negligible — one extra classify subprocess per reviewer (already the guard's
  cost profile); no parent-context flood (the win).

## Test Environment
- Local `prove` against `t/`; `PERL5OPT=-CDSLA` already in env; core-Perl only.
- Synthetic JSON fixtures for hook stdin; a temp scratch tree honouring the tmp-paths guard.
- The manual spike requires a **fresh session** (session-cached hooks) on this branch.

## Validation Criteria
- [ ] `prove -r t/` green (new + updated + existing)
- [ ] `cwf-manage validate` clean (hashes + perms)
- [ ] Every failure path resolves to `error`/passthrough (no silent pass)
- [ ] Fresh-session spike: no prompt, disposition+path only, report retrievable, gate intact,
      plan-review unaffected
- [ ] `run_classifier` removed; guard behaviour unchanged

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-M, TC-H, TC-I all executed and PASS (full suite 1143 tests); TC-S (live exec spike)
deferred to a fresh session per the session-cache constraint the plan anticipated. Results in
`g-testing-exec.md`. See `j-retrospective.md`.

## Lessons Learned
Planning the fresh-session spike as an explicit, separate testing step was correct — its
one-session lag is structural, not a miss. See `j-retrospective.md`.
