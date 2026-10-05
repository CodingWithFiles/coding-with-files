# agent-scope bounds only cwf subagents - Design
**Task**: 297 (bugfix)

## Task Reference
- **Tracker ID**: internal-297
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/297-agent-scope-bounds-only-cwf-subagents
- **Template Version**: 2.1
- **Review Anchor**: 6835aca347a9c5d0673aadaf0ceb74fb6303aef1
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Define architecture and design decisions for agent-scope bounds only cwf subagents.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Carried Forward (restated from `b-requirements-plan.md`)
- **Scope is the `cwf-` prefix**, case-sensitive, on `agent_type` (b- § Definition, the owner's
  explicit choice). Not the `CWF::Common` reviewer list.
- **Prohibitions**: no widening of what CwF subagents may run; no change to main-agent handling;
  no new configuration surface; no `--check` change (b- § Decisions Taken Here); the old AC8
  test is inverted, **not deleted**.

## Key Decisions
### D1 — One narrowed predicate at gate position 1
- **Decision**: replace `is_subagent_call` with `is_cwf_subagent_call($payload)` in
  `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm`. It is true only when `agent_type` is a
  plain token, as now, **and** begins with `cwf-`. `verdict()` calls it at gate 1 exactly where
  `is_subagent_call` sits today (`AgentScope.pm:710`). The prefix is a named constant beside
  the predicate.
- **Rationale**: `is_subagent_call` has one caller (gate 1). Keeping it and adding a second
  predicate would leave either dead code or two gates where the pinned order has one. Renaming
  makes the name say what the gate now decides (scope, not identity). A single anchored regex
  keeps the existing malformed-identity behaviour: a non-token type still reads as
  out-of-scope (abstain).
- **Trade-offs**: the rename touches every live reference to the old name.
  - `AgentScope.pm`: :512/:520 (doc comment and sub), :550 (`load()` failure-path comment),
    :700 (gate-order comment), :710 (call).
  - `t/agent-scope-lint.t:333` (test message) and `t/pretooluse-bash-tool-check-compose.t:484`
    (comment).
  - Mentions in `BACKLOG.md` and `CHANGELOG.md` are history and stay as they are.
  - Accepted, for a name that does not lie.
- **Rejected**: lifting the prefix into `CWF::Common` to share with `CWF::Validate::Agents`.
  That module globs *filenames* (`^cwf-.*\.md`), a different subject, and there are two uses,
  not three (Rule of Three).

### D2 — Plugin load failures keep their session-wide deny (boundary, not a defect)
- **Fact**: `evaluate_plugin` (`.cwf/scripts/hooks/pretooluse-bash-tool-check:359-398`) runs
  `load()` **before** `verdict()`. A load that dies or overruns its budget yields `incomplete`,
  and a fail-closed plugin turns that into a deny. This happens before any scope gate, so it
  reaches every caller, the main agent included. It is the owner-accepted "loud failure on a
  broken ship" (BACKLOG "TC-R1b: pin the owner-accepted session-wide deny").
- **Decision**: unchanged. b- FR1's "never denied … at any activation and for any command"
  holds on the plugin's **verdict path**. The pre-verdict `incomplete` deny stays as it is for
  every caller, exactly as the main agent already experiences it. f- must not move the scope
  check ahead of `load()` to "fix" this. That would remove the loud failure TC-R1b protects.
- **Recorded as a deviation from b-**: FR1's wording is qualified to the verdict path.

### D3 — Test changes
- Invert `t/agent-scope-lint.t:634` "AC8: every subagent is bounded". `general-purpose`,
  `Explore`, `Plan` and a decorated/non-`cwf-` type now abstain under `enforce` for an
  off-allowlist command. Keep the subtest; retitle it.
- Swap the compose fixtures that need to reach the plugin to a CwF type
  (`t/pretooluse-bash-tool-check-compose.t:82`, `t/tool-check-compose.t:216`, `:233`, `:268`).
