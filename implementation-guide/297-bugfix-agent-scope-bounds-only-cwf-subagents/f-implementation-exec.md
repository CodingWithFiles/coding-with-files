# agent-scope bounds only cwf subagents - Implementation Execution
**Task**: 297 (bugfix)

## Task Reference
- **Tracker ID**: internal-297
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/297-agent-scope-bounds-only-cwf-subagents
- **Template Version**: 2.2
- **Review Anchor**: ceca9002d645c67226bc404126dc3065a687daa1
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–4 of `d-implementation-plan.md`, executed in order.

## Step Results

### Step 1: Tests first (red)
- **Planned**: invert AC8, add a file-scope list of shipped agents, add two FR3 subtests,
  swap the four compose fixtures.
- **Actual**: done in `t/agent-scope-lint.t`, `t/tool-check-compose.t`,
  `t/pretooluse-bash-tool-check-compose.t`. `@SHIPPED_AGENTS` is built once from
  `verified_paths`. Red observed: 6 of 11 AC8 assertions failed (the four non-CwF types,
  `CWF-…` and `cwf-` were still denied), and FR3 died on the undefined
  `is_cwf_subagent_call`. `plugin:cwf-x`, `"cwf-x\n"` and `cwf-has space` already abstained,
  because the old plain-token shape rejected them.
- **Deviations**: the `t/tool-check-compose.t` DD7 subtest title now says "CwF subagent
  calls only", to match.

### Step 2: Implementation (green)
- **Planned**: replace `is_subagent_call` with `is_cwf_subagent_call` (a literal regex),
  update the comments, rename the test references.
- **Actual**: done. `AgentScope.pm` has the predicate, doc comment (scope decision,
  prefix-not-lookup rationale, stopgap), the :550 comment, the DD7 block, gate-order list and
  gate 1, plus the header comment at :60. The three files are green. No live reference to
  `is_subagent_call` remains; BACKLOG, CHANGELOG and earlier task docs keep it as history.
- **Deviations**: a literal regex, not c- D1's named constant, as recorded in d-.

### Step 3: Documentation
- **Actual**:
  - `tool-check-rules.md`: the lead sentence (:26) now names `cwf-*`; the :66 paragraph is
    rewritten (scope, stopgap, slug-directory follow-up, a link to Safety posture); the Safety
    posture now says "CwF subagent calls only" and gains a "What the narrow scope trades away"
    paragraph (prompt-injection exposure, residual controls, the dispatch-free invariant
    pinned by the test); the forgery paragraph notes that a forged `cwf-` name only moves into
    the bound.
  - `glossary.md` § "bounded agent": the population is defined by the `cwf-` prefix.
  - `tool-check-seed:595`: wording changed.
  - BACKLOG entry: amended in place, inheritance notes kept. `backlog-manager validate --all`
    is clean.
- **Deviations**: the table row at :22 is unchanged. It carries no scope claim, so nothing
  there was stale.

### Step 4: Integrity and suite
- **Actual**: `git log` shows the last change to each of the four files is a prior task's
  squash commit on main (ab2ef8b5 or earlier), so only this task's edits intervene. Four
  sha256 entries refreshed with `sha256sum`; permissions restored to 0400/0400/0500, and the
  `.pm` stays 0600 with no key. `cwf-manage validate` OK. `prove -r t/`: 153 files, 3130
  tests, PASS.

### Review response (applied after the round)
- **Robustness 1, case-sensitive prefix**: applied. The predicate is now `/aai`, so it is
  case-insensitive with an ASCII-only fold. `agent_type` carries the dispatch string
  verbatim, so a `CWF-…` dispatch the harness resolved to a CwF agent would otherwise run
  unbounded. A wider match only moves an agent into the bound. AC8 now asserts that
  `CWF-plan-reviewer-security` is **denied**, and the docs and glossary say "in any case".
  **This deviates from the case-sensitive regex presented to the owner before exec.** It is
  the stricter direction.
- **Robustness 2, colon/JSON dispatch form**: applied. The `"subagent_type": "x"` /
  `subagent_type: "x"` form is now extracted. It has no floor, because no such site exists
  today.
- **Robustness advisories**: `+{` applied. Not taken: an unhashed `cwf-*.md` lying outside
  the roster (it falls under the hash-manifest registration rule, not this test); the
  pre-verdict `incomplete` deny (owner-accepted, c- D2).
- **Best-practice 1, `\s*` crossing newlines**: applied (`[ \t]*`).
- **Improvements 1, duplicated payload construction**: applied. `verdict_for` takes an
  `agent_type` option.
- **Misalignment 1, `BACKLOG.md:5977`**: applied. The entry names both the old and new name.
- **Misalignment 2, the `AgentScope.pm:616` comment**: applied ("every CwF subagent call").
- Re-run: the three test files pass. Three hashes were refreshed again (`AgentScope.pm`,
  `tool-check-rules.md`, `glossary.md`). `cwf-manage validate` OK; `backlog-manager
  validate` clean.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (CHANGELOG entry at j- per c- D5)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (n/a)

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/changeset-reviews/implementation-exec/ceca9002d645-1791187737/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/changeset-reviews/implementation-exec/ceca9002d645-1791187737/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/changeset-reviews/implementation-exec/ceca9002d645-1791187737/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/changeset-reviews/implementation-exec/ceca9002d645-1791187737/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
agent-scope now bounds only `cwf-*` subagents (any case). Tests are inverted and extended,
with the FR3 roster and dispatch checks. Docs, glossary, seed notice and BACKLOG are
amended, and the four hashes refreshed. `prove -r t/` passes; validate OK.

## Lessons Learned
The robustness lens caught the case-variant bypass; the narrowing direction made accepting it cheap.
