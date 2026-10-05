# plan-mechanical-check path:line false positives - Design
**Task**: 298 (bugfix)

## Task Reference
- **Tracker ID**: internal-298
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/298-plan-mechanical-check-pathline-false-positives
- **Template Version**: 2.1
- **Review Anchor**: 8efda6e2e37a908b0454445e4b3fc058982aa763
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for plan-mechanical-check path:line false positives.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Owner Decisions Raised by This Design
**Resolved 2026-10-05: the owner accepted all three defaults below.**

1. **FR5 — `plan-round-resolve` adopts `cited_path`.** Default: yes. If declined, see D5.
2. **FR4 narrowed: `.` segments and a trailing `/` are not refused.** A `.` segment cannot
   leave the tree, and committed plans cite `./t/...`. A trailing `/` is a directory
   citation. FR4 as written refused every empty, `.` or `..` segment. Default: refuse only
   `..` and empty *interior* segments. `b-requirements-plan.md` FR4 is amended to match if
   the owner agrees.
3. **Symlink escape: accepted risk.** The FR4 guard is lexical. A tracked symlink inside
   the repository that points outside it still lets a citation through it be probed, and
   whether a finding appears reveals whether the target exists. This needs a committed
   symlink, and the output is one advisory line.
   - Default: accept, and word NFR4 as "lexically in-tree".
   - The alternative is a per-component `lstat` walk that checks each symlink prefix with
     `path_contained`. A `path_contained` call on the probe alone does not close the leak,
     because an existing escaped target and a missing one would still produce different
     findings.
   - **Reversed at exec (owner, 2026-10-05):** the premise "needs a committed symlink" was
     wrong, because the probe follows any working-tree symlink. The alternative was
     implemented as `escapes_via_symlink`. It walks prefixes with `lstat`, checks each
     symlink prefix with `path_contained`, and stops at the first missing component. A
     dangling link counts as escaping, so existing and missing outside targets give the
     same finding.

## Key Decisions
### D1 — One textual cited-path function, beside the extractor
- **Decision**: add `cited_path($token)` to `CWF::MarkdownParser`, exported through
  `@EXPORT_OK` next to `extract_path_tokens`, with a POD entry stating its contract. It is
  a pure string transform:
  1. cut at the first `#` using `index`/`substr`, so a newline cannot bypass it;
  2. remove one `:[0-9]+(?:-[0-9]+)?\z`, using `/a`.

  It does no I/O. `undef` in gives `undef` out; any other input gives the remainder, which
  may be empty.
- **Rationale**: two consumers derive "the path a citation names", and each has its own
  copy of the anchor strip today (`plan-mechanical-check:280`, `plan-round-resolve:876`).
  The module already holds the shared answer to "which tokens are citations" for the same
  reason (Task 270).
- **Trade-offs**: it adds one export to a hash-recorded module.
  - Folding the strip into `extract_path_tokens` would change the token identity that
    `plan-mechanical-check` reports.
  - Separate copies are the drift NFR3 rules out.

### D2 — `extract_path_tokens` is not changed
- **Decision**: its refusal set and output are unchanged, so TC-40 holds by construction.
  Bare `name.ext:N` candidates (FR3) come from a local pass in `plan-mechanical-check`.
