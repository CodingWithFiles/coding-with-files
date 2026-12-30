# Keep reviewers read-only after a manual install - Implementation Plan
**Task**: 353 (bugfix)

## Task Reference
- **Tracker ID**: internal-353
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/353-keep-reviewers-read-only-after-a-manual-install
- **Template Version**: 2.2

## Goal
Implement Keep reviewers read-only after a manual install following the approved design and requirements.

## Trade-offs
- **Spends / buys**: Correct for Simple. The seeder gains two subcommands and the hook one rule; the installer and the report shrink. The limit no longer depends on how CwF was installed.
- **Expected size**: 550
- **Existing code (from a-)**: see c-

## Planned Subtasks
none

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm` - `with_shipped`; one refusal when no permit is in force
- `.cwf/scripts/hooks/pretooluse-bash-tool-check` - `read_layers` completes the layers; the report's blocks
- `.cwf/scripts/command-helpers/tool-check-seed` - the comparison and the merge; the drift report goes
- `.cwf/lib/CWF/ToolCheck/Plugin/TrustFiles.pm` - the merge is the user's
- `.cwf/scripts/command-helpers/cwf-claude-settings-merge` - `tool-check-seed` is granted by subcommand
- `scripts/install.bash` - the write goes, the comparison comes

### Supporting Changes
- `.cwf/lib/CWF/ToolCheck.pm` - the comment on `agent-scope`'s default
- `.claude/settings.json` - the one broad `tool-check-seed` entry becomes the four
- `.claude/skills/cwf-init/SKILL.md`, `.claude/skills/cwf-config/SKILL.md` - per c-
- `.cwf/docs/tool-check-rules.md`, `INSTALL.md`, `.cwf/docs/glossary.md`, `.cwf/docs/skills/security-review.md` - words
- `.cwf/security/script-hashes.json` - the changed files' `sha256`, in the same commit
- `t/tool-check-seed.t`, `t/tool-check-compose.t`, `t/tool-check-layer.t`, `t/agent-scope-lint.t`, `t/pretooluse-bash-tool-check-compose.t`, `t/pretooluse-bash-tool-check.t`, `t/trust-files.t`, `t/install-bash-reinstall.t`, `t/cwf-claude-settings-merge.t` - the cases in e-, and today's cases that hold the old behaviour. The other tests that isolate `HOME` because the install wrote there keep it; their comments change

- **Deletes**: DROPPED_REASON, lint_emptied, agent_scope_drift, print_drift, _differs, CWF_AGENT_SCOPE_UNARMED

## Implementation Steps
### Step 1: Tests first
- [x] Write the cases in e-, and see those for the fault fail on the present code
- [x] Change the cases that hold the old behaviour, each to the new outcome and not merely removed

### Step 2: `AgentScope.pm`
- [x] `with_shipped(\@layers)`: returns the list, with the shipped layer first when the user-global layer is not there, is `absent`, or is `ok` with no `rules` key. It copies the list and changes no layer
- [x] `load`: drop `inert` and `lint_emptied` from what it returns
- [x] `verdict`: one deny when `rules` is empty, after the unusable-layer deny. New constant `NOTHING_ENABLED_REASON`, per c- D2. Renumber the gate-order comment
- [x] Rewrite the header's three paragraphs on where the list lives, on the lockout and on the emptied set, the comment on `ACTIVATION_DEFAULT` and the one on `DEFAULT_RULES`. Shorter than today

### Step 3: The hook
- [x] `read_layers($root, $pkg)` takes the plugin, and calls `with_shipped` if the plugin has it. Both callers change
- [x] Report: remove "UPGRADE NOTE", "BROKEN CONFIG" and "EMPTY allowlist". Add "NOTHING ENABLED" for an allow-on-match plugin with no rules, no unusable trusted layer and `activation` not `off`: each file that has a `rules` list, the tracked one with a note that a permit it does not list stays out, the three ways out, exit 1 under `enforce` and `observe`
- [x] The "to change this" block tests for rules in force instead of `inert`
- [x] "STALE DISABLE" skips the ids of the plugin's `DEFAULT_RULES`, if it has them
- [x] The header says that the configurable part ships inert: true of `bash-rules` alone now

### Step 4: `tool-check-seed`
- [x] `agent_scope_offer($decoded)`: returns the missing and the different shipped ids, in shipped order. From `merge_rules([load_layer($decoded, 'user-global')])`: an id in force with the shipped `regex` is the same, in force with any other matcher is different; not in force, it is settled if `load_layer` gave a disabled entry for it, else missing
- [x] `print_offer`: the text in c-, printed by the comparison, and by `seed-agent-scope` when the file is there (still exit 3), where it replaces the advice to compare and edit by hand
- [x] `cwf_name($root)`: the version text, from `CWF::Upstream`'s `parse_install_record` and `ref_ok`
- [x] `cmd_compare_agent_scope`: under `sudo` one line; no `HOME` or no file, nothing; unusable or `rules` not a list, the state and that calls are refused; otherwise the offer, and the nothing-enabled line when `load` gives no rules for the file alone and `resolve_activation` gives `enforce`. Always 0
- [x] `cmd_merge_agent_scope`, in this order: `resolve_home`; read; the cases that write nothing; `ensure_parent` with `verify_owner`; build and `encode_settings`; read again and compare the two contents as canonical JSON; `atomic_write`; print what was added and replaced
- [x] `resolve_home` and `ensure_parent`: their messages speak of making the file only; reword them to fit both users, and end the refusal of a directory with what to do (c- D4)
- [x] The check after the write in `cmd_seed_agent_scope` goes (changed after f-'s review)
- [x] Shrink `print_arm_notice` to: this list now replaces the shipped one, where to change `activation`, and that `--check` shows what is in force
- [x] Header, `usage` and the dispatch: the two subcommands, their exit statuses, and why a merge is now allowed when the user runs it

### Step 5: The controls on the merge
- [x] `TrustFiles.pm`: `$MERGE_RE` in the shape of `$ACCEPT_RE`, `MERGE_REASON` with the command to show the user, a line in the header
- [x] `cwf-claude-settings-merge`: the entry in `%ROUTE_SCOPED_GRANT`, with the four subcommands of c- D5
- [x] `.claude/settings.json`: with the Edit tool. If that is refused, ask the user to make it, and keep f- open until they have made or declined it

### Step 6: The installer
- [x] Remove the block that writes the file, the flag and the closing lines, and "agent-scope" from the two messages, and their comment, on what a run registered
- [x] After `.cwf/version` is written: run the comparison with its output and status captured, a missing helper counting as status 2. 0 prints the output; 2 prints the one warning of c- D3; any other prints the output and the second warning. None ends the install

### Step 7: Words
- [x] `tool-check-rules.md`: the plugin table's row; the section on arming becomes one on the shipped list, a list of the user's own, the comparison and the merge; "Widening"; the emptied set; the message table; "Activation"
- [x] It says what FR4 asks: how to narrow, how to switch off, that deleting the file brings the shipped list back, what an older CwF does without a file or with an empty list, what changes for a list that was only in a project's untracked file, and the broad grant that an existing project keeps
- [x] `INSTALL.md`: one paragraph under "Post-Install Setup" that holds for every method: reviewers are limited once the hooks are registered, no file is needed, and how to look
- [x] Glossary: "permit" and "owner route". `security-review.md`: the rule list
- [x] The two skills, per c- `/cwf-init`
- [x] Search documents, skills, templates, comments and printed text, ignoring case, for other statements of the old behaviour: "armed", "arm ", "inert", "lockout", "create-once", "drift", and "agent-scope" in the installer
- [x] `BACKLOG.md`, through `backlog-manager`: the note on the open entry about the drift report (b- Backlog)

### Step 8: Validation
- [x] Refresh the hashes, run `cwf-manage validate`, then the whole test suite
- [x] In a scratch project with an empty home directory: each manual method of `INSTALL.md`, the settings step, then a `cwf-` agent's call through the hook

## Code Changes
See c- for the data flow and the printed text; the code follows it.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
All steps are in scope; none is deferred.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All steps done; the deviations are in `f-`.

## Lessons Learned
An expected size must count the text that is replaced.
