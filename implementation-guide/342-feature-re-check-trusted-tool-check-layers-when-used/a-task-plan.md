# Re-check trusted tool-check layers when used - Plan
**Task**: 342 (feature)

## Task Reference
- **Tracker ID**: internal-342
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/342-re-check-trusted-tool-check-layers-when-used
- **Baseline Commit**: f0b8a9f24e144aa7d068455b81d951272882b421
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
A trusted tool-check layer file that someone else could have changed is not trusted when it
is used, and refusing it never switches off the protection it configured.

**Why (intent):** `perl` rules in a trusted layer are run as code on every Bash call a
plugin judges. Ownership and mode are checked once, when CwF seeds the file; nothing checks
when it is read. Since Task 256 every installed host has such a file at a known path. The
backlog entry is rated Medium for security, so it blocks a release until fixed or re-rated.

**Explicit request:**
- "Trusted tool-check layer is never re-checked at the point of use, and the obvious fix
  disarms the plugin" (the backlog entry, approved by the owner on 2026-12-25)

**Useful?** The alternative is to re-rate the entry and rely on the file keeping the owner and
mode CwF gave it. To plant a rule, an attacker needs write access to the file through another
account or a shared group, so the exposure is narrow; the result is code run as the user. The
cost is a check on every judged call, and a refusal the user must repair by hand.
- "never re-checked at the point of use": a check where the file is read, small in itself.
- "the obvious fix disarms the plugin": the larger part. It needs a refused layer to be told
  apart from a missing one, in the hook and in `agent-scope`.

**Existing code touched:** expected `.cwf/scripts/hooks/pretooluse-bash-tool-check`,
`CWF::ToolCheck::Plugin::AgentScope`, perhaps `CWF::ToolCheck::Plugin::BashRules`,
`CWF::Common`, `.cwf/docs/tool-check-rules.md`, and the tool-check tests.

### Current state (read from the code, 2026-12-25)
- `read_layer_file` refuses a symlink or a non-regular file, and checks no owner or mode.
- `agent-scope` (fail-closed) drops a trusted layer that did not load. If that leaves no rules
  it abstains, so every call it should bound goes through unjudged. This already holds for an
  **unreadable or unparseable** user-global layer, not only for the refusal this task adds.
- `bash-rules` (fail-open) also runs `perl` rules from trusted layers, so it has the same
  exposure. Losing its layer loses its denies.
- Activation is read from the decoded layers. Both plugins default to `enforce`, so dropping a
  layer does not switch them off, but it does lose an owner's `off`.
- `t/pretooluse-bash-tool-check.t` TC-U10 asserts that a `0644` layer is still read. `0644`
  lets others read the file, not change it.

## Success Criteria
- [x] A trusted layer file that another account could have changed has no effect on what is
      allowed, and none of its code runs, in every plugin that reads layers
- [x] When that happens to the only `agent-scope` layer, the calls it bounds are denied, not
      let through
- [x] The main agent's Bash is never denied by this, so the repair can always be made
- [x] The user is told which file was refused and how to repair it
- [x] A hand-made layer file with default permissions (`0644`) works as it does today, and a
      host with no layer files sees no change

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.1 h · b Requirements: 0.15 h · c Design: 0.25 h · d Implementation plan: 0.15 h
- e Testing plan: 0.05 h · f Implementation: 0.4 h · g Testing: 0.15 h · h Rollout: 0.05 h
- i Maintenance: 0.05 h · j Retrospective: 0.15 h · **Total**: 1.5 h
**Complexity**: Medium
**Dependencies**: the plugin contract (Tasks 241, 253, 256)

Task 341 was estimated at 4 h and took 0.9 h; these figures are scaled from its actuals.

## Major Milestones
1. **Rule agreed**: what makes a layer file untrustworthy, and what each plugin then does
2. **Refusal works**: a refused layer is told apart from a missing one, end to end
3. **Shown to hold**: tests cover each plugin, each unsafe state, and the untouched cases

## Risk Assessment
### High Priority Risks
- **The refusal switches off the protection** (what stopped Task 256): a refused layer is
  treated as no layer.
  - **Mitigation**: test the only-layer case first, through the real hook
- **The refusal locks the user out**: normal hosts have files or folders the check rejects.
  - **Mitigation**: refuse only what lets others change the file; test `0644` files; keep the
    main agent outside the deny

### Medium Priority Risks
- **The check looks at the file but not at what holds it**: a folder others can write to lets
  them replace a file whose own mode is clean.
  - **Mitigation**: decide the folder question in requirements
- **The file changes between the check and the read**.
  - **Mitigation**: settle in design whether both can use the same open file

## Dependencies
- None outside this repository

## Constraints
- Core Perl only, on Linux and macOS
- The hook has a two-second budget shared by its plugins and must never block Bash by failing
- A deny reason reaches the model's context, so it carries fixed text, never file content
- Changed files listed in `script-hashes.json` get their hash refreshed in the same commit

## Open Decisions
- Which states make a trusted layer file untrustworthy: writable by others, foreign-owned, or
  also merely readable by others?
- Do the folders above the file count, and up to where?
- What does `bash-rules`, which is fail-open, do with a refused layer?
- Does an unreadable or unparseable only layer deny as well, or is that left as it is?
- When one trusted layer is refused and another is sound, does `agent-scope` use the sound one
  or deny?
- Does a refused layer's `activation: off` still count?
- How is the user told, given that a deny in a subagent reaches the subagent first?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one check and its consequence
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No: the check alone is the disarm

No signal is met, so no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All five criteria are met. The slow layer and the damaged layer were added to the scope.

## Lessons Learned
The entry named how the obvious fix fails, and that made the first test to write plain.
