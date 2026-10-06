# Release docs refresh - Testing Plan
**Task**: 300 (chore)

## Task Reference
- **Tracker ID**: internal-300
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/300-release-docs-refresh
- **Template Version**: 2.1
- **Review Anchor**: 48a42486dce5bb94baa461017ee5bf1d290acafa

## Goal
Show that AC1–AC4 of `b-requirements-plan.md` hold at the task's tip, using the decisions in
`d-implementation-plan.md`.

## Test Strategy
### Test Levels
- **Regression (automated):** the existing suites only. No code changes, so no new unit
  tests: `prove -r t/`, `backlog-manager validate` and `cwf-manage validate`.
- **Acceptance (scripted checks):** each FR item is checked against its named source of
  truth (NFR2) with a grep, or a comparison against tool output.
- **Provenance (AC4):** replay the logged `backlog-manager` calls from the baseline and
  compare byte-for-byte.

### Coverage Targets
- Every FR1, FR2 and FR3 item, (a)–(n), has exactly one check below, and f- records its
  result.
- No new test files. Docs-only changes have no code path to cover.

## Test Cases
### Functional Test Cases
- **TC-1 README phase sets (FR1(a))**
  - **Given** README at the tip.
  - **When** each type's phase list or skip line is compared with
    `ls .cwf/templates/<type>/`.
  - **Then** the two agree for all five types. The generic chain reads in the order d → e
    → f → g, and README names the symlinks as authoritative.
- **TC-2 README `cwf-manage` and autoload (FR1(b)(c))**
  - **Given** README at the tip.
  - **When** grepping it for `fix-security`, `list-releases` and `autoload`.
  - **Then** there are no matches, and the
    `COMMANDS.md#installation-management-cwf-manage` link target heading exists.
- **TC-3 COMMANDS.md (FR3(a))**
  - **Given** the COMMANDS.md `cwf-manage` table.
  - **When** compared with the command names in `cwf-manage help`.
  - **Then** every subcommand in `help` has a row and no row lacks one. The
    `/cwf-new-subtask` example takes a numeric parent.
- **TC-4 Other docs (FR3(b)–(g))**
  - **When** grepping each doc for its stale string: `looser, filter` (DESIGN.md),
    `Manual validation` (CLAUDE.md), `list-form invocations` (dead-code-audit-perl.md),
    and `template-copier-v2.1` in design-alignment's version-suffix list.
  - **Then** none matches.
  - CWF-PROJECT-SPEC.md mentions `main_branch` and has a `Retired: trunk` heading.
  - design-alignment lists every `.d/` subcommand that
    `ls .cwf/scripts/command-helpers/*.d` shows.
- **TC-5 INSTALL.md (FR3(e))**
  - **Given** the INSTALL.md Methods 1 and 2.
  - **Then**:
    - Method 2 Install names all four trees and three link loops;
    - `chmod u+rx` comes before `fix-security`, which comes after the link loops;
    - a stop-on-failure sentence follows each `fix-security`;
    - Update reads as Remove then Install;
    - Remove covers all four trees.
  - This is a manual read, with the line numbers recorded in g-.
- **TC-6 BACKLOG per-entry checks (FR2, AC2)**
  - **Retired** (a), (g), (h), (m): the title is absent from `backlog-manager list` output
    and present under **Task 300's** `### Retired Backlog Items` in CHANGELOG.md, with a
    note naming the delivering or obviating task: (a) Tasks 229/299, (g) Task 272, (h) Task
    289, (m) Task 275.
  - No CHANGELOG entry other than Task 300's changes:
    `git diff 9c760d73 -- CHANGELOG.md` touches only the Task 300 block.
  - **Re-added** (b)–(f), (i)–(l): `entry-extract` on the new title succeeds (exactly one
    match), and its fields equal the intended scratch files (NFR5).
  - None of these stale identifiers has an active-entry match in BACKLOG.md:
    `validate_read_path_allowlist`, `validate_temp_path_allowlist`, `hierarchy-resolver`,
    `%WORKFLOW_FILES`, `subagentstop-payload-capture`.
  - Exactly one entry concerns the dead `aggregate`/`get_workflow_status` ((l) owns it,
    (f) cross-references it).
  - (b)'s body states narrow-only and non-overridable absolute and `..` refusals.
  - (n) exists and names both `autoload.yaml` citers.
