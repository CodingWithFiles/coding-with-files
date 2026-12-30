# Keep reviewers read-only after a manual install - Testing Plan
**Task**: 353 (bugfix)

## Task Reference
- **Tracker ID**: internal-353
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/353-keep-reviewers-read-only-after-a-manual-install
- **Template Version**: 2.2

## Goal
Show that CwF's reviewers are limited however CwF was installed, that a user's own list is followed and never changed unasked, and that the merge does what the offer says and nothing more.

## Test Strategy
### Test Levels
- **Unit**: `with_shipped`, `load` and `verdict` in `AgentScope.pm`; the TrustFiles rule; the grants
- **Integration**: the hook as a process over real files, the seeder in a scratch repository with its own home directory, the installer from a scratch upstream
- **Regression**: the whole suite; today's cases for the old behaviour, changed to the new outcome
- **By hand**: the two manual methods as `INSTALL.md` gives them

### Test Coverage Targets
- Each acceptance criterion of b- has at least one case
- Each state of a layer file (absent, no list, a list, an empty list, all disabled, unusable, `rules` not a list) is tested in the check, the comparison and the merge

## Test Cases
Every case has a home directory of its own. "A call off the list" is one that no shipped permit admits.

### The check (`t/pretooluse-bash-tool-check-compose.t`, `t/tool-check-compose.t`, `t/tool-check-layer.t`)
- **TC-1** (AC1, AC2): *Given* a home directory with no CwF files, and again `HOME` unset; *when* a `cwf-` agent makes a call off the list and one on it; *then* the first is refused and the second gets no answer
- **TC-2** (AC3): *Given* no list, and `activation` as `off`, then `observe`, in the user's file, and the same in the project's untracked file; *then* `off` answers nothing, `observe` answers nothing and records the refusal, and with the key at `enforce` or absent the shipped list decides
- **TC-3** (AC3): *Given* only a tracked file, that names one shipped permit, one of its own, or nothing; *then* the first narrows the list, and the other two leave it whole
- **TC-4** (AC4): *Given* a list in the user's file; *then* it admits its own permit and no shipped one. *Given* the project's untracked file that adds one, replaces one and disables one, over that list and again over the shipped one; *then* exactly those three differ
- **TC-5** (AC5): *Given* an empty list, one with every permit disabled, one whose patterns all fail the check, and each unusable state; *then* every judged call is refused. So it is when the tracked file leaves only a permit whose pattern fails. The reason names no file and no way to lift the limit
- **TC-6** (AC6): *Given* each of those files, and none; *when* the main agent or an agent of another name calls; *then* there is no answer
- **TC-7** (AC7): `--check` with no file prints the shipped layer with its path, and the five permits, with nothing on standard error. With nothing enabled it prints "NOTHING ENABLED" and each file that has a list, the tracked one included, and exits 1, under `enforce` and `observe`; under `off` it does not. It does not also print the "to change this" block. A disabled shipped permit gets no "STALE DISABLE" line, and a disabled unknown one does

### The seeder (`t/tool-check-seed.t`)
- **TC-8** (AC9): *Given* the file that AC9 describes; *when* the comparison runs; *then* it names the first two and the fifth, each in its line, and not the user's own; the file is unchanged. After the merge those three are as shipped, the rest is equal as data, and the mode is 0600. The comparison then prints nothing, and a second merge changes no byte
- **TC-9** (AC10): *Given* a missing permit disabled, and a changed one renamed beside its disabled shipped name; *then* neither is named or merged, and through the hook the renamed one admits its call and the shipped ones do not
- **TC-10** (AC9): merge and comparison with no file, and with a file that only has `activation`: nothing written, exit 0. The merge says that the shipped list is in force
- **TC-11** (AC12): the merge under `sudo`, with a home directory that others can write to, with a directory on the way that is a symlink or that others can read, with each unusable state, with `rules` that is not a list, with a file changed between its two reads, and with a result over the limit: non-zero, the reason on standard error, the file byte for byte as it was. The refusal of a directory says what to do
- **TC-12** (AC13): the comparison with an unusable file and with `rules` that is not a list says that calls are refused; under `sudo` it prints one line; each exits 0
- **TC-13**: a list from which nothing is in force gets its line, also when all five shipped permits are disabled; not under `off` or `observe`
- **TC-14**: an id that is in the file twice ends up there once
- **TC-15**: the version text for a release version, a full commit id, no record, an odd record, and a record that holds other text, which is not printed
- **TC-16**: `seed-agent-scope` with a file there exits 3 and prints the offer; with `rules` that is not a list it exits 3, says that calls are refused, and offers no merge (changed after f-'s review)

### The controls (`t/trust-files.t`, `t/cwf-claude-settings-merge.t`)
- **TC-17** (AC14): a call that names the merge is refused, by the main agent and by a `cwf-` one, quoted in pieces too. One that names the comparison is not
- **TC-18** (AC14): the generated grants hold `seed`, `on`, `off` and the comparison, and neither the merge, nor `seed-agent-scope`, nor the broad form

### The installer (`t/install-bash-reinstall.t`)
- **TC-19** (AC11, AC1): an install, and a second one, on an empty home directory write nothing there and print nothing on the limit. The installed hook then refuses a call off the list
- **TC-20** (AC9, AC13): an install and an update with the file of TC-8 name the three permits, with the version, the command and how to decline. With an unusable file, and under `sudo`, each says so and completes
- **TC-21**: a helper that exits 2 and one that is not there give the one warning, without the helper's own text; any other status gives the other warning; each time the install completes and records its version
- **TC-22** (AC8): no document, skill or message says that there is no limit without the file: a search for the phrases that Step 7 of d- lists, each hit read

### By hand
- **TC-23** (AC1, AC2): each manual method of `INSTALL.md` with an empty home directory, then `/cwf-init`'s settings step, then a call off the list and one on it through the installed hook; and the same in a clone of that project

### Non-functional
None in b-. The hook's own time tests stay green with one more merge of five permits.

## Test Environment
- Scratch directories only. No case reads or writes the real home directory, except the existing one that compares its file with the check's own lint and skips when there is none
- Cases on file modes need a user who is not root, as today's do

## Validation Criteria
- [x] The cases for the fault (TC-1, TC-5, TC-19, TC-23) fail on the code before this task
- [x] Every case passes, the whole suite passes, and `cwf-manage validate` is clean

## Decomposition Check
No signal triggered.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-23 pass. TC-16 changed after f-'s review.

## Lessons Learned
Name each state of a file once, and test every command against all of them.