- New subtests in `t/agent-scope-lint.t` for b- FR3:
  - **Shipped definitions**: read the `.claude/agents/` paths from
    `.cwf/security/script-hashes.json`, parse each file's frontmatter `name:`, and assert
    `is_cwf_subagent_call({agent_type => $name})`. Assert the list is non-empty, so an empty
    manifest read cannot pass vacuously.
  - **Dispatch types, two-way set equality**: scan `.claude/skills/**/SKILL.md` and
    `.cwf/docs/skills/*.md` and capture the **whole value, whatever its prefix**, in each of
    the three dispatch forms in use:
    - quoted `subagent_type="…"` in the SKILL files;
    - unquoted `subagent_type=…` (`best-practice-review.md`, `security-review.md`);
    - the `subagent_type` column of the plan-review table (`plan-review.md:307-313`).

    Assert each form yields at least one value. Then assert that the set of dispatched types
    **equals** the set of shipped `name:` values. One way, a dispatch to a non-CwF or
    unshipped type fails. The other way, a shipped reviewer whose dispatch line was lost or
    reworded fails. Because the loss case fails, an Agent call that omits `subagent_type` and
    falls back to `general-purpose` is caught as a missing dispatch. This follows the existing
    both-ways pattern at `t/agent-scope-lint.t:832`. The exact extraction regexes are d-'s.

    **Stated limit**, carried into the test comment: a prose fallback ("otherwise use
    general-purpose") that never names a `subagent_type` is not visible to this scan.
  - **No nested-dispatch escape**: for each manifest-listed agent, parse the frontmatter
    `tools:` and assert `Agent` is absent. Otherwise a bounded `cwf-` agent could hand work to
    an unbounded non-CwF subagent one layer down. All ten hold today. This makes it an
    invariant rather than a coincidence.
- A case-sensitivity subtest: `CWF-…` is out of scope.

### D4 — Documentation (b- FR4)
- `.cwf/docs/tool-check-rules.md`:
  - :22 table row: scope reads "CwF subagents (`agent_type` `cwf-*`)".
  - :26 lead sentence ("`agent-scope` bounds subagents …"): "bounds CwF subagents
    (`agent_type` `cwf-*`) …".
  - :66–69 paragraph: rewrite to state the narrowed scope, the stopgap, and the slug-directory
    follow-up.
  - § "Safety posture" (:439): "subagent calls only" becomes "CwF subagent calls only". Add
    the accepted threat (non-CwF subagents read untrusted content, and their prompt-injection
    exposure is not bounded by this plugin). Add the residual controls (harness permission
    system, other tool-check plugins). Add the invariant the bound relies on: CwF agents hold
    no `Agent` tool, so they cannot delegate to an unbounded subagent (pinned by D3).
  - :455–461 forgery paragraph: add that a forged `cwf-` name only moves an agent into the
    bound.
- `.cwf/docs/glossary.md` § "bounded agent": define the population as subagents whose
  `agent_type` begins `cwf-`. This is the glossary home for b-'s "CwF subagent", so no new
  term is coined.
- `AgentScope.pm` comments: the DD7 block in `verdict()` and the predicate's doc comment.
- `.cwf/scripts/command-helpers/tool-check-seed:595`: "bounded subagents (CWF reviewers and
  the like)" → "bounded subagents (CwF's own `cwf-*` agents)". "And the like" no longer holds.
  The file is hash-recorded, so its manifest entry is updated.
- Other agent-scope mentions checked and need no change, because they describe the bound
  without claiming it covers every subagent: `subagent-tool-selection.md:63`,
  `shell-hygiene.md:25`, `cwf-markdown-reader.md:482`, `install.bash:449`,
  `tool-check-seed:564,581,599`.

### D5 — Records (b- FR5)
- **BACKLOG**: edit the slug-directory entry's body **in place**, then run
  `backlog-manager validate`. `backlog-manager modify --help` says: "other fields can be edited
  manually until follow-up tasks add them". `pretooluse-planning-write-guard` admits BACKLOG.
  (This corrects the earlier draft's unsupported claim that direct edits are refused.) The
  amended body:
  - rewrites the opening premise ("EVERY subagent is bounded … THIS ENTRY IS ITS REMEDY");
  - keeps the inheritance notes the successor should not re-derive (the `trusted_layers`
    slice, the forged-token threat, and the Task 253 d- Step 5 pointer);
  - adds that the Task 297 stopgap exists, and that the successor must restore the ability to
    bound non-CwF subagents.

  Title, type, priority and identified-in are untouched, and the entry keeps its position.
- **CHANGELOG**: written at j- per `retrospective-extras.md` Step 8, with the
  security-posture-narrowing marking b- FR5 requires.

## System Design
### Component Overview
- **`is_cwf_subagent_call`**: the one definition of in-scope.
- **`verdict()`**: gate order unchanged; gate 1 calls the new predicate.
- **Hook `evaluate_plugin`**: unchanged (D2).

### Data Flow
1. PreToolUse Bash payload → hook → `load()` (unchanged; failure → session-wide deny, D2).
2. `verdict()` gate 1: `agent_type` absent, malformed, or not `cwf-*` → abstain.
3. `cwf-*` → gates 2–7 unchanged.

## Interface Design
- `CWF::ToolCheck::Plugin::AgentScope::is_cwf_subagent_call($payload) -> 0|1`. It replaces
  `is_subagent_call`, which is not exported and has no external caller (only gate 1 and
  test prose).
- No change to plugin constants, layer format, activation, or hook output.

## Constraints
- Core Perl only. Update the `AgentScope.pm` and doc entries in
  `.cwf/security/script-hashes.json` at their recorded ceilings.
- Gate order pinned (b- NFR3).
- **FR4(a–e) threat categories**, mapped so d-/f- reviewers can check coverage:
  - Untrusted input: `agent_type` stays gated by the anchored ASCII token regex, and nothing new
    is parsed.
  - File permissions: hash-manifest ceilings are kept for every touched recorded file.
  - Environment variables: none read.
  - Prompt injection: the exposure of non-CwF subagents is accepted and documented (D4).
  - Command composition: the gate 5 pre-filter is unchanged for in-scope calls.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

No signals triggered.

## Validation
- [ ] Design review completed
- [ ] Architecture approved by team
- [ ] Integration points verified

## Plan Review — design

Plan revision reviewed: `daeeb71db817791ca7564a072f0d3f2b82a22ba4`
Run key: `daeeb71db817-1791185979`

### Security Review

**State**: findings

Summary: the planned test that every CwF dispatch names a bounded cwf- agent type has no non-empty or coverage assertion, so a drifted extraction pattern passes vacuously and silently drops the dispatch invariant

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/plan-reviews/design/daeeb71db817-1791185979/security.md`

### Best-Practice Review

**State**: findings

Summary: narrowing the bound to cwf- agents depends on those agents never having the Agent tool (otherwise they can hand work to unbounded nested subagents); the design should document and test that

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/plan-reviews/design/daeeb71db817-1791185979/best-practice.md`

### Improvements Review

**State**: findings

Summary: the planned test asserting that extracted cwf- tokens begin with cwf- cannot fail, so drop it and keep the manifest-names check and the subagent_type scan; the BACKLOG entry is to be deleted and re-added on an unconfirmed claim that direct edits are refused, when the helper's own usage permits a manual edit in place

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/plan-reviews/design/daeeb71db817-1791185979/improvements.md`

### Robustness Review

**State**: findings

Summary: the dispatch-type drift test can pass without checking anything (cwf-only extraction, no non-empty floor, blind to an omitted subagent_type defaulting to general-purpose), and re-recording the slug-directory backlog entry can drop the successor analysis it carries

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/plan-reviews/design/daeeb71db817-1791185979/robustness.md`

### Misalignment Review

**State**: findings

Summary: one docs line (tool-check-rules lead sentence) still claims agent-scope bounds every subagent; BACKLOG delete+add rests on an unverified "direct edits refused" premise contradicted by backlog-manager's own help; rename misses two is_subagent_call references

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/plan-reviews/design/daeeb71db817-1791185979/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Prefix predicate as designed; the f- robustness review widened it to case-insensitive (`/aai`).

## Lessons Learned
Case-folding of an identity string was missed at design; ask "what spellings resolve to the same thing?" for any name-based gate.
