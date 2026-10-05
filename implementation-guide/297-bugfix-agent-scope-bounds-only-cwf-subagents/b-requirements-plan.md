# agent-scope bounds only cwf subagents - Requirements
**Task**: 297 (bugfix)

## Task Reference
- **Tracker ID**: internal-297
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/297-agent-scope-bounds-only-cwf-subagents
- **Template Version**: 2.1
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Define functional and non-functional specifications for agent-scope bounds only cwf subagents.

Carried from `a-task-plan.md` § Goal (restated, owner-owned): the `agent-scope` plugin
bounds only CwF's own subagents until per-agent scoping (the slug directory) lands. It narrows
what the control covers rather than turning it off.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
### Definition
**CwF subagent**: a subagent call whose `agent_type` begins with `cwf-` (case-sensitive), as
the owner specified ("only bound `cwf-*` agent types … one match condition"). That namespace is
already the CwF agent set: `CWF::Validate::Agents` treats `.claude/agents/cwf-*.md` as CwF's,
and every shipped agent definition uses it. Every other subagent is a **non-CwF subagent**.

The prefix is a deliberate exception to `CWF::Common`'s "a HASH LOOKUP against it, never a
pattern" rule for reviewer names (`.cwf/lib/CWF/Common.pm:543-546`). That rule exists
because the captured name builds a filesystem path. Here nothing is captured and no path is
formed. A forged `cwf-` name only puts an agent *into* the bound, the safe direction. Narrowing
to the reviewer list instead would drop any future non-reviewer CwF agent *out* of the bound.

### Core Features
- **FR1 — Non-CwF subagents and the main agent abstain.** A Bash call from a non-CwF
  subagent (`general-purpose`, `Explore`, `Plan`, a repo-, user- or plugin-defined agent) is
  never denied by `agent-scope`, at any activation and for any command. A call with no
  subagent identity (the main agent) still abstains, as now.
  *AC*: under `enforce`, an off-allowlist command from each of those types, and from the main
  agent, yields no `agent-scope` deny. The existing test asserting the opposite
  (`t/agent-scope-lint.t:634`, "AC8: every subagent is bounded") is **inverted and kept** as
  this AC's test. It is not deleted.
- **FR2 — CwF subagents are judged as before.** A Bash call from a CwF subagent goes through
  the existing gate sequence unchanged. Off-allowlist commands are denied, allowlisted ones
  pass. Composition, over-cap and lint-emptied still deny, and the matcher-raised and
  budget-exhausted session deny is unchanged.
  *AC*: existing agent-scope verdict and compose tests pass with only their supplied agent
  type changed to a CwF type where they rely on reaching the plugin. Named fixtures:
  `t/pretooluse-bash-tool-check-compose.t:82`, `t/tool-check-compose.t:216`, `:233`,
  `:268`. A fixture that keeps `general-purpose` would silently start testing abstain.
- **FR3 — Everything CwF ships or dispatches is in scope.** Every agent definition CwF
  installs, and every `subagent_type` CwF's shipped skills and docs dispatch for review work,
  is a CwF subagent. No shipped instruction falls back to a non-CwF type for review work.
  *AC*: a test lists the shipped agent definitions from a source independent of the scope
  check: the `.claude/agents/` entries in `.cwf/security/script-hashes.json`. It reads each
  file's frontmatter `name:`, the value the harness supplies as `agent_type`, and asserts that
  exact string is in scope. The same test asserts every review-dispatch `subagent_type` value
  in `.claude/skills/` and `.cwf/docs/skills/` is in scope.
- **FR4 — Shipped docs state the narrowed scope and its trade-off.** The record is
  `.cwf/docs/tool-check-rules.md`: the scope paragraph (around :66) and § "Safety posture"
  (around :439). It states which subagents are bounded and that others are not. It names the
  threat accepted: non-CwF subagents read untrusted repository content, so their prompt-
  injection exposure is no longer bounded by this plugin. It names what still applies: the
  harness permission system and the other tool-check plugins. It says the change is a stopgap
  and that per-agent scoping is the recorded follow-up.
  *AC*: a named grep pattern set, run at g-, finds no shipped claim (`.cwf/`, `.claude/`,
  `scripts/`, top-level install docs) that every subagent, or `general-purpose`/`Explore`/
  `Plan`, is bounded by agent-scope. This includes code comments: the `verdict()` DD7 block and
  the `is_subagent_call` doc comment in `AgentScope.pm`, and the test prose at
  `t/agent-scope-lint.t:636-638`.
- **FR5 — Records updated.** The slug-directory BACKLOG entry says the stopgap exists and
  that its successor must restore the ability to bound non-CwF subagents. The CHANGELOG entry
  is marked as a **security-posture narrowing**. It tells an upgrader who armed agent-scope
  that non-CwF subagents are no longer bounded, and that this release has no way to restore
  that.

### User Stories
- **As an** adopter **I want** my `Explore`/`Plan`/`general-purpose` subagents to run Bash
  commands after installing CwF **so that** installing CwF does not break my existing workflow.
