# Review changeset can miss a hidden submodule - Design
**Task**: 335 (bugfix)

## Task Reference
- **Tracker ID**: internal-335
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/335-review-changeset-can-miss-a-hidden-submodule
- **Template Version**: 2.2

## Goal
Make every git call that review and closure depend on see a submodule as git shows it with no
ignore setting, with one rule in one place.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- `security-review-changeset`: changes. Its two git adapters stay as they are and get the rule
  from the function they call. One diff that goes round them moves onto that function (Simple,
  one fewer route). A v2.1 round gains the FR5 stop.
- `.cwf/lib/CWF/Seal.pm`: changes. `_git` stays as it is and gets the rule the same way. It
  gains two small functions: the FR5 check and the advice.
- "any other helper found to feed a gate":
  - `.cwf/lib/CWF/Common.pm`, `capture_git`: changes. It is where the rule goes (D1).
    `status_records`, in the same file: changes (D3).
  - `cwf-seal`: changes. Its diff moves onto `capture_git`, and it gains the FR5 stop.
  - `cwf-manage`, `dirty_records`: changes (D3).
- `docs/conventions/perl.md`, "Capturing git": changes. One sentence says that `capture_git`
  adds the option, and that a caller's own value wins.
- Tests under `t/`: stay, with no expectation changed (AC3). New cases are added.

### D1: one rule, in `CWF::Common::capture_git`
- **Decision**: when the git command is `diff`, `diff-tree`, `diff-index`, `diff-files`, `log` or
  `show`, `capture_git` puts `--ignore-submodules=untracked` directly after the command's name.
  It finds the name by stepping over git's own options before it, with the value of each that
  takes one as a separate word (`-c`, `-C`, `--git-dir`, `--work-tree`, `--namespace`).
- **Rationale**: `Seal::_git`, both adapters in the changeset helper, `Upstream`, `pinned_git`
  and every other captured git call already end here. So a later call gets the rule without its
  author knowing about it, which answers a-'s fourth open decision and NFR3.
- **A caller's own value wins**, as git obeys the last one given (probed). `cwf-privgrep` keeps
  its `none`, and the FR5 check can ask for `dirty`.
- **Trade-offs**: calls that never needed the rule get it too (Simple, a little: a reader of a
  trace sees one more option). It cannot change their answers, because `untracked` is what git
  does when nothing is set (FR2). It was accepted, and changed nothing, on `log --format`,
  `log -p --follow`, `log -S`, `show <blob>`, `diff --no-index` and `diff-tree --stdin` (probed).
- **Rejected**: the option at each call (about 15 places; the next call would miss it), and one
  copy in each wrapper (four copies of the same step-over logic).

### D2: calls that go round it
- `cwf-seal:67`, `system('git', 'diff', '--cached', '--quiet')`: calls
  `CWF::Common::capture_git` and reads the exit code. 0 is "nothing to commit", 1 goes on, and
  anything else prints a `cwf-seal:` message with git's failure and exits 1, where today it goes
  on to the commit (Correct). It carries `-z`: that changes nothing under `--quiet`, but
  `validate` flags a captured `diff` without it.
- `security-review-changeset:698`, `run_quiet(... 'diff', '--quiet', 'HEAD')`: the same function,
  by its full name, as the file's own `capture_git` would exit on a dirty tree. It keeps
  `@NO_HOOKS`, git's messages are still dropped, and the answer is still for information only.
- `git commit` compares the index itself. It commits a hidden move that is staged (probed), so
  it needs nothing.

### D3: `git status`
- `status` is left out of D1. Its default lists an untracked-only submodule, except with
  `--untracked-files=no`, where it does not. No single value matches both.
- The two that feed a refusal both use `--untracked-files=all`, whose default equals `none`
  (probed), so each carries `--ignore-submodules=none` itself: `status_records` (task deletion,
  the squash guard, the format migration) and `cwf-manage`'s check before an update.

