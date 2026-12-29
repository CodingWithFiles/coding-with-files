# Keep deny rules and sandbox settings on update - Testing Plan
**Task**: 352 (bugfix)

## Task Reference
- **Tracker ID**: internal-352
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/352-keep-deny-rules-and-sandbox-settings-on-update
- **Template Version**: 2.2

## Goal
Show that a merge keeps what the user wrote, still removes what CwF wrote, and says what it removes or changes.

## Test Strategy
- **The merge script** (`t/cwf-claude-settings-merge.t`): each case runs the real script in a scratch project. Where a last record is needed, the project is a repository with real commits, the user's git configuration shut out.
- **The whole route** (by hand in g-): install, init's merge and update on a scratch project, as Task 351 did when it found the fault.

The cases for the fault are run against the present script first, and must fail there.

### Test Coverage Targets
- Every row of b-'s table, each of its limits, and AC1 to AC10
- Every line of c-'s output, in both the normal and the dry run

## Test Cases
### Functional Test Cases
"Own rules" means `Read(./.env)`, a whole set for a path CwF never listed, and the `sandbox` key `network`.

- **TC-1** (AC1, AC6): *Given* the feature never on, and in turn own rules, `sandbox.enabled` alone, and the two keys with a whole set; the settings file committed and not. *When* merged twice. *Then* every entry stays, in order; the second run changes no byte; no new line is printed, except the line for kept keys in the last case.
- **TC-2** (AC2): *Given* own rules and the feature on, merged and committed. *When* merged again, then turned off and merged. *Then* own rules survive both.
- **TC-3** (AC3): *Given* the feature on with two paths, merged and committed. *When* one path leaves the list, or the feature is turned off, with that change committed before the merge and not. *Then* only that path's set goes, or both sets, the two keys and the emptied objects go; each removed entry is printed once.
- **TC-4** (AC3): as TC-3's turning off, *given* the block and denies in the order that release v1.1.257 wrote them; an empty list; and a non-ASCII path, which is also printed readably.
- **TC-5** (AC3): *Given* one path, committed. *When* it leaves the list while the feature stays on. *Then* no empty `filesystem` or `denyRead` stays. *When* instead `p` becomes `p/**`. *Then* the rule they share is neither printed nor moved.
- **TC-6** (AC4): *Given* the user's `Read(~/.ssh)` and `enabled: true`, then the feature on with that path, merged and committed, then off and merged. *Then* both are removed and named. *When* both files are committed and the same entries, and then a whole set with both keys, are put back. *Then* they survive a merge, uncommitted and committed.
- **TC-7** (AC5): *Given* the feature off and both keys in the file, in each of AC5's four cases. *Then* the keys and sets stay, and the line for kept keys is printed.
- **TC-8** (b-'s limit): *Given* the feature on and merged but not committed. *When* a path leaves the list. *Then* its set stays. *When* the file is restored to its committed form and merged. *Then* only the present list is there.
- **TC-9** (AC7): *Given* a listed path with a newline and a control character. *Then* its removal prints as one escaped line; under `--dry-run` each line of TC-3 reads "would", and the file is unchanged.
- **TC-10** (AC8): *Given* `failIfUnavailable: false` by hand and the feature on. *Then* the knob's value is written and the change printed; a second run prints none.
- **TC-11** (AC9): *Given* in turn a `sandbox`, `filesystem` or `denyRead` of the wrong type, and a last record that says on. *When* the feature is off. *Then* the value stays, and the denies of the set still go. *When* it is on. *Then* the error names the key and the file is unchanged.
- **TC-12** (b-'s table): *Given* a committed `cwf-project.json` that does not parse, or whose `sandbox` or list has the wrong type; a committed settings file likewise. *Then* it counts as no record: nothing is removed, and no Perl warning is printed.
- **TC-13**: the trust-file denies are present, once each, after every case above that writes; the retired ones go, as the present TC-6c shows.

### By hand, in g-
- **TC-14** (AC1): Task 351's reproduction, through `install.bash`, init's merge and `cwf-manage update`, with own rules and with the two keys and a whole set.
- **TC-15** (AC10): each statement in the two documents about what is kept, removed or printed, checked against a case above.

### Non-Functional Test Cases
- **Regression**: the whole suite, and `cwf-manage validate`
- **Security**: TC-7's case with git's location variables, and TC-9's escaping

## Test Environment
Scratch projects under the test's own temporary directory. No network, no database.

## Validation Criteria
- [x] TC-1 to TC-15 pass
- [x] The cases for the fault fail on the script as it was
- [x] The whole suite passes, and `cwf-manage validate` is clean

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-15 pass.

## Lessons Learned
Cases by mistyped value should cover each key, not only the objects that hold them.
