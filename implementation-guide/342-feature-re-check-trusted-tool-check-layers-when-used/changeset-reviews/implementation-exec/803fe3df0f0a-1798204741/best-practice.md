<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 342
     Window start: 803fe3df0f0a9d26847216669acea9c2e7ffc341   Run key: 803fe3df0f0a-1798204741
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; the condition stays; the comment and the test label give the true reason, that the repair comes first and that switching the check down is no remedy for a broken file (Correct)
- best-practice-2: applied — minor; one rule in every place: the user repairs a trusted layer that cannot be used, whatever its state. The document says so, and its "you can make the repair" goes (Correct)

# Best-practice review: Task 342, implementation-exec (second round)

## What I checked

I read the whole changeset: 14 files, 88 production lines, from the last review seal to the worktree. I also read these in the working tree:
- `call_in_child` in `.cwf/lib/CWF/IO.pm`
- all of `ToolCheck.pm`, `BashRules.pm`, `tool-check-seed` and `t/tool-check-layer.t`
- `load`, `verdict` and the reason constants in `AgentScope.pm`
- `run_check` and `activation_of` in the hook
- the edited parts of `tool-check-rules.md`, `Validate/Hooks.pm` and `t/io.t`

I read the previous best-practice report whole. Its marker names this lens.

**Sources.** All nine listed directories could be listed, and nothing I opened failed to read.

| Source | Opened this round |
|---|---|
| perl | documentation, testing-debugging, builtin-functions, subroutines, control-structures |
| software-design | interfaces |
| claude-code | security-design, hooks-design, hooks-implementation, plus one table row of the session-token-economics explainer |
| agentic-saas | testing-conventions, llm-agent-conventions |

I did not open the golang, postgres, requirements or product-development files, or the other files in the four directories above. I judged them by title not to bear on this small Perl and wording change.

My tools are read-only, so I ran nothing. Both findings come from reading the code.

## Previous findings

- **Process-group test: fixed.**
  - The child now ignores the alarm and moves to the caller's group with a checked `setpgid`.
  - It ends by itself more than 2 s after it starts, because `time` counts whole seconds. A missing `$pid` kill would therefore break the `< 2` bound.
  - The author response says the case was seen to fail with that kill removed. I did not repeat that.
- **Stale comments: fixed** in `Validate/Hooks.pm`, and in `tool-check-seed` for both the `-e` test wording and the `$HOME` block.
- **`IO::Select`: declined**, with a start-up cost reason. I do not raise it again.
- **Four-argument `substr`: applied.**

## Where the changeset agrees with the sources

- **Smaller interface** (`interfaces.md`, "Reveal as Little as Possible"): `verdict_incomplete` loses its `layer` argument. Its one production caller and all four test calls match the new signature.
- **Removed tests are still covered.** The three deleted subtests (TC-D9, FR3, TC-U10) are covered by TC-7, TC-8/9 and TC-11 in `t/tool-check-layer.t`. This is the shared-harness table form that `testing-conventions.md` asks for.
- **Comments cut down to the reason** (`documentation.md` 93 and 96): the long `$HOME` history is now three lines that say why.

## Findings

1. **The comment on the new `--check` guard gives a reason that is false in two cases**

   Location: `.cwf/scripts/hooks/pretooluse-bash-tool-check:592-595`.

   The guard hides the "set activation to observe or off" advice whenever any trusted layer is unusable. The comment says an edit there has no effect, and an edit in a lower layer is outranked. That holds only when the project-local layer is the unusable one and the plugin is `agent-scope`. It fails here:
   - **User-global layer unusable, `agent-scope`.** Project-local is the higher layer, and `resolve_activation` asks it first, so `observe` or `off` there does take effect. `tool-check-rules.md:187-188` documents this as the one exception, and `t/tool-check-layer.t:207-212` tests it. It is also the location the hidden advice marks "start here".
   - **Project-local layer unusable, `bash-rules`.** That plugin is fail-open, so `resolve_activation` passes over the unusable layer. An `activation` set in the user-global layer then decides.

   The test label at `t/tool-check-layer.t:249` ("no advice that would have no effect") repeats the claim for the user-global case, where it is wrong.

   Hiding the advice may still be right, since the repair should come first. If so, give that as the reason in the comment and the label. If the stated reason is the intended rule, the condition is too wide. The cheap fix is the wording, plus recording the hook's hash again.

   Source: `~/analysis/perl-best-practices/best-practice-analysis/documentation.md` 96 (a comment that does not match the code is worse than none).

   Grade: Correct, minor

2. **The rules document and the denial disagree on who may repair a damaged layer**

   Locations: `.cwf/docs/tool-check-rules.md:189-194` and `:206-207`; `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm:136-139`.

   - The denial says "No agent should make the repair" for all four states: `exposed`, `oversize`, `unreadable` and `unparseable`.
   - The document gives the repair to the user only for an exposed layer. For a damaged one it says only that the text, kind or mode must be put right.
   - Just above the new sentence, the document still says "Your own calls ... are never denied for it, so you can make the repair". A main agent reading that takes "you" as itself.

   An agent that meets the denial and then opens the document gets two answers for a damaged file.

   Suggested fix: state one rule in both places. Either the document says the user repairs any unusable layer, or the denial limits the ban to exposed ones. In either case, reword line 189 so that "you" is plainly the user. The document's hash then needs recording again.

   Source: `~/analysis/claude-code-best-practice/explainers/session-token-economics.md:212` (instructive text such as hook guidance is judged on being unambiguous and actionable, and ambiguity is its listed failure).

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the diagnostic hides the advice to switch a plugin to observe whenever a trusted layer file is unusable, but the comment's reason (such an edit has no effect) is false when only the user-global file is bad; and the denial bans agents from repairing any unusable layer file while the rules document bans it only for files another account could change
```