- **TC-7 AC4 replay**
  - **Given** the f- commit `F` and `task-300/replay/` (`calls.log` plus the durable
    inputs).
  - **When**, steps in order:
    1. `git checkout 9c760d73 -- BACKLOG.md CHANGELOG.md`.
    2. For each log line in order: copy its inputs into the leaf, then run the call.
    3. `git diff --quiet F -- BACKLOG.md CHANGELOG.md`.
    4. `git checkout HEAD -- BACKLOG.md CHANGELOG.md` to restore.
  - **Then** the diff is empty: exit 0.
  - On mismatch, record the diff and still restore.

- **TC-8 Phase terminology (FR4, added 2026-10-05)**
  - **Given** the tip after f- Pass 2, with T8 applied by the owner.
  - **Then**:
    - **Glossary**: `## phase` and `## workflow` exist and are in the Index. The phase-set
      and `wf` entries say "phase files" and name `wf step files` only as deprecated.
      "Workflow steps / phases" is gone from "Not defined here".
    - **Completeness**: excluding `implementation-guide/`, CHANGELOG and BACKLOG, both
      `git grep -n -i -E 'step[- ]sets?|canonical-step'` and
      `git grep -n 'Canonical Step$'` return nothing.
    - **Negative control**: both greps hit at `073c5fac`, the f- Pass 1 commit.
    - **Anchors**: every `#default-phase-sets` link resolves to the heading
      `## Default Phase Sets`.
    - **Tests**: `prove t/task-type-inference-rubric.t t/installmanifest-integrity.t`
      passes.
    - **Rules**: `.cwf/rules-inject.txt` and `.claude/rules/cwf-workflow-files.md` say
      "phase file(s)" and no longer "wf step" or "workflow step".
    - **Hashes**: `cwf-manage validate` is OK after the refresh of the three recorded
      sha256 entries (glossary, central-template-pool, install-manifest) and the
      `install-manifest.json` entry for the rules file. All three hashed files are at
      `0400`.
- **TC-6/TC-7 extension (T9)**
  - The terminology entry, re-added, extracts to one match with Priority `Very High`,
    equal to its intended files.
  - The AC4 replay of the extended `calls.log` from `9c760d73` reproduces the f- Pass 2
    commit byte for byte. The precondition is unchanged: `HEAD` = that commit, and both
    files are clean.

### Non-Functional Test Cases
- **Reliability (NFR5):** `backlog-manager validate` exits 0 after every mutation (logged
  in f-) and at the tip.
- **Security (NFR4):**
  - `cwf-manage validate` passes at the tip.
  - `git diff 9c760d73 --stat` touches no path recorded in
    `.cwf/security/script-hashes.json`, except FR4's three: glossary,
    central-template-pool and install-manifest. Each of those is refreshed in the same
    commit as its edit (TC-8).
  - Any sha256 violation is surfaced, never smoothed.
- **Regression:** `prove -r t/` is all green at the tip.

## Test Environment
### Setup Requirements
- The task branch at the tip, plus the scratch leaf
  `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-300/` with `replay/` and
  `entry-extract`. If a reaper has removed the leaf, TC-6's read-back and TC-7 cannot run:
  record them as blocked, not passed.
- `PERL5OPT=-CDSLA` from the settings environment. It is not set inline.

### Automation
- No CI. Checks run by hand in g-, each with its command and result recorded.

## Validation Criteria
- [ ] TC-1 to TC-8 pass.
- [ ] `prove -r t/`, `backlog-manager validate` and `cwf-manage validate` pass at the tip.
- [ ] No hashed path changed, except FR4's three, which were refreshed in-task.

## Decomposition Check
One signal fires (Independence), so no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-8 pass at `e1fa6de4`; the AC4 replay (28 calls) reproduces it byte-for-byte.

## Lessons Learned
Scripted checks (`tc`, `tc8`) made each re-execution pass a single command.
