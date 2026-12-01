# Normalise paths when preserving review reports - Requirements
**Task**: 316 (feature)

## Task Reference
- **Tracker ID**: internal-316
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/316-normalise-paths-when-preserving-review-reports
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for Normalise paths when preserving review reports.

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
This task trades a little **Correct** (in its integrity sense: a preserved report is no
longer byte-for-byte what the reviewer wrote) for **Useful** (no private location is
published). The loss is bounded: only the listed locations change, and the body bound
still covers every byte that is kept. Integrity is not traded further: no requirement here
may weaken tamper detection after preservation (security is not cut on usefulness, per
the standing requirements). **Simple** outranks completeness of the list: a short, closed
list of known locations beats a general "find anything private" scan, which is the
separate, unsolved half of the backlog entry.

## Terms and Assumptions
Glossary terms: [preserved report](../../.cwf/docs/glossary.md#preserved-report) (the
artefact), its two **producers** (the capture hook at hand-back, and
`review-report-preserve`), and its one writer (`CWF::ReportPreserve`). The **body bound**
is the round record's length-and-hash of a preserved report's body, defined at
`CWF::ReportPreserve::body_bound` (Task 305); it is not a glossary term.

**Private locations** (proposed; the owner confirms at plan review). Each is a value the
system determines, never one read from a report:
- **L1 — scratch parent**: the CwF scratch parent for this repository, as
  `CWF::Common::scratch_parent` gives it.
- **L2 — repository root**: the git root, as `CWF::Common::find_git_root` gives it.
- **L3 — home directory**: the home directory of the effective user, from the user
  database, not from the environment.
- **L4 — dashed home**: L3 in the dashed spelling a path takes when it is flattened into
  one directory name: the rule `scratch_parent` already applies (`/` to `-`), and the
  harness's rule for its per-project and session-scratchpad directories, if that differs
  (c- confirms it against a path containing `.` and `_`). For example
  `-home-<user>` inside `cwf-home-<user>-repo-<name>` or
  `-tmp-claude-<uid>-cwf-home-<user>-…`. It is how the username appears in a path that
  L1–L3 do not start, for every repository, not only this one.

**Matching.** L1–L3 match at a path boundary: the next character ends the path or is `/`.
L4 matches wherever it occurs, provided the next character is `-`, `/`, or ends the
name, so `-home-<user>x` is not a match; only the L4 part is replaced and the rest of the
name is kept. The dashed spelling is lossy: another user whose name is `<user>-<more>`
has a dashed home that L4 also matches, and it is replaced. That over-match is accepted
(it errs towards hiding) and stated. Where one location lies inside another (L2 inside L3, L4 inside L1), the
longest match wins. A location is matched in the spelling the producers use and, where
it differs, in its symlink-resolved spelling.

**Assumptions to check in c-**: every location above resolves to the same value in the
hand-back hook (unsandboxed) and in the preserve step (sandboxed). None is read from
`TMPDIR` or `HOME`; Task 229 established this for L1 and L2. L2 comes from git, which
honours its own `GIT_DIR`/`GIT_WORK_TREE` environment variables; c- settles whether the
producers can see different values of them.

**Not covered** (FR5 states it):
- a username written on its own, outside these paths, and a `~<user>` form;
- paths outside the four locations;
- content that is private for reasons other than its path;
- text the author writes after the round (the Author Response block, phase-file prose):
  the author is responsible for it, as for any other committed text;
- the summary line in a v2.1 task's review block, which the skill copies by hand;
- encoded or escaped spellings of a location: percent-encoded (in a `file://` URL whose
  path has a space or non-ASCII character), JSON-escaped (`\/home\/…`), or any other
  transformation of the literal path.

## Functional Requirements
### Core Features
- **FR1 — No private location in what a review round commits.** A preserved report of
  either family, and the reviewer's summary line that a v2.2 round writes into the phase
  file's review block, contains no occurrence of a private location. Each occurrence is
  replaced by a fixed, stated form naming which location it was; for L2, by the path
  relative to the repository root. A literal path inside a `file://` URL is included;
  encoded spellings are not (Not covered).
  *Acceptance*: a report and summary naming every location, at the start of a line,
  mid-sentence, in backticks, in a code block, inside a `file://` URL, bare with no
  trailing slash, followed by `.`, `)` or end of line, and (for L4) inside a longer dashed
  name and with `.` or `_` in the username, are committed with none present and each
  replaced by its stated form. A location reached through a symlink is replaced in both
  spellings.
- **FR2 — Nothing else changes.** Every other byte is kept unchanged: text that only
  resembles a location (another user's home in an L3 path, a longer directory name sharing an L1–L3
  prefix, `-home-<user>x` for L4, a location inside an `http(s)` URL path on another
  host), and invalid UTF-8 in an `error` capture. Rewriting is idempotent: a replaced
  form matches no location.
  *Acceptance*: a report with no private location is kept byte-identical; each near miss
  is kept unchanged; rewriting a rewritten report changes nothing.
- **FR3 — Every existing check still holds.** A preserved report passes every check it
  passes today (flag recording, closure, the Author Response parser, the summary byte
  contract), the verdict parsed from it (state, findings, security) equals the verdict
  parsed from the reviewer's raw report, and any later edit to its body is refused. Every
  replacement form passes the summary byte contract itself, and the summary is rewritten
  before that contract is checked.
  *Acceptance*: a flag records on a rewritten report; the verdicts match; a one-byte edit
  to the body after preservation is refused; a summary near the length limit is still
  recorded after rewriting, or refused by the same rule as an over-long one.
