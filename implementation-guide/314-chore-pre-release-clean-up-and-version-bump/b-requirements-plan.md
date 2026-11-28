# pre-release clean-up and version bump - Requirements
**Task**: 314 (chore)

## Task Reference
- **Tracker ID**: internal-314
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/314-pre-release-clean-up-and-version-bump
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for pre-release clean-up and version bump.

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
This task serves `Useful` and `Correct`: release-facing text that states the right thing
and names the version. It costs some `Efficient`: nine hash-recorded files are edited for
wording alone, each needing its hash refreshed. Correct outranks Efficient here, because an
adopter reading "next minor release" in the last 2.0 release cannot tell which version
removes the name. No task-specific weighting factors.

## Scope changes recorded
The a- plan's item 3 named four doc lines. The owner widened it twice (question dialog,
2026-11-28):
1. To the two shipped scripts that print the same phrase: `cwf-manage` (validate's
   message for the old `wf_step_config` key) and `review-report-preserve` (usage text).
2. After the requirements review (robustness-1) found the promise also written as
   "removed next minor": to every **user-visible** instance (help and usage text, docs).
   Code comments and lib POD stay as they are; the 2.1 task deletes them with the aliases.

## Functional Requirements
### Core Features
- **FR1 — CHANGELOG headings**: the headings for Tasks 310, 311, 313 and this task read
  as the task's squash-commit subject on `main`, less the `Task N: ` prefix and the
  version suffix:
  - 313: "upgrade path fixes for the last 2.0 release"
  - 311: "a missing versioning.major_minor is reported, not silent"
  - 310: "fresh cwf-init passes on symlinked rules and absent base-path"
  - 314: its own squash-commit subject, set at j- (its directory slug would drop the
    hyphen in "pre-release")

  The entries' bodies are unchanged. Resolves a-'s open decision on Task 311's wording:
  the commit subject, because it describes the fix and already exists.
