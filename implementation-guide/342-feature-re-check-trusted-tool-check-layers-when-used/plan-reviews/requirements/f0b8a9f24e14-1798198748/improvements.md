<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 342
     Window start: f0b8a9f24e144aa7d068455b81d951272882b421   Run key: f0b8a9f24e14-1798198748
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — important; FR6 and AC6 name `seed`, which refuses before it writes either layer (Correct)
- improvements-2: applied — minor; one rule replaces two. The owner chose on 2026-12-25 to deny for a damaged layer even when the other is sound. Corner case: the mixed case no longer exists (Simple)

## What I read

- **In full:** `b-requirements-plan.md`, `a-task-plan.md`, the tool-check hook, `AgentScope.pm`, `tool-check-seed`, `tool-check-rules.md` and the backlog entry.
- **In part:** `ToolCheck.pm` (`resolve_activation`, `merge_rules`, `compile_perl`), and the changeset only as far as its header and the start of `a-task-plan.md`. I grepped the tool-check tests rather than reading them.
- **Not opened:** the supplied history of `phases.md`. The plan cites that file only for status values, so nothing here depends on it.
- **Prior rounds:** none; this is the first round.

## Assessment

The task should be built. I weighed three smaller options, and each loses:

- **Re-rate the entry and rely on the seeded mode.** The code still runs from a file that nobody re-checks.
- **Remove `perl` rules.** This closes the code-execution half with less code. An exposed layer could still widen the `agent-scope` allowlist or switch it off, so FR1 and FR2 would still be needed.
- **Ignore an exposed layer and do nothing else.** This is the Task 256 change that disarmed the plugin.

Much of what the plan asks for already has a place to go, so its small cost estimates look right:

- Every layer is read through one function, `read_layer_file`.
- `AgentScope.pm` already records `load_failures`.
- `--check` already exits non-zero for any layer state other than `ok` or `absent`.
- `is_cwf_subagent_call` already runs first, which supports FR3's claim of no new code.
- The owner-and-write-bits test already exists in `resolve_home` (`tool-check-seed`) and in `Privacy.pm:156-157`. The design should reuse one of these forms, not `owned_and_private`, which would refuse `0644`.

I checked one possible gap and it is closed. Dropping an exposed layer's `enforce` does not let a checked-in `observe` lower the plugin, because `resolve_activation` never goes below the default.

## Findings

1. **FR6 names only two of the three subcommands that make an exposed layer private**

   Where: FR6 and AC6.

   FR6 says no CwF command may do this, then names only `on` and `off`, and AC6 tests only those. `tool-check-seed seed` does it too. When the project-local layer holds `active: false`, `cmd_seed` (`tool-check-seed`, lines 338-343) reads the file, deletes the key and rewrites it through `atomic_write` at `0600`, keeping every rule. A planted rule beside `"active": false` therefore becomes trusted, and is switched on, at the next `seed`. Work done to AC6 as written would pass and leave this open.

   What to do: name `seed` in FR6 and add it to AC6. This need not cost a second refusal. All three paths read the project-local file through `read_settings`, so one check on that read covers them. The check must apply to the project-local path only, because `seed` also reads the checked-in layer, which the constraints leave alone. AC6 should also say whether `seed` may already have written the checked-in rules when it refuses. Checking before the first write is simpler to explain.

   Grade: Correct, important

2. **FR2 and FR5 give the same denial two different conditions, and FR2's reason applies to both**

   Where: FR2 and FR5.

   FR2 denies whenever any trusted layer is exposed, because the lost file may have switched a permit off. FR5 denies for an unreadable or unparseable layer only when no other trusted layer supplies rules, and otherwise keeps today's behaviour. A damaged project-local file can hold `"enabled": false` entries just as an exposed one can. `merge_rules` applies those as deletions, so losing the file brings the permits back. The `AgentScope.pm` comment that every consequence of a dropped layer "falls toward the bound" is wrong for this case.

   Simpler alternative: one rule. While `agent-scope` is on, a trusted layer that exists but is exposed, unreadable or unparseable denies every bounded call and is named. That is one condition over the existing `load_failures` list, one message and one line in the document. It also removes the need to work out whether another layer still supplies rules.

   Trade-off: a typo in one repository's project-local file would stop all reviewer Bash there until it is fixed. Today the user-global permits carry on. Task 253 chose today's behaviour deliberately, and tests pin it (`t/pretooluse-bash-tool-check-compose.t`, from line 475, and `t/agent-scope-lint.t`, line 474). The main agent stays free to repair the file either way.

   What to do: the owner approved FR5 in its "only layer" wording, so put the merge to the owner as a choice and do not widen it silently. If the two conditions stay separate, add a line to FR5 saying why a lost "switched off" entry matters for an exposed file but is accepted for a damaged one.

   Grade: Simple, minor

I found no requirement to strike. FR3, FR4 and FR7 each cost a test, a message or a few lines, and each covers a failure the task plan states.

```cwf-review
state: findings
findings: 2
security: 1
summary: The seed subcommand of tool-check-seed also rewrites an exposed project-local layer as private and keeps its rules, but only on/off are required to refuse; separately, exposed and damaged layers get two different deny conditions where one rule would do, which is an owner choice.
```