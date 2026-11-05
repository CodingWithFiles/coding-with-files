<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 303.1.2
     Window start: 8060678364672b4e06ae0b5668e7df1eb8ed38c2   Run key: 806067836467-1792084355
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Improvements review: 303.1.2 implementation-exec, fix round 1**

**What I checked.** I read the whole changeset, which runs from anchor `806067836467` and covers the fix round, and I read the prior improvements report in full (marker: improvements lens). I grepped `.cwf/` and `t/` for the callers of `each_line`, `head =>`, `is_content_fault`, `_parse_config_file`, `compute_file_sha256` and the `CWFTest::Fixtures` read/write helpers, and for existing JSON `systemMessage` emitters.

Nearly all of the prior round's findings landed. `Fixtures::write_file` now encodes characters, which removes the 21 copies of the generated test writer. `compute_file_sha256` takes `%o` and is the single file digest. `is_content_fault` and `not-container` replace the regex matching on read errors. `git_failed`, `read_latin1_json` and `read_json` are reused where the report pointed. `_open_ro` is shared. The `md_section` probe is now scalar. The duplicate import, the dead `POSIX`/`read_bytes` imports and the `-noperldoc` arguments are gone. The two Stop hooks now build their JSON with `JSON::PP->encode`, the same way `sessionstart-hooks-check` does, so that is not a new pattern. The pre-checks kept with a recorded reason (`cwf-claude-settings-merge`, the PerlConventions filter) are owner decisions, and I have not raised them again. What remains is small.

**Findings (advisory)**

1. **`each_line`'s decoding mode has no production caller (R3).** The only caller, `CWF::ActiveHours::read_entries`, passes `bytes => 1` in both of its calls. Nothing in `.cwf/` uses the default mode, which decodes each line and returns `invalid-utf8` with "lines before it were seen", or the `follow` option. That branch and its `t/io.t` cases exist only for themselves. A plain byte streamer is enough: drop the decode path and the `bytes` flag.

2. **Presence pre-checks came back as `-e $p || -l $p`.** The read already reports the same thing as `absent`, and this diff applied the "map `$why` once" approach to `pretooluse-bash-tool-check read_layer_file`. Four sites could do the same:
   - `Validate/Security.pm` `validate_install_manifest`, twice (the manifest guard and the version-file guard). For the version file: call `read_text`, treat `absent` as no pin, and report any other reason through `$unreadable`.
   - `WorkflowFiles.pm` `first_config_unparseable` and `load_config`: call `read_json` and skip on `absent`.

   Relatedly, `cwf-manage` `compute_install_manifest_sha` keeps `return '' unless -f $path`, but `compute_file_sha256` already returns `''` on any read failure. Its caller at line 397 checks `-f` again as well.

3. **`WorkflowFiles::_parse_config_file` is now a pure pass-through** of `read_json`'s first two return values. It could be `return read_json($path)`, or its two callers could call `read_json` directly.

4. **The "not a JSON object" outcome is written twice in two places.**
   - `best-practice-resolve` `load_config` emits the same warning in its `not-container` branch and in its `ref $data ne 'HASH'` branch.
   - `Versioning::trunk_ref` dies with the same message on two lines.

   In each, one test covers both cases: either `not-container` or a defined non-HASH value.

5. **The test read wrappers were rewritten in place, not consolidated.** About 24 test-local `slurp`/`slurp_raw`/`read_log`/`read_cfg` subs were each expanded to the same three lines: read, die with `$why ($detail)`, return. Examples: `t/backlog-structure.t`, `t/closure-gate.t` (two subs), `t/cwf-manage-fix-security.t` (two subs), `t/task-state.t`, `t/versioning.t`, `t/installmanifest-integrity.t`. Writes moved into Fixtures this round, but reads did not, even though `CWFTest::Fixtures::read_file` already exists (bytes, `undef` on failure).
   - A dying variant in Fixtures, for bytes and for text, would turn each wrapper into one call.
   - About ten local writers are now pure forwarders to `Fixtures::write_file` and could be replaced by importing it: `t/validate-agents.t`, `validate-templates.t`, `validate-consistency.t`, `validate-workflow.t`, `security-review-classify.t`, `task-reference-template-version.t`, `contextinheritance.t`, `markdownparser.t`.
   - Five more keep a `system('mkdir', '-p', …)` that `Fixtures::write_file`'s `make_path` already does: `cwf-detect-merges.t`, `cwf-manage-update-end-to-end.t`, `cwf-manage-update-migrate.t`, `install-bash-read-tree.t`, `version-records-commit-sha.t`.

   All of this is deletion only.

6. **Cosmetic:** in `t/subtask-gate.t`, the `$slurp` closure's `return $body // '';` is under-indented.

```cwf-review
state: findings
summary: the fix round reused well; left over are an unused per-line decode mode in each_line, four -e/-l presence pre-checks that the read's absent reason already answers, a pass-through config parser, and about 24 test read wrappers not moved into Fixtures
```