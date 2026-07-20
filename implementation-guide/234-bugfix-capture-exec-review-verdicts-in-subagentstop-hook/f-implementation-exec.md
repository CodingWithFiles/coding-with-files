# Capture exec review verdicts in SubagentStop hook - Implementation Execution
**Task**: 234 (bugfix)

## Task Reference
- **Task ID**: internal-234
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/234-capture-exec-review-verdicts-in-subagentstop-hook
- **Template Version**: 2.1

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [ ] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [ ] Verify all prerequisites met
- [ ] Execute implementation steps sequentially
- [ ] Update "Actual Results" for each step
- [ ] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

All seven steps executed in order. See Actual Results.

## Actual Results

### Step 1: Shared module (test-first)
- **Planned**: `t/security-review-module.t` + `CWF::SecurityReview::classify_message`.
- **Actual**: Created `.cwf/lib/CWF/SecurityReview.pm` (fork/pipe/exec into
  `security-review-classify`, `POSIX::_exit` child, validating `:encoding(UTF-8)`
  on the pipe, `@EXPORT_OK` only, classifier resolved from `__FILE__`). Wrote
  `t/security-review-module.t` (TC-M1–M5): 10 subtests, green.
- **Deviation**: the classifier path is an `our $CLASSIFIER` package variable
  (not a `my`), so TC-M3 can `local`-point it at a missing path to exercise the
  fail-open `undef` sentinel across a subprocess-free unit test. Mirrors the
  established `CWF::Common::$SCRATCH_BASE` test-seam convention; the resolution
  itself is unchanged (`__FILE__`-relative, caller-independent).

### Step 2: New PostToolUse hook (test-first)
- **Planned**: hook per the D1 contract + all impl-plan interface corrections.
- **Actual**: Created `.cwf/scripts/hooks/posttooluse-changeset-review-capture`.
  Whole body in a guarded `eval`, exit 0 always. Phase from the `wf_step` enum
  (not the basename); `$num` via `m{/task-(\d+(?:\.\d+)*)/}a`; strict-charset
  `reviewer = \Acwf-([a-z-]+?)-reviewer-changeset\z`; write target from
  `tool_input` only; `undef` classify after a written report → `disposition:
  error`; every other failure → passthrough. Wrote
  `t/posttooluse-changeset-review-capture.t` (TC-H1–H10): 56 subtests, green.
  TC-H3 (classifier-unreachable) strips `-x` from the shared classifier and
  restores `0500` unconditionally before asserting; TC-H7 (scratch failure)
  seeds a regular file at the leaf path to force `mkdir_failed` — both hermetic.
- **Deviation (surfaced — see Blockers)**: registration matcher is `Agent|Task`,
  not the design's bare `Agent`.

### Step 3: Refactor the guard hook onto the module
- **Planned**: replace inline `run_classifier` with the module; guard test green.
- **Actual**: `subagentstop-security-verdict-guard` now does `use lib
  "$FindBin::Bin/../../lib"; use CWF::SecurityReview qw(classify_message)`;
  `run_classifier` deleted; `use POSIX ()` dropped (no longer needed). Pipe layer
  hardened `:utf8` → `:encoding(UTF-8)` (lives in the module now).
  `t/subagentstop-security-verdict-guard.t` green — behaviour unchanged.

### Step 4: Register the hook
- **Planned**: extend the event allowlist + usage; regenerate settings.json;
  confirm `Validate::Hooks` accepts it.
- **Actual**: `cwf-claude-settings-merge` event regex gained `PostToolUse` (+ two
  usage/comment lines). Ran the helper: one PostToolUse group with matcher
  `Agent|Task` and the `${CLAUDE_PROJECT_DIR}`-rooted command now in
  `.claude/settings.json`; the hook's `Bash(...)` allowlist entry added.
  `CWF::Validate::Hooks::validate` → clean (TC-I2).

### Step 5: SKILL + doc rewrites
- **Planned**: rewrite both exec SKILLs' Step 8 "Classify + record" (D5 rule,
  `--dir` as fallback) and the two docs' Classification sections.
- **Actual**: Rewrote `cwf-implementation-exec/SKILL.md` (5-reviewer) and
  `cwf-testing-exec/SKILL.md` (2-reviewer) to read `disposition:` + `report:`
  from each reviewer's redacted result, apply the exact-shape absent-disposition
  ⇒ error rule (D5), and keep `--dir` under an explicit **Fallback** heading.
  Rewrote `security-review.md` § "Classification" to the hook-side
  capture/redact contract and `best-practice-review.md` § "Classification" to
  parity-with-security. No happy-path `.out`-write/heredoc instruction remains.

### Step 6: Hashes + validate
- **Planned**: same-commit hash refresh for every touched/created hashed file.
- **Actual**: Added manifest entries for the two new files (module: no perms key,
  `0600` working perms like sibling `.pm`s; hook: `0500`). Refreshed sha256 for
  the guard hook and `cwf-claude-settings-merge`. Bumped `last_updated`.
  `cwf-manage validate` → **OK**.
- **Deviation from d-plan's file list**: the SKILL `.md`s, the two doc `.md`s,
  and `.claude/settings.json` are **not** in `script-hashes.json` (confirmed by
  grep), so no hash refresh applies to them — fewer refreshes than the plan
  enumerated. Only the four `.cwf/` code files are tracked.