- **FR2 — No unversioned removal promise**: every user-visible statement that a name or
  key is kept until, or removed in, the "next minor" release instead names v2.1 as the
  release that removes it. Twelve statements, in two classes:
  - **Full form**, also naming `v2.0.314` as the last release that has it, in the
    existing `v1.1.307` wording ("`v1.1.307` is the last release that reads them"); this
    resolves a-'s open decision on wording. The five docs, `versioning-standard.md:40`,
    `state-tracking.md:201`, `state-tracking.md:207`, `glossary.md:1569`,
    `security-review.md:268`, and the `cwf-manage:1494` validate message.
  - **Short form**, "removed in v2.1", in the six help and usage strings:
    `review-report-preserve:775`, `alignment-resolve:143`, `best-practice-resolve:200`,
    `security-review-changeset:1055`, `security-review-classify:139`,
    `.cwf/scripts/command-helpers/workflow-manager.d/control:48`. Every 2.0.x release
    has the alias, so v2.1 is the version a help reader needs; this keeps help lines
    short and the `v2.0.314` pin in six places, not twelve.

  Line numbers are as at the baseline commit; edits may move them.

  Exempt, with reasons:
  - Code comments and lib POD, not shown to adopters (owner's choice, scope change 2):
    `Common.pm:54`, `TaskContextInference.pm:302,316,832`, `Versioning.pm:223`,
    `best-practice-resolve:77`, `review-report-preserve:117`,
    `security-review-changeset:320,1943`, `security-review-classify:150`,
    `task-context-inference:22`.
  - Not a removal promise: `docs/conventions/design-alignment.md:131` and `:156` (the
    maintainers' general alias rule); `versioning-standard.md:85` and
    `cwf-version-seed:71` ("next minor" as a version computation).
- **FR3 — README example**: the `last_released` example in `README.md` shows a 2.0
  version.
- **FR4a — Existing backlog entry**: the body of "Remove the Task 306 old-name aliases at
  the next minor release" names v2.1 and `v2.0.314`. Its title is unchanged, because
  entries are referenced by title.
- **FR4b — New backlog entry**: a new entry records that CHANGELOG titles derived from
  the task directory drop dots and hyphens (Tasks 310, 311, 313), naming its source,
  `resolve_task_title_from_dir`.
- **FR5 — Version recorded**: at task close `versioning.last_released` is `v2.0.314`.

### User Stories
- **As an** adopter upgrading to the last 2.0 release **I want** the CHANGELOG headings
  to state what changed **so that** I can judge the upgrade from the headings alone.
- **As an** adopter still using an old name **I want** the docs and tool output to name
  the release that removes it **so that** I know which release I must migrate before.

## Non-Functional Requirements
### Performance (NFR1)
- Not applicable: wording only; no run-time path changes.

### Usability (NFR2)
- The `cwf-manage` message stays one sentence and keeps "(reported, not a violation)".
- A help-text line stays one line.

### Maintainability (NFR3)
- After retitling, the CHANGELOG tooling still treats each retitled entry as the task's
  one entry: updating an entry again with the same title neither duplicates it nor
  refuses.

### Security (NFR4)
- Every edited hash-recorded file has its `script-hashes.json` entry refreshed in the
  same commit as the edit (`.cwf/docs/conventions/hash-updates.md`). Nine files:
  `glossary.md`, `security-review.md`, `cwf-manage`, `review-report-preserve`,
  `alignment-resolve`, `best-practice-resolve`, `security-review-changeset`,
  `security-review-classify`, `workflow-manager.d/control`. A refresh covers only those
  files; no other entry changes. `cwf-manage validate` passes afterwards.

### Reliability (NFR5)
- No behaviour changes: a script edit is to string literals and usage text only; the
  test suite passes unchanged.

## Constraints
- Historical statements (`v1.1.307 is the last release that reads…`) stay as they are.
- The aliases themselves are not removed (2.1 work). The heading generator is not fixed
  (FR4 backlogs it).
- Tagging, pushing tags and creating the release stay with the owner.
- The `v2.0.314` pin holds only if no other task completes before the tag. If one does,
  that task re-pins every `v2.0.314` this task wrote to its own number, and the owner
  checks the pin against `last_released` before tagging.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: release-facing wording.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? Yes, but each is small.

No decomposition.

## Acceptance Criteria
- [ ] AC1 (FR1): The headings for 310, 311 and 313 equal the FR1 strings, and 314's equals its squash-commit subject; the 310, 311 and 313 bodies are byte-identical to `main`.
- [ ] AC2 (FR2): A case-insensitive search for `next minor` across tracked files, excluding `implementation-guide/`, `BACKLOG.md`, `CHANGELOG.md` and `t/`, returns only lines whose file and text match the FR2 exempt lines at the baseline commit (matched by content, not line number); the six full-form statements name v2.1 and `v2.0.314`, the six short-form ones name v2.1.
- [ ] AC3 (FR3): `README.md`'s `last_released` example is a `v2.0.N` version.
- [ ] AC4 (FR4a, FR4b): The existing entry's body names v2.1 and `v2.0.314` under its unchanged title; the new entry is present and names `resolve_task_title_from_dir`.
- [ ] AC5 (FR5, NFR4, NFR5): After j-, `last_released` is `v2.0.314`, and every `v2.0.314` this task wrote equals it; `cwf-manage validate` and `prove -rQ t/` pass; `script-hashes.json` changes only for the nine files NFR4 names.
- [ ] AC6 (NFR3): Updating one retitled CHANGELOG entry again with its new title leaves `CHANGELOG.md` byte-identical.

## Review: requirements

Run key: `5228e87e3f29-1795870358`

### Improvements Review

**State**: no findings

Summary: last round's help-string pin cut is applied; every requirement maps to one owner-approved deliverable and the statement and exempt lists match the repository exactly

### Misalignment Review

**State**: no findings

Summary: the twelve removal-promise rewrites and exempt lines match the repository, the nine hash refreshes are exactly the recorded files edited, and retitling uses the existing backlog-manager options

### Robustness Review

**State**: no findings

Summary: last round's line-number fragility in the exempt-line check is fixed by content matching; the split into full and short wording keeps counts, pin fallback and search coverage consistent

### Security Review

**State**: no findings

Summary: wording-only release clean-up; the nine hash refreshes are exactly the hash-recorded files edited, validate gate kept, no new attack surface

### Best-Practice Review

**State**: no findings

Summary: the split into full-form and short-form removal wording stays verifiable, and matching exempt lines by content at a baseline makes the search check unambiguous

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