- **FR4 — Either producer, one result.** Both producers give the same bytes for the same
  report, even when their environments differ; a re-run over an already-preserved report
  accepts it; a scratch report that really changed is still refused as diverged.
  *Acceptance*: both producers, run with different `TMPDIR` and `HOME`, give equal
  bytes; a re-run accepts; a changed scratch report is refused.
- **FR5 — Stated.** Shipped documentation says what is rewritten, to what, and what is
  not covered, and no longer describes a preserved report as verbatim.
  *Acceptance*: every such statement is updated, including the glossary's "preserved
  report" entry and plan-review.md's "What is committed is unread" paragraph.

### User Stories
- **As a** CwF maintainer publishing this repo **I want** a review round to commit none of
  the listed private locations **so that** it does not publish my home directory or
  username through them.
- **As an** adopter **I want** the same on my machine, whatever my OS layout **so that**
  my paths are not published either.
- **As a** later reviewer **I want** preserved reports to be the earlier reviewer's text,
  protected by the body bound **so that** I can trust what I am shown.

## Non-Functional Requirements
### Performance (NFR1)
- None set: the rewrite is a substitution over a few kilobytes of text and no test would
  measure it.

### Usability (NFR2)
- No new command, option or owner step. A replaced path is still recognisable as the
  location it named.

### Maintainability (NFR3)
- None beyond FR4 and AC1, which already require one result from both producers and a
  test per location; how the rewrite is shared is left to c-.

### Security (NFR4)
- The locations come only from the sources named in Terms (git root, effective user's
  user-database entry); no environment variable is read beyond git's own (see
  Assumptions). Report content cannot add, remove or change a location.
- A location value that is empty or not absolute is treated as undetermined (NFR5).
  A home of `/` is not private and holds no username, so it turns L3 and L4 off with a
  named warning on that producer's output; L1 and L2 still apply.

### Reliability (NFR5)
- No producer writes a preserved report while a location is undetermined. The capture
  hook leaves the report in scratch; the preserve step refuses with a named cause, before
  the round can be committed, and a re-run preserves it once the cause is fixed. The
  owner sees the refusal; a path is never committed silently.

## Constraints
- Reports already preserved are not edited; their paths stay (proposed in a-, owner to
  confirm).
- Perl core modules only. Hash-tracked files get their hash refreshed in the same commit.
- The round record format is not changed unless c- shows a need and the owner agrees.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No.
- [ ] **Risk**: Are there high-risk components that need isolation? Handled by FR3/FR4 tests.
- [ ] **Independence**: Can parts be worked on separately? No.

## Acceptance Criteria
- [ ] AC1: FR1 and FR2 hold for a plan report, a changeset report and a summary line built to contain every private location and every near miss.
- [ ] AC2: FR3: a flag records on a rewritten report, its verdict equals the raw report's, and a one-byte edit after preservation is refused.
- [ ] AC3: FR4: both producers give equal bytes under different `TMPDIR`/`HOME` (and git environment, if c- finds the producers can differ there); a re-run accepts; a changed scratch report is refused.
- [ ] AC4: FR5: no shipped doc still says a preserved report is verbatim, and the not-covered forms are stated.
- [ ] AC4a: NFR4/NFR5: an undetermined location (empty, relative) refuses preservation with a named cause; a home of `/` turns L3 and L4 off with a warning while L1 and L2 still apply.
- [ ] AC5: This task's review reports preserved by a round that runs with the change in the working tree (from f-'s rounds on) contain no private location in reviewer text. Reports preserved before then (b- to e-) keep theirs, like every earlier task's.
- [ ] AC6: `prove -rQ t/` passes.

## Review: requirements

Run key: `8e2998ca461e-1796045545`

### Improvements Review

**State**: no findings

Summary: after round two's cut the path-normalisation requirements are minimal; each private location and check traces to the owner's request or a stated leak, and no existing redaction code could be reused

### Misalignment Review

**State**: no findings

Summary: the path-normalisation requirements reuse the existing single report writer, the scratch-parent and git-root derivations, and the hook's scratch fallback; earlier misalignment findings are all applied

### Robustness Review

**State**: findings

Summary: the dashed-home match over-rewrites other users whose names share a prefix, contradicting keep-unchanged; rewriting can push a summary past its byte cap; a root home blocks every round; percent-encoded and JSON-escaped paths leak unstated

Report: `implementation-guide/316-feature-normalise-paths-when-preserving-review-reports/plan-reviews/requirements/8e2998ca461e-1796045545/robustness.md`

### Security Review

**State**: no findings

Summary: both earlier gaps are closed — the home path is now caught in every repository's dashed directory names, and author-written text is declared not covered; locations come from fixed sources and nothing is committed while one is unknown

### Best-Practice Review

**State**: findings

Summary: the dashed-home match treats a following dash as a boundary, so another user whose name starts with the same name plus a dash is rewritten despite the promise to keep other users' homes; a constraint mandates a single shared rewrite routine while the maintainability section says that choice is left to design

Report: `implementation-guide/316-feature-normalise-paths-when-preserving-review-reports/plan-reviews/requirements/8e2998ca461e-1796045545/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
