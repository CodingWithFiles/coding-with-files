<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 342
     Window start: f0b8a9f24e144aa7d068455b81d951272882b421   Run key: f0b8a9f24e14-1798204300
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; `--check` leaves the advice on `activation` out while a trusted layer is unusable, so the repair text stands alone. TC-11 checks it (Correct)
- robustness-2: applied — minor; with improvements-2 and improvements-3 (Correct)

# Robustness review: Task 342, implementation-exec changeset

First round for this phase, so there is no previous report. I read the whole changeset and the resulting versions of the hook, `CWF::IO`, `CWF::ToolCheck`, `AgentScope` and `tool-check-seed`, plus the seeder block of `install.bash`. All conclusions come from reading the code. I did not run the tests, and no conclusion depends on a run.

## What I checked and found sound

**`call_in_child` (`.cwf/lib/CWF/IO.pm`)**
- Pipe failure and fork failure both return `not-started`.
- The parent closes its write end before reading, so end of file does arrive.
- The length prefix separates a whole answer from a cut-off one, and from a pipe that a forked copy still holds open.
- `EINTR` is retried on both sides.
- `setpgid` is called on both sides, so the group exists before it is killed. The kill comes before the `waitpid`, so the number cannot be reused.
- The child kills itself 0.5 s after the parent's limit if the hook dies first. This also bounds the wait if the wall clock steps back.
- Every child path leaves by `POSIX::_exit`.

**`evaluate_plugin` (the hook)**
- Anything that is not a well-formed verdict becomes `incomplete`, and the plugin's own failure disposition decides what that means.
- Activation is resolved in the parent, so a dead child cannot lose it.
- If no child can start, always-on plugins are judged in process inside an `eval`. `bash-rules` fails open. `agent-scope` denies bounded calls only, because `bounds` runs first and keeps the main agent out.

**Reading layers**
- Exposure is judged on the `fstat` of the handle that is then read, before size and content. The `EACCES` fallback reads nothing.
- Every read reason maps to a state, and an unknown one falls to `unreadable`. That fails closed for `agent-scope`.

**`inert`**
- An unusable layer, or rules that all failed the lint, no longer count as inert. The hook's early return therefore cannot discard the denial.

**The seeder**
- `on`, `off` and `seed` read, build and measure every text before the first write.
- `seed-agent-scope` still reaches its `unlink` on every failed read-back.

**Changed return shapes**
- I searched for remaining callers of `load`, `resolve_activation` and the removed names. None depends on the old two-value `load`. The hook's calls to `resolve_activation` are in list context.

The denial, the seeder's refusal and `--check` now share one repair text, and failures are isolated per plugin. That leans anti-fragile.

## Findings

1. **`--check` gives a remedy that has no effect when the project-local `agent-scope` layer is unusable**

   Location: `run_check` in `.cwf/scripts/hooks/pretooluse-bash-tool-check`, lines 591-599. The block itself is unchanged, but the changeset makes it reachable in this state: an unusable layer now gives `enforce`, and `inert` is now false.

   The block tells the user to set `activation` to `observe` or `off`. It lists the project-local file first as "start here", then the user-global file. When the project-local layer is exposed, neither edit works:
   - An edit made in place leaves the owner and mode as they were, so the file is still ignored. It also contradicts the text printed a few lines above, which says not to mend the file where it is.
   - An edit to the user-global file is outranked, because `resolve_activation` stops at the unusable project-local layer and returns `enforce`.

   A user locked out of their reviewers would follow the diagnostic and see no change. An unusable user-global layer has a milder form: its path is still offered, though the project-local advice does work.

   Suggested fix: skip this block when a trusted layer is unusable and let the repair text stand alone, or list only the paths whose edit would take effect.

   Grade: Correct, minor

2. **Comments in the seeder still say the layer file is held to the stricter private-file test**

   Location: `resolve_home` in `.cwf/scripts/command-helpers/tool-check-seed`, lines 387-390 and 405-407. The changeset edits the code directly below them but not the comments.

   They say that the full `owned_and_private` test applies to "the layer file itself". `seed-agent-scope` now judges that file through `read_layer`, which accepts a sound `0644` file. The requirements (AC7) say that no comment may still state that an existing layer must be private to count as armed.

   The risk is a later maintainer "restoring" the stricter test on the strength of the comment. The seeder and the hook would then disagree again about which file counts, which is what this change removes.

   The comment in `.cwf/lib/CWF/Validate/Hooks.pm` above `_read_settings` has a smaller fault of the same kind. It places `read_layer` in the hook, but the function now lives in `CWF::ToolCheck::Layer`.

   Suggested fix: limit both seeder comments to the folders the helper creates, and name the right module in `Hooks.pm`.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the --check diagnostic tells users to change activation in files where the edit has no effect while the project-local agent-scope layer is unusable, and seeder comments still claim the layer file must pass the stricter private-file test; both minor, the child-process and fail-closed paths are sound
```