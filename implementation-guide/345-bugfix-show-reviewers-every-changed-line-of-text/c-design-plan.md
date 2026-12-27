# Show reviewers every changed line of text - Design
**Task**: 345 (bugfix)

## Task Reference
- **Tracker ID**: internal-345
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/345-show-reviewers-every-changed-line-of-text
- **Template Version**: 2.2

## Goal
Define architecture and design decisions for Show reviewers every changed line of text.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- `security-review-changeset`: changes. The body, the count and one new check; the end tree E and the
  `clean-filter-configured` refusal of a listed file stay.
- `t/security-review-changeset.t`: changes, new cases only.
- `plan-round-resolve`: changes. Its three diff captures (D4), and the header text that accepts the `-diff` limit goes.
- `CWF::Common` (not named by a-): gains the two functions of D1 and D2, because two helpers need them.
- `CWF::Validate::PerlConventions` and its test: the one exemption that quotes the body's diff call follows
  the call's new text. The rule itself stays.
- `security-review.md`: states the new contract. `script-hashes.json`: refreshed with each change.

### D1: Diff in a git directory that has no settings (FR1, FR2, FR4)
- **Decision**: `CWF::Common` gets a function that writes an empty bare git directory in a temporary directory and
  returns `capture_git` options for it. The options drop every inherited variable whose name starts with
  `GIT_`, then point `GIT_DIR` at the new directory, `GIT_OBJECT_DIRECTORY` at the repository's own objects, and `HOME`
  and `XDG_CONFIG_HOME` at the new directory, and turn off the system configuration and system attributes. The
  body and the line count compare the same two object ids as today, with these options.
- **The directory is written by hand**: `config`, `HEAD`, `refs` and `info`, as the migration's `own_git_dir`
  does. `git init` would copy in a template, and a template can hold attributes. The two builders stay
  separate: the migration's needs a work tree, an index and an exclude file, and they share four lines.
- **Rationale**: git decides that a file is binary from attributes, the size limit and the content. The first
  two are settings. With no settings to read, only content is left, which is FR1's definition of text. It works
  by leaving nothing to read, not by listing keys to override, and both of the misses this task fixes were
  gaps in such lists.
- **Why no other setting reaches the diff or the count (AC1)**: git takes settings from the system, user and
  repository configuration, from the environment (`GIT_ATTR_SOURCE` names a tree of attributes, and
  configuration can be passed there too), from attributes files, and from replacement refs and grafts in the git
  directory. The new directory holds none, and no `GIT_` variable but the ones set here is left. What
  remains is git's built-in 512 MiB limit; a larger file is counted as not shown (D3).
- **All three users of the line count change together**: the cap, the credited lines and `--measure`, so one change
  has one size. `--measure` still writes nothing in the repository or the scratch directory. When the directory cannot
  be made, the credit is declined, as for any failed measurement, and the other two exit 1.
- **Measured** (git 2.43): with `* -diff` committed, `binary` in the git directory, a configured driver, a
  size limit of 1 and a replacement object all set at once, the ordinary diff called every file binary; this one
  showed and counted the text and still gave one line for a file with a NUL byte. With `GIT_ATTR_SOURCE` left in, the
  text was hidden again; with every `GIT_` variable dropped it was shown. `git log -p --follow` works too.
- **Alternatives**: `--text` opens the body, but not the count, and prints real binaries. `--attr-source` is
  newer than git 2.31 and still reads the git directory's own attributes. A Perl rule for "binary" would be a second
  copy of git's.
- **Trade-offs**: `Correct` over `Efficient`: one short git call per run, to find the objects. Context
  lines and the like now ignore the user's configuration, which makes the changeset the same for everyone. In a
  partial clone an object that was never fetched makes the diff fail: the changeset exits 1 and names git's
  error, so nothing is hidden.

### D2: Files that an attribute marks as text (FR1's second half, AC2)
- **Decision**: one numstat over the body's span names the files that git calls binary. A second function asks
  `git check-attr diff` about them in the repository, writes one `"/<path>" diff` line into the new directory's
  attributes for each whose value is `set`. This runs before the body and the count. Glob
  characters, quotes, backslashes and control bytes are escaped.
- **Rationale**: UTF-16 text has NUL bytes, and `diff` is how a project says it is text. It is shown today, and
  dropping it would be a step back.
- **Cost**: one numstat a round, and one more call when a round has binary files. No second classifier. The credit
  and `--measure` mark their own spans the same way. Measured with spaces, `#`, `!`, `[ ]`, `*`, quotes, a backslash, a
  newline, a non-ASCII letter and a trailing space in the name.
- **Limit**: only the plain `diff` attribute counts. A named driver whose configuration says `binary = false` is
  judged by content, and counted by D3 if it is not shown.

### D3: Tell reviewers what they were not shown (FR4)
- **Decision**: the body is made before the context block, and the block gets one `note not-shown <n>` record: the
  number of `Binary files … differ` lines in the body. The block's legend says that each such line names a file
  whose content the reviewer has not seen. The record is absent when there are none.
