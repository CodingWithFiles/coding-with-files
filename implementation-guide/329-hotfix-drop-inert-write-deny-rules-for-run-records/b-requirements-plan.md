# Drop inert Write deny rules for run records - Requirements
**Task**: 329 (hotfix)

## Task Reference
- **Tracker ID**: internal-329
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: hotfix/329-drop-inert-write-deny-rules-for-run-records
- **Template Version**: 2.2

## Goal
Specify how the settings merge stops writing, and removes, the six inert `Write(...)` run-record denies while run records stay protected.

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
<!-- See `requirements.md`, "Trade-off statement". -->
Useful (silence six warnings in every install) over Simple by a small margin: the merge
keeps a short list of retired deny text it no longer writes, so existing settings files
are cleaned rather than left holding dead rules. Correct is not traded: the run records'
file-tool protection is unchanged (the `Edit(...)` denies stay).

## Functional Requirements
### Core Features
- **FR1**: The settings merge writes no `Write(...)` deny for a run record. Every run-record
  `Edit(...)` deny it writes today (`**/plan-reviews/*/<name>` and
  `**/changeset-reviews/*/<name>`, for each run-record name) is still written.
- **FR2**: A settings file holding any of the retired `Write(...)` run-record denies loses
  them on the next merge. Re-running the merge is idempotent (no change on a second run).
- **FR3**: Denies the merge does not own (user-written, e.g. `Bash(curl *)`) are kept, in
  order, as today. A user-written deny that only resembles a retired one (different path)
  is kept.
- **FR4**: The other CwF `Write(...)` denies (trust files, transcripts, owner-route
  scripts) are unchanged.
- **FR5**: Docs that describe the run-record denies say `Edit` only.

### User Stories
- **As a** CwF adopter **I want** Claude Code to start without "never matches" warnings
  **so that** settings warnings I do see are worth reading.

## Non-Functional Requirements
### Maintainability (NFR3)
- One place lists the run-record denies the merge writes; one place lists retired deny
  text it removes. No sidecar or provenance record (ownership by shape stays the rule).

### Security (NFR4)
- The Write and Edit tools stay refused on a path matching `**/plan-reviews/*/<name>` or
  `**/changeset-reviews/*/<name>`, for each run-record name. The Bash-side guard is
  untouched.
- Hash-tracked files changed refresh their `script-hashes.json` entries in the same commit.

### Reliability (NFR5)
- `prove -rQ t/` passes and `cwf-manage validate` reports no sha256 violation.

## Assumptions
- **A1 (fact about Claude Code, not a wanted change)**: an `Edit(<path>)` deny blocks the
  Write tool on that path, and a path-scoped `Write(<path>)` rule matches nothing.
  Evidence: Claude Code's permissions page (https://code.claude.com/docs/en/permissions.md,
  read 2026-12-20): "`Edit` rules apply to all built-in tools that edit files", and under
  "`Write(path)`, `Glob(path)`, and `Grep(path)` rules don't match": "use `Edit(docs/**)` in
  place of `Write(docs/**)`"; and the startup warning itself ("never matches · use
  Edit(...)"). AC5's probe checks it in this build.
- **A2 (why FR4 keeps the other `Write(...)` denies)**: by A1 they are equally inert, but
  (a) Claude Code does not warn about them, and (b) `CWF::Privacy::denies_trusted` checks
  that the acceptance-ledger and transcript denies, `Write` forms included, are present in
  `.claude/settings.json`, so removing them also means changing that check. Widening the
  task to them is an open owner decision, put to the owner at plan review.

## Constraints
- `.claude/settings.json` is write-protected for the agent; the owner runs the merge to
  regenerate it.
- Observing the warnings needs a fresh Claude Code session.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

## Acceptance Criteria
- [ ] AC1 (FR1): a merge into an empty settings file yields the run-record `Edit(...)`
      denies and no run-record `Write(...)` deny.
- [ ] AC2 (FR2, FR3): a merge into a settings file seeded with the six retired entries, a
      plain user deny and a lookalike user deny (`Write(**/plan-reviews/*/other)`) removes
      the six, keeps both user denies in their original order, and a second merge changes
      nothing.
- [ ] AC3 (FR4): trust-file, transcript and owner-route `Write(...)` denies are still written.
- [ ] AC4 (FR5): no doc says the run records get `Write` denies.
- [ ] AC5 (NFR5): `prove -rQ t/` passes; `cwf-manage validate` shows no sha256 violation.
- [ ] AC6 (FR1, FR2): after the owner's merge, `.claude/settings.json` holds the `Edit(...)`
      run-record denies and none of the six, and a fresh session shows none of the six
      warnings.
- [ ] AC7 (NFR4, A1): in that fresh session a Write-tool call to
      `implementation-guide/000-probe/plan-reviews/x/blank` (inside the project root,
      because an unprefixed pattern is anchored at the working directory; in a task
      directory that does not exist, so no real record) is refused by the settings deny
      rather than a CwF hook. If the write succeeds, the task stops at g-: the agent does
      not delete the file (the Bash run-record guard refuses it, and working round that
      guard is itself a defect); the owner removes it with one `!` line and decides
      whether to restore the `Write(...)` denies. This probe supersedes a-'s "probe not
      run", which assumed a real protected path.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
AC1 to AC7 met. Three review rounds; the agent closed the phase at the round limit with two
fixes (the owner-run probe clean-up and the AC5 split), which d-'s first round reviewed.

## Lessons Learned
A live probe needs its failure path specified too: the first draft had the agent delete
a file that the Bash run-record guard forbids it to delete.
