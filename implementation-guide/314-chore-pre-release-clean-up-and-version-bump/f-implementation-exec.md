# pre-release clean-up and version bump - Implementation Execution
**Task**: 314 (chore)

## Task Reference
- **Tracker ID**: internal-314
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/314-pre-release-clean-up-and-version-bump
- **Template Version**: 2.2
- **Review Anchor**: 10d5d26f170132dd9f808949a48ddded56e0c895
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–4 of d-, executed in order. Line numbers at HEAD matched the d- citations
(baseline `967db700`).

## Step Results

### Step 1: Wording edits
- **Planned**: pre-edit validate; per-file pre-refresh `git log`; the twelve edits;
  per-file diff, `sha256sum`, manifest edit; validate.
- **Actual**:
  - Pre-edit `cwf-manage validate`: OK (33 baselined items, no violation).
  - Pre-refresh check: for each of the nine files the last-hash-set commit is the
    file's own last commit (glossary.md `260ade7b`, security-review.md `d7191263`,
    cwf-manage `967db700`, security-review-changeset `260ade7b`, the other five
    `91d66e77`); `git log <set>..HEAD -- <path>` is empty for all nine.
  - The six full-form and six short-form edits made as planned. versioning-standard.md,
    glossary.md and security-review.md were rewrapped to their paragraph width. The
    `cwf-manage` literal now reads "…is read until v2.1; v2.0.314 is the last release
    that reads it (reported, not a violation); …", still over two concatenated
    lines.
  - `git diff` of each file shows only the planned wording. Nine `sha256` values
    refreshed through a scratch script (`refresh-hashes.pl`) that recomputes each
    digest and rewrites only that entry's value; `git diff` of the manifest is 9 lines
    changed. No mode changed. Post-edit validate: OK.
- **Deviations**: in round 1 the hash entries were written by a scratch script
  rather than by hand. Each digest it wrote was printed and matched the `sha256sum`
  output taken before it ran, and validate passed. After the round-1 findings,
  the two refreshes needed by the fix-round rewrap (glossary.md, security-review.md)
  followed the convention's steps exactly: `sha256sum`, then an Edit of the entry.
  The round-1 record wrongly claimed the glossary.md and security-review.md
  paragraphs were rewrapped; the fix rounds rewrapped them (glossary.md's last
  two lines in round 3, `sha256sum` and a hand edit again).

### Step 2: CHANGELOG and README
- **Actual**: `backlog-manager changelog --title-file` for 313, 311 and 310; the
  diff against `967db700` is those three heading lines only. README:196-197 now
  `"v2.0"` / `"v2.0.313"`.
- **Deviations**: none.

### Step 3: Backlog
- **Actual**: FR4a appended to "Remove the Task 306 old-name aliases at the next
  minor release" (title unchanged). FR4b added: "CHANGELOG titles derived from the
  task directory drop dots and hyphens" (chore, Medium, identified in Task 314).
- **Deviations**: none.

### Step 4: Check
- **Actual**: `git grep -n -i "next minor"` with AC2's exclusions returns only FR2's
  exempt lines (`versioning-standard.md` table row now at :86 after the rewrap
  added a line; same text). `cwf-manage validate` OK. `prove -rQ t/`: see g-.
- **Deviations**: none.

## Blockers Encountered

None.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (version bump is j-'s, per plan)
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `4d726621e6a5-1795872031`

### Security Review

**State**: no findings

Summary: whitespace-only rewrap of two glossary lines; the refreshed manifest digest matches the file on disk, the 0400 mode is unchanged, and no code or security control was touched

### Best-Practice Review

**State**: no findings

Summary: the glossary paragraph now wraps at one consistent width (its one-word last line cannot fit on the line above), and the implementation record now says accurately which round rewrapped it

### Improvements Review

**State**: no findings

Summary: the round-3 fix only re-flows two glossary lines and refreshes that file's hash by sha256sum and a hand edit; nothing duplicates existing code and nothing avoidable is added

### Robustness Review

**State**: no findings

Summary: whitespace-only rewrap of one glossary paragraph that no test depends on; its refreshed digest keeps 0400 and a wrong value would fail validate loudly; the implementation record now matches the file

### Misalignment Review

**State**: no findings

Summary: the glossary paragraph is now evenly wrapped, its single hash refresh follows the sha256sum-and-hand-edit convention, and the implementation record now matches the file

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during retrospective*
