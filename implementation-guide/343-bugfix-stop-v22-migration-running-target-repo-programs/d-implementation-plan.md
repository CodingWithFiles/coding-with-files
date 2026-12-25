# Stop v2.2 migration running target repo programs - Implementation Plan
**Task**: 343 (bugfix)

## Task Reference
- **Tracker ID**: internal-343
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/343-stop-v22-migration-running-target-repo-programs
- **Template Version**: 2.2

## Goal
Implement Stop v2.2 migration running target repo programs following the approved design and requirements.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends `Efficient` (one more set-up step and more files hashed) and a little `Useful` (a task holding a converted file must be excluded) to buy `Correct`
- **Expected size**: 210
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` - the private git directory, the dirty check, the unreadable exit, messages and help
- `.cwf/lib/CWF/Common.pm` - `status_records` takes an optional submodule setting, `none` by default

### Supporting Changes
- `t/migrate-v21-to-v22.t` - tests for each requirement (see e-)
- `.cwf/scripts/command-helpers/cwf-history-scrub` - usage text and header comment: trust (D4)
- `INSTALL.md` - the migration's new refusals; trust in a local source
- `docs/conventions/perl.md` - the exception for a repository that is not trusted
- `.cwf/security/script-hashes.json` - the recorded sums of the two scripts and the module, in the same commit

## Implementation Steps
### Step 1: Failing tests
- [ ] Add hostile targets to the test file: marker programs behind the monitor, a clean and a process
  filter, a submodule's config and hooks. Each fetch route (`uploadpack`, an alias transport, a bundle)
  gets a target of its own, because the first to run hides the others
- [ ] Two more cases take the setting from the operator: `GIT_COMMON_DIR` set to the target, and a relative
  monitor path in the config of a scratch `HOME`
- [ ] One case runs the migration from another repository whose `status-values` differ from the
  target's: the map of the repository it runs from still counts, as today
- [ ] Add the tests for FR4's rows and FR5's cases, and see those that describe new behaviour fail

### Step 2: The private git directory (D1)
- [ ] Before the first git call, delete the inherited variables in `@CWF::Common::GIT_LOCATION_VARS`
- [ ] Ask the target, by `pinned_git` with `rev-parse`, for its top directory, the commit id
  (`--verify --quiet HEAD`, unpeeled), and `--git-path` of `objects`, `index` and `info/exclude`, one
  path a call because a path may hold a newline. Resolve each against the directory asked from
- [ ] Write the private directory with `CWF::IO::write_bytes` in a `File::Temp` directory. Its `config`
  sets `repositoryformatversion`, `bare = false`, an empty `fsmonitor` (an older git would run `false`
  as a program) and, for SHA-256, `objectFormat`. A failure at any part exits with the usage status and
  the cause, before any tree
- [ ] Set the four variables with `local` in the `$git` closure and at the top of `changed_paths`, which
  covers its two direct helper calls. No other code in the process sees them
- [ ] The existing `HEAD^{commit}` check goes through `$git`, so a missing commit gives today's message
- [ ] `owner_confirms` asks the target for `HEAD` again, unpeeled, by `pinned_git`

### Step 3: Unreadable objects (D3)
- [ ] `unreadable($rel)` prints the refusal for the loop's current tree through `tree_line`, then the
  list of task directories that could not be read, if any, then that later trees were not examined, and
  exits `EX_WRITE`. The block that prints that list at the loop's end becomes a sub for both
- [ ] `at_head` calls it when `ls-tree` lists the path or fails; `head_paths` calls it when its listing fails
- [ ] Remove `record_state`'s `ls-tree` and the `git-failed` entry of `%CAUSE`
- [ ] The exit also passes the `eval` in `stopped_elsewhere`. Accept it: its comment says that a failed
  `git status` costs only the hint and that an unreadable object ends the run

### Step 4: The dirty check (D2)
- [ ] `head_paths` reads modes as well (`head_modes`, path to mode; `head_paths` returns its keys in order)
- [ ] In `changed_paths`, sort HEAD's paths into: a submodule, refused by name; a regular file that is one
  on disk too but does not open, refused by name; a symlink outside the phase and review files,
  compared by `readlink`; and the rest, which go to `paths_differing_from_head`. That one already
  handles a path that is missing or has another type
- [ ] Pass `dirty` to `status_records`, with the reason in a comment
- [ ] Skip a ` M` record when HEAD holds the path as a regular file and its bytes are HEAD's. Every other record is treated
  as today, an intent-to-add file included
- [ ] Reword the index-flag note after its opening words, and add the last line about conversions when a
  regular file on disk differs

### Step 5: Text
- [ ] The script's help: what is refused, that the target's config is not read, that git run by
  hand there does read it (D5), and that a relative program path in the operator's own config
  resolves inside the target
- [ ] `cwf-history-scrub` usage and header, `INSTALL.md`, `docs/conventions/perl.md`
- [ ] Rewrite the comments that describe the old behaviour (`changed_paths`, `at_head`, `head_paths`,
  `record_state`, `stopped_elsewhere`, `status_records`)

### Step 6: Validation
- [ ] Restore the recorded modes, refresh the recorded sums, run the whole suite and `cwf-manage validate`
- [ ] Run the final marker tests against the script as it was before this task: each marker except the
  hooks' must fire in at least one of the three kinds of run

## Code Changes
### Before
```perl
my $git = sub { pinned_git($top, @_) };

my ($records, $why) = CWF::Common::status_records({ chdir => $top }, ['--no-replace-objects'],
                                                  "$base_rel/$tree/");
```

### After
```perl
# git with a config of ours: %own names the private directory and the target's
# work tree, objects and index. Local to each call: the helpers that look up the
# project's config by git must not see them.
my $git = sub { local @ENV{ keys %own } = values %own; pinned_git($top, @_) };

local @ENV{ keys %own } = values %own;    # first line of changed_paths
my ($records, $why) = CWF::Common::status_records({ chdir => $top }, ['--no-replace-objects'],
                                                  "$base_rel/$tree/", 'dirty');
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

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
Carried out as planned, except that the tests were written after the code. 265 production edit-lines against 210.

## Lessons Learned
A variable that redirects git must be set for single calls: the project-config lookup uses git too.
