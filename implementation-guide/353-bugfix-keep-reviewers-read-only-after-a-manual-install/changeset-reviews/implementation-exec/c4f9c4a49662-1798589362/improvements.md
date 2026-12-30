<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 353
     Window start: c4f9c4a4966267e419fd868f61ee47eb19a97f2c   Run key: c4f9c4a49662-1798589362
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; the check guarded an unattended write at install, which is gone. TC-16 of e- loses its first half (Simple)
- improvements-2: applied — minor; the same change as best-practice-1 (Simple)
- improvements-3: applied — minor; `tree_list` replaces the new helper, and the unused option goes (Efficient)

## What I checked

I read the whole changeset: code, documents, installer, tests and plan files. I then compared the new code with `CWF::ToolCheck`, `CWF::ToolCheck::Layer`, `AgentScope.pm`, `CWF::Upstream`, `CWF::IO`, the hook, `cwf-manage`, `t/lib/CWFTest/Fixtures.pm` and the test files it touches. There was no prior round.

**Reuse is good in most places:**
- `with_shipped` adds a layer and leaves `merge_rules`, `load` and `resolve_activation` to do the rest. No second merge path is added.
- The comparison is built from `load_layer` and `merge_rules`, so it reads the file as the check does.
- The version text uses `parse_install_record` and `ref_ok`. `read_version_file` in `cwf-manage` is private to that script and dies on a missing file, so it could not be reused.
- The merge uses `resolve_home`, `ensure_parent`, `encode_settings` and `atomic_write`.
- `merge_seed` never replaces an entry, so not using it is right.
- The TrustFiles pattern and the `%ROUTE_SCOPED_GRANT` entry extend existing tables.
- The drift report, the `lint_emptied` and `inert` states, two `--check` blocks and the installer's flag are removed, not left beside their replacements.

**Considered and not raised:**
- `seed-agent-scope` no longer has a caller in the code, but the requirements record that the owner's choice keeps it for users who want their own list.
- The installer's branch for older releases is a recorded design decision.

Three small findings remain. None affects behaviour, and none removes a security control.

## Findings

1. **The post-write check in `seed-agent-scope` guards a case that cannot arise in a tested release**

   Location: `.cwf/scripts/command-helpers/tool-check-seed`, `cmd_seed_agent_scope`, lines 552-575. The changeset edits its condition and rewrites its test.

   The block reads the new file back, loads it, and removes it if no permit is in force. The file holds only `DEFAULT_RULES`. `t/agent-scope-lint.t` ("every shipped permit survives its own lint") already proves that those load. `encode_settings` has already refused an oversized text, and `atomic_write` exits on a write failure.

   The block's original reason was an unattended, one-time write at install, and this changeset removes that. The user now runs the command by hand. If the shipped permits did fail to load, the shipped layer would be just as broken, and removing the file would not help. TC-E1 in `t/tool-check-seed.t` can only reach the block by replacing `load()` with a stub.

   Suggested change: remove the block, TC-E1, and the matching text for exit 1 in the header and usage. That is about 55 lines.

   What is lost: automatic removal of a file that was damaged between write and read. Such a file makes the check refuse calls, not allow them, and `--check` and the comparison both report it.

   Grade: Simple, minor

2. **The test for "the user has no list of their own" is written three times**

   Locations:
   - `with_shipped` in `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm`, lines 530-531, as a double negative
   - `cmd_compare_agent_scope` in `tool-check-seed`, line 457
   - `cmd_merge_agent_scope` in `tool-check-seed`, line 486

   All three encode one rule: the state is `absent`, or it is `ok` with no `rules` key. The two in the seeder decide whether to stay silent or to say that the shipped list is in force, so they must agree with the first. If the rule changes in one place, the message will be wrong with no error.

   Suggested change: put one small predicate beside `with_shipped`, taking the state and the decoded contents, and call it from all three. The seeder already loads that module. The line count stays about the same; the gain is one definition and no double negative.

   Grade: Simple, minor

3. **`files_under` repeats a helper that is already in the same test file**

   Location: `t/install-bash-reinstall.t`, lines 176-182, used once at line 203.

   `tree_list` in the same file (line 308) already walks a directory and returns a sorted listing, or an empty string for an empty tree. `is(tree_list($ENV{HOME}), '', ...)` would replace the new function. It is also stricter, because it sees directories and symlinks as well as files, and the criterion is that nothing is written there. I could not run the test, so check that no other tool in the install creates a directory in that home.

   The comment on `files_under` says that it leaves out the paths git makes, but the code leaves nothing out. In the next function, `write_list`, no caller passes the `mode` option, so it can go too.

   Grade: Efficient, minor

```cwf-review
state: findings
findings: 3
summary: reuse is good overall; three small cuts: a read-back check after writing the user's reviewer-command list that tested shipped permits cannot fail, the "user has no list of their own" condition written three times, and a new test helper that repeats a directory-listing one in the same file
```