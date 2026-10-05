# agent-scope bounds only cwf subagents - Implementation Plan
**Task**: 297 (bugfix)

## Task Reference
- **Tracker ID**: internal-297
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/297-agent-scope-bounds-only-cwf-subagents
- **Template Version**: 2.1
- **Review Anchor**: 95cd20fa0feeaaf06f169d4c4d95a3a44c2e3419
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Implement agent-scope bounds only cwf subagents following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Carried Forward (restated from `c-design-plan.md`)
- Scope is `agent_type` matching `\Acwf-` (case-sensitive) on top of the existing plain-token
  shape (c- D1).
- **Do not** move the scope check ahead of `load()` in the hook; the pre-verdict `incomplete`
  deny is owner-accepted and stays (c- D2).
- **Do not** delete the AC8 subtest; invert it (c- D3).
- **Do not** recompute hashes wholesale; refresh only the entries for files this task edits,
  per `.cwf/docs/conventions/hash-updates.md`.
- No `--check` change, no new configuration (b- § Decisions Taken Here).

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm`: rename and narrow the predicate; update the
  comments at :512–519, :550, :681–700 (DD7 block and gate-order list).
- `t/agent-scope-lint.t`: invert AC8 (:634), update the :333 message, and add the FR3
  subtests.

### Supporting Changes
- `t/tool-check-compose.t`: fixtures at :216, :233, :268 become `cwf-plan-reviewer-security`.
- `t/pretooluse-bash-tool-check-compose.t`: :82 fixture becomes `cwf-plan-reviewer-security`;
  :484 comment rename.
- `.cwf/docs/tool-check-rules.md`: :22, :26, :66–69, § "Safety posture" (:434–453), :455–461.
- `.cwf/docs/glossary.md` § "bounded agent" (:1009–1021).
- `.cwf/scripts/command-helpers/tool-check-seed:595`: wording.
- `.cwf/security/script-hashes.json`: sha256 for the four recorded files above
  (`AgentScope.pm` :301, `tool-check-rules.md` :192, `glossary.md` :182, `tool-check-seed`
  :635). The recorded permissions are unchanged.
- `BACKLOG.md`: in-place body edit of "Per-agent scoping for agent-scope via a slug directory
  (~/.cwf/tool-check/{slug}/)", then `backlog-manager validate`.
- `CHANGELOG.md`: at j-, not f- (c- D5).

- **Deletes**: is_subagent_call

## Implementation Steps
### Step 1: Tests first (red)
- [ ] Invert AC8: retitle "AC8: only CwF subagents are bounded, and the main agent never is".
      Keep the shared non-empty `DEFAULT_RULES` state and the same `rm -rf /` command for
      every type, so a `deny` for the CwF type proves each `abstain` comes from gate 1.
  - `abstain` for: `general-purpose`, `Explore`, `Plan`, `my-agent`;
    `CWF-plan-reviewer-security` (case); `plugin:cwf-x` (decorated); `cwf-` (empty
    suffix); `"cwf-x\n"` (trailing newline, rejected by `\z`); `cwf-has space`.
  - `deny` for: `cwf-plan-reviewer-security`.
  - Keep the main-agent `abstain` assertion. Replace the owner-ruling comment with the
    stopgap rationale.
- [ ] Add one file-scope list of shipped agents, built once before both FR3 subtests:
  - decode `script-hashes.json` with `JSON::PP`;
  - take `keys %{ CWF::Validate::Security::verified_paths($decoded) }` filtered by
    `\A\.claude/agents/[^/]+\.md\z`. This is the same walk `validate()` uses, so "shipped"
    means "verified";
  - for each, read the frontmatter with the `frontmatter()` regex copied from
    `t/exec-changeset-reviewers.t:29-32`;
  - yield records `{ path, name, tools => [comma-split, trimmed] }`. `name` or `tools`
    missing is recorded as `undef`, and the subtest fails on it.
- [ ] Subtest "FR3: every shipped agent definition is in scope, and none can dispatch":
  - assert the list has ≥ 1 entry, and record the count (10 today) in the test name;
  - for each record: `name` and `tools` defined (a missing `tools:` inherits every tool,
    `Agent` included); `is_cwf_subagent_call({agent_type => $name})`;
  - **nested-dispatch invariant as an allowlist**: every `tools` entry is in
    `{Read, Grep, Glob, LSP, Bash}`. This rejects `Agent`, `Task`, `Agent(<type>)`, and any
    unknown tool by default. Comment: widening the set needs a reason, because a
    dispatch-capable tool reopens the escape to unbounded subagents.
- [ ] Subtest "FR3: dispatched types equal shipped names, both ways":
  - corpus: `.claude/skills/*/SKILL.md` and `.cwf/docs/skills/*.md` (via `glob`; assert each
    glob is non-empty);
  - form Q: `/subagent_type="([^"]+)"/g`;
  - form U: `/subagent_type=([^\s"`,)]+)/g` (unquoted; whole token, any prefix);
  - form T: in `plan-review.md` only. Find the header row whose second cell is
    `` `subagent_type` ``, skip the next line (the `|---` separator), then take
    `/^\|[^|]*\|\s*`([^`]+)`/` from each following line. Stop at the first line not
    beginning with `|`. This captures the whole cell value whatever its prefix;
  - assert each form yields ≥ 1 value;
  - assert `sort(uniq(Q∪U∪T)) eq sort(shipped names)`. On failure, report both differences
    (dispatched-not-shipped, shipped-not-dispatched);
  - the comment states two limits: a prose fallback naming no `subagent_type` is not seen,
    and dispatches outside the two globs are not seen. The loss direction is still caught,
    because a shipped name with no dispatch fails.
- [ ] Swap the compose fixtures (:82, :216, :233, :268) to `cwf-plan-reviewer-security`.
- [ ] Run `prove t/agent-scope-lint.t t/tool-check-compose.t t/pretooluse-bash-tool-check-compose.t`.
      Expected red: the inverted AC8 (non-CwF types still denied) and the `is_cwf_subagent_call`
      calls (undefined sub).

### Step 2: Implementation (green)
- [ ] In `AgentScope.pm`, replace `is_subagent_call` with:
  ```perl
  sub is_cwf_subagent_call {
      my ($payload) = @_;
      return 0 unless ref $payload eq 'HASH';
      my $t = $payload->{agent_type};
      return (defined $t && !ref $t && $t =~ /\Acwf-[A-Za-z0-9_-]+\z/a) ? 1 : 0;
  }
  ```
  A literal regex, not c- D1's named constant. A one-use constant needs the `${\ }`
  interpolation idiom and buys nothing a literal does not. The precedent is
  `CWF::GitHooks::is_cwf_part_name` (`.cwf/lib/CWF/GitHooks.pm:99`). This is recorded as a
  deviation from c- D1. Gate 1 (:710) calls it. Rewrite the doc comment to say it is the
  scope decision:
  identity *and* the `cwf-` namespace, why a prefix rather than the `CWF::Common` lookup (no
  capture, no path, a forged name only moves into the bound), and that it is a stopgap until
  per-agent scoping.
- [ ] Update the :550 comment and the DD7/gate-order block (:681–700): "subagent calls" →
  "CwF subagent calls", and gate 1 named `is_cwf_subagent_call`.
- [ ] Update the :333 test message and the :484 compose comment.
- [ ] Re-run the three test files: green.

### Step 3: Documentation
- [ ] `tool-check-rules.md`, per c- D4: table row :22, lead sentence :26, paragraph :66–69
      (narrowed scope, stopgap, slug-directory follow-up), § "Safety posture" (CwF subagent
      calls only; accepted prompt-injection exposure; residual controls; the invariant that
      CwF agents hold no dispatch-capable tool, pinned by the FR3 allowlist), forgery paragraph (forged `cwf-` only moves into the bound).
- [ ] `glossary.md` § "bounded agent": population = subagents whose `agent_type` begins
      `cwf-` (CwF's ten reviewers today).
- [ ] `tool-check-seed:595`: "(CWF reviewers and the like)" → "(CwF's own `cwf-*` agents)".
- [ ] BACKLOG entry: in-place body edit per c- D5 (rewrite the premise, keep the inheritance
      notes, add the stopgap and the restore requirement); `backlog-manager validate`.

### Step 4: Integrity and suite
- [ ] Before refreshing, run `git log --oneline <last-hash-set-commit>..HEAD -- <path>` for
      each of the four recorded files, and confirm only this task's edits intervene.
- [ ] Refresh the four sha256 entries (`sha256sum`). Restore working permissions to recorded
      ceilings (`tool-check-seed` 0500; docs 0400). The lib `.pm` has no permissions key.
- [ ] `prove -r t/` green; `.cwf/scripts/cwf-manage validate` OK.

## Code Changes
### Before
```perl
sub is_subagent_call {
    my ($payload) = @_;
    return 0 unless ref $payload eq 'HASH';
    my $t = $payload->{agent_type};
    return (defined $t && !ref $t && $t =~ /\A[A-Za-z0-9_-]+\z/a) ? 1 : 0;
}
...
    return verdict_abstain(PLUGIN_ID) unless is_subagent_call($payload);
```

### After
```perl
sub is_cwf_subagent_call { ... /\Acwf-[A-Za-z0-9_-]+\z/a ... }
...
    return verdict_abstain(PLUGIN_ID) unless is_cwf_subagent_call($payload);
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Decomposition Check
No signals triggered: one predicate, its tests, docs and records.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Plan Review — implementation

Plan revision reviewed: `3579e2a68892cf6dbe52d1e2711c1ff73eb53f4b`
Run key: `3579e2a68892-1791186354`

### Security Review

**State**: findings

Summary: the planned test that no bounded reviewer can spawn subagents matches only the exact tool name Agent, so a Task or Agent(type) grant would pass and reopen an escape to the now-unbounded general-purpose subagents

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/plan-reviews/implementation/3579e2a68892-1791186354/security.md`

### Best-Practice Review

**State**: findings

Summary: prefix regex is specified two different ways (an interpolated-constant trick vs a literal) and should use one named qr// pattern; the inverted scope test omits edge cases for the new prefix (bare cwf-, trailing newline, embedded space)

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/plan-reviews/implementation/3579e2a68892-1791186354/best-practice.md`

### Improvements Review

**State**: findings

Summary: the cwf- prefix check is wrapped in a one-use constant needing an awkward interpolation idiom, though the plan's own after-snippet and the repo's existing is_cwf_part_name use a plain literal regex; the two new shipped-agent tests should share one read of the hash manifest instead of parsing it twice; an "only if malformed" compose-test step can be dropped

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/plan-reviews/implementation/3579e2a68892-1791186354/improvements.md`

### Robustness Review

**State**: findings

Summary: the no-nested-dispatch invariant test checks only the bare token "Agent" and so misses the legacy "Task" name and "Agent(type)" restricted form, either of which lets a bounded agent dispatch an unbounded one; the plan-review table extraction's start/end rule is ambiguous (loud failure, not silent)

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/plan-reviews/implementation/3579e2a68892-1791186354/robustness.md`

### Misalignment Review

**State**: findings

Summary: new agent-roster test walks script-hashes.json by hand instead of reusing CWF::Validate::Security::verified_paths, the shared walk that keeps callers at the same depth as validate()

Report: `implementation-guide/297-bugfix-agent-scope-bounds-only-cwf-subagents/plan-reviews/implementation/3579e2a68892-1791186354/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Steps followed; only deviation is the case-insensitive regex.

## Lessons Learned
Listing every comment and doc site naming the old scope up front kept the sweep short.