- **As a** CwF maintainer **I want** CwF's reviewers to stay bounded **so that** the reviewer
  least-privilege posture from Task 253 survives the stopgap.

## Non-Functional Requirements
### Performance (NFR1)
- No measurable change. The scope decision is a constant-time check on a field already read.

### Usability (NFR2)
- No new configuration. An adopter needs to do nothing to get the narrowed behaviour on
  install or upgrade.

### Maintainability (NFR3)
- One definition of CwF subagent (the Definition above), stated once in code.
- The plugin's pinned gate order is kept: the scope decision stays at position 1.

### Security (NFR4)
- **The narrowing is explicit and recorded** in the FR4 record, as an owner-accepted
  trade-off. A non-CwF subagent has the same Bash reach as the main agent, which is unbounded
  by design.
- **Fail direction on forgery.** A repo-authored agent that takes a `cwf-` name may only move
  *into* the bound, never out of it. FR3 pins that no CwF agent falls *out*.
- **Malformed identity unchanged.** A malformed or non-token `agent_type` still reads as
  main-agent (abstain), as now. No new parse of untrusted input beyond the existing field.
- **Harness rendering of `agent_type`.** The scope check relies on the harness supplying a
  CwF subagent's `agent_type` as its bare frontmatter `name:`. This is already measured
  evidence, not an assumption: the review-capture hooks resolve reviewer reports by exact
  lookup on that value (`reviewer_and_family_from_agent_type`), and capture works in
  production. A decorated or namespaced rendering would break capture first and visibly.

### Reliability (NFR5)
- Covered by FR2: in-scope fail-closed behaviour is unchanged.

## Constraints
- Narrow only. No widening of what CwF reviewers may run, and no change to main-agent handling.
- No new configuration surface. The configurable successor is the slug directory, which this
  task does not build.
- Core Perl only. Every hash-recorded file touched gets its manifest entry updated, at its
  recorded ceiling permissions.

## Decisions Taken Here
- **Discriminator: the `cwf-` prefix.** This is the owner's explicit request. See Definition.
- **No `--check` change.** `pretooluse-bash-tool-check --check` makes no scope claim today,
  so nothing there goes stale. The upgrade signal is the CHANGELOG security-posture entry (FR5)
  plus the docs (FR4). The owner reviews this at plan review and can widen it.

## Open Questions for Design
- Placement: widen `is_subagent_call`, or add a separate scope predicate at gate position 1?
  `is_subagent_call` is named for identity, not scope.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition

No signals triggered.

## Acceptance Criteria
- [ ] AC1 (FR1): Non-CwF subagent types and the main agent get no `agent-scope` deny
      under `enforce` for an off-allowlist command. The old AC8 test is inverted, not deleted.
- [ ] AC2 (FR2): CwF subagent types are denied off-allowlist commands and pass allowlisted
      ones. The existing fail-closed tests still pass.
- [ ] AC3 (FR3): A test fails if a shipped agent definition's `name:` or a shipped review
      dispatch type falls outside the scope.
- [ ] AC4 (FR4, FR5): No shipped claim survives the named grep. The trade-off is recorded in
      `tool-check-rules.md`. The BACKLOG entry and the security-posture CHANGELOG entry are
      updated.
- [ ] AC5: `prove -r t/` green, and `cwf-manage validate` OK.

## Plan Review — requirements

Plan revision reviewed: `33d0c680bc48323f27648a10e6c7ae155381ceb1`
Run key: `33d0c680bc48-1791185636`

### Security Review

**State**: findings

Summary: narrowing agent-scope leaves no requirement that CwF dispatches its own reviewers only under bounded agent types, so a fallback to general-purpose or fork would run injection-exposed review unbounded; the trade-off statement also omits the prompt-injection exposure and the upgrade-time silent loss

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/plan-reviews/requirements/33d0c680bc48-1791185636/security.md`

### Best-Practice Review

**State**: no findings

Summary: narrowing agent-scope to CwF-shipped subagents with a recorded trade-off and a drift test is consistent with the curated Claude Code security, hook and configuration guidance

### Improvements Review

**State**: findings

Summary: the drift-test requirement only exists to protect the roster option; the owner's cwf- prefix choice avoids that by construction and the existing cwf- naming rule already backs it, so that requirement can shrink or go; the main-agent and fail-closed items repeat other requirements

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/plan-reviews/requirements/33d0c680bc48-1791185636/improvements.md`

### Robustness Review

**State**: findings

Summary: one existing test asserts the opposite of the fix; the shipped-agent check has no named source or identifier; upgraders silently lose the bound

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/plan-reviews/requirements/33d0c680bc48-1791185636/robustness.md`

### Misalignment Review

**State**: findings

Summary: shipped-agent test needs a source independent of the scope check (hash manifest) or it cannot fail; a cwf- prefix would break CWF::Common's lookup-not-pattern rule; "reviewer roster" clashes with the glossary

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/plan-reviews/requirements/33d0c680bc48-1791185636/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All FRs met. FR3 (no shipped CwF agent can dispatch another) is now pinned by two tests.

## Lessons Learned
Naming the residual exposure as a requirement made the trade-off reviewable instead of implicit.