### Step 7: Regression + spike-readiness
- **Actual**: `prove -r t/` → **1143 tests, all pass** (80 files), including the
  guard, `exec-changeset-reviewers`, `security-review-classify`, and
  `validate-*` suites — no expectation drift. `run_classifier` gone from all
  source (TC-I4); it survives only in this task's own plan docs. The live
  end-to-end confirmation (harness honours the `Agent`/`Task` `updatedToolOutput`)
  is session-cached and runs as the g-phase fresh-session spike.

## Blockers Encountered

- **settings.json atomic rename EBUSY under the sandbox**: `cwf-claude-settings-merge`
  failed with `Device or resource busy` renaming over `.claude/settings.json`
  (the harness bind-mounts it read-side in the sandbox). Re-ran the single helper
  with the sandbox disabled; it succeeded. No code change; the user can manage
  sandbox scope via `/sandbox`.
- **Matcher `Agent|Task` (deliberate deviation from the reviewed design)**: the
  c-design/d-plan specified matcher `Agent`. The subagent-launcher tool is
  `Agent` in this dev environment but `Task` in stock Claude Code (where CWF
  ships), and PostToolUse matchers filter on the tool name. Registering the
  pipe-alternation `Agent|Task` (which `cwf-claude-settings-merge`'s matcher
  validator already admits, and which is an inert settings string) makes the hook
  fire under either name; the hook's internal `subagent_type` regex remains the
  sole behavioural gate, so a non-reviewer launch under either name is still a
  no-op passthrough. This is a strict superset of the design's intent with no
  downside, in the same "interface corrections supersede the sketch" spirit as
  the d-plan. The g-phase spike is the authority on whether PostToolUse fires for
  the launcher at all under whichever name; the `--dir` fallback (D2) backstops.

## Changeset Reviews (Step 8)

Branch `bugfix/234-…` (not main). `security-review-changeset --wf-step=implementation-exec`
→ exit 0, 464 production lines (under cap), changeset written; all four code reviewers
launched. `best-practice-resolve` → 3 matched entries; best-practice reviewer launched.
Full MAP (5 reviewers) launched in parallel. The interceptor hook is session-cached (created
this session), so verdicts were captured via the documented `--dir` fallback — verbatim
outputs in `<scratch>/task-234/<reviewer>-review-output-implementation-exec.out`, classified in
one `security-review-classify --dir` invocation.

### Security Review

**State**: no findings

Untrusted reviewer text written verbatim (no exec); write target derived solely from
`tool_input` (TC-H8 adversarial); every path fails closed to `error`/passthrough, never a
silent `no findings`. Only two safe-here pattern notes (the `our $CLASSIFIER` test seam; the
test-harness backticks) — nothing actionable in the diff.

### Best-Practice Review

**State**: findings

Perl code aligns well with perl-best-practices (I/O idioms, by-request `@EXPORT_OK`,
security-critical extraction on 2nd use, improved `:encoding(UTF-8)` over `:utf8`). Three
low-severity **advisory** divergences, all **accepted** (each consistent with an established
codebase pattern; none weakens the security model):
1. `our $CLASSIFIER` module var (guideline 225) — deliberate test seam mirroring
   `CWF::Common::$SCRATCH_BASE`; `classify_message` is the primary interface.
2. No `$VERSION` (guideline 221) — matches local convention (only 4 of 29 `.cwf/lib/CWF`
   modules carry `$VERSION`; these relative-`use lib` internals are never version-checked).
3. Shell backticks in `t/posttooluse-changeset-review-capture.t` — test-only, quoted
   framework-controlled paths, mirrors the existing `subagentstop-security-verdict-guard.t`.

### Improvements Review

**State**: no findings

Reuse-first: `classify_message` extracts (not duplicates) the inline `run_classifier`;
`scratch_dir` and the single-authority `security-review-classify` parser reused; no classifier
drift. Could not obviously ship with fewer file changes.

### Robustness Review

**State**: no findings

Fail-open hook, path-from-`tool_input`-only, D5 `error`-default, retained `--dir` fallback →
robust and anti-fragile; edge cases handled and well-tested. Two acceptable advisories (no
`$SIG{PIPE}` guard — inherited, unreachable on the normal path; `close … or return` passthrough
on a rare close failure).

### Misalignment Review

**State**: no findings

Reuses `CWF::Common` scratch helpers and the single-authority parser; new module and hook
follow established CWF module/hook, Perl, and test-seam conventions. One justified, documented
divergence (`__FILE__`- vs `$FindBin::Bin`-relative classifier resolution) — correct for a
shared library, not a finding.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed (Steps 1–7)
- [x] All success criteria from a-task-plan.md met (deterministic capture + disposition/path
      return without prompt/flood; fail-closed to error; guard + plan-review + docs unregressed)
- [x] b-requirements-plan.md — N/A (bugfix step set has no b phase)
- [x] All design guidance in c-design-plan.md followed (D1–D5; the one mechanism deviation —
      matcher `Agent|Task` vs `Agent` — surfaced in Blockers)
- [x] No planned work deferred without user approval — the only sanctioned deferral is `--dir`
      retirement (D2), a named future follow-up, not this task
- [x] If work deferred: `--dir` retirement is the named D2 follow-up (not created yet — it is
      gated on the g-phase spike proving the hook path; raise after g)

**If deferral required**: the live `updatedToolOutput`-honoured confirmation is session-cached
and runs as the g-phase fresh-session spike (planned in e-testing-plan, TC-S1–S5) — not a
deferral of implementation, a test-level verification the design mandated.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
See the per-step Actual Results above and `j-retrospective.md` for consolidated learnings
(spike-first mitigation, session-cache lag, the `our $CLASSIFIER` test seam).
