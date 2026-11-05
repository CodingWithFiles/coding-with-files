# agent-scope bounds only cwf subagents - Testing Plan
**Task**: 297 (bugfix)

## Task Reference
- **Tracker ID**: internal-297
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/297-agent-scope-bounds-only-cwf-subagents
- **Template Version**: 2.2
- **Review Anchor**: ceca9002d645c67226bc404126dc3065a687daa1

## Goal
Define test strategy and validation approach for agent-scope bounds only cwf subagents.

## Test Strategy
### Test Levels
- **Unit**: `verdict()` and `is_cwf_subagent_call` driven directly in `t/agent-scope-lint.t`.
- **Integration**: plugin through the composed algebra (`t/tool-check-compose.t`) and through
  the hook process (`t/pretooluse-bash-tool-check-compose.t`).
- **Corpus/consistency**: shipped agent definitions and dispatch sites read from the tree
  (FR3 subtests).
- **Regression**: full `prove -r t/`.

### Test Coverage Targets
- Every b- AC maps to at least one TC below. Every new subtest must have been seen red before
  green (d- Step 1).

## Test Cases
### Functional Test Cases
- **TC-1 (FR1, AC1): non-CwF subagents abstain**
  - **Given**: `DEFAULT_RULES` state; command `rm -rf /` (off-allowlist).
  - **When**: `verdict()` with `agent_type` ∈ {`general-purpose`, `Explore`, `Plan`, `my-agent`}.
  - **Then**: `abstain` for each. (Inverted AC8 in `t/agent-scope-lint.t`.)
- **TC-2 (FR1, NFR4): out-of-scope edge identities abstain**
  - **Given**: same state and command.
  - **When**: `agent_type` ∈ {`CWF-plan-reviewer-security`, `plugin:cwf-x`, `cwf-`,
    `"cwf-x\n"`, `cwf-has space`}.
  - **Then**: `abstain` for each.
- **TC-3 (FR1): main agent abstains**: no `agent_type` → `abstain`.
- **TC-4 (FR2, AC2): CwF subagent still bounded**
  - **Given**: same state and command.
  - **When**: `agent_type` = `cwf-plan-reviewer-security`.
  - **Then**: `deny`. Because the state and command are shared, this proves TC-1/TC-2 abstain at
    gate 1.
- **TC-5 (FR2): existing in-scope behaviour unchanged**: every existing `t/agent-scope-lint.t`
  subtest (they default to `cwf-plan-reviewer-security` via `verdict_for`) passes unmodified.
- **TC-6 (FR2): compose fixtures still reach the plugin**: `t/tool-check-compose.t` :216
  (lockout guard), :233, :268 and `t/pretooluse-bash-tool-check-compose.t:82` pass with
  `cwf-plan-reviewer-security`. Red check: temporarily setting one back to
  `general-purpose` must make its deny assertion fail. Run once at g-, then revert.
- **TC-7 (FR3, AC3): shipped definitions in scope and dispatch-free**
  - **Given**: `verified_paths` entries under `.claude/agents/` (≥ 1; 10 today).
  - **Then**: each has `name:` and `tools:`; each `name` is in scope; each `tools` entry ∈
    {Read, Grep, Glob, LSP, Bash}.
  - **Red check (g-, temporary, reverted)**: in a scratch copy of the parse input, a tools list
    containing `Agent` and one containing `Task` each fail the allowlist assertion.
- **TC-8 (FR3, AC3): dispatched types equal shipped names, both ways**
  - **Then**: forms Q, U and T each yield ≥ 1 value; the union equals the shipped-name set.
  - **Red check (g-, temporary, reverted)**: (a) change one dispatch in a skill to
    `general-purpose` → fails as dispatched-not-shipped; (b) remove one table row in
    `plan-review.md` → fails as shipped-not-dispatched.
- **TC-9 (FR4, AC4): no shipped stale claim**. g- runs this grep set over `.cwf/`, `.claude/`,
  `scripts/`, `INSTALL.md`, `README.md`, `COMMANDS.md`, case-insensitive:
  `every subagent`, `all subagents`, `no exemption`, `bounds subagents`,
  `subagent calls only`, `general-purpose.*bounded`, `Explore.*bounded`, `Plan.*bounded`.
  Each hit is either absent or reads correctly under the narrowed scope (judged and listed in
  g-). The known non-agent-scope hits ("every subagent's hand-back" in the review-capture
  docs and hooks) are listed as out of scope.
- **TC-10 (FR4): trade-off recorded**: `tool-check-rules.md` § "Safety posture" names the
  prompt-injection exposure, the residual controls, and the dispatch-free invariant. Checked by
  reading at g-.
- **TC-11 (FR5)**: the BACKLOG entry body is amended in place with its inheritance notes kept,
  and `backlog-manager validate` passes. The CHANGELOG security-posture entry is checked at j-.

### Non-Functional Test Cases
- **Security**: TC-2, TC-7 and TC-8 cover forgery direction, malformed identity and the
  dispatch escape. D2's pre-verdict `incomplete` deny is untouched: the existing
  `t/pretooluse-bash-tool-check-compose.t` load-failure tests pass unmodified.
- **Integrity**: `cwf-manage validate` OK after the hash refresh, with no sha256 or permission
  violation.
- **Performance**: not tested. The change is one anchored regex replacing another.

## Test Environment
### Setup Requirements
- Repo checkout; core Perl; `PERL5OPT` from settings. No network and no live harness.
- Red checks edit tracked files temporarily. Revert them with `git checkout -- <file>` and
  confirm with `git status` that the tree is clean before g- closes.

### Automation
- `prove -r t/` (bare, no inline `PERL5OPT`).

## Validation Criteria
- [ ] TC-1 – TC-11 pass; red checks for TC-6/7/8 observed and reverted
- [ ] `prove -r t/` green
- [ ] `cwf-manage validate` OK

## Decomposition Check
No signals triggered.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-11 executed; TC-2's expectation amended for the case change.

## Lessons Learned
A test over the real verified roster can only be red-checked by editing a live hashed file; record that method in the plan, not after.
