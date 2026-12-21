# History scan misses reused-content file names - Testing Plan
**Task**: 332 (bugfix)

## Task Reference
- **Tracker ID**: internal-332
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/332-history-scan-misses-reused-content-file-names
- **Template Version**: 2.2

## Goal
Show that each miss in b- is closed, that nothing the scans report now is lost, and what it costs.

## Test Strategy
### Test Levels
- **Command tests**: the scanner is run on throwaway repositories (`t/cwf-privgrep.t`). This is
  where nearly every case sits, as the scanner is one script with one interface.
- **Integration tests**: the commit check on a staged submodule (`t/privacy-commit.t`, which has
  the fixture for it) and `cwf-history-scrub verify` (`t/history-scrub.t`).
- **Regression**: the full suite.
- **Measurement**: one timed comparison on this repository's own history.

### Test Coverage Targets
- Every acceptance criterion of b- has a case or a recorded check, as listed below
- Every place that reads entries from git is exercised: the index listing, a tree listing, the
  staged records, the commit records, a tree a ref names, and a blob a ref names

### Fail first
Each case is run on the unchanged scanner first and must fail for the reason it names. These
pass there and are kept as guards, marked **(guard)** below: a commit record header that cannot
be parsed, a missing blob in the tree and history scans, and the place shown for a file finding.

## Test Cases
### Functional Test Cases
- **TC-1** (AC1): a term in a file name is found when another path has the content
  - **Given**: a clean path and a path whose name holds the term, with the same content, where
    the clean one is met first: in one commit; after a rename; in a tree only a ref names; and
    where a ref whose name holds the term names a blob that a clean path also holds
  - **When**: `history` runs on each
  - **Then**: exit 1, with a finding whose place is that name

- **TC-2** (AC2): content is judged under each path
  - **Given**: content with a finding that is accepted for the first path only; and content a
    rule covers under the second path only. The second path is in a commit, in a tree only a ref
    names, or is a ref's own name
  - **When**: `history` runs, with `--allow-rev HEAD` for the accepted one
  - **Then**: exit 1, with exactly one finding for the second path and none for the first, also
    when a later commit and a ref's tree list the same pair again

- **TC-3** (AC3): a submodule's path name is checked
  - **Given**: a submodule whose path holds the term and whose commit is not in the repository
  - **When**: `staged`, `tree` (index and `HEAD`) and `history` run, the last also with the
    submodule in a tree only a ref names, and after the submodule was updated twice
  - **Then**: exit 1 each time. The finding's place is the masked path followed by `(file name)`,
    and `history` lists it once

- **TC-4** (AC3): no setting hides a submodule
  - **Given**: TC-3's submodule, with `ignore = all` for it in a tracked `.gitmodules`; and with
    `diff.ignoreSubmodules` set to `all`
  - **When**: `staged` and `history` run
  - **Then**: exit 1, as in TC-3

- **TC-5** (AC4): the commit check handles submodules
  - **Given**: a staged submodule with a clean name that is added, updated, or replaces a file
  - **When**: `cwf-privacy-check --staged` runs
  - **Then**: exit 0 each time; and exit 1 for a submodule whose name holds the term

- **TC-6** (AC5): `verify` fails on such a file name
  - **Given**: an origin with a file name that holds the term inside a longer word, which a
    rewrite does not replace, and a clean path with the same content
  - **When**: `cwf-history-scrub rewrite` runs, which ends with `verify`
  - **Then**: exit 1, no success line, and the origin unchanged

- **TC-7** (c- D4): a scan does not depend on the current directory
  - **Given**: a term at the top of the repository, `diff.relative` set, and an acceptance record
  - **When**: `staged`, `tree` (index and `HEAD`) and `history` run in a subdirectory
  - **Then**: each gives the findings it gives at the top; an accepted finding stays accepted; and
    `message FILE` still reads a path relative to the subdirectory

### Non-Functional Test Cases
- **TC-8** (AC8, NFR4): a record that cannot be parsed stops the scan
  - **Given**: a stand-in `git` on `PATH` that passes everything to the real one and alters the
    output of one listing
  - **When**: each is altered in turn: the index listing; a tree listing; a tree only a ref names,
    in `history`; the staged records; a commit record's header **(guard)**; and a commit record
    left with no path
  - **Then**: exit 2, with a message that names the git command and holds no path
- **TC-9** (AC8, NFR5): a file whose blob is missing makes `staged`, `tree` and `history` exit 2
  **(guard)**
- **TC-10** (AC7): no output of TC-1 to TC-8, on either stream, holds the term
- **TC-11** (NFR2): the place of a file finding is the path in `staged` and `tree`, and the path
  with the content's id in `history` **(guard)**
- **TC-12**: a first commit, a bare repository and a repository with no submodule scan as they do
  now **(guard)**
- **TC-13** (AC6): scan time
  - **Given**: this repository's history, a synthetic term list, and the scanner as it was at
    commit `0eceb283`
  - **When**: that scanner and the changed one run `history` one after the other
  - **Then**: the changed one takes at most 10% longer. Both times and both counts of findings are
    recorded, and any difference in the findings is explained. Reading the change shows no git
    process started per entry

## Test Environment
### Setup Requirements
- Throwaway repositories in temporary directories, with the user's git settings shut out, as the
  three test files do now
- Synthetic terms only. No test reads the owner's scanner configuration
- A submodule is staged as an index entry with a made-up commit id, so no second repository is
  needed

### Automation
- `prove`, as for the whole suite: the three files while working, then all of `t/` in parallel
- TC-13 is run once by hand in g-, in the background, as it takes about 11 minutes

## Validation Criteria
- [x] TC-1 to TC-12 pass, and each that is not a guard was seen to fail first
- [x] TC-13 is within its limit
- [x] The full suite passes
- [x] `cwf-manage validate` reports no violation

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All thirteen cases pass. TC-6 changed: `rewrite` stops before it starts, so `verify` is tested by itself.

## Lessons Learned
Marking the guards apart from the cases that must fail first made the run on the unchanged scanner easy to check.
