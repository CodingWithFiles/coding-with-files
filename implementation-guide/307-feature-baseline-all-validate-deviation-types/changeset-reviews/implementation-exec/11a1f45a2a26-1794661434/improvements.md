<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 307
     Window start: 11a1f45a2a2652e08b7b1a14e4e5a6b0f12cd362   Run key: 11a1f45a2a26-1794661434
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — NFR3: `record_for` is now the one adapter from each validator's own row (config, citation, unscanned, approval); cwf-manage passes rows unchanged and its `$rel` / `;both` copies are gone.
- improvements-2: applied — `CWF::Validate::Config::config_path()` is the one definition; `$CONFIG_REL` removed.
- improvements-3: applied — `_link_contained` is `-e` plus `path_contained`.
- improvements-4: applied — `basename`.
- improvements-5: applied — `_item_ok` inlined.
- improvements-6: backlog (SaDG6htX5nEHYXCPgxby6Q) — the d- plan keeps `skipped_count` and `unscanned_files` as contracts, and the counts are still read by `t/lib/CWFTest/ValidateTree.pm`; removing five accessors is API churn this task does not need.

## Improvements review: implementation-exec, Task 307

I read the whole changeset. Production code: `PhaseBaseline.pm`, `WarningBaseline.pm`, `Validate/SectionRefs.pm`, `Validate/Workflow.pm`, `cwf-manage`, `security-review-changeset`, plus the docs. I checked the new code for overlap with `CWF::Common`, `CWF::IO`, `CWF::Validate::Config`, `CWF::PhaseSetHistory` and what `security-review-changeset` already imports.

Most of the diff reuses well:
- The inline reader gate became `_reader_gate`, which validate and the update now both call.
- The refusal naming became `_named_tasks`.
- `sources()` is the one builder of the source map, which settles the d- improvements finding.
- `_cov_key` is gone in favour of `CWF::WarningBaseline::key`.
- The review floor takes both store names from where they are defined.

Six places still duplicate existing code or add more than needed.

## Findings

1. **The row-to-record mapping is written twice, once in `CWF::PhaseBaseline` and once in `cwf-manage` (R3, R1).** `record_for` calls itself "THE one record builder", but each caller still turns validator rows into `{ task|file, item }` itself, and that shape decides the key:
   - The `$rel` closure that strips the repo root is copied word for word (`PhaseBaseline.pm` `sources`; `cwf-manage` `_validate_tree`).
   - The config-renamed item `key . ($both ? ';both' : '')` is built in both places.
   - The unresolved-citation row `{ file, item => target }` and its `why eq 'absent'` filter appear in `rows_of` and in cwf-manage's SECTION_REFS block.
   - The `"unscanned-$why"` kind name is built in both.

   If the two copies drift, the lookup misses and the item prints even though it is baselined. That fails safe, but it silently switches the baseline off for that kind — the same "two edits that can drift" problem the d- round raised about the source map. `record_for` already has the fix for one kind: for `approved` it takes the history row as-is and calls `approved_row`. Do the same for every kind with one adapter, used by both `rows_of` and `$is_covered`. cwf-manage then passes `$r` and `$_` unchanged, and its `$rel` closure and `;both` code go away.

2. **`$CONFIG_REL` is a fifth hard-coded copy of the config path.** `PhaseBaseline.pm` adds `'implementation-guide/cwf-project.json'`. `CWF::Validate::Config` already holds it as `$CONFIG_PATH`, but as a `my` variable, so it cannot be read from outside. Its own security-review floor change reads the store names "from their definitions, so a rename cannot empty the floor". Do the same here: make `$CONFIG_PATH` an `our` variable, as `$CWF::PhaseSetHistory::APPROVALS_FILE` is, or have Config's rows carry the repo-relative path, which also removes the `$rel` stripping from finding 1.

3. **`_link_contained` resolves the path twice.** It calls `Cwd::abs_path`, tests `-e`, then passes the result to `CWF::Common::path_contained`, which calls `abs_path` again. `-e` follows symlinks, so this does the same thing: `-e $link && CWF::Common::path_contained($link, $git_root)` (`.cwf/lib/CWF/Common.pm:211`).

4. **`security-review-changeset` matches the file name with a regex when `basename` is already imported.** The floor test uses `(m{([^/]+)\z})[0] // ''`. `File::Basename qw(basename)` is already imported in that script and used at five call sites (e.g. line 951). `$protected_name{ basename($_) }` is shorter and matches the rest of the script.

5. **`_item_ok` has one caller and only wraps `defined render_item($kind, $item)`.** Inline it in `record_for`.

6. **Five count accessors no longer have a production caller (R3).** `skipped_count`, `unscanned_files`, `unrecorded_count`, `malformed_type_headers` and `unmigrated_count` are now called only by `t/` and `t/lib/CWFTest/ValidateTree.pm`, because cwf-manage reads the new list accessors. The d- plan chose to keep `skipped_count` and `unscanned_files` unchanged, so this is the owner's call. Removing them and having the tests use `scalar` on the list accessors would shrink two module APIs.

```cwf-review
state: findings
findings: 6
summary: validate and the baseline module each convert validator rows into baseline keys, so a drift silently stops the baseline covering that kind; the config path is hard-coded again instead of read from the config validator, plus four small cuts
```