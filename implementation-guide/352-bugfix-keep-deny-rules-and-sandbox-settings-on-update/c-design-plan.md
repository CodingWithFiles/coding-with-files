# Keep deny rules and sandbox settings on update - Design
**Task**: 352 (bugfix)

## Task Reference
- **Tracker ID**: internal-352
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/352-keep-deny-rules-and-sandbox-settings-on-update
- **Template Version**: 2.2

## Goal
Say how the settings merge learns from git what CwF wrote, and what it then removes, keeps and prints.

## Key Decisions
### Existing code (from a-)
- `cwf-claude-settings-merge`: changes. `reconcile_sandbox` stops clearing by shape. `is_cwf_owned_deny` goes, and the comments that state the old rule are rewritten
- `t/cwf-claude-settings-merge.t`: changes. The sandbox cases need a repository with commits. The one that turns the feature on and off with no commit between changes its outcome, and gets a committed twin; the case that an identical user entry goes when the feature is off keeps its outcome
- `.cwf/docs/sandboxing.md` and `INSTALL.md`: change (FR5)
- the script's recorded hash: changes with the script, in the same commit

### D1: git is the record
- **Decision**: find the last commit, reachable from `HEAD`, that changed `.claude/settings.json`, and read two files from it: `cwf-project.json`, which says what the feature was set to write, and the settings file itself, which says whether that was written. An entry is CwF's only if both agree. Nothing is written anywhere to keep the record.
- **Rationale**: the owner's proposal. Both files are tracked, so their history already says what CwF wrote, for installs made before this fix too. Once a removal is committed in both files, the record no longer names the entry, so one put back by hand is safe from then on. With only the settings file committed, it is safe until that file is committed again (b-'s limits).
- **Why that commit and not `HEAD`**: a user may turn the feature off, commit, and update later; the update asks for a clean tree. `HEAD` would then say off while CwF's entries are still in the file.
- **Why not "was it ever on"**: a project that once had the feature would lose a hand-written entry at every merge from then on.
- **Why both files**: `cwf-project.json` alone says what was asked for. A user who turned the feature on, never merged, and turned it off again would lose entries of their own.
- **Trade-offs**: Correct over Efficient, by about 3×: three git reads per merge, on a command that runs a few times in a project's life. Useful over Correct in one place: entries never committed are kept where today they are cleared (b-'s limits). A record file would close that gap, and would have to be kept, tracked and explained.

### D2: entries are judged one by one
- **Decision**: a path is on the record only if its whole set is in the committed settings. Each of its three entries is then CwF's in the present file, wherever it stands. A path not on the record is never touched.
- **Rationale**: the record says what was written, so the shape of the present file no longer has to. A set half deleted since is cleaned up too; one half deleted and then committed is kept.

### D3: a changed value is printed, a new one is not
- **Decision**: with the feature on, the merge prints a line when `enabled` or `failIfUnavailable` was in the file with another value. Adding what was missing stays covered by the existing `sandbox: on` line.

### D4: other readers of the file
- `denies_trusted` in `CWF::Privacy` trusts the acceptance ledger only with the sandbox enabled. A user's own `enabled: true` now survives a merge, so it counts there. That is right: the sandbox is on, and the function already accepts the same setting from `settings.local.json`. No change.

## System Design
### Component Overview
- **`last_sandbox_record`** (new, in the merge script): returns an array reference of the paths CwF had written, empty when the feature was on with none, and undef when there is no record that it wrote anything
- **`reconcile_sandbox`** (changed): takes that record, edits the settings, and returns the lines to print
- **`reconcile_trust_denies`** (changed): removes the retired denies, then adds what is missing, as it does now. Nothing clears the others any more, so nothing has to put them back

### Data Flow
1. Find the commit: `git rev-list -1 HEAD -- .claude/settings.json`. Read the two files with `git cat-file blob <commit>:./<path>`. All go through `CWF::Common::pinned_git`, with git's location variables (`@CWF::Common::GIT_LOCATION_VARS`) removed, so that an inherited `GIT_DIR` cannot bring in another project's record. They are plumbing commands, so no user setting (a pager, a signature check, a text conversion) changes what they do.
2. Decode both as the script decodes its other JSON, one character per octet, by splitting that step out of `read_latin1_json`; decoded otherwise, a non-ASCII path would never match. Any failure, an empty answer, JSON that does not parse, or a value of the wrong type: no record. Otherwise the feature must be `enabled` in the one, and `enabled: true` and `failIfUnavailable` must be in the other. The paths are the strings in `credential-deny-list` whose whole set the committed settings hold.
3. Let the paths to drop be those on the record and not on the current list. With the feature off, the current list is empty.
4. **Feature off, no record or record off**: change nothing.
5. **Otherwise, remove**: take out the dropped paths' entries, then a `denyRead` or `filesystem` that this leaves empty. With the feature off, also take out `failIfUnavailable`, `enabled` if it is true, and a `sandbox` left empty; a value of the wrong type is skipped, and the rest is still done.
6. **Feature on**: the types are checked before step 5, and a wrong one stops the merge with an error. After step 5, set the two keys, and add the current paths' missing entries after what is there.
7. Trust-file denies: the retired ones are removed and missing ones added.
8. With the feature off and both keys still there, add the line for kept keys.

In a shallow clone the oldest commit counts as the last to change every file in it. If that is newer than the real change, the record can say off too early, and entries are kept.

## Interface Design
### Output
On standard output, after the existing summary line. Under `--dry-run` the verb is "would remove" or "would change". A value from the file is turned back into its octets, where it can be, and passes through `display()`; as the script holds it, `display()` would garble a non-ASCII path.
```
[CWF] settings: removed CwF sandbox entry: Read(~/.ssh)
[CWF] settings: removed CwF sandbox entry: sandbox.enabled
[CWF] settings: to keep one of these as your own, commit .claude/settings.json and implementation-guide/cwf-project.json, then add it back to .claude/settings.json
[CWF] settings: changed sandbox.failIfUnavailable from false to true, as implementation-guide/cwf-project.json sets it
[CWF] settings: kept sandbox.enabled and sandbox.failIfUnavailable. If CwF's sandbox feature wrote them, delete them, sandbox.filesystem.denyRead and its Read(...) deny rules by hand
[CWF] sandbox: on (failIfUnavailable=true, 2 credential path(s)); commit .claude/settings.json and implementation-guide/cwf-project.json together, so that CwF can tell its entries from yours
```
The third line is printed once, after the last removal. It asks for the commit first because until then the record still names the entry. The last line exists today and gains its second half.

### Errors
`[CWF] ERROR: .claude/settings.json: sandbox.filesystem must be a JSON object`, and the same for `sandbox` and for `sandbox.filesystem.denyRead` (an array). Exit as for other errors; nothing is written.

## Constraints
- The merge runs from the top of the repository, as its other paths assume
- Core Perl; no new module
- `install.bash`, `/cwf-init` and `cwf-manage update` need no change: all three run this script and show its output

## Decomposition Check
No signal triggered.

## Validation
- [x] Every row of b-'s table and each of its limits has a step above
- [x] The three commands that run the merge show the new lines

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed, but for one decoder; see `f-`.

## Lessons Learned
Reading the last commit of the settings file, not the latest commit, is what lets the change to the config be committed first.
