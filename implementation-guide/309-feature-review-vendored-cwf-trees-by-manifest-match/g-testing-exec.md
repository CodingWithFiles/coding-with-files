# Review vendored CwF trees by manifest match - Testing Execution
**Task**: 309 (feature)

## Task Reference
- **Tracker ID**: internal-309
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/309-review-vendored-cwf-trees-by-manifest-match
- **Template Version**: 2.2
- **Review Anchor**: 1e251968e7b07beafbf1d4b6bdc8bf2bdcb5d8a8
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md
- [x] Run the full suite (`prove -rQ t/`)
- [x] Run the one-off g- measurements
- [x] Record results and failures

## Test Results

### Functional Tests
All automated cases run under `prove -rQ t/` (result in Coverage Report). Where each TC lives:

| TC | Result | Where |
|---|---|---|
| TC-1 clean laydown | PASS | `t/upstream-classify.t`; helper end to end in `t/security-review-changeset.t` (a 1500-line release file stays under the default cap) |
| TC-2 not upstream (edit, add, mode, symlink, shipped-file deletion) | PASS | `t/upstream-classify.t` |
| TC-3 dropped file, adopter deletion, edited-then-deleted, old release absent | PASS | `t/upstream-classify.t` |
| TC-4 fix round from the reviewed end | PASS | `t/upstream-classify.t` |
| TC-5 mismatch, downgrade, stray record | PASS | `t/upstream-classify.t`; helper: a record naming another release prints no rule and no note |
| TC-6 gate (no record, record in window, no plan, `HEAD`, branch, option-shaped, non-ancestor, historical non-install file) | PASS | `t/upstream-classify.t` |
| TC-7 reporting, three notes, NFR2 bound | PASS | `t/security-review-changeset.t` |
| TC-8 release records always reviewed | PASS | both files |
| TC-9 residual: forged orphan release | PASS | `t/security-review-changeset.t`, added in g-: the planted `.cwf/` file is set aside and the residual stated; `.githooks/pre-commit`, `.claude/settings.json` and `.cwf/version` reviewed |
| TC-10 every cause, incl. `release-in-history` (commit on HEAD and on a side branch) and a held `git-failed-diff-tree` | PASS | `t/upstream-classify.t` |
| TC-11 partial clone (a)–(c) | PASS | `t/upstream-classify.t`; (c) counts missing objects before and after with the source reachable, and fails when `--no-lazy-fetch` is removed (checked in f-). On this host's git 2.43, (b) is a silent full review |
| TC-12 post-round edit to a set-aside path | PASS | `t/security-review-changeset.t`, added in g-: the laydown is not a post-round change; an edit to `.cwf/a` after the round is |
| TC-13 keepalive refs, both methods, gc, rejecting hook | PASS | `t/install-bash-read-tree.t` |
| TC-14 pre-309 upgrade, both methods | PASS | one-off below |
| TC-15 linked worktree | PASS | `t/security-review-changeset.t` |
| TC-16 charset | PASS | `t/security-review-changeset.t` |
| TC-17 replace refs and grafts | PASS | `t/upstream-classify.t` |
| TC-18 pins | PASS | `t/upstream-pins.t`, `t/checkpoint-anchor.t`, `t/validate-security-coverage.t` |

**One-off measurements** (`<scratch>/task-309/g-oneoff.t`, not committed; run 2026-11-16, git 2.43.0):
- **FR3 AC1, byte identity.** The pre-task helper (`git archive dee4e704 .cwf`) and the new one, run in turn on the same source fixture (Baseline with no install record, `.cwf/` changed), wrote byte-identical `.out` files and identical stdout. The first `.out` was read aside before the second run. Same result on the variant with partial-clone config set, which takes classify past `diff-tree` and the config check into the gate. **PASS.** The plan's "forced pre-gate git failure" variant is replaced by this one: nothing outside the helper can make its `diff-tree` fail, and the held-failure path is covered in `t/upstream-classify.t`.
- **TC-14, a real upgrade.** Release R1 is the v1.1.257 tree and R2 this branch's tree. A consumer installed R1 with v1.1.257's own `install.bash` (pre-309: no keepalive ref, and for copy no fetch), then upgraded to R2 with R2's installer. Both methods: `refs/cwf/install/release` names R2; `classify` is `ok`; every eligible changed CwF file is set aside (215 paths), none left in review. **PASS** for read-tree and copy.
- **AC11, real-sized laydown, default cap, no exclusion configured.** The same upgrade through the real helper: 223 files changed, 215 set aside; **1,110 diff lines, 606 production, under the 1,000 cap, exit 0**. Measured without the set-aside, the same window is 61,722 lines, 50,831 production: exit 2. The three `upstream-*` notes print, with `upstream-ref v0.0.2`. **PASS.**
- **NFR1, git calls.** Through a counting `git` wrapper on `PATH`: `classify` made **12** git calls on the 215-path laydown, for both methods. **PASS** (bound 12).

### Non-Functional Tests
- **NFR1** (no network, bounded calls): 12 calls on a real laydown; TC-11(c) shows no fetch.
- **NFR2** (usability): at most three lines beyond the path list (TC-7). `security-review.md` names every cause token (`record-absent`, `record-unreadable`, `sha-malformed`, `commit-absent`, `release-unreadable`, `release-in-history`, `partial-clone`, `git-failed-<step>`), each with its remedy, and all four note tokens: checked by grep.
- **NFR4** (security): the negative cases TC-3, TC-6, TC-8, TC-9, TC-10 (`release-in-history`), TC-16 and TC-17 pass.
- **NFR5** (reliability): umask 0077 and `core.autocrlf=true` give the same set-aside (`t/upstream-classify.t`).

## Test Failures

None open. Fixture mistakes made and corrected while writing the g- checks, recorded because they cost time: TC-12's first version wrote the wf record in a different shape from the recorder's, so the probe counted the wf file itself. The first one-off used v2.0.308 as R1, which differs from this branch by only 7 CwF files, and an f- file created in the anchor commit, which the helper rightly rejected as `anchor-too-new`.

## Coverage Report
- Every `classify` state and every cause token is reached by at least one test.
- Every b- AC maps to a TC above, and every TC passes.
- Full suite: see Actual Results.

## Review: testing-exec

Run key: `04b81ca1dea9-1794870332`

### Security Review

**State**: no findings

Summary: the two new tests stay in temporary repos with local fetches only; one pins the known forged-orphan residual and checks hooks, settings and the install record stay in review, the other confirms a later edit to a set-aside file is still counted

### Best-Practice Review

**State**: no findings

Summary: the two new Perl subtests each assert both the accepted weakness and the case that must still be reviewed, and reuse the existing test helpers; the testing record maps every test case to a test or measured result

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
- `prove -rQ t/`: **PASS**, 178 files, 3,694 tests (2026-11-16, after the TC-9 and TC-12 subtests were added).
- `cwf-manage validate`: OK.
- One-off measurements: all PASS (above). The headline: a real upgrade from v1.1.257 to this branch drops from 50,831 production lines (over the cap) to 606, with 215 vendored files set aside and 6 files left in review.

## Lessons Learned
Measure on real data: the synthetic fixtures all passed, and only the real upgrade showed the size of the effect (50,831 → 606 production lines).
