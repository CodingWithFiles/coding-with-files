# History scan misses reused-content file names - Implementation Plan
**Task**: 332 (bugfix)

## Task Reference
- **Tracker ID**: internal-332
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/332-history-scan-misses-reused-content-file-names
- **Template Version**: 2.2

## Goal
Change the scanner's git readers as c- decided, with a failing test first for each miss.

## Trade-offs
- **Spends / buys**: spends a little `Efficient` (content held by several paths is judged for each) and buys `Correct`; it also buys `Simple`, as two parsers replace four and one lookup of the repository's top replaces three
- **Expected size**: 120
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/cwf-privgrep` - the readers, the skip and the scan loop

### Supporting Changes
- `.cwf/security/script-hashes.json` - the scanner's sha256, in the same commit
- `t/cwf-privgrep.t` - the cases of AC1 to AC4, AC7 and AC8
- `t/history-scrub.t` - the case of AC5

No document describes how the scanner reads git, so none changes. The CHANGELOG entry (j-) says
that a scan may report names it missed before.

## Implementation Steps
### Step 1: Failing tests
- [x] Add the subtests e- lists, and see each fail on the unchanged scanner for the reason it
  names. Three cases pass today and are kept as guards: a missing blob (AC8), a commit record
  whose header cannot be parsed (AC8), and the place shown for a file finding. A commit record
  with no path must fail first, as must every submodule case, the file it replaces included.

### Step 2: One lookup of the repository's top
- [x] Add `repo_top`, which asks git once per run and keeps the answer, an undef one included:
  the top, or undef when there is no work tree
- [x] `own_name`, `user_locations` and `baseline` use it, and keep what they do without a top:
  the first two return undef, `baseline` dies
- [x] `git_ok` and `tree_entries` run git in `repo_top() // '.'`. When git cannot read the
  repository at all, the listing that follows fails as well, so the fallback hides no fault
- [x] Drop the `capture_git` import if nothing uses it any more

### Step 3: Two parsers
- [x] `tree_entries` returns `[content id, path]` for every record of an index or tree listing.
  The content id is undef for a submodule (mode 160000). A record that does not match dies
- [x] `committed_files` keeps only entries with a content id, so rules and acceptances read what
  they read now
- [x] Add `raw_entries`, which runs a `git log` or `git diff` with the fixed raw options
  (`--raw -z --no-renames --no-abbrev --ignore-submodules=none`) and returns entries of the same
  form. A record that does not match dies, a record with no path dies, and a deletion is
  passed over
- [x] The messages name the git command and never quote the record, which can hold a private path

### Step 4: The scans
- [x] An entry the scan loop takes is `[content id, path, place]`. The place is what a finding
  shows, and it is the path when an entry has none, so readers' entries pass straight through
- [x] `scan_staged` passes `raw_entries` of the index against `HEAD` to `scan_blobs`, with the
  change filter it has now, and with no revision named, so that a first commit is still scanned
- [x] `scan_tree` passes every entry of `tree_entries`
- [x] `scan_history` and `scan_ref_objects` add entries through `add_entry`, which holds the skip
  keyed on content id and path, and gives a file's place its content id, as now.
  `scan_ref_objects` reads a tree through `tree_entries`, and its own parser goes.
  `scan_history` keeps its own log options beside the fixed raw ones
- [x] `scan_batch` sends git the ids of the entries that have one. For an entry without one it
  checks the name and reads nothing, so findings keep the listing's order
  An entry without an id goes to `scan_file` with empty content, so `scan_file` and its masking
  do not change

### Step 5: Comments, hash and validation
- [x] Update the comments above `tree_entries`, `scan_history`, `scan_ref_objects` and `scan_blobs`
  where they describe the old skip or say files only
- [x] Refresh the scanner's sha256 and restore its recorded mode 0500
- [x] Run `t/cwf-privgrep.t`, `t/history-scrub.t` and `t/privacy-scanner-contract.t`, then the
  full suite, then `cwf-manage validate`

### Step 6: Scan time (g-)
- [x] Extract the unchanged `.cwf` tree of commit `0eceb283` into scratch. Run its scanner and the
  changed one, one after the other, over this repository with a synthetic term list, and record
  both times. About 11 minutes, in the background

## Code Changes
### Before
```perl
push @blobs, [$sha, $p, "$p ($sha)"] if !$seen{$sha}++;       # scan_history
my ($t, $sha, $p) = $rec =~ /.../xms or next;                 # scan_ref_objects, tree_entries
$n += scan_file($ctx, $p, $p, git_ok('cat-file', 'blob', ":$p"));   # scan_staged
```

### After
```perl
# An entry met again with the same content under the same path is judged once.
# A submodule has no content id, so its name is judged once per path.
sub add_entry {
    my ($list, $seen, $id, $path, $shown) = @_;
    return if $seen->{ ($id // q{}) . "\0$path" }++;
    $shown //= $path;
    push @$list, [$id, $path, defined $id ? "$shown ($id)" : $shown];
    return;
}

# scan_batch: a submodule has a name to check and no content
if (!defined $sha) { $n += scan_file($ctx, $path, $where // $path, q{}); next }
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

- Every acceptance criterion of b- has a passing test or a recorded result
- `cwf-manage validate` reports no violation
- The change stays under NFR3's goal of 40 net lines in the scanner

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished. Nothing is
deferred. The same submodule setting in the review changeset is a separate defect, already in
the backlog as "Review changeset can miss a submodule hidden by ignore=all".

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Followed, with no step dropped. 182 edit-lines against 120 expected.

## Lessons Learned
An expected size should count the removal of the code being replaced.
