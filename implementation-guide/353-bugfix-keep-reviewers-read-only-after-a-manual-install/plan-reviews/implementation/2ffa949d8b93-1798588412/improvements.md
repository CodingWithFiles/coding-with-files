<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation   Task: 353
     Window start: 2ffa949d8b93eef12cc838dd11222611cbc9587f   Run key: 2ffa949d8b93-1798588412
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; four subcommands are granted. Making the file now replaces a list that follows each release with a fixed copy, so a prompt there is right (Correct)
- improvements-2: applied — minor; the test file joins the list, and its two assertions look only at the `bash-rules` part (Correct)

## What was read

- **In full:** the implementation plan, a-, b- and c-, the changeset, the mechanical-check output, my lens's design-round report, `AgentScope.pm`, `tool-check-seed`, the tool-check hook and `TrustFiles.pm`.
- **In part:** `scripts/install.bash` (400-552), `cwf-claude-settings-merge` (95-134, 255-314), `ToolCheck.pm` (50-149), `Upstream.pm` (50-109), `PerlConventions.pm` (225-314), the `/cwf-init` skill (90-188) and `t/pretooluse-bash-tool-check.t` (425-489). The remaining tests and documents were searched only.
- **Not opened:** the eight source-history files. Sixteen cited paths were not supplied; I read what I needed of those directly.
- **Prior round:** `none: first round` on this plan file.

## Assessment

**Problem:** the reviewers' limit exists only where an installer wrote a file. It must hold everywhere, without changing a user's list unasked or letting a clone widen it.

**Moving parts:** one synthetic layer, one deny outcome, a comparison, a merge, one TrustFiles pattern, one grant entry, one installer call.

**Weighed, nothing extra:**
- `with_shipped` in the plugin, called from `read_layers`, reuses `merge_rules`, `load` and `--check` unchanged. A fallback inside `load` would need the same rule again in the report.
- `agent_scope_offer` uses `load_layer` and `merge_rules`, so there is no second reading of the file's meaning. It replaces `agent_scope_drift`, `_differs` and `print_drift`. `_differs` is called only by `agent_scope_drift`, so it goes too; the "Deletes" line omits it.
- `parse_install_record` and `ref_ok` exist and behave as the plan says. This is reuse with no duplicated data.
- The second read before the merge's write is required by b-, and a lock is rightly rejected.
- The installer's three outcomes are the smallest set that is true for older releases.

**The c- wording fixes are sound.** The "to change this" block does read `inert`, so naming it as a second reader is correct. The single older-release warning settles my last finding. "Missing or not usable" matches how `load_layer` drops an entry.

**Mechanical check:** the `.cwf/version` path finding is a false alarm, since the installer writes that file. The live-code symbol references are all in files the plan edits.

## Findings

1. **`seed-agent-scope` is given a prompt-free grant that nothing uses, for a write that is the user's choice**

   Where: Step 5, the `%ROUTE_SCOPED_GRANT` entry, and "the one broad `tool-check-seed` entry becomes the five" under Supporting Changes. The list itself is in c- D5.

   No skill, agent definition or rule tells an agent to run `seed-agent-scope`. My search of `.claude/skills`, `.claude/agents` and `.claude/rules` finds only `seed`, `on` and `off`. Its one automated caller is `install.bash`, which runs outside Claude Code's permissions, and this task removes that call.

   After this task the command also means something else. It turns "the shipped list is in force, and follows each release" into "a fixed copy is in force for every project of this user". That is the stale copy the owner chose to stop writing, and b- calls the file one that "a user who wants a list of their own makes". With the grant, an agent can make that choice without a prompt.

   Do this: grant four subcommands, `seed`, `on`, `off` and `compare-agent-scope`, and correct "five" here and the list in c- D5. The trade-off is one permission prompt when a user asks an agent to make the file, which is the right moment for one. A TrustFiles rule would be too much, since the copy widens nothing.

   Grade: Correct, minor

2. **The test-file list omits a test that the change will break**

   Where: Supporting Changes, the `t/` list.

   `t/pretooluse-bash-tool-check.t`, subtest TC-U9 (line 476), runs `--check` with an empty home directory and asserts that no "to change this, set" block is printed. After Steps 2 and 3 the shipped list is in force there under `enforce`, so `agent-scope` prints that block and the assertion fails. The plan lists `t/pretooluse-bash-tool-check-compose.t` but not this file.

   The next assertion (line 481) has the opposite fault. It looks for the `observe`/`off` text anywhere in the output, so `agent-scope`'s block would satisfy it even if `bash-rules` printed none.

   Do this: add the file to the list, and have both assertions look only at the `[bash-rules]` part of the report. That keeps what the test is for. I read this from the code and did not run it.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: The plan is about as small as its requirements allow; it grants agents prompt-free use of the command that writes a fixed copy of the reviewers' permitted list, which no skill calls, and it omits one existing test file whose no-rules report case will fail once the shipped list is always in force.
```