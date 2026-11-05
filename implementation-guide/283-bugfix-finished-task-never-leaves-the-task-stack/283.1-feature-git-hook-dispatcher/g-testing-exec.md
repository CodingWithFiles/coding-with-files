# git hook dispatcher - Testing Execution
**Task**: 283.1 (feature)

## Task Reference
- **Tracker ID**: internal-283.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 283
- **Branch**: feature/283.1-git-hook-dispatcher
- **Template Version**: 2.2
- **Review Anchor**: aec2042fa933c22c45f2e318bf03d4b182d4bd8a
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

### Functional Tests
Every TC below passes on this branch. They come from `e-testing-plan.md`, plus the cases
added in f's review rounds (marked *review*).

| Test ID | Test Case | Status | Notes |
|---------|-----------|--------|-------|
| TC-V1–V4 | `verified_paths` digests; dest allowlist in both mirrors; clean copies | PASS | V3 now also asserts the installer refuses `git-hooks`/`tree` |
| TC-V5, V7, V9 | edited copy; symlinked stub or `.d`; only when the path is `.githooks` | PASS | red with the check disabled (below) |
| TC-V6, V8 | a project's own files; no `.githooks/` | PASS | negative cases; pass either way |
| TC-V10 *review* | an unreadable `.d` is a violation | PASS | red with the check disabled |
| TC-D1–D9 | order, bad parts, input, early exit, failure, names, verification, swap, empty | PASS | |
| TC-D10 | terminal stdin, by hand | PASS | below |
| TC-D11 *review* | a part with no `#!` runs with `/bin/sh` | PASS | see "Test Failures" |
| TC-S1 | a real `git checkout` runs the stub and a part | PASS | |
| TC-S2 *review* | a stub with no dispatcher names it | PASS | |
| TC-I1–I16 | the install cases | PASS | I2, I5, I6 and I8 were extended in review |
| TC-I17, I18 *review* | unreadable directories refuse; uncommitted and per-hook warnings | PASS | |
| TC-NO-GRANT *review* | no agent Bash grant for the dispatcher | PASS | red without the exclusion |

**Fail-first, re-established here** (f could not record these cleanly). The suite ran
from a scratch copy of `.cwf/` and `t/`, with the code under test disabled:
- **`validate` check disabled** (the `_githooks_violations` call removed): TC-V5, V7,
  V9 and V10 go red. V1–V4, V6 and V8 stay green, as expected.
- **`%NO_AGENT_GRANT` line removed**: TC-NO-GRANT goes red.
- **TC-I8's new cases against the pre-fix code** (`aec2042`'s `cwf-apply-artefacts`
  and `CWF::GitHooks`):
  - "unrelated override: path set" goes red.
  - The equal-override case at first stayed green: the old blanket skip also kept the
    originals, and its message also matched `/overrid/`. So it did not prove the fix.
    It was tightened to assert that the step went ahead, and to match the re-read's
    own message. It then went red on the old code.
  - On the current code with only the re-read's `$p->{env}` removed, "caught by the
    re-read" and "original kept" go red. That line is what protects the originals.

**TC-D10, by hand.** `script -qec` gave the dispatcher a real pty on stdin (confirmed
with `[ -t 0 ]`), and a part ran under `pre-commit`. The run returned in 0 s with exit 0,
and the part read 0 bytes. It did not wait for input.

**E5, self-hosting on this repository.**
1. This repo's `core.hooksPath` was an absolute path to `.git/hooks`, which held only
   samples.
2. An untracked probe was created: `.githooks/post-checkout.d/90-probe`.
3. The install was run from a scratch source root. It held only the `git-hooks` entry,
   the repo's templates and the repo's real `script-hashes.json`.
   - A full `cwf-apply-artefacts` run is not clean on the CwF source repo: there is a
     rules-bundle conflict and a `.gitattributes` line to add.
4. The result:
   - nothing moved, and the 14 samples were left in place;
   - the `post-checkout` stub was written;
   - `cwf.previousHooksPath` = `<repo>/.git/hooks` (the absolute path);
   - `core.hooksPath` = `.githooks`;
   - the "not committed" warning was given.
5. `git checkout` ran the probe: `probe ran: 3 args: aec2042… aec2042… 1`.
6. `cwf-manage validate` was OK with the live check active. After the stub was
   tampered with, it reported a `sha256` violation on `.githooks/post-checkout`.
