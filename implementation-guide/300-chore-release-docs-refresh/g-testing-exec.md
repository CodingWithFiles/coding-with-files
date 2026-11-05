# Release docs refresh - Testing Execution
**Task**: 300 (chore)

## Task Reference
- **Tracker ID**: internal-300
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/300-release-docs-refresh
- **Template Version**: 2.2
- **Review Anchor**: 073c5fac194ca484bc04300f5d765da762a1f1ac
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready (scratch leaf with `replay/` and `entry-extract` present)
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results
TC-1 to TC-4, TC-6 and TC-7 ran as one scratch script, `task-300/tc 073c5fac` (`F` is the
f- commit). It printed 52 checks: **52 PASS, 0 FAIL**. TC-5 is the manual read below.

### Functional Tests

| Test ID | Test Case | Actual | Status |
|---------|-----------|--------|--------|
| TC-1 | README phase sets vs `.cwf/templates/<type>/` | All five Skips rows equal the letters missing from each type directory; the chain reads d → e → f → g; the symlinks are named authoritative | PASS |
| TC-2 | README `cwf-manage`/autoload | No `fix-security`, `list-releases` or `autoload`; the `COMMANDS.md#installation-management-cwf-manage` heading exists | PASS |
| TC-3 | COMMANDS table vs `cwf-manage help` | Same command set, with nothing missing and nothing extra; `/cwf-new-subtask 1 1.1` | PASS |
| TC-4 | Other docs | The stale strings are absent from DESIGN, CLAUDE.md and dead-code-audit-perl; `template-copier-v2.1` is out of the version-suffix list; all three `.d/` lists equal `ls`; SPEC has `main_branch` and `### Retired: \`trunk\`` | PASS |
| TC-5 | INSTALL manual read | **Method 1:** symlink guard :180 before `read-tree` :190–193; link loops :200–202; `fix-security && git commit` :207; stop paragraph :210–213. **Method 2:** guard :245–247 before the four `cp -r` :250–253; `chmod u+rx` :256 before the link loops :260–262; `fix-security` :266 after them; stop paragraph :269–271; Update is "Remove, then Install" :280; Remove covers four trees and three link sets :286–287 | PASS |
| TC-6 | BACKLOG per-entry | (a), (g), (h) and (m) are absent from `list --all-items` and present under Task 300's Retired Backlog Items, with notes naming 229, 272, 289 and 275. `git diff 9c760d73 073c5fac -- CHANGELOG.md` is one pure-addition hunk, the Task 300 block. All 11 re-added or added entries (b–f, i–l, o, n) extract to one match equal to their intended files. Stale identifiers: 0 hits, except `hierarchy-resolver` ×1, the (d) "which replaced hierarchy-resolver" historical mention recorded in f-. One entry owns the dead `aggregate`/`get_workflow_status`. (b) states narrow-only and non-overridable refusals. (n) names both citers | PASS |
| TC-7 | AC4 replay | Precondition holds: `HEAD == 073c5fac`, both files clean (robustness finding 2 from f-). Checked out 9c760d73, replayed 25 calls, and `git diff --quiet 073c5fac` exited 0. Restored from `F`, and the tree is clean | PASS |

### Non-Functional Tests
- **Reliability (NFR5)**: `backlog-manager validate` passed after every mutation (f-) and
  at the tip.
- **Security (NFR4)**:
  - `cwf-manage validate`: OK at the tip.
  - None of the 32 paths in `git diff --name-only 9c760d73 HEAD` is recorded in
    `script-hashes.json` (`grep -F -f` count 0).
  - No sha256 violation was seen.
- **Regression**: `prove -r t/` at the tip: PASS (156 files, 3187 tests).

## Test Failures

None in the deliverables. The first two runs failed on bugs in the test script itself:
- TC-3's regex kept the closing backtick;
- `tc-readback/` was not created;
- (n) had no intended task-type and priority files to compare against.

All three were fixed in the script, and nothing under test changed.

### Negative control (from best-practice review)
`task-300/negctl` runs each absence pattern from TC-2, TC-4 and TC-6 against the
9c760d73 baseline. All 12 matched there (for example `autoload` ×3 in README and
`validate_temp_path_allowlist` ×4 in BACKLOG). So each zero-hit PASS at the tip shows
that a real change happened, not that a pattern was wrong.

## Coverage Report

Every FR1, FR2 and FR3 item has its check above: FR2 (a)–(n), plus deviation (o) from f-.
Docs only, so there is no code coverage.

## Pass 2 Results

