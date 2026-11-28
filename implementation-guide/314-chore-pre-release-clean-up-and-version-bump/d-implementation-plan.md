# pre-release clean-up and version bump - Implementation Plan
**Task**: 314 (chore)

## Task Reference
- **Tracker ID**: internal-314
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/314-pre-release-clean-up-and-version-bump
- **Template Version**: 2.2
- **Review Anchor**: 8362c0e51cebc8e6534165613458713dc3e8d10f
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement pre-release clean-up and version bump following the approved design and requirements.

## Trade-offs
<!-- See `implementation-planning.md`, "Trade-offs and size". -->
- **Spends / buys**: spends `Efficient` (nine hash refreshes for wording-only edits);
  buys `Correct` and `Useful` (release-facing text names the version that removes each
  old name, and the CHANGELOG headings state what changed).
- **Expected size**: 14
- **Existing code (from a-)**: a- named none; b-'s scope changes brought in seven
  scripts. Each **changes**, string literals and usage text only: `cwf-manage` (one
  `log_msg` literal) and six help/usage strings. No logic, control flow or interface
  changes; the trade-off is two `script-hashes.json` lines per file. The heading
  generator `resolve_task_title_from_dir` **stays** (FR4b backlogs it).

## Workflow
No new behaviour, so no new test: each edit is a wording change verified by search (e-).
Verify the file is unchanged since its hash was set → edit → diff → refresh hash →
validate, per file.

## Files to Modify
Line numbers are as at the baseline commit `967db700`.

### Primary Changes — full form (FR2: names v2.1 and `v2.0.314`)
- `.cwf/docs/workflow/versioning-standard.md:39-40` — "The old key is still read until
  the next minor release," → "The old key is still read in v2.0 and removed in v2.1
  (`v2.0.314` is the last release that reads it),"
- `.cwf/docs/context/state-tracking.md:201` — "until the next minor release" → "until
  v2.1 (`v2.0.314` is the last release that prints it)"
- `.cwf/docs/context/state-tracking.md:207` — the same change.
- `.cwf/docs/glossary.md:1568-1569` — "accepted with a warning until the next minor
  release." → "accepted with a warning until v2.1 (`v2.0.314` is the last release that
  accepts them)." Rewrap the paragraph to its existing width if needed.
- `.cwf/docs/skills/security-review.md:268` — "and removed in the next minor per" →
  "and removed in v2.1 (`v2.0.314` is the last release that honours it) per"; rewrap.
