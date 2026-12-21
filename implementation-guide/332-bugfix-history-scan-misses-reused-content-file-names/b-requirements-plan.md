# History scan misses reused-content file names - Requirements
**Task**: 332 (bugfix)

## Task Reference
- **Tracker ID**: internal-332
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/332-history-scan-misses-reused-content-file-names
- **Template Version**: 2.2

## Goal
Say what the scans must report, and what they must keep, once no path is skipped.

## Standing Requirements
<!-- These come first, in every task, and outrank this task's own requirements.
     Don't reword, reorder or delete them; your own go below, from FR1. A task
     may state different weighting factors, with a reason, in its own
     requirements; it does not edit this block.
     They belong to the project. To change them everywhere, edit
     .cwf/docs/conventions/standing-requirements.md, which also says how to
     apply them (existing code, goal ownership, security). Changing them here
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not steps to carry out. -->
Four objectives, in order. Each is roughly 3–30× less important than the one
before; the factors cannot be measured, so treat them as fudge factors and salt
to taste. A decision says which objectives it trades against which, and roughly
by how much.
**Useful** — Is it worth having at all? Ask it of what exists, not only of what is added.
**Correct** — Does it work and give the right result? Security is part of this.
**Simple** — Is it simple to understand, and simple to use?
**Efficient** — Least code, least maintenance, least run time.

## Trade-offs
`Correct` over `Efficient`: a file name or content missed without a word costs far more than a
longer scan, by about 30×. Measured on this repository's history (2026-12-21), the price is
small: 24,853 distinct blobs make 25,055 distinct blob and path pairs, under 0.1% more bytes.
`Simple` over `Efficient`: a finding in content that several paths hold is listed once per
path, as each is a separate place to fix.

## Terms
- **Entry**: a path in a commit, the index or a tree, with what git records there: a file, a
  symbolic link or a submodule. A blob that a ref names directly is also an entry, with the
  ref's name as its path.
- **Git scans**: the three scans of the privacy scanner that read entries from git: staged,
  tree and history. The scan of a list of working-tree files is not one of them.

## Functional Requirements
### Core Features
- **FR1**: The history scan checks the path name of every entry in history, whatever other path
  holds the same content.
  - Holds for one commit with two such files, for a rename that keeps the content, for a tree
    that a ref names directly, and for a blob that a ref names directly.
- **FR2**: The history scan judges content under every path that holds it: each rule's scope and
  each accepted finding is applied to that path alone.
  - Content that is out of a rule's scope, or accepted, under one path is still reported under
    another path where it is neither.
  - One content under one path is judged once in a scan, wherever and however often it is met.
- **FR3**: Every git scan checks the path name of a submodule entry, and reads no content for it.
  - Holds whether or not the submodule's commit is in the repository, and whatever the user's
    git configuration or `.gitmodules` says about ignoring submodules.
  - The history scan reports a submodule's path name once, however many commits it pointed to.
- **FR4**: The staged scan completes when a submodule is added or updated, so the commit check
  judges such a commit like any other.

### User Stories
- **As a** maintainer about to publish a repository **I want** a clean history scan to mean that
  every file name was checked **so that** I need no path check of my own.
- **As a** developer in a repository with submodules **I want** the commit check to work **so
  that** I can commit a submodule update.

## Non-Functional Requirements
### Performance (NFR1)
- A full history scan of this repository takes at most 10% longer than the unchanged scanner,
  the two run one after the other over the same refs, with the same synthetic term list. The
  unchanged scanner took 333 s on 2026-12-21.
- The history scan still starts one git process per batch of blobs, never one per commit, file
  or path.

### Usability (NFR2)
- A submodule finding names its path in the form a file name finding has now.
- What the scans report for histories with no shared content and no submodule does not change.

### Maintainability (NFR3)
- The change is smaller than 40 net lines in the scanner. This is a goal, not a limit.
- Each case in FR1 to FR4 has a test that fails on the unchanged scanner.

### Security (NFR4)
- No output holds a private term, a submodule's path name included.
- Every git scan stops with exit 2 on an entry record it cannot parse, or one with no path. This
  is a change: today only the commit walk's record header stops the scan, and the readers of the
  index and of trees drop such a record without a word.

### Reliability (NFR5)
- A git failure while reading a file's content still stops the scan with exit 2. Only submodule
  entries are exempt from reading content.

## Constraints
- Core Perl modules only
- The scanner's command line, exit codes and output fields do not change
- The hash of a changed script is refreshed in the same commit

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: which entries a scan reads
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No, the same few functions

## Acceptance Criteria
- [ ] AC1 (FR1): with a private term in the second path to hold some content, the history scan
  exits 1 and reports that name, in each of the four cases of FR1
- [ ] AC2 (FR2): a finding accepted for one path, and one out of a rule's scope there, are each
  reported exactly once under a second path with the same content, whether that path is in a
  commit, in a tree only a ref names, or is a ref's own name
- [ ] AC3 (FR3): a private term in a submodule's path name makes each git scan exit 1, with the
  submodule's commit absent from the repository
  - The history scan does so for a commit and for a tree only a ref names, and lists the name
    once after the submodule was updated
  - The staged and history scans do so with `ignore = all` for the submodule in `.gitmodules`
  - The finding has the form of a file name finding
- [ ] AC4 (FR4): `cwf-privacy-check --staged` exits 0 for a submodule with a clean name when it is
  added, when it is updated, and when it replaces a file; it exits 1 when the name holds a term
- [ ] AC5 (FR1): `cwf-history-scrub verify` fails on a repository with such a file name
- [ ] AC6 (NFR1): both scan times are recorded and within the 10%; reading the change shows no
  git process started per entry
- [ ] AC7 (NFR4): no output of the cases above holds the term
- [ ] AC8 (NFR4, NFR5): each git scan exits 2 on an entry record it cannot parse, and on a file
  whose blob is missing
- [ ] AC9: the existing test suite passes

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Every requirement is met. NFR1: 328 s against 331 s. NFR3: 25 net lines.

## Lessons Learned
The two malformed records promised here, a tree only a ref names and a commit record with no path, are both tested in TC-8.
