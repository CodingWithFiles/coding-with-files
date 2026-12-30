# Keep reviewers read-only after a manual install - Design
**Task**: 353 (bugfix)

## Task Reference
- **Tracker ID**: internal-353
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/353-keep-reviewers-read-only-after-a-manual-install
- **Template Version**: 2.2

## Goal
Say where the shipped list comes in, what changes when nothing is enabled, and how the user is shown and offered a merge.

## Key Decisions
### Existing code (from a-)
- `AgentScope.pm`: changes. `DEFAULT_RULES` stays the one copy of the shipped list and is now also read when a call is judged. The lockout guard, the `lint_emptied` state and its reason go (D2). The comments that say the list is never in force from code are rewritten
- `pretooluse-bash-tool-check`: changes in `read_layers` and `--check`. The judging path stays as it is
- `ToolCheck.pm`: code stays; one comment on `agent-scope`'s default changes
- `TrustFiles.pm`: gains one pattern (D5). `cwf-claude-settings-merge`: grants `tool-check-seed` by subcommand (D5)
- `tool-check-seed`: gains two subcommands (D3, D4). `seed-agent-scope` stays, for a user who wants a list of their own. Its drift report goes, and its notice shrinks to what is still true. The check it makes after its write goes too: it guarded an unattended write at install, which D3 removes (changed after f-'s review)
- `scripts/install.bash`: the block that writes the file goes, with its flag and closing lines. One call to the comparison takes its place
- `/cwf-init`: gains one step. `/cwf-config`, `tool-check-rules.md`, `INSTALL.md`, the glossary: words (FR4)
- the merge joins the places that list what TrustFiles refuses: "The `TrustFiles` rule" in `security-review.md`, the glossary's "owner route" entry, and the module's header
- the session-start hook, and `validate`: stay as they are. a- asked whether `validate` should say anything: no, since a missing file is no longer a fault
- the recorded hashes change with their files, in the same commit

### D1: the shipped list is a layer
- **Decision**: a function in `AgentScope.pm`, `with_shipped(\@layers)`, puts a layer `{provenance: shipped, state: ok, path: .cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm, decoded: {rules: DEFAULT_RULES}}` in front, at the lowest precedence, when the user-global layer is missing, or is sound and has no `rules` key. `read_layers` in the hook calls it for a plugin that has it.
- **Rationale**: everything after it is today's code. `merge_rules` lays the project's file over it by id. `load` narrows it by the tracked file, never to nothing. `resolve_activation` reads only the three known layers, so `activation` is untouched. The hook skips a check whose layers are all absent, and now one never is. `--check` prints the layer like any other.
- **Alternative**: have `load` fall back to the list. `--check` counts overridden and stale ids from the layers, so it would need the same rule a second time.
- **An unusable user's file gets no shipped layer.** It is refused before any permit is read, so a shipped layer in the report would only suggest that the list is in force.
- **Trade-offs**: Simple and Correct agree. Efficient loses one merge of five permits on each Bash call by a CwF agent, on a computer with no file.

### D2: nothing enabled refuses
- **Decision**: `verdict` denies when no permit is left, whatever the cause: an empty list, all disabled, or all failed by the pattern check. One reason text replaces two outcomes: that no permit is in force, that every call is refused, and that the agent should report the check it could not do. It says neither which file decides nor how to lift the limit, because the restricted agent reads it.
- **Rationale**: "empty" and "emptied by the pattern check" were told apart only because one let calls through. With both refused, neither `lint_emptied` nor `inert` has a use, and `load` returns neither. The hook reads a missing `inert` as 0, and `--check` prints that line only for a plugin that has it. Two other readers change to a test for permits in force: the check in `seed-agent-scope`, and the "to change this" block of `--check`.
- **In `--check`**: one block, "NOTHING ENABLED", replaces the "EMPTY allowlist" warning and the "BROKEN CONFIG" block. It names each file that has a list, the tracked one included, since that one can leave only a permit that fails the pattern check. It gives the three ways out (enable a permit, take out the `rules` key, set `activation`), and exits 1 as "BROKEN CONFIG" does. With `activation` at `off` it is not printed; at `observe` it says "would be refused".
- **The "UPGRADE NOTE" goes.** It warned that rules without an `activation` key had become active in Task 253. The limit is now on without any rules, so the note would tell nobody anything.
- **"STALE DISABLE"** skips the ids of the shipped list.

### D3: the comparison
- **Decision**: `tool-check-seed compare-agent-scope` reads the user's file and prints either nothing or a message. It writes nothing, and exits 0 for every state of the file.
- A shipped permit is compared with what `load_layer` and `merge_rules` make of the file alone, so the comparison and the check cannot disagree on what the file holds:

| In the user's file | Result |
|---|---|
| disabled | settled, not named |
| in force with the shipped pattern | same, not named |
| in force with any other matcher | named as different |
| not there, or there and not loaded | named as missing or not usable |

- No file, no home directory, or no `rules` key: prints nothing, as the shipped list is in force. `rules` that is not a list, or an unusable file: says so, and that every Bash call by CwF's reviewers is refused until the user repairs it. `SUDO_USER` set: one line, comparison skipped.
- A list from which no permit is in force, under `enforce`: one line, also when every shipped permit is settled. This used to let every call through, and an update turns it round. It says that the list enables nothing, that every Bash call by CwF's reviewers is refused in a project with no list of its own, and that `--check` shows it.
- **Who calls it**: `install.bash`, after it has written `.cwf/version`, which covers `cwf-manage update` too; and `/cwf-init`. Neither stops if it fails.
- **An older release**: `install.bash` is often fetched from the main branch and given an older `CWF_REF`. That release's reviewers have no limit without the file. The installer does not write it (FR5). It takes the status and goes on in every case:

| The comparison | The installer prints |
|---|---|
| 0 | the comparison's own text |
| 2, or the helper is not there | one warning: this release does not limit its reviewers by itself, `tool-check-seed seed-agent-scope` turns the limit on, and a release that does not know that command has none. The older helper's error and usage text is not shown |
| anything else | a warning: the comparison could not run, with the command to run it again |

One warning, because `tool-check-seed` is older than `seed-agent-scope` and the installer need not tell those releases apart.

### D4: the merge
- **Decision**: `tool-check-seed merge-agent-scope` puts the shipped entry in place of each named permit that is in the file, adds those that are not, and leaves every other entry, key and position alone. An id that is in the file twice ends up there once. The file is written as the other subcommands write theirs, with its keys sorted.
- It uses what the file's creation uses: `resolve_home` (which refuses under `sudo` and with an exposed home directory), `ensure_parent` with the owner check, `encode_settings` (the size limit) and `atomic_write`. Just before the write it reads the file again, and stops if the contents are not those it started from.
- With nothing to merge it writes nothing, says why, and exits 0.
- `ensure_parent` refuses a directory that is a symlink or that others can read, and the check accepts such a file, so the offer can come back to a user whose merge is refused. The refusal stays. Its message says what to do: make the named directory private, or, for a symlink, copy the named permits in by hand.
- **Not `merge_seed`**: that adds what is missing and never replaces, which is right for the other plugin's starter rules and not for this.
- **Trade-offs**: the second read leaves the moment between it and the rename. Closing that needs a lock that no text editor would honour. Correct loses a little to Simple.

### D5: only the user merges
- **Decision**: `TrustFiles.pm` refuses a Bash call that has the word `merge-agent-scope` in it, by the main agent or any other, as it does for the commands that are the owner's. The reason tells the agent to show the user the command to type.
- **And no grant**: `.claude/settings.json` now lets agents run every `tool-check-seed` subcommand unasked. `%ROUTE_SCOPED_GRANT` in `cwf-claude-settings-merge` grants by subcommand, as for `cwf-seal`, whose owner route has no grant. `tool-check-seed` joins it with `seed`, `on`, `off` and `compare-agent-scope`. `seed-agent-scope` gets no grant either: it now replaces a list that follows each release with a fixed copy, and no skill runs it.
- **Two controls**: TrustFiles is always on, but a script or a variable that hides the word gets past it. The call then meets a permission prompt.
- **An existing project keeps its broad entry**, since the settings merge takes no grant away from a script that is still there. It has the first control alone until the user deletes the entry; `tool-check-rules.md` says so. This repository's entry is replaced in this task.
- **Trade-off**: a search for the word is refused as well, as for the others.

## System Design
### Data Flow
1. **A CwF agent's Bash call**: the hook reads the layers, `with_shipped` completes them, `load` merges and checks patterns, `verdict` judges.
2. **Install, update, init**: the files are laid down, then the comparison prints its message or nothing.
3. **Merge**: the user types the command shown. It refuses, or writes and names what it added and replaced.

## Interface Design
### The offer
On standard output, wrapped in the source as shown. `~` stands for the home directory, so that a pasted message does not carry the user's name.
```
[CWF] Your list of Bash commands for CwF's reviewers differs from the one that CwF v1.1.353, in this project, ships.
[CWF]   your list: ~/.cwf/tool-check/agent-scope/settings.json
[CWF]   missing from your list, or not usable there: mdr-frontmatter
[CWF]   in your list with a different pattern: wc-lines
[CWF] Your list stays in force as it is. The shipped patterns are in .cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm.
[CWF] To take the shipped permits named above, type this in Claude Code, in this project:
[CWF]   ! .cwf/scripts/command-helpers/tool-check-seed merge-agent-scope
[CWF] To keep your list as it is and not be told again:
[CWF]   for one that is missing or not usable, add {"id": "<name>", "enabled": false}
[CWF]   for one with a different pattern, first give yours another id, then add that line with the shipped name
```
A line of the last two is printed only when its case is there. The version is `cwf_version` in `.cwf/version`, read with `parse_install_record` and printed when `ref_ok` accepts it (both in `CWF::Upstream`), or cut to 12 characters when it is a full commit id, as it is during an update. With no such file, or any other value, the text is "the CwF in this project".

### After a merge
```
[CWF] Merged into ~/.cwf/tool-check/agent-scope/settings.json. Added: mdr-frontmatter. Replaced: wc-lines.
```

### Exit statuses
`compare-agent-scope`: 0, or 2 for a wrong use. `merge-agent-scope`: 0 merged or nothing to do; 4 refused because of the home directory, `sudo` or the file; 1 not merged for any other reason. After 1 or 4 the file is as it was. `seed-agent-scope` keeps its own.

### `/cwf-init`
A new step before the commit: run the comparison, relay what it prints, and do not run the merge. The step that offers the starter rules says that `bash-rules`, not the whole tool-check, ships without rules.

## Constraints
- Core Perl; no new file
- What is printed holds only CwF's own permit names, a checked version and fixed text

## Decomposition Check
No signal triggered.

## Validation
- [x] Each requirement and criterion in b- has a decision here
- [x] Each state of the user's file has one outcome in the check, the comparison and the merge

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed. The check after the write was removed after f-'s review.

## Lessons Learned
A default that is an ordinary layer needs no second path in the code that judges or reports.
