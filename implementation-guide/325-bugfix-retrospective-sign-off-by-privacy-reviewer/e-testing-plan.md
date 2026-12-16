# Retrospective sign-off by privacy reviewer - Testing Plan
**Task**: 325 (bugfix)

## Task Reference
- **Tracker ID**: internal-325
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/325-retrospective-sign-off-by-privacy-reviewer
- **Template Version**: 2.2

## Goal
Define test strategy and validation approach for Retrospective sign-off by privacy reviewer.

## Test Strategy
### Test Levels
- **Unit**: `TaskState` tables and decisions (`round_family`, `expected_lenses`,
  `_limit_decision`), `Versioning::differs_beyond_version`,
  `Seal::bookkeeping_offenders`, `records`, `_round_problem`.
- **Integration**: closure and squash against throwaway git repos built by the
  existing fixture helpers in `t/seal-closure.t` and `t/checkpoints-branch-manager.t`.
  The producer runs through `t/security-review-changeset.t`.
- **Acceptance (live)**: this task's own j- (b- AC3). After the owner applies the
  skill patch, in a fresh session, j- runs the privacy round, closes and squashes
  without a routine waiver.

### Test Coverage Targets
- Every case d- Steps 1–4 lists, plus FR8.
- Regression: `prove -rQ -j16 t/` green, and no existing f-/g- test edited (b- FR6),
  checked with `git diff --stat <baseline> -- t/`: existing files show additions
  only.

## Test Cases
### Functional Test Cases
- **TC-1 Lens set (FR1)**
  - **Given**: a v2.2 task.
  - **When**: `round_family('j', …)` is called with the task directory and with
    the wf file, and `expected_lenses('j', 40)` and `expected_lenses('j', 400)`.
  - **Then**: `changeset` both times; `['Privacy']` both times. A j seal recording
    any other lens fails (`_round_problem`), and a task-40 f round recording Privacy
    passes.

- **TC-2 Window (FR2)**
  - **Given**: a task past its g seal with edits to phase files, CHANGELOG, BACKLOG,
    the config version and a code file.
  - **When**: the producer runs with `--phase-stem=retrospective`.
  - **Then**: the window lists every bookkeeping path and no code path.

- **TC-3 Bookkeeping only (FR3)**. Each case is a j review seal over a range:
  - **Then offender** (the seal fails with a `problem`): a code path; a rename into
    the glob; a non-version config key; a one-line version-plus-key edit; a config
    absent at the start and created with version plus a key; unparseable JSON or
    invalid UTF-8 at one end; a moved baseline; a- missing or its baseline
    unparseable at one end.
  - **Then clean** (no problem): a version-only bump; a first-ever bump; a config
    created with version only; no bump.
  - **Also**: a duplicate-key config is judged last-key-wins (pinned). A j seal with
    a non-existent Start fails only itself, and the walk continues. A path holding a
    control character prints escaped.

- **TC-4 Round rules (FR4)**: fixtures (a)–(d) from b-, through j's round as f/g's.

- **TC-5 Post-seal (FR5)**. For each, both `closure(j)` and the squash are run:
  - **Given** a j review seal: a CHANGELOG, Lessons Learned, or Status-with-trailing-
    text edit refuses; the masked Status, Next Action and review-record lines plus
    the round directory pass; an untracked file refuses.
  - **Given** a j waiver: a Lessons Learned or BACKLOG edit refuses; a Status-only
    edit passes. The waiver lists `j-retrospective.md`.
  - **Given** no j seal: an edit to only `j-retrospective.md`, Lessons Learned and
    BACKLOG refuses; a raised version key plus another config key refuses.
  - A refused squash prints the j waiver line, and that waiver clears it.
  - **Old skill (d- amendment)**: with no j seal, the refusal names
    retrospective-extras.md § "Privacy round (Step 9a)" before the waiver line, the
    anchor resolves to a heading in that doc, and that section, the checkpoint-commit
    section and § Step 10 each lead to the round without the skill's Step 9a.

- **TC-6 j findings (D6)**: a j round with findings routes to the owner below and at
  the limit; an `applied` flag does not close it; a clean j round closes.

- **TC-7 Round limit (FR8)**:
  - **Given**: a reviewed phase at round 3, every finding flagged `applied`.
  - **When**: `control` and closure are asked.
  - **Then**: both say agent close, and the phase closes. Also: `raised` →
    both owner, with the same text; below the limit → `fix`.

- **TC-8 Docs (FR7)**: the four docs name j's window, the bookkeeping rule, the
  owner route and the limit decision; `cwf-manage validate` is clean with the hashes
  refreshed.

### Non-Functional Test Cases
- **Size (NFR3)**: net added production lines ≤150, read from the f- changeset
  count.
- **Reliability**: TC-3's unreadable-seal case; every refusal names one route.
- **Security**: TC-3 and TC-5's refusals fail closed; escaped paths (TC-3).

## Test Environment
### Setup Requirements
- Core Perl only; temp git repos per test (existing fixture helpers).
- AC3: the owner applies `<scratch>/task-325/skill.patch`, and j- runs in a fresh
  session.

### Automation
- `prove -rQ -j16 t/`, run in the background.

## Validation Criteria
- [ ] TC-1 to TC-8 pass
- [ ] Full suite green; existing tests unedited
- [ ] NFR3 within cap
- [ ] `cwf-manage validate` clean
- [ ] AC3: this task's j- closes and squashes through the privacy round

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-8 passed; AC3 passed at j-.

## Lessons Learned
The skill change was missed as non-bookkeeping work: a skill edit cannot wait for j-.