- **Rationale**: git already names each file, exactly, on a line that no file content can imitate, because every
  content line in a diff starts with a space, a sign or a backslash. What was missing is the statement that
  this content is unread.
- **Trade-offs**: `Simple`: no list of names in the block, so a reviewer finds them by those lines. A list would
  repeat them in an altered form, since the block replaces every character outside a small set.

### D4: The plan reviewers' history (FR5)
- **Decision**: the three captures in `plan-round-resolve` (the plan's committed change, its uncommitted
  change, a cited file's history) use D1's options. `HEAD` is passed as a commit id, since the new directory has
  no refs. The byte bounds and their disclosure stay. D2 is used for a cited file only.
- **Limits**: a plan file is judged by content alone. It is CwF's own UTF-8 markdown, so a marking could matter
  only for one with a NUL byte, in the deprecated format. After a rename, the marking applies to a cited file's current
  name only.
- **Trade-offs**: `Simple`: the uncommitted capture loses its own attribute settings, which D1 covers. The header
  passages that explain those settings are rewritten to name D1's directory as the defence. The check that the
  derivation directory is outside a work tree stays, as a second line of defence that costs one call. A failure to
  make the directory reads `not supplied — <why>`, like the helper's other failures.

### D5: Refuse when a conversion hides a committed change (FR3)
- **Decision**: only when the round is not under a seal, after E is built. The files to check are those that a commit
  since the start changed and that differ between HEAD and E, less those the exclusion rules set aside, and only
  those that are a regular file in HEAD. The lists and HEAD's object ids are read with D1's options, so a
  replacement object cannot shorten them.
  - One whose `filter` driver has any command configured is refused by the existing check, with its existing message. For these
    files the check also looks for a `smudge` command, so the next step never runs one.
  - For the rest, HEAD's content is checked out and added again in memory (`git cat-file --filters`, then
    `git hash-object --path`, both with `--no-replace-objects`). If the result is not HEAD's object, the
    round is refused: `conversion-hides-change <path>`, exit 1. If a step fails, it is refused with git's own error.
- **Rationale**: E can lack a committed change only if the file differs between HEAD and E. If the committed
  content survives a round trip, the conversion is not why it differs, so the author's edit is. Git converts
  neither a symlink nor a submodule, and a file that HEAD lacks has no committed content to lose.
- **Measured**: `ident` text expanded in a commit, and CRLF committed under `text`, `eol=crlf` or
  `autocrlf`, do not survive. UTF-16, UTF-16LE and Latin-1 encodings, plain `ident` and LF under `eol=crlf` or
  `autocrlf` do. Earlier, ten whole cases gave the right answer, among them a file that `ident` hides in part and
  one that was really undone.
- **Trade-offs**: `Simple` over a finer test: b- accepts the refusal of a file that has a filter or whose
  committed content the conversion would change anyway. Such a user commits the edit or the normalised file
  and runs again. The cost is two short calls for each file that was both committed and edited since.
- **Not a control on execution**: as the code already says of the existing check, comparing the working tree
  can run a configured clean filter before either refusal.

## System Design
### Component Overview
- **`CWF::Common::isolated_git_opts`**: writes the empty git directory and returns the options (D1).
- **`CWF::Common::mark_text_paths`**: carries over the `diff` attribute (D2).
- **`security-review-changeset`**: a function that marks the binary paths before each count, the body, the
  block's new record, and the check of D5.
- **`plan-round-resolve`**: the captures of D4.

### Data Flow
1. The helper makes the empty git directory and builds E as today, then runs D5's check if there is no seal.
2. A numstat over the body's span finds the binary paths, and D2 marks those that are text.
3. The body is made, and its `Binary files` lines are counted. The cap's count runs with the same options and marks.
4. The block is rendered with the `not-shown` record, checked against its size bound as today, and written with the body.

## Interface Design
- `isolated_git_opts($git_root)` returns `(\%opt, undef)` or `(undef, $why)`. `%opt` is what
  `capture_git` takes, so the lint that finds git calls still sees each call.
- `mark_text_paths(\%opt, $git_root, @paths)` returns undef, or why it failed; a caller treats that as it does
  a directory that cannot be made. It changes the
  directory behind `%opt`: every later call with the same options sees the marks, and a second call adds to them.
- Changeset: record `# note not-shown <n>`, and its legend line.
- Refusal: `security-review-changeset: conversion-hides-change <path>`, exit 1.

## Constraints
- The new directory is made fresh for each run and removed at exit, so no earlier attributes file is reused.
- Nothing is written to the repository: a diff only reads objects.
- Object ids are SHA-1 only, as the helper already requires.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

## Validation
- [x] The git directory without settings, the marked names and the round trip were measured
- [x] Design review completed

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Comparing in an empty git directory that borrows the objects replaced a list of flags.

## Lessons Learned
Taking every setting away is smaller than naming each one, and it also covers those nobody listed.
