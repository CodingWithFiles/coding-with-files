# upgrade runbook in INSTALL.md - Testing Execution
**Task**: 313.1 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.1-upgrade-runbook-in-installmd
- **Template Version**: 2.2
- **Review Anchor**: c000b415972b3370a9016325bcc9c9631dde3005
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 | Step order, commands (AC1) | FR1 order; commands in v1.1.155 and now | CHANGELOG → update → review/commit → restart → fix-security → validate → migration; `update`, `status`, `fix-security`, `validate` in `v1.1.155`'s dispatch table and current tree | PASS | |
| TC-2 | `fix-security` output (AC1/5/8) | same block format both versions | `UNFIXABLE — <path>` and `Note: chmod failed:` in both (`_print_unfixable`); exit 1 routes by block; no exec-bit route | PASS | checked in d- review rounds; text unchanged since |
| TC-3 | Owner-terminal steps (AC2) | each says so, and why | update (step 2, reason + link), recovery (links step 2), migration `--write` | PASS | |
| TC-4 | One installer re-run (AC3) | only recovery | `CWF_FORCE=1` only at the recovery block; other runs are fresh installs; recovery commits before `update <tag>`; non-script artefacts named | PASS | |
| TC-5 | Source conditions (AC4) | stated with link | local-clone section: `CWF_SOURCE` for `update`, three conditions, no unpacked release; recovery same tag | PASS | |
| TC-6 | Failure destinations (AC5/8) | each failure has one | every step's lines link an undo block or recovery; both undo blocks quit Claude Code; no "guarantee" wording | PASS | AC5's "restore to HEAD" per c-'s recorded departure |
| TC-7 | Passages link the runbook (AC6) | links, no own steps | Quick Install, management block, method table, Method 1/2 § Update | PASS | |
| TC-8 | Command shape (AC7) | no `\` in runbook; no fixed `/tmp/`; pinned force | only `\` at Method 2 § Install (523), outside the runbook; `grep '/tmp/'` empty; both `CWF_FORCE=1` carry `<tag>` | PASS | |
| TC-9 | Walk-through upgrade | update 0, commit, fix-security 0, validate OK | scratch repo at `v2.0.308` → `c000b415` over `file://`: update exit 0; step 3's lines staged the rest (`CLAUDE.md`, `.gitignore`, `.gitattributes`, `.githooks/`, `settings.json` were unstaged, as step 3 says); nothing left uncommitted; fix-security exit 0; validate OK | PASS | run from the Bash tool: the scratch repo's `.claude/` was writable. Expected revised from e-: f- round 3 made step 3 stage `.gitattributes` and `.githooks/` too, so the changed set is "the files an upgrade changes" (step 3), which is what ran |
| TC-11 | Round-3 failure paths, run (added from the g- review) | each path behaves as `INSTALL.md` says | scratch repos at `v2.0.308` with an owner `pre-commit` hook, updated to `c000b415`: (a) `git add -- CLAUDE.md .no-such-file` exits 128 and stages nothing; re-run without it stages `CLAUDE.md`. (b) uncommitted undo with an own `.githooks/pre-commit.d/60-mine` saved first: status empty, part copied back, `.cwf/version` back to `v2.0.308`. (c) committed undo: revert of the `.cwf/version` commit leaves `HEAD` without `.githooks` and `core.hooksPath=.githooks`; Removing it steps 1, 2, 4 restore the unset path and `pre-commit` from `pre-commit.cwf-moved`, and the next commit runs the owner hook | PASS | scratch script `tc11.sh` |
| TC-10 | Anchors, fixed headings (AC9) | all resolve | every `](#…)` and README's `INSTALL.md#` resolve; the five headings code names are present | PASS | |

### Non-Functional Tests
- `prove -rQ t/`: PASS (exit 0) on the final `INSTALL.md`.
- `cwf-manage validate`: OK.
- Undo commands: tested under `sh` in f- rounds 1–2, and the final (round-3) text in
  TC-11. zsh is not installed here; the commands hold no unquoted expansion.

### Size against plan
<!-- See `testing-execution.md`, "Size against plan". -->
- **Expected size**: 260 (d-)
- **Measured size**: 329 production edit-lines (f-, a8e4b82..c000b41)
- **Outcome**: within

## Test Failures

None.

## Coverage Report

Every AC (AC1–AC9) has at least one passing case. The walk-through covers the success
path; TC-11 runs the staging, uncommitted-undo and committed-undo failure paths.
Covered by reading only:
- the sha256-refusal entry (forcing it needs a tampered release);
- `fix-security` exit-1 routing (TC-2, checked against `_print_unfixable` in both
  versions);
- the recovery re-install and its follow-up `update <tag>` (TC-4, TC-5);
- the remaining "If it fails" lines (TC-6).

## Review: testing-exec

Run key: `6ddd39b5b3b1-1795647912`

### Security Review

**State**: no findings

Summary: the testing-exec record update changes only coverage notes, test-result counts and review-record prose, with no runnable command, fixed tmp path, code, out-of-repo path or instruction-shaped text

### Best-Practice Review

**State**: no findings

Summary: the g- record's coverage note now lists every failure branch checked only by reading (sha256 refusal, fix-security exit 1, recovery re-install, remaining If-it-fails lines) and the results line counts eleven cases, consistent with its test table

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All eleven test cases (TC-1 to TC-11) pass; the walk-through upgrade from `v2.0.308` follows the runbook
cleanly.

## Lessons Learned
See j-retrospective.md § Key Learnings.