- `.cwf/scripts/cwf-manage:1494` — "and is read until the next minor release (reported,
  not a " → "and is read until v2.1; v2.0.314 is the last release that reads it
  (reported, not a ". Still one sentence; NFR2's "(reported, not a violation)" kept.
  No backticks: this is terminal output.

### Primary Changes — short form (FR2: "removed in v2.1")
- `.cwf/scripts/command-helpers/review-report-preserve:775` (POD usage) — "until the
  next minor release." → "until v2.1."
- `.cwf/scripts/command-helpers/alignment-resolve:143` — "removed next minor" →
  "removed in v2.1"
- `.cwf/scripts/command-helpers/best-practice-resolve:200` — the same.
- `.cwf/scripts/command-helpers/security-review-changeset:1055` — the same.
- `.cwf/scripts/command-helpers/security-review-classify:139` — "is removed next
  minor." → "is removed in v2.1."
- `.cwf/scripts/command-helpers/workflow-manager.d/control:48` — "removed next minor"
  → "removed in v2.1"

### Primary Changes — CHANGELOG (FR1)
- `CHANGELOG.md` — retitle with `backlog-manager changelog --task=N --title-file=…`,
  one call per task, each title in a scratch file:
  - 313 → "upgrade path fixes for the last 2.0 release"
  - 311 → "a missing versioning.major_minor is reported, not silent"
  - 310 → "fresh cwf-init passes on symlinked rules and absent base-path"
  - 314 → the title part of its squash-commit subject (no `Task 314: ` prefix, no
    `(v2.0.314)` suffix), chosen at j- before the squash and written by the same call
    in the retrospective's CHANGELOG step. Recorded here so j- does not let the
    slug-derived default stand.

### Supporting Changes
- `README.md:196-197` (FR3) — the example `"major_minor": "v1.1"` /
  `"last_released": "v1.1.232"` → `"v2.0"` / `"v2.0.313"`. An example value, not a pin,
  so it is not one of the `v2.0.314` sites AC5 checks.
- `BACKLOG.md` (FR4a) — `backlog-manager modify --uid=eDIblssUkJndpF7fG0MNFA
  --append-body-file=…` adding one paragraph: "v2.1 is the release that removes them;
  `v2.0.314` is the last release that has them." Title unchanged.
- `BACKLOG.md` (FR4b) — `backlog-manager add`, chore, Medium, identified in Task 314:
  "CHANGELOG titles derived from the task directory drop dots and hyphens". Body: the
  three cases (310 "cwf init", 311 "majorminor", 313 "20"), the source
  `resolve_task_title_from_dir` in `backlog-manager`, and the manual workaround
  (`changelog --title`).
- `.cwf/security/script-hashes.json` (NFR4) — the `sha256` of the nine hash-recorded
  files above (`glossary.md`, `security-review.md` and the seven scripts), each
  recomputed with `sha256sum` after its edit. No other entry changes.
- `versioning.last_released` (FR5) — written by `cwf-version-bump` at j-; nothing here.

Out of scope (b-): code comments and lib POD saying "next minor"; the test comment at
`t/review-report-preserve.t:375` (under `t/`, excluded by AC2).

## Implementation Steps
### Step 1: Wording edits
- [ ] **Before any edit**: run `cwf-manage validate` and record the result in f-. It
      must report no sha256 violation for any of the nine files. A sha256 violation
      stops the step: surface it to the owner, never refresh over it. A permission
      violation is fixed on sight with `cwf-manage fix-security`.
- [ ] For each of the nine files, before editing it: `git log --oneline
      <last-hash-set-commit>..HEAD -- <path>` (`hash-updates.md` § "Pre-refresh
      verification"), where the last-hash-set commit is the last commit that changed
      that file's `script-hashes.json` entry. Record each result in f-. Any commit in
      the range that is not a known, intended change stops the step, as above.
- [ ] Make the six full-form and six short-form edits above with the Edit tool. Keep
      the `cwf-manage` literal within its neighbours' width by re-splitting the
      concatenation.
- [ ] For each of the nine files: `git diff -- <path>` shows only the planned wording
      change; then `sha256sum` and edit its `script-hashes.json` entry.
- [ ] Restore each edited script's working mode to its recorded mode if the edit
      changed it; run `cwf-manage validate` again (fix-security on a permission
      violation; surface any sha256 violation).

### Step 2: CHANGELOG and README
- [ ] Retitle 310, 311 and 313 through `backlog-manager changelog`.
- [ ] Edit the README example.

### Step 3: Backlog
- [ ] FR4a append and FR4b add through `backlog-manager`.

### Step 4: Check
- [ ] `git grep -n -i "next minor"` with AC2's exclusions; compare by file and text
      with the FR2 exempt list.
- [ ] `prove -rQ t/` and `cwf-manage validate`.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Review: implementation

Run key: `9befdadc1ada-1795870877`

### Improvements Review

**State**: no findings

Summary: the twelve wording edits match the repository's "next minor" hits exactly; manual hashing and the pre-refresh checks are what the hash convention requires, and backlog-manager is reused, so nothing can be cut

### Misalignment Review

**State**: no findings

Summary: the only new change, Task 314's own CHANGELOG title without prefix or suffix, uses the existing backlog-manager title-file option; the hash refresh still follows the hash-updates convention

### Robustness Review

**State**: no findings

Summary: the Task 314 CHANGELOG title is now the bare title without task prefix or version suffix, as asked last round; the twelve edit sites still match the repository and every hash refresh still checks validate, history and diff first

### Security Review

**State**: no findings

Summary: wording-only release clean-up; the only change this round limits Task 314's own changelog title to its title text, and hash refreshes stay gated by validate, a git-log check since each hash was set, and a diff before rehashing

### Best-Practice Review

**State**: no findings

Summary: wording-only release clean-up; the cwf-manage message keeps its break-before-operator layout, the help and POD edits stay within their line widths, and the one change this round (dropping the task prefix and version suffix from Task 314's CHANGELOG title) raises no practice issue

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
