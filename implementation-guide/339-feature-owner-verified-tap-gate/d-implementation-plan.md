# Owner verified tap gate - Implementation Plan
**Task**: 339 (feature)

## Task Reference
- **Tracker ID**: internal-339
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/339-owner-verified-tap-gate
- **Template Version**: 2.2

## Goal
Build the check before the question, prove it live, then build the run after the answer and change the texts.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends Efficient (one plugin, one hook, about 400 lines with texts and records) to buy Useful (a waiver by one tap). Correct is held by refusing whatever is not recognised.
- **Expected size**: 400
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/ToolCheck/Plugin/OwnerTap.pm` (new, mode 0600): `check`, and the plugin's constants, `load` and `verdict`. `TrustFiles.pm` is the pattern
- `.cwf/scripts/hooks/posttooluse-owner-tap` (new, mode 0500): the run after the answer. `posttooluse-owner-question-stop` is the pattern
- `.cwf/scripts/hooks/pretooluse-bash-tool-check`: the plugin joins `PLUGINS`, and the matcher line becomes `AskUserQuestion|Bash`
- `.cwf/lib/CWF/Seal.pm`: `seal_waiver` takes `tap => 1` and passes it to `_write_seal`; `_message` adds the line for it
- `.cwf/scripts/command-helpers/cwf-seal`: the `waive` branch reads `CWF_OWNER_TAP` for a range, not for `start`
- `.cwf/lib/CWF/ToolCheck/Plugin/TrustFiles.pm`: a rule for the name `posttooluse-owner-tap`; the waiver's deny message names the question first; the header lists the rule
- `.cwf/scripts/command-helpers/cwf-claude-settings-merge`: the hook joins `%NO_AGENT_GRANT`, and the hooks branch of `partition_manifest` skips the permission entry, and only that, for a path on the list

### Supporting Changes
- `.cwf/security/script-hashes.json`: two new records, and a refresh for every recorded file changed here, each in the commit that changes the file
- `.claude/settings.json`: written by the settings merge, never by hand. The sandbox does not let the agent write it, so the merge runs outside; if that is refused, the owner runs it
- `.cwf/docs/skills/security-review.md`: "Putting an owner choice" (the procedure), "Seal signing" (what a tap skips), the over-cap stop, and the list of `TrustFiles` rules
- `.cwf/docs/tool-check-rules.md`: the opening, the count, and a row for `trust-files` and for `owner-tap`
- `.cwf/docs/glossary.md`: "owner route" and "code-review waiver"
- `.cwf/docs/skills/plan-review.md`, `.cwf/docs/skills/checkpoint-commit.md`, `.cwf/docs/sandboxing.md`, `COMMANDS.md`, `README.md`, `.claude/skills/cwf-implementation-exec/SKILL.md`, `.claude/skills/cwf-testing-exec/SKILL.md`: each passage about waiving a range becomes a link to the procedure
- Tests: `t/owner-tap.t` (new), `t/posttooluse-owner-tap.t` (new), and additions to `t/trust-files.t`, `t/seal.t`, `t/cwf-claude-settings-merge.t`, `t/tool-check-compose.t` and `t/hooks-broken-tree.t`

Not changed: the refusals that print the waiver's `! ` line, the `start` form's texts, the privacy commands' texts, and `posttooluse-owner-question-stop`.

## Implementation Steps
Each step writes its tests first and ends with those tests green and `cwf-manage validate` clean. The full suite runs at the end of steps 1 and 4.

### Step 1: The check before the question
- [x] `check(\@questions)` returns nothing for an ordinary question, `{ argv => [...] }` for a good tap question, and `{ why => $text }` for a bad one. It walks every string in the call, hash keys excepted, to find a `Command:` line or `cwf-seal\s+waive`
- [x] Order of the refusals: one question; known fields only; one answer allowed; the choices `Yes` and `No`, in that order; characters; length; one `Command: ` line, and last; no second mention of the waiver; the list
- [x] Anything of an unexpected type (a question that is not an object, a text that is not a string) in a tap question is refused as an unknown field
- [x] Characters: refuse `(?!\n)$LINE_BREAKING` and `$INVISIBLE_OR_UNASSIGNED`, both from `CWF::Common`
- [x] The list: `my @RUNS = (qr{\A\.cwf/scripts/command-helpers/cwf-seal waive [0-9]+(?:\.[0-9]+)* [a-j] --end=[0-9a-f]{40}\z});` then `split / /`
- [x] `verdict`: an absent or empty `answers` passes; one that holds anything, or is not an object, refuses. Then refuse with `why`; else abstain. `SCOPE` is `['AskUserQuestion']`, `ALWAYS_ON` 1, `FAILURE_DISPOSITION` `closed`, `ALLOWS_REPEAT_BYPASS` 0, `MATCH_DISPOSITION` `deny-on-match`
- [x] Add it to the hook, record the hashes, run the settings merge, and confirm the matcher by reading `.claude/settings.json`

### Step 2: The live trial
- [x] Ask one question with an answer filled in, and one tap question that is too long. Neither text names a command that does anything, and each says "you should not see this". Both must come back refused with the reason
- [x] Ask one ordinary question, of use to the task or not at all; the owner's next real question serves
- [x] If the hook has not loaded, ask the owner for a new session and repeat. If a refusal does not hold, or the trial is itself refused, stop and tell the owner. Nothing after this step is built before it passes

### Step 3: The run after the answer
- [x] Flow: decode the payload; leave silently unless the tool is `AskUserQuestion`; `check` the questions in `tool_input`; leave silently for an ordinary question, for no answer (`is_answered`), and for an answer other than `Yes`
- [x] A `Yes` runs only if `check` gave a command, `tool_response` has no key but `questions`, `answers` and `annotations`, there is one answer and its key is the question's text, and `annotations` is absent or empty. Otherwise: nothing ran, and why
- [x] Run with `capture_cmd({ chdir => <the checkout's root>, env => { CWF_OWNER_TAP => 1 }, stderr => 'merge', timeout => 4 }, @argv)`. The root comes from the hook's own path
- [x] Report the exit code and the output. Each line goes through `CWF::IO::display` without its line break, since `decode_text` dies on bad bytes and `Encode` is not allowed here. Over 4,000 characters keep the end, after a line that says it was cut. On a failure or the time limit add the typed line and `workflow-manager control`
- [x] The whole body runs as `eval { ...; 1 } or ...`, not by testing `$@`, which can be empty after a failure. On a failure print a fixed text, built with no module: the command may or may not have run, claim neither, run `workflow-manager control`. Exit 0 always
- [x] The mark in `Seal.pm` and `cwf-seal`, the `TrustFiles` rule, and the settings merge's list. Record the hashes, and run the merge again

### Step 4: The texts
- [x] Write the procedure first, then cut each other text to a link. The procedure holds one example question of under 700 characters, which a test feeds to `check` so that it stays valid
- [x] Search for "own terminal", "relay the", and `waive` across `.cwf/docs`, `.claude/skills`, `COMMANDS.md`, `README.md` and `INSTALL.md`, and account for each hit

## Code Changes
### The question, as the procedure will show it
```
Why: phase f of Task 41 is at its 3-round limit, and the last fixes are unreviewed.
Unreviewed: 2 commits, 3 files, about 40 lines, in lib/export.
Benefit: work goes on now. Cost: a mistake in those lines is found later, or not at all.
Yes: records that you accept this without review. No: I split the work and review it again.

Command: .cwf/scripts/command-helpers/cwf-seal waive 41 f --end=<40 hex>
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Decomposition Check
No signal: well under a week, one person, one concern, and the risk is met by the trial in step 2.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Applied as written. 417 production lines against 400 expected.

## Lessons Learned
Trying the riskiest step live before building on it cost minutes.