This pass re-runs every TC against `F` = `20b82091`, the f- Pass 2 commit (FR4 plus the
Pass 2 review fixes). The scratch scripts are `task-300/tc 20b82091`, now including (p),
the re-added terminology entry, and `task-300/tc8`. **71 checks: 71 PASS, 0 FAIL** (53
from `tc`, 18 from `tc8`).

| Test ID | Test Case | Actual | Status |
|---------|-----------|--------|--------|
| TC-1 to TC-4 | As in Pass 1 | Unchanged results | PASS |
| TC-5 | INSTALL manual read (Pass 2 text) | **Method 1:** the guard at :180 is its own block, followed by "stop here" and the missing-root note at :183. `read-tree` follows at :195–198, then the link loops :205–207 and `fix-security && git commit` :212. The stop paragraph at :215 unstages and deletes the trees and says a pass proves intact, not genuine. **Method 2:** the guard at :253 is its own block, "stop here" at :258, then `cp -r` :263–266, `chmod u+rx` :269 before the link loops :273–275, and `fix-security` :279. The stop paragraph at :282 removes the trees. Update at :294 runs the guard before Remove. Remove is at :302–303 | PASS |
| TC-6 (+T9) | BACKLOG per-entry | Every Pass 1 check still holds. The CHANGELOG diff is still one pure-addition hunk. All 12 entries, (b–f, i–l, o, n, p), extract to one match equal to their intended files. (p) is intended and extracted at `Very High` | PASS |
| TC-7 (+T9) | AC4 replay | Precondition: `HEAD == 20b82091`, both files clean. Checked out 9c760d73 and replayed all 27 logged calls; `git diff --quiet 20b82091` exited 0. Restored from `F`, and the tree is clean | PASS |
| TC-8 | Phase terminology | The glossary has `## phase` and `## workflow`, both in the Index. The phase-set and `wf` entries say "phase files", with `wf step files` deprecated, and "Workflow steps / phases" is gone. Both completeness greps return nothing at the tip, and both hit at `073c5fac` (negative control). `#default-phase-sets` is linked from central-template-pool, decomposition-guide and workflow-overview, and resolves to `## Default Phase Sets`. The rubric and installmanifest tests pass. The rules files say "phase file(s)" with no "wf/workflow step". `validate` is OK, and all three hashed files are `0400` | PASS |

- **NFR5**: `backlog-manager validate` exits 0 at the tip.
- **NFR4**:
  - `cwf-manage validate` is OK.
  - Of the paths changed between 9c760d73 and HEAD, the only hash-recorded ones are
    FR4's three: glossary, central-template-pool and install-manifest
    (`task-300/nfr4`). Each was refreshed in the commit that edited it.
  - No sha256 violation was seen.
- **Regression**: `prove -r t/` at the tip: PASS (156 files, 3187 tests).

## Pass 3 Results

This pass re-runs every TC against `F` = `e1fa6de4`, the f- Pass 3 commit (the owner's
2026-10-06 decisions plus the Pass 3 review fixes). `task-300/tc e1fa6de4` now includes
(q), the new symlink-check entry, and `task-300/tc8` runs unchanged. **72 checks: 72
PASS, 0 FAIL** (54 from `tc`, 18 from `tc8`).

| Test ID | Test Case | Actual | Status |
|---------|-----------|--------|--------|
| TC-1 to TC-4 | As before | Unchanged. The README table still matches the symlinks | PASS |
| TC-5 | INSTALL manual read (Pass 3 text) | **Method 1:** the guard at :181, with a comment saying targets are compared as text, so a chain of links is not caught. "Stop here" at :184, `fix-security && git commit` at :213, and the stop paragraph at :216 says only recorded files are checked. **Method 2:** the guard at :255, "stop here" at :260, `fix-security` at :281, and the stop paragraph at :284. Update at :296 runs the guard first | PASS |
| TC-6 (+q) | BACKLOG per-entry | All 13 entries (b–f, i–l, o, n, p, q) extract to one match equal to their intended files | PASS |
| TC-7 | AC4 replay | Precondition: `HEAD == e1fa6de4`, both files clean. Replayed all 28 calls from 9c760d73, and `git diff --quiet e1fa6de4` exited 0. Restored, and the tree is clean | PASS |
| TC-8 | Phase terminology | Unchanged from Pass 2 | PASS |

- **NFR5**: `backlog-manager validate` exits 0.
- **NFR4**:
  - `cwf-manage validate` is OK.
  - Hash-recorded paths changed since 9c760d73: FR4's three, plus
    `.cwf/docs/conventions/shell-hygiene.md`.
  - **Deviation from the plan**: the plan allowed only FR4's three. The fourth comes
    from the owner's `prove -rQ` decision: the convention prescribed the old invocation
    and called it "already summary-only", which was false. Its digest was refreshed in
    the commit that edited it (`e1fa6de4`), and it is back at `0400`.
  - No sha256 violation was seen.
