<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 353
     Window start: c4f9c4a4966267e419fd868f61ee47eb19a97f2c   Run key: c4f9c4a49662-1798589362
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; `$REV_RE` replaces the pattern (Simple)
- misalignment-2: applied — minor; both messages say the user's own terminal, and that `!` goes in front in Claude Code (Simple)

# Misalignment review: Task 353, implementation-exec

I read the changeset and the alignment set in full, then the changed code as it stands: `tool-check-seed`, `AgentScope.pm`, `pretooluse-bash-tool-check`, `TrustFiles.pm`, `ToolCheck.pm`, `tool-check-rules.md`, and the related parts of the glossary, `cwf-claude-settings-merge` and `CWF::Upstream`. This is the first round, so there is no earlier report.

**Degradation.** The set's header shows `defects: 1`: the `applies-when` of `.cwf/docs/abstractions/central-template-pool.md` is truncated. The change touches no template, task type or phase-set code, so I judged that entry not met. Its condition could not be read to the end.

## What I checked

**Reuse is good.**
- `with_shipped` adds the shipped list as an ordinary layer, so `merge_rules`, `load`, `resolve_activation` and `--check` handle it with no second path.
- The comparison is built on `load_layer` and `merge_rules`, so it reads the list as the check does.
- The merge reuses `resolve_home`, `ensure_parent`, `encode_settings` and `atomic_write`. The code comment says why `merge_seed` does not fit.
- The version text comes from `parse_install_record` and `ref_ok`.
- The grant uses the existing `%ROUTE_SCOPED_GRANT`, and the refusal follows the shape of `$ACCEPT_RE`.

**Conventions whose condition is met:**
- `docs/conventions/perl.md`: file reads and the merge's write go through `CWF::IO` and `read_layer`; core modules only. No divergence.
- `docs/conventions/cross-doc-references.md`: new references use links, and the renamed heading's two inbound anchors resolve to the new name.
- `docs/conventions/design-alignment.md` (rename and removal audit): I found no live mention of the removed names or messages outside `BACKLOG.md`. There, one entry has its "After Task 353" note. The other is one that b- says this task closes.
- `.cwf/docs/conventions/hash-updates.md`: each changed file that has a manifest entry has a changed `sha256` in the diff. I did not compute the hashes. `cwf-manage validate` settles that.
- `.cwf/docs/glossary.md`: "shipped list" is defined under "permit" and used consistently. "Owner route" is finding 2.

**Seen, not raised as findings:**
- `.cwf/docs/conventions/shell-hygiene.md:179` cites `AgentScope.pm:242-245`. The note it means is now at lines 247-250. By the diff's line counts the citation was already stale before this task.
- The comment on `files_under` in `t/install-bash-reinstall.t` says that git's own files are left out, but the function filters nothing.

## Findings

1. **The commit-id pattern is spelled out again instead of using `$REV_RE`**

   `cwf_name` in `.cwf/scripts/command-helpers/tool-check-seed:423` tests the recorded version with its own 40-hex pattern. `$CWF::Common::REV_RE` (`.cwf/lib/CWF/Common.pm:854`) is the exported definition, and its comment names respelling the literal as the drift it exists to prevent. `CWF::Upstream`, `plan-mechanical-check` and `security-review-changeset` all take it from there. The helper already imports from `CWF::Common`, so the fix is one import and one substitution. The 12-character test after it has no shared definition and can stay.

   Grade: Simple, minor

2. **The merge is an owner route, but its messages and the glossary disagree on where it is typed**

   The changed "owner route" entry in `.cwf/docs/glossary.md:1826-1829` says that such a route "is typed in their own terminal", and gives `tool-check-seed merge-agent-scope` as the example. The two messages that show the command say to type it in Claude Code: `print_offer` (`tool-check-seed:440`) and `MERGE_REASON` (`.cwf/lib/CWF/ToolCheck/Plugin/TrustFiles.pm:125`). The established wording for a `!` line is the one in `SEAL_WAIVE_REASON` (`TrustFiles.pm:99`) and `posttooluse-owner-tap`: "in their own terminal", followed by the `!` line. The offer is also printed by `install.bash`, which `INSTALL.md` tells users to run in their own terminal, where a leading `!` is not the command. Either use the established wording in both messages, or have the glossary say that a `!` line is typed in Claude Code and the same command without it in a terminal.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: the seeder respells the shared 40-hex commit-id pattern, and the merge command's messages say to type it in Claude Code while the glossary says the owner's own terminal; reuse is otherwise sound
```