- **Span walk**: the bare pass walks backtick spans with the **same pattern** as the
  extractor (`` /`([^`]+)`/g ``, `MarkdownParser.pm:67`), cited at the use site. Only its
  admission predicate differs, so the two passes cannot disagree about which spans exist.
- **Rationale**: the extractor's refusals are load-bearing for `plan-round-resolve`
  (`MarkdownParser.pm:41-47`), and the two callers need different answers about bare
  tokens.
- **Rejected**: exposing a span iterator from the module. It would refactor a shared
  hash-recorded function to serve one pattern line.

### D3 — `basename_index`: every path per basename, and a distinguishable failure
- **Decision**: one `git ls-files -z` call per run, as today (NFR1).
  - On success it returns basename → array of tracked paths.
  - On any failure it returns a bare `return;`. Failure means the spawn fails (`-1`), the
    exit status is non-zero, or no output comes back. Callers test the result with
    `defined`.
- **Extension set**: derived in the bare pass from `keys %$index`, not returned. A
  basename's extension is the text after its **last** `.`. It counts only if it matches
  `\A[A-Za-z][A-Za-z0-9]*\z` (`/a`), and the comparison is case-sensitive. The bare-pass
  regex uses the same definition, so the two sides cannot differ. A basename with no `.`
  after its first character (`.gitignore`, `Makefile`) has no extension.
- **Rationale**: FR2 needs a count per basename. FR3 needs to tell "no such basename"
  apart from "no index", because an empty map would report every bare shorthand.
- **Test seam**: a synthetic repo with a corrupted `.git/index` makes `git ls-files` exit
  non-zero. Root and task resolution do not read the index.

### D4 — Path-check order
One dedup set, keyed on the cited path, is shared by both passes. A missing file
therefore yields at most one finding, whichever pass sees it first.

**Main pass**: for each token from `extract_path_tokens`, in document order, with
`c = cited_path(tok)`:
0. **Empty.** If `c` is empty (e.g. `#x/y`), skip the token. This carries over today's
   `next unless length`.
1. **Out-of-tree guard (FR4, narrowed per Owner Decision 2).** If `c` or `tok` has a `..`
   segment, or an empty interior segment (`a//b`), do not probe it.
   - Report `path-advisory`: "referenced path `X` is not a path inside the repository -
     not checked." Dedup applies.
   - `.` segments and a trailing `/` pass.
2. **Literal first (FR1).** If `-e "$ROOT/$tok"`, the token is silent.
3. **Cited path (FR1).** If `-e "$ROOT/$c"`, the token is silent.
4. **Dedup.** If `c` has already been reported, skip it.
5. **Classify (FR2).** Take the basename of `c`, with any trailing `/` removed, as today.
   - Index present and exactly one path for that basename: `path-high`, naming it.
   - Otherwise: `path-advisory` with today's wording.

**Bare pass (FR3)**:
- Skip the pass entirely if the index is unavailable.
- For each span with no `/` that matches
  `\A[A-Za-z0-9_][A-Za-z0-9_.+~-]*\.[A-Za-z][A-Za-z0-9]*:[0-9]+(?:-[0-9]+)?\z` (`/a`),
  take `c = cited_path(span)`.
- Drop the candidate if its extension is not in the derived set.
- It is silent if its basename is in the index.
- Otherwise it is a `path-advisory` finding, subject to dedup. It is never probed on disk.

The reviewers' non-path literals all stay silent:

| Literal | Why it stays silent |
|---|---|
| `example.com:443`, `localhost.localdomain:8080` | extension not in the set |
| `v1.1:3`, `1.2:3` | extension must start with a letter |
| `n/a` | main pass, no suffix, behaviour unchanged |

### D5 — `plan-round-resolve` adopts `cited_path` only (Owner Decision 1)
- **Decision**: in `derive_source_history`, `cited_path($tok)` replaces the local anchor
  strip. Everything else is unchanged:
  - the empty-path skip;
  - the `%seen` dedup, now keyed on the cited path;
  - `MAX_SOURCE_PATHS`;
  - `source_path_refusal` on the result, which still runs before any filesystem or git
    call.
- It does not run the bare pass.
- **If declined**: `cited_path` becomes a private sub in `plan-mechanical-check`, and
  `CWF::MarkdownParser` and `plan-round-resolve` are not touched. `plan-round-resolve`'s
  own anchor strip predates this task, so declining introduces no new duplication. It is
  moved to the module when a second caller exists.

### Technology Stack
Core Perl only; no new modules. Tests go in the existing `t/plan-mechanical-check.t` and
`t/plan-round-resolve.t`, using their synthetic-repo fixtures.

## System Design
### Component Overview
- **`CWF::MarkdownParser::cited_path`** (new; POD documented): derives the cited path,
  textually.