### D4: a submodule git would not stage (FR5)
- git's source (master, `skip_submodule` in `read-cache.c`): a tracked path that is now a
  submodule on disk is skipped, with exit 0, when its `ignore` is `all`: one that was moved, or
  one that replaces a tracked file (found by f-'s review). Removals and new submodules are
  staged. `git add -f -- <path>` stages it.
- **Decision**: after staging, ask what is still moved:
  `git diff --raw -z --no-renames --ignore-submodules=dirty` of the index against the working
  tree, read in pairs as `bookkeeping_offenders` does, keeping entries whose new side is a
  submodule (mode 160000). One function, `CWF::Seal::submodule_refusal($root, $outcome, @specs)`,
  through `_git` with the caller's index, returns the refusal or `''`. `dirty` leaves out edited
  submodules and does not look inside them.
- `cwf-seal work` asks over the paths that phase commits plus any `--add` paths, each of those as
  `:(literal)<path>` because `stage` adds them as literal names, right after staging and
  before "nothing to commit". A planning phase commits only its phase files, so a submodule
  elsewhere is not its business. On a stop, the rest stays staged and nothing is committed;
  running it again is safe.
- A v2.1 round asks once the exclusion rules are known and before they reset anything, over
  `:(top)` and the active rules' own exclude specs. A submodule behind a sandbox mount is no
  longer a directory, so its new side is not a submodule (probed). A round with a
  seal chain does not ask: `changed_since` has already refused.
- Both stops, and a failure of the check itself, come from inside an `eval` and exit 1. In the
  changeset helper a bare `die` could exit with a number that means something else there.
- **Trade-offs**: one more git call in each (Efficient, a little; NFR1 allows it).
- **Rejected**: staging it with `-f` for the user. That overrides their setting in the
  repository's index, and has to be done path by path.

### D5: advice that works (NFR2)
- `CWF::Seal::submodule_advice($root, @paths)` returns nothing unless one of the paths is a
  submodule on disk: not a symlink, and holding a `.git` entry. No git call. The text: for a
  submodule, commit or put away the edits inside it; if its new commit is still not taken, run
  `git add -f -- <path>`.
- Each caller adds its own last step: `cwf-seal work` for a v2.2 task, "run this again" for a
  v2.1 round. `cwf-seal work` refuses a v2.1 task, and that round reads the user's index, so
  the staged submodule is already in it.
- `<path>` is printed as that placeholder, never filled in, so a path from the repository cannot
  become part of a command someone runs. The refusal names the path already, through
  `CWF::Common::printable`.
- Used by the round's `uncommitted` refusal, the closure gate's "commit it" route and both D4
  stops. A removed submodule gets the plain advice, which works for it.

### D6: programs in a submodule's own config (NFR4)
- **Accepted, not limited.** Comparing with the working tree now runs a clean filter or
  `core.fsmonitor` program set in the config of a submodule that `all` or `dirty` had kept git
  out of. Three reasons:
  - It is what happens today for every user with no setting.
  - That config is in `.git/modules` or the submodule's `.git`, not in tracked content, so a
    clone or a pull cannot bring it. Whoever can write it can run programs already.
  - `-c core.fsmonitor=false` would stop one of the two and suggest both were covered.
- **Trade-off**: Correct on the review side (much more) against a narrow local exposure.

### Seals already made
As b- settles it: nothing is rewritten or searched for. The changelog command lists each commit
that added, moved or removed a submodule, on any branch, and nothing else (probed):
`git log --all -m --oneline --raw --ignore-submodules=none -G'^Subproject commit '`

## System Design
### Component Overview
- **`CWF::Common::capture_git`**: adds the rule to the commands that compare content.
- **`CWF::Seal::submodule_refusal`**: why to stop after staging, or nothing.
- **`CWF::Seal::submodule_advice`**: what to do about a submodule in a refusal, or nothing.
- **`cwf-seal work`, `security-review-changeset`**: print the refusal and stop.

### Data Flow
1. `cwf-seal work`: stage → `submodule_refusal` → stop and name them, or go on → is anything
   staged → commit.
2. v2.2 round: `changed_since` (rule from D1) → `uncommitted` refusal with D5's advice, or the
   changeset, list and count, all under D1.
3. v2.1 round: stage into the private index → rules → `submodule_refusal` → stop, or go on.
4. Closing: the gate and the commit hook read through `Seal::_git`, so under D1.

### Every call accounted for (FR3)
What each does when git fails is unchanged unless stated. None retries without the option.

| Call | Feeds | Decision | When git fails |
|---|---|---|---|
| `Seal.pm` 335 `log --name-only`, 419 and 606 `diff-tree`, 748 and 763 `diff`, 877–878 `diff` | seals, squash, gate | D1 | `_git` dies; callers refuse |
| `Seal.pm` 1053, 1155 `diff --cached` | commit hook | D1 | dies; the commit is refused |
| other `log` in `Seal.pm` (395, 562, 587, 601, 814, 1325) | seals | unaffected: they read messages and ids | dies |
| `security-review-changeset` 739 `diff` | masked paths | D1 | exit 1 |
| 753, 756 `add` | changeset | unchanged; D4 checks what it left | exit 1 |
| 1014, 2188, 2726, 2835 `diff` | body, list, count | D1 | exit 1, or as today for the soft ones |
| 1476 `diff-tree`, 792 `diff` | earlier anchor, disclosure | D1 | declined or left out, as today |
| 698 `diff --quiet` | a note in the output | D2 | note left out |
| 821 `reset` | exclusions | unaffected: it resets a hidden move (probed) | exit 1 |
| `cwf-seal` 62, 65 `add` | sealed work | unchanged; D4 checks | exit 1 |
| `cwf-seal` 67 `diff --quiet` | sealed work | D2 | stops (new) |
| `cwf-checkpoint-commit` 160, 188, 213, 224 `add` | closing | unaffected: they name phase files and review records | as today |
| `Upstream.pm` 150 `diff-tree` | exclusions | D1 | the class is held back |
| 2057 `log -1 -- <phase file>` | `--measure`'s end commit | unaffected: it picks a commit | exit 1 |
| `Common.pm` 348 `status` | delete, squash guard, format migration | D3 | callers refuse |
| `PhaseSetHistory.pm` 508, through the same function | review records | unaffected: keeps record names only | refuses |
| `cwf-manage` 232 `status` | update refusal | D3 | stops |
| `cwf-privgrep` 668, 731 | privacy check | already `none` (Task 332) | dies |

The rest, one line per file:
- `alignment-resolve` 556, 580 `diff`: D1; choose which conventions reviewers are given.
- `plan-round-resolve` 671, 700, 1009 `log`, 793 `diff --no-index`: D1; about single files.
- `PhaseSetHistory.pm` `log`, `status-aggregator-v2.1` `log`, `cwf-history-scrub` 1321
  `diff-index`: D1; limited to CwF's own files.
- `stop-stale-status-detector` `diff`: D1; phase files only.
- `stop-uncommitted-changes-warning` `status`: unaffected; phase files only.
- `TaskStack.pm` 635 `status`: unchanged. It lists changed files after a refused checkout, for
  information, and may leave out a hidden submodule.
- `cwf-detect-merges`, `cwf-active-hours`, `cwf-checkpoint-commit` 244, `TaskState.pm` 3031 and
  `.cwf/scripts/command-helpers/task-workflow.d/delete` 314 `log`: unaffected; they read ids,
  dates and subjects.
- `cwf-apply-artefacts` 430 `diff --no-index`: unaffected; compares two files.
- `ArtefactHelpers.pm`, `Privacy.pm`, `cwf-manage` 1041 `add`: unaffected; name their own files.

## Interface Design
- `capture_git(\%opt, @args)`: the same contract. Its comment says which commands get the option.
- `CWF::Seal::submodule_refusal($root, $outcome, @specs)` → the refusal text, or `''` to go on.
  A check that could not run is a refusal too; it does not die. The caller must stop on any text.
- `CWF::Seal::submodule_advice($root, @paths)` → text to add to a refusal, or `''`.
- Both new stops show paths through `CWF::Common::printable`.
- No new option, configuration or file.

## Constraints
- The option comes directly after the command's name, never at the end, where it would follow a
  `--` and be read as a path.
- `%GIT_Z_CALL_EXEMPT` matches the changeset body call's text. That text does not change.
- Line numbers above are those of the code before the fix.
- Expected size: about 40 net production lines, b-'s goal.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: no
- [ ] **People**: no
- [ ] **Complexity**: no
- [ ] **Risk**: no
- [ ] **Independence**: no

No signals, so no subtasks.

## Validation
- [ ] Design review completed
- [x] Git behaviour the design relies on is probed (git 2.43.0) or read from git's source (D4)
- [x] Every call in FR3's terms has a row or a line

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed, with D4 corrected in f-: git also skips a file replaced by a submodule.

## Lessons Learned
D4 paraphrased git's source and lost a case. Quote such a condition as it is written.
