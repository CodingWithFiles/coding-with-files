# Keep deny rules and sandbox settings on update - Implementation Plan
**Task**: 352 (bugfix)

## Task Reference
- **Tracker ID**: internal-352
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/352-keep-deny-rules-and-sandbox-settings-on-update
- **Template Version**: 2.2

## Goal
Make the settings merge remove only what git shows CwF wrote, and print what it removes or changes.

## Trade-offs
- **Spends / buys**: Efficient for Correct. The script grows, and a merge makes three git reads; a user's own protections survive it.
- **Expected size**: about 100 lines of code net, 250 of tests, 30 of documents
- **Existing code (from a-)**: see c-

## Planned Subtasks
none

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/cwf-claude-settings-merge` - the record, the removal, the output
- `t/cwf-claude-settings-merge.t` - the cases in e-, and TC-6 changed to fit

### Supporting Changes
- `.cwf/security/script-hashes.json` - the script's `sha256`, in the same commit
- `.cwf/docs/sandboxing.md` - who owns what, both files committed together, the limits and the way out of them
- `INSTALL.md` - the update's staging step, and one sentence on what a merge does to the settings file

- **Deletes**: is_cwf_owned_deny, TRUST_FILE_DENY

## Implementation Steps
### Step 1: Tests first
- [x] Make the fixture a repository with what `CWFTest::Fixtures` has: `isolate_git` under a local environment, `git_must`, and `commit_all` where every file goes in
- [x] Write the cases in e-, and see the ones for the fault fail on the present script
- [x] TC-6: commit after each merge, so that it keeps its outcome; the form with no commit becomes its own case, with entries kept

### Step 2: The record
- [x] Decode through `CWF::IO::decode_json_text`, in `read_latin1_json` too: given bytes, it yields one character per octet. It returns its error instead of dying, needs list context, and refuses a top level that is neither an object nor an array
- [x] Add `set_of($path)`: the two rules for a path, in one place, for the record, the removal and the writing
- [x] Add `last_sandbox_record()`, per c- Data Flow steps 1 and 2:
  - `local` the environment without `@CWF::Common::GIT_LOCATION_VARS`, as `CWF::Common::head_commit` does
  - check the commit against `$CWF::Common::REV_RE` before using it
  - test each level's type before reading into it, so that an odd file means no record and never a Perl error
  - return an array reference, or undef

### Step 3: The merge
- [x] `reconcile_sandbox`: rewrite per c- Data Flow steps 3 to 6. It returns the lines to print, and the main part prints the count from the list
  - with the feature on, check the types before anything else
  - an entry is compared as a string, and only if it is one
  - an entry that a path on the current list still wants stays where it is, unprinted: `p` and `p/**` share a rule
  - an entry present more than once is removed everywhere and printed once
  - a path listed twice is written once
- [x] `reconcile_trust_denies`: filter out the retired denies, then add what is missing. Delete `is_cwf_owned_deny` and `%TRUST_FILE_DENY`
- [x] Rewrite the comments on both, and the script's header where it says that user entries are preserved

### Step 4: The output
- [x] Print the lines of c- "Output" after the existing ones, in both the normal and the dry run. The `sandbox: on` line gains its second half
- [x] Show a value from the file through one small function: `utf8::downgrade` where it can be, then `display()`. A changed key's old value is shown as JSON

### Step 5: Documents
- [x] `.cwf/docs/sandboxing.md`: replace the paragraph that calls the region CwF-owned and the `enabled` bullet's claim that turning off removes everything; say that other `sandbox` keys, `allowRead` among them, are kept and can weaken the feature; correct the advice on narrowing a default
- [x] `INSTALL.md`: stage `implementation-guide/cwf-project.json` in a block of its own after the update's, saying why. It is the user's file, not one the update changes, so it must stay out of the list that the undo sections revert
- [x] Search the documents, skills and templates for other statements of the old rule, and correct them

### Step 6: Validation
- [x] Refresh the hash, run `cwf-manage validate`, then the whole test suite
- [x] Run Task 351's reproduction again: a scratch project with its own rules, through install, init's merge and update

## Code Changes
See c- for the data flow and the output; the code follows it.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
All steps are in scope; none is deferred.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All steps done; the one deviation is in `f-`. `set_of` is named `path_rules`.

## Lessons Learned
Give the expected size as one whole number, or the comparison in g- cannot be made.
