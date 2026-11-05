<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 303.1.2
     Window start: 1957566bc0ea412e725338f2020f09500839533b   Run key: 1957566bc0ea-1792086202
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Misalignment review: changeset, implementation-exec, Task 303.1.2 (fix round 3)

**The alignment set is degraded.** Its header shows `defects: 1`: the `applies-when` text for `central-template-pool` is truncated. This changeset touches no templates and no phase sets, so I don't think anything was missed through it. For that entry, though, the set is known to be incomplete.

**What I checked.** I read the changeset and the prior misalignment report (run key 1720ad1fa139-1792084957; its marker names this lens). I then used grep to check four things in `t/` and `.cwf/lib`:
- whether any `t/` file that lost `use CWF::IO ()` still calls `CWF::IO::`;
- which helpers `CWFTest::Fixtures` already provides;
- existing dev/ino comparisons and ENOENT presence checks;
- other places that test for the `not-container` reason.

**Last round's findings: all fixed.**
- The dead `$dir` line is gone from all three test writers. The leftover `mkdir` in `cwf-detect-merges.t` is also gone, since `Fixtures::write_file` already creates the parent directory.
- Unused `use CWF::IO ()` imports were removed from about 35 files. None of them still call `CWF::IO::`. The three remaining importers that never write `CWF::IO::` import `run_quiet` (or test the module itself) and use it.
- `v22-rounds.t` `slurp` now calls `must_read_text`.
- `status-terminality.t` now imports Fixtures at the top of the file.
- `closure-gate.t` dropped its duplicate `slurp_lines` in favour of the file's own `slurp`.

**Production code checked, no issues:**
- `.cwf/docs/conventions/hash-updates.md` applies. All five changed shipped modules have their `script-hashes.json` entries updated in the same change: IO, ActiveHours, Validate::Security, Versioning and WorkflowFiles.
- `docs/conventions/perl.md` applies. There are no new backticks and no non-core modules (`Carp` is core).
- `config_file_present` now treats only ENOENT as "no file" (`lstat || !$!{ENOENT}`). That matches the pattern already used in `CWF::TaskState` (around line 3523) and `CWF::Validate::Workflow`.
- `trunk_ref` now relies on `read_json`'s `absent` reason instead of checking presence first, as the other converted reads do.
- The dev/ino check in ActiveHours has no shared helper it should have used. `CWF::DirWalk` compares inline too, though with literal indices rather than named ones; that difference doesn't matter.

### Findings (minor, advisory)

1. **The new hook test builds its git repo by hand instead of using the Fixtures helpers** (R3).
   - Where: `/home/matt/repo/coding-with-files/t/status-terminality.t:97-102`.
   - What: a new `$setup` closure runs `git init`, an empty commit, `git add` and a second commit, passing user identity with `-c` flags, and dies if any step fails.
   - What already exists: `CWFTest::Fixtures::create_git_repo` does the init, identity config and first commit. `CWFTest::Fixtures::commit_all` stages, commits (`--allow-empty`) and dies on failure. Its own header says "Call under isolate_git", which this subtest already does. Over 40 test files use these helpers.
2. **A third inline copy of the "valid JSON, wrong shape" check** (R3).
   - Where: `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Security.pm:436` adds `defined $data || $why eq 'not-container'`.
   - Existing copies: the same expression is in `Versioning.pm:106` and `scripts/command-helpers/best-practice-resolve:210`, with a variant at `GitHooks.pm:156`.
   - Suggested fix: `CWF::IO` already sorts read reasons with `is_content_fault`. A matching predicate there would give the three callers one shared test.
3. **Nit: a leftover blank line.** `/home/matt/repo/coding-with-files/t/closure-gate.t:129-130` has two blank lines where `slurp_lines` was removed.

```cwf-review
state: findings
summary: last round's test leftovers are all fixed; minor: the new hook test builds its git repo by hand instead of the Fixtures create_git_repo/commit_all helpers, the install-manifest check adds a third inline copy of the JSON wrong-shape test, and a double blank line is left in closure-gate.t
```