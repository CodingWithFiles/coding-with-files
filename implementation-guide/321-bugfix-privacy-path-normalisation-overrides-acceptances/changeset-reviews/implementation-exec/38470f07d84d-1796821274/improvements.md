<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 321
     Window start: 38470f07d84d1e5af7856eb9a1d3a406be191853   Run key: 38470f07d84d-1796821274
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: backlog — minor; the builder has variants in four files (release counts, markers); reconciling them is one change across all of them, not a fixture only the new file uses: "Share the installer test harness in CWFTest::Fixtures" (Simple)
- improvements-2: applied — minor; one private `_real($what, $path)` serves the scratch parent and `_home_entries`, same `$detail` text (Simple)

## Improvements review: implementation-exec (Task 321)

**What I checked.** I read the whole changeset. I compared the new production code with what already exists in `CWF::ReportPreserve` (`private_locations`, `normalise_paths`, `$HOME_OF`, the placeholder strings in `_normalise_once`) and in `CWF::IO` (`display`, `print_bytes`, `encode_text`). I compared the new test file with the existing installer and update test harnesses (`t/install-bash-read-tree.t`, `t/cwf-manage-update-end-to-end.t`, `t/cwf-manage-update-migrate.t`) and with `t/lib/CWFTest/Fixtures.pm`.

**Production code.**
- The new home rule (`user_home`, `home_entries`, `home_locations`) is taken out of `private_locations`, not copied.
- `source_form` reads back the same placeholder constants the normaliser writes.
- `cmd_source_record` reuses `normalise_paths(..., literals_only => 1)` rather than doing its own prefix rewrite.
- `cwf-manage` reuses `display`, `print_bytes` and `encode_text`.
- The checks in `install.bash` repeat the reader's checks, but they have to: they run before any `cwf-manage` exists.
- The `cmd_source_record` dispatch and help entries and the `COMMANDS.md` row follow existing patterns.

There is one small leftover duplicate in the module (finding 2).

**Tests.** The installer half of `t/cwf-source-home-form.t` writes its own upstream-release builder, consumer builder and git wrapper. These already exist in several test files, and the git wrapper exists in the shared fixtures module (finding 1).

## Findings

1. **The new test re-builds the installer harness instead of reusing it**
   `t/cwf-source-home-form.t` (changeset lines 962–993) defines its own `$git` closure, an inline upstream builder (`git init`, copy `scripts`, `.cwf` and `.claude/{skills,rules,agents}`, `strip_runtime_files`, commit, tag `v0.0.1`) and a `$consumer` builder.
   - The `$git` closure duplicates `CWFTest::Fixtures::git_must` (`t/lib/CWFTest/Fixtures.pm:788`). Use `git_must` directly.
   - The upstream builder is the same as `build_upstream` in `t/install-bash-read-tree.t:75`. Variants also exist in `t/cwf-manage-update-end-to-end.t:80` and `t/cwf-manage-update-migrate.t:80`.
   - The consumer builder is the same as `fresh_consumer` in `t/install-bash-read-tree.t:92`.

   The testing plan (e-) said to use the `build_upstream`/`fresh_consumer` pattern. With this file the builder exists in four places, well past the Rule of Three. The smallest fix within this task: move `build_upstream` and `fresh_consumer` into `CWFTest::Fixtures`, next to `strip_runtime_files`, and call them from the new file only. Switching the older copies over can be a backlog item. What that loses: nothing in behaviour. The new file gets shorter, and the shared builder becomes one more fixture whose changes affect several files.
   Grade: Simple, minor

2. **`home_entries` repeats the `$real` closure it sits beside**
   `.cwf/lib/CWF/ReportPreserve.pm:162–166`: `home_entries` calls `Cwd::realpath`, checks `defined && length`, and builds `"cannot resolve the home directory $home"`. That is the same code as the `$real` closure in `private_locations` (`:126–130`), which existed to build `"cannot resolve the $what $path"` for both the scratch parent and the home. After this change `$real` has one caller (the scratch parent), so its `$what` parameter always gets the same value. Fix: move `$real` to a private sub at file level (e.g. `_real($what, $path)`) and call it from both `private_locations` and `home_entries`. That gives one realpath-and-refuse rule and leaves the `$detail` text unchanged. What that loses: nothing.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: production code reuses the privacy module's home rule, normaliser and IO helpers; the new test re-creates the installer test harness found in several test files and the shared git helper, and home_entries repeats the realpath closure beside it
```