7. The probe, the stub and `.githooks/` were removed, and validate was OK again.
   - `core.hooksPath` stays `.githooks`, per E5. No hooks ran here before, and 283.2's
     first part brings the stub on the next install.

### Non-Functional Tests
- **Security (NFR4)**: V3, V5, V7, V10, D1, D2, D6, D7, D8, I5, I13, I14 and NO-GRANT
  pass.
- **Reliability (NFR5)**:
  - I2: the original is kept as `.cwf-moved`;
  - I9 and I16's lock case pass;
  - I17: an unreadable directory refuses the step, and is never read as empty;
  - E5's first run met a sandbox-locked `.git/config` and stopped with `$EXIT_PATH`,
    leaving the config unchanged.
- **Usability (NFR2)**: every skip and warning in I5–I11, I17 and I18 names the hook or
  variable.
- **Performance**: not measured, per plan.

## Test Failures
Nothing fails now. Testing found three defects, each fixed in this phase:

1. **The environment skip fired in every Claude Code session** (found running E5).
   - **Reproduction**: in this session, `env` has `GIT_CONFIG_COUNT`,
     `GIT_CONFIG_KEY_0/1=safe.directory` and `GIT_CONFIG_PARAMETERS` (a proxy setting),
     all set by the harness.
   - **Effect**: A3's "any `GIT_CONFIG_*` set → skip" meant an agent-run
     `cwf-manage update` would never install the hooks.
   - **Fix**: `core.hooksPath` is read twice, with and without the overrides (they
     are passed back through `capture_git`'s `env`). The step is skipped only if the
     two reads differ. Phase 5's re-read now carries the overrides, so an override
     equal to the old value is still caught before the originals are touched.
   - **Tests**: TC-I8 was rewritten with three cases: an override that sets the path
     (skip), an unrelated override (goes ahead), and an equal override (the re-read
     catches it).
   - This narrows c's amendment A3. h carries the change forward; c is not edited
     here.
2. **The dispatcher's `/bin/sh` fallback was dead code** (found by the fail-first run).
   - TC-D11 passed with the fallback removed. Perl's `exec` is `execvp`, which already
     runs an ENOEXEC file with `/bin/sh`, as POSIX requires.
   - The line was removed, and the reason is kept as a comment. TC-D11 still pins the
     behaviour.
3. **E5's first config write failed.** This was an environment limit, not a defect: the
   sandbox mounts `/dev/null` at `.git/config.lock`. The helper stopped as designed. The
   write was re-run outside the sandbox, through the permission gate.

## Coverage Report
- 49 `TC-` subtests pass across the three new or extended files. Of those, the nine
  TC-A cases in `t/validate-security.t` predate this task.
- TC-NO-GRANT is in `t/cwf-claude-settings-merge.t`.
- Every Acceptance case in b FR1, FR2, NFR4 and NFR5 maps to a TC above.
- `prove -r t/`: 123 files, 2618 tests. The only failure is the known, pre-existing
  `t/backlog-roundtrip-live.t`.
- `cwf-manage validate`: OK.

## Review: testing-exec

Run key: `aec2042fa933-1790332504` (changeset-context: present; run-attribution: ok).

### Security Review

**State**: findings

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.1-feature-git-hook-dispatcher/changeset-reviews/testing-exec/aec2042fa933-1790332504/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/283-bugfix-finished-task-never-leaves-the-task-stack/283.1-feature-git-hook-dispatcher/changeset-reviews/testing-exec/aec2042fa933-1790332504/best-practice.md`

Run key: `aec2042fa933-1790332504` (changeset-context: present; run-attribution: ok).
Both lenses returned findings, and all were applied (see each report's Author
Response):
- an invariant comment: the re-injected `GIT_CONFIG_*` env is for config reads only;
- the `exec` comment states that the path always contains a `/`;
- a home path was removed from this file;
- TC-I8's fail-first record (above), with the equal-override case tightened.

After the fixes, validate is OK and the affected suites pass. The hashes for
`CWF::GitHooks`, `cwf-apply-artefacts` and `cwf-git-hook-dispatch` were refreshed.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- All planned and review-added tests pass.
- TC-D10 and E5 were checked by hand on this repository.
- Three testing findings, each fixed and tested: the environment skip was too broad,
  the fallback was dead code, and E5's first config write hit the sandbox lock.
- Hashes refreshed: `CWF::GitHooks`, `cwf-apply-artefacts` and `cwf-git-hook-dispatch`.

## Lessons Learned
See `j-retrospective.md`.
