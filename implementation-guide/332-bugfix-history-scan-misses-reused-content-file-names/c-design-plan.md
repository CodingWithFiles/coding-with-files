# History scan misses reused-content file names - Design
**Task**: 332 (bugfix)

## Task Reference
- **Tracker ID**: internal-332
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/332-history-scan-misses-reused-content-file-names
- **Template Version**: 2.2

## Goal
Give the three git scans one form of entry, so that no path is dropped on the way to being checked.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- The history scan: changes. Its two readers feed one skip that is keyed on content and path,
  where it was keyed on content alone. `Correct` over `Efficient`, about 30×; b- measured the
  cost at under 0.1% more bytes.
- The tree scan: changes. It keeps submodule entries, which it dropped.
- The staged scan: changes. It takes entries from one raw listing and reads contents in batches,
  where it started one git process per file and failed on a submodule. This is less code to
  reason about and fewer processes, for no loss.
- The reader of rules and acceptances (`committed_files`; not named in a-): stays as it behaves
  now. It shares the tree reader, so it must be given files only.
- `.cwf/security/script-hashes.json`: changes, one hash.
- `t/cwf-privgrep.t` and `t/history-scrub.t`: stay, and gain tests.
- `cwf-history-scrub`: stays unchanged. Its `verify` takes the wider result as it is.

### D1: one form of entry
- **Decision**: every reader of git content returns entries of the same form: the content's id
  and the path. A scan may add the text that says where the entry is; without it, that is the path. A submodule entry has no content id. The scan
  loop checks each entry's name, and reads content only for an entry that has an id.
- **Rationale**: a submodule becomes a value the loop handles, not a case each reader filters.
  The filters are what caused the miss: three readers, each with its own.
- **Trade-offs**: `Correct` and `Simple` together, at no cost to `Efficient`.
- **Alternative not taken**: a separate pass over path names. It would not judge content under
  each path (FR2), and it would add a second walk of the history to keep in step.

### D2: the skip is keyed on content and path
- **Decision**: the history scan's two readers add entries through one function, which drops an
  entry already met with the same content id and path. A submodule has no id, so its key is its
  path alone, and its name is reported once however many commits it pointed to (FR3).
- **Rationale**: the skip exists so that a kept tree listing the whole repository again costs
  nothing. That still holds, as the second listing has the same pairs.
- **Trade-offs**: `Simple` over `Efficient`. A finding in content that several paths hold is
  listed for each path, which is what a reader has to fix.

### D3: two parsers of git's listings, and neither skips a record
- **Decision**: one parser reads git's raw change records, for the staged and history scans. One
  reads index and tree listings, for the tree scan, for trees a ref names, and for rules and
  acceptances. A record that does not parse, or a change record with no path, stops the scan
  with exit 2 (NFR4). A deletion is a record that parses and yields no entry.
- **Rationale**: there are four parsers now, three of which drop what they cannot read.
- **Trade-offs**: `Correct` over `Useful` in one case: a future git that adds a kind of record
  stops the scan until the parser is taught it. For a privacy check that is the right failure.

### D4: listings do not depend on settings or the current directory
- **Decision**: the raw listings always ask git not to ignore submodules. Every git read of
  history, trees or the index runs from the top of the repository, through the directory
  argument the shared git wrapper (`pinned_git`) already has. A repository with no work tree has
  no top, so there the reads run from the current directory, as they do now.
- **Rationale**: probes on 2026-12-21 showed each of these hiding entries without a word:
  `ignore = all` in a tracked `.gitmodules`, `diff.ignoreSubmodules`, and, in a subdirectory,
  `diff.relative` and a tree or index listing. Run from the top, all four kinds of listing were
  complete. CwF runs the scanner from the top, so the subdirectory cases touch only a scan run
  by hand.
- **Alternative not taken**: an option on each listing. The index listing has none that works,
  and each new listing would need its own.
- **Trade-offs**: one more git call per run. The scanner's own directory does not change, as the
  message and working-tree scans take paths relative to the caller. One effect goes beyond the
  scans: rules and acceptances kept in the repository are now also found from a subdirectory.

## System Design
### Component Overview
- **Raw change reader**: git's raw change records in, entries out. Used by the staged and history
  scans.
- **Tree reader** (`tree_entries`, extended): an index or tree listing in, entries out,
  submodules included. Used by the tree scan and for trees a ref names.
- **File reader for rules and acceptances** (`committed_files`): the tree reader's entries that
  have content.
- **Entry collector**: holds the skip of D2, for the history scan only.
- **Scan loop** (`scan_blobs`, `scan_batch`): takes entries in batches as it does now, asks git
  for the contents of those that have any, and checks each entry in the order it was listed.

### Data Flow
1. Staged: index against `HEAD` → raw change reader → scan loop
2. Tree: revision → tree reader → scan loop
3. History: every commit → raw change reader → collector; each tree a ref names → tree reader →
   collector; each blob a ref names, under the ref's name → collector; then the scan loop
4. Rules and acceptances: `HEAD`, the index or the allowed revision → tree reader → files only

## Interface Design
- The command line, exit codes, JSON fields and text form of a finding do not change.
- A submodule finding uses the file name form. Its place is the path in every scan, with the
  ref's name before it for a tree a ref names. A file's place in the history scan has its
  content's id after it, as now; a submodule has none to show.
- Findings keep the order of the listing, submodules included.

## Constraints
- A finding about a name goes through the masking that file names have now, so no new code
  prints a path (NFR4)
- A content read that fails still stops the scan. Only an entry whose recorded mode is a
  submodule has no content (NFR5)

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

## Validation
- [x] Git's raw listing of staged changes probed for an added, changed, deleted and retyped file,
  a file replaced by a submodule, and an intent-to-add file
- [x] Index, tree, history and staged listings probed from the top with `diff.relative` set, and
  the history listing in a bare repository
- [x] Callers of the tree reader checked: rules, acceptances, tree scan, baseline
- [ ] Design review completed

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed.

## Lessons Learned
Per-listing options could not cover the subdirectory case. Reading everything from the top could, with less code.