- **`CWF::MarkdownParser::extract_path_tokens`** (unchanged): decides which spans are path
  citations.
- **`plan-mechanical-check` `path_check`** (changed): runs the D4 main pass and the bare
  pass, with one shared dedup set.
- **`plan-mechanical-check` `basename_index`** (changed): basename → paths, or a bare
  `return;`.
- **`plan-round-resolve` `derive_source_history`** (changed if Owner Decision 1 holds):
  uses `cited_path`.

### Data Flow
1. Plan text goes through `extract_path_tokens` to give tokens, and `cited_path` turns
   those into cited paths.
2. In `plan-mechanical-check`:
   - cited paths go through the guard, the literal and cited probes, dedup, then
     classification;
   - the bare pass checks bare spans against the index;
   - findings go to the report file, whose format is unchanged.
3. In `plan-round-resolve`, cited paths go through dedup, the cap, `source_path_refusal`,
   then `git log`.

## Interface Design
### Module interface
- `cited_path($token) -> $string | undef`: pure and never dies. Exported through
  `@EXPORT_OK`. The POD states the strip order, the ASCII `\z`-anchored suffix, and that
  the result may be empty.

### Output (unchanged format)
- The finding kinds are still `path-high` and `path-advisory`.
- One new `path-advisory` text, for the out-of-tree case.
- The shared-basename case reuses today's advisory text.

## Constraints
- `plan-mechanical-check`, `plan-round-resolve` and `CWF::MarkdownParser` are
  hash-recorded. Their sha256 values are refreshed in the implementing commit, and their
  working permissions are restored to the recorded modes.
- No change to exit codes, the run boundary or the other scans.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? No.

0 signals triggered.

## Validation
- [ ] Design review completed
- [x] Owner decisions 1–3 recorded
- [ ] Integration points verified (both callers of `extract_path_tokens`)

## Plan Review — design

Plan revision reviewed: `b6d28fbd7642020110464a4a6ebb18c9163887f0`
Run key: `b6d28fbd7642-1791193630`

### Security Review

**State**: findings

Summary: the new out-of-tree guard only checks path text, so a citation through a tracked symlink still has its existence probed outside the repo; either add the path_contained check plan-round-resolve already uses, or record this as an accepted risk

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/plan-reviews/design/b6d28fbd7642-1791193630/security.md`

### Best-Practice Review

**State**: findings

Summary: a failed git index lookup should return bare `return;` not `return undef` (list-context truthiness), the shared line-suffix strip should pin `\z` not an unnamed end anchor, and the new exported cited-path function needs a POD entry for its contract

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/plan-reviews/design/b6d28fbd7642-1791193630/best-practice.md`

### Improvements Review

**State**: findings

Summary: the tracked-file index need not return an extension set it can derive from its own keys, and the shared-module home for the cited-path helper is unjustified if plan-round-resolve does not adopt it — keep it private until a second caller exists

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/plan-reviews/design/b6d28fbd7642-1791193630/improvements.md`

### Robustness Review

**State**: findings

Summary: refusing every "." segment makes existing ./path citations new false advisories; an empty cited path, the extension-set definition, the dedup set across passes and the ls-files-failure test seam are left unspecified

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/plan-reviews/design/b6d28fbd7642-1791193630/robustness.md`

### Misalignment Review

**State**: findings

Summary: bare file.ext:N pass re-walks backtick spans independently of the shared extractor (divergence risk); declining the plan-round-resolve adoption leaves two anchor-strip copies and a single-caller export, contrary to the one-rule requirement

Report: `implementation-guide/298-bugfix-plan-mechanical-check-pathline-false-positives/plan-reviews/design/b6d28fbd7642-1791193630/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- D1–D5 were implemented as designed.
- Owner Decision 3 was reversed at exec, and the alternative (`escapes_via_symlink`) was
  built.

## Lessons Learned
A lexical guard needs its accepted gap stated as the code's behaviour ("`-e` follows any
symlink"), not as a scenario.
