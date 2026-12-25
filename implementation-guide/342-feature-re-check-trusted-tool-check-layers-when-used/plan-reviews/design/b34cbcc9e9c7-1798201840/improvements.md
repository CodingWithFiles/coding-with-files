<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 342
     Window start: b34cbcc9e9c793bcb9aea0626afa972ad79384eb   Run key: b34cbcc9e9c7-1798201840
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; both functions go in the policy module, and the new module only reads. Corner case: none, dependencies run one way (Simple)
- improvements-2: applied — minor; "Existing code" names what goes, the two always-on plugins and the tests (Simple)
- improvements-3: applied — minor; the flag is corrected where it is set, and the hook's early return stays as it is. Corner case: the main agent's calls no longer reach this plugin at all, see robustness-1 (Correct)

## What I read

- **In full:** `c-design-plan.md`, `b-requirements-plan.md`, `a-task-plan.md`, my lens's requirements report (its marker names improvements), the changeset, `pretooluse-bash-tool-check`, `CWF::ToolCheck`, `BashRules.pm` and `tool-check-seed`.
- **In part:** `AgentScope.pm` (`is_cwf_subagent_call`, `load`, `verdict`), the reads in `CWF::IO`, `_user_layer` in `Privacy.pm`, and the arming and closing sections of `install.bash`. I used grep on `TrustFiles.pm`, `OwnerTap.pm`, `tool-check-rules.md` and the tests.
- **Not opened:** the three source histories. My findings rest on the current files. No prior round exists for this plan.

## Assessment

The design suits the problem, and nothing in it should be dropped outright. My requirements finding (no layer reads for an always-on plugin) is applied in D4. The last fixes to `b-requirements-plan.md` are sound for this lens: the slow-pattern half of FR8 removes a real way to switch every check off, and its cost is small.

I weighed these alternatives, and the plan's choice wins:

- **Fold the reader into `CWF::ToolCheck`, with no new module.** This saves one registered file. It also breaks that module's stated "no I/O" contract, and the hook and the seeder still need a shared home. The new module is worth it, though not with everything the plan puts in it (finding 1).
- **Judge exposure by `lstat` in each caller, as `Privacy.pm` does.** This is smaller, but the file can be swapped between the test and the read. FR1 rules it out.
- **Leave out the limit check when the seeder writes.** It would save one condition. Without it, `seed` could write a layer that the hook then refuses and `seed` cannot repair. Keep it.
- **Leave `_user_layer` alone.** I agree with the plan: it is outside this task.

## Findings

1. **Two pure functions are placed in the module that does I/O, and the pure policy module needs one of them**

   Where: D1, D5 and Interface Design (`is_unusable` and `unusable_text` in `CWF::ToolCheck::Layer`).

   `resolve_activation` stays in `CWF::ToolCheck` and must now know whether a state is unusable. `AgentScope` needs both functions. As designed, `CWF::ToolCheck` either loads the I/O module, which undoes D1's reason for having a separate one, or keeps its own list of the four states.

   What to do: put `is_unusable` and `unusable_text` in `CWF::ToolCheck`, beside `resolve_activation`. `AgentScope`, the hook and the seeder already import that module. `Layer` then holds only `LAYER_MAX` and `read_layer`. The file count is the same, dependencies run one way, and the states have one list.

   Trade-off: the states are produced in one file and classified in another.

   Grade: Simple, minor

2. **Returning the state alone from `load` leaves dead code and two more files the plan does not mention**

   Where: Interface Design ("`load(\@layers)` returns the state alone") and "Existing code".

   Once `BashRules` and `AgentScope` stop reporting layer errors, these have no live producer or caller:
   - `KIND_CONFIG_UNREADABLE` and `KIND_CONFIG_UNPARSEABLE` (`ToolCheck.pm:262-263`). Their only production users are the two `load` functions being changed.
   - The `$lerr` branch in `evaluate_plugin` (hook `:398-400`).
   - The structured-error handling there (`ref $err eq 'HASH'`, hook `:386-390`). No plugin dies with a hash today.
   - `failure_reason` in `normalise_verdict` (`ToolCheck.pm:406`, `:432-433`). The hook never passes it, and no test does either.

   `TrustFiles.pm:159` and `OwnerTap.pm:112` also return the old pair. The plan does not name either file. `tool-check-rules.md:327-334` documents the two kinds and the `LOAD ERROR` lines.

   What to do: say in "Existing code" that these go, with the tests that hold them (`t/tool-check-compose.t:162`, `:445-456`). For the two always-on plugins, either name them as changed or state that their extra `undef` is left. `failure_reason` is older and separate, so removing it is optional.

   Trade-off: a few more lines touched now. In return, no reader has to work out how a `config-unreadable` verdict can arise when it cannot. Removal loses nothing that runs.

   Grade: Simple, minor

3. **D3 works round a wrong `inert` flag instead of correcting it, so `--check` still reports a denying plugin as inert**

   Where: D3, and D5's special case for the `EMPTY allowlist` warning.

   `inert` means "this plugin has nothing to judge". `AgentScope.pm:668` sets it from the kept rules alone, so it is true when the pattern check emptied the set and the plugin denies. It would also be true for a single unusable layer. D3 makes the hook look past the flag, but two `--check` lines still mislead:
   - `inert: yes (no effective rules)` (hook `:607`) would print for a plugin that denies every bounded call.
   - The `EMPTY allowlist — abstaining` warning (hook `:777`) already prints falsely when the pattern check empties the set. D5 suppresses it only for an unusable layer.

   What to do: in `AgentScope::load`, set `inert` only when there are no kept rules, no rules were dropped by the pattern check, and no trusted layer is unusable. Then key the `EMPTY allowlist` warning on `inert`. Both report lines become true, D5's special case goes, and the existing early return already lets the denial out.

   Trade-off: with the flag corrected, D3's hook change is no longer needed for either known case. It still protects against a future plugin that sets the flag wrongly, so keeping it as a one-condition guard is defensible (Correct over Simple). If only one of the two is done, the flag is the better one, because it fixes both the lost denial and the report. The cost is that, while a layer is broken, the main agent's calls also reach the repeat-state files, as they do now whenever any rule exists.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: The design is sound and its new reader module is justified; three small simplifications remain: keep the pure layer-state functions in the policy module, remove the layer-error kinds and branches left without a producer, and correct the agent-scope "inert" flag so the diagnostic stops calling a denying plugin inert.
```