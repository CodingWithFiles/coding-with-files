<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 342
     Window start: 0510632af7815eb8c7d645c4625637f7fd3e9c83   Run key: 0510632af781-1798201135
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; the hook reads no layer for an always-on plugin, and AC8 tests a far-oversize one. Corner case: the reads themselves go away (Efficient)

## What I read

- **In full:** `b-requirements-plan.md`, `a-task-plan.md` (the only prior plan file), my lens's previous round, the changeset, `pretooluse-bash-tool-check`, `AgentScope.pm` and `tool-check-seed`.
- **In part:**
  - the read functions in `CWF::IO`
  - `owned_and_private` in `CWF::Common`
  - `_user_layer` in `Privacy.pm`
  - `install.bash` lines 425-544
  - by grep: `TrustFiles.pm`, `OwnerTap.pm`, `tool-check-rules.md` and the tests of the two always-on plugins
- **Not opened:** the supplied `phases.md` history, because the plan cites that file only for status values. The other cited source was not supplied (refused: path shape). I needed neither.

## Assessment

I found no requirement to strike. Last round's finding is resolved: FR6 now has a bullet on the install's closing line, and AC6 tests it.

FR8 is the main addition this round, and it is cheap. `read_json` already takes `max`, which refuses by the size of the open file before any content is read, and other CwF readers use it the same way. One argument in `read_layer_file` covers every hook layer, so no new mechanism is needed.

I weighed one alternative to FR8: moving the layer reads inside the per-plugin alarm. It loses. Activation is resolved outside the alarm on purpose, and the hook's own comments say the alarm is best effort. A size limit is smaller and more certain.

## Findings

1. **The hook also reads layer files for the always-on plugins and throws them away; AC8 does not count those reads**

   Where: FR8 ("every layer it reads") and AC8 ("all three layers of both plugins").

   `run_hook` calls `read_layers` for every applicable plugin (`pretooluse-bash-tool-check:450-451`), always-on ones included. On a Bash call that adds the three `trust-files` paths. The hook therefore reads and parses up to nine files, not six. Nothing uses the three extra results:
   - `TrustFiles::load` ignores its argument (`TrustFiles.pm:159`).
   - `activation_of` returns before it looks at the layers (`:207`).
   - `OwnerTap` is the same on `AskUserQuestion` calls (`OwnerTap.pm:112`).

   The hook's header (`:33`) already says these plugins "read no layer", and `--check` skips them before reading (`:584-588`).

   The effect on this plan is that AC8's timing case is not the worst case FR8 promises. A repository can ship `.cwf/tool-check/trust-files/settings.json`, and the hook will parse it. A limit in `read_layer_file` would bound that file too, so this is a gap in the test and wasted work, not an open hole.

   What to do: have the hook read no layers for an always-on plugin, which is one condition at the `read_layers` call. AC8's "both plugins" is then the full set and the header comment is true. Add to AC8 that a far-oversize `trust-files` layer does not change the hook's answer.

   Trade-off: this adds one condition to the hook and removes up to three opens and parses per Bash call. Nothing is lost, because no caller uses the result. The alternative is to leave the reads and widen AC8 to nine files. That needs no hook change, but it keeps work whose output nothing reads.

   Grade: Efficient, minor

```cwf-review
state: findings
findings: 1
summary: The hook also reads and parses three layer files for each always-on plugin and discards them, so the size-limit timing test covers six files where a Bash call can read nine; skipping those reads is one condition and makes the test complete.
```