- **Regression**: `prove -rQ t/` (the new invocation) at the tip: PASS, 156 files and
  3187 tests, in 281 lines of output against 437 for bare `prove -r t/`.

## Review: testing-exec

### Security Review

**State**: no findings

### Best-Practice Review

**State**: findings

Report: `implementation-guide/300-chore-release-docs-refresh/changeset-reviews/testing-exec/073c5fac194c-1791266257/best-practice.md`

## Review Dispositions
The sections above record the Pass 3 round (`073c5fac194c-1791266257`). Pass 2's reports
are in `073c5fac194c-1791238763`. In Pass 1
(`073c5fac194c-1791225488`), security found nothing and best-practice had one finding:
the absence checks had no negative control. It was applied; see "Negative control"
above. All three rounds: `changeset-context: present`, `run-attribution: ok`.

**Pass 3** (security: no findings):
- **Best-practice 1**: the new-task skills now name the rubric's "Ambiguity Prompt
  Format" heading, but the test pinned only "Resolution Algorithm", so renaming that
  heading would have passed silently. That is the failure that made T8 necessary.
  Fixed: `t/task-type-inference-rubric.t` now requires that heading too, and it passes
  (30 tests).
- **Best-practice 2**: no check covered Pass 3's own claims. Fixed by checking each one:
  - **README "v2.0 still read in this release"**: confirmed in code.
    `CWF::TaskLayout` detects v2.0 by `a-plan.md` (:61, :280) and dispatches to
    `CWF::WorkflowFiles::V20::phase_set` (:655). `status-aggregator-v2.0` and
    `context-inheritance-v2.0` are still shipped.
  - **The skills' pointer**: both headings it names now resolve under test (above).
  - **Rubric step order**: read in f-, and the security reviewer confirmed it.
- **Best-practice 3**: two stale lines in the test file (a "step-letter" comment and
  "canonical-table row" messages) now say "phase-letter" and "default-phase-set table
  row".
- **Security pattern note**: f- recorded only a shortened digest of the owner-run
  `task-300/apply-skill-dedup`. In full it is
  `8ad3c08042d46d792877a32666409714f8f41321d66c101b39133e3aface5525`; the reviewer
  recomputed it, and the script's effect is exactly the two SKILL.md hunks.

**Pass 2**:
- **Security 1 / Best-practice 1**: Actual Results still described Pass 1 only (TC-1 to
  TC-7, "no hashed path changed"). Fixed: it now carries a Pass 2 line naming TC-8, the
  three refreshed digests and the install-manifest rules entry.
- **Security 2** (pattern risk): T8 was applied by the owner running the agent-written
  scratch script `task-300/apply-t8`, which no changeset includes. Its body was shown in
  this session before the run. Recorded now:
  - sha256 `421c0294c5616394fdef7d8516a245676741045f0167460c60babf304b1ce0c7`;
  - mtime 20:09:32 UTC, its creation time, so it has not been rewritten since it was
    written and shown.
  
  Its effect is exactly the two `SKILL.md` hunks in this changeset. For future
  owner-applied edits, prefer a reviewed diff the owner runs `git apply` on.
- **Best-practice 2**: the new-task skills restating the rubric's algorithm is the same
  item as f-'s Improvements 3, left for the owner.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-7 pass, including the byte-for-byte AC4 replay. `prove -r t/`,
`backlog-manager validate` and `cwf-manage validate` are green at the tip. No hashed path
changed. AC1–AC4 hold.

**Pass 2** (the current state; it supersedes the Pass 1 line above): TC-1 to TC-8 pass at
`20b82091`, including the 27-call AC4 replay. Three hash-recorded paths changed:
glossary, central-template-pool and install-manifest. Their `script-hashes.json` digests
were refreshed, as was `install-manifest.json`'s entry for
`.claude/rules/cwf-workflow-files.md`, each in the commit that edited the file, and
`validate` is OK. `prove -r t/` and `backlog-manager validate` are
green. AC1–AC4 and FR4 hold.

**Pass 3** (the current state; it supersedes the lines above): TC-1 to TC-8 pass at
`e1fa6de4`, including the 28-call AC4 replay. Four hash-recorded paths have changed:
FR4's three plus `shell-hygiene.md`, which is a recorded deviation. Each was refreshed in
the commit that edited it, and `validate` is OK. `prove -rQ t/` and `backlog-manager
validate` are green.

## Lessons Learned
A drift test must pin every heading its consumers cite; the second rubric heading was
unguarded until Pass 3.
