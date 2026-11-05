# Staging leak, validate containment, num collisions - Retrospective
**Task**: 295 (bugfix)

## Task Reference
- **Tracker ID**: internal-295
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/295-staging-leak-validate-containment-num-collisions
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-04
- **Review Anchor**: 9e5092da3930da1d2afda75f7e1043c436ee83c0

## Executive Summary
- **Duration**: 2.0 active hours against 4.5 estimated.
- **Scope**: three of the four backlog items asked for (1, 2, 4). Item 3 (quarantine a
  sha-mismatched file with `chmod 000`) was parked by the owner before planning: it
  needs a design for CwF-developing-CwF.
- **Outcome**: all three fixed, each with tests that failed first; full suite 153 files,
  3120 tests, PASS; `cwf-manage validate` OK. One new backlog item (slug grammar).

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 295` on 2026-10-04 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.0 | −0.3 |
| b Requirements | 0.5 | 0.1 | −0.4 |
| c Design | 0.5 | 0.1 | −0.4 |
| d Implementation plan | 0.4 | 0.1 | −0.3 |
| e Testing plan | 0.3 | 0.0 | −0.3 |
| f Implementation | 1.5 | 1.4 | −0.1 |
| g Testing | 0.7 | 0.2 | −0.5 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.3 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 4.5 | 2.0 | −2.5 |

- **Variance**: planning ran far under; f- ran to estimate only because it took six
  review rounds. The plan-phase estimates assume human-paced drafting that active hours
  do not count.

### Scope Changes
- **Additions**:
  - Round-2 hardening of the private index: a leftover `.lock` is removed, and an
    unreadable index path is fatal (TC-295-A8, A9).
  - Phase-set history rows converged on the `internal-error: <detail>` shape, and the
    glossary notes slug uniqueness is checked only at creation (owner, round 2).
  - One shared error-line renderer, `CWF::TaskPath::error_line` (round 5).
- **Removals**: item 3 (quarantine) parked before planning.
- **Impact**: about +0.5 h in f-; no quality compromise.

### Quality Metrics
- **Test Coverage**: every AC has a case; TC-A7 (fork child) and TC-C8 (control-byte
  rendering) by inspection, with reasons recorded in g-.
- **Defect Rate**: none after the f- checkpoint. Review rounds caught: a dead manifest
  lookup, an empty error rendering two ways, an unguarded `require` path, and a wrong
  claim about the slug grammar.
- **Performance**: one added git call in `security-review-changeset` (NFR1, accepted).

## What Went Well
- The private index removed the problem rather than patching it: the END-block restore,
  the signal handlers and the PID guard all went, so there is no cleanup left to fail.
- Containment by wrapper: `_run_validator` protects every present and future validator,
  not one call site, and loading the module inside it made a compile failure
  containable for free.
- Reusing `enumerate_tasks`/`trap_unreadable`/`diag_path` kept the collision check small.
- Fail-first was recorded for every new case, and the existing suites caught the
  `chomp` bug in the first private-index run.

## What Could Be Improved
- **Twelve review rounds in total (six in f-, six in g-).** The f- rounds converged:
  each found something real and smaller. The g- rounds were all on one backlog entry's
  wording, and each fix drew the next finding; two of them corrected earlier review
  advice (round 4's shared fragment would have silenced `bad-name`). A backlog entry
  is a scope note; its design belongs to its own task's plan reviews. The owner closed
  the loop at round 6 with the last edit unreviewed and recorded.
- **A claim made without checking the grammar.** f- said a task-shaped name cannot hold
  a control byte; `$TASK_DIRNAME_RE`'s slug is `.+`. Reading the regex first would have
  saved a review round and produced a test or the backlog item a phase earlier.
- **A fix introduced the next finding.** Round 4's dynamic `require` created round 5's
  security finding (an unguarded require path). A change that turns data into a code
  path should carry its guard in the same edit.

## Key Learnings
### Technical Insights
- Point `GIT_INDEX_FILE` at a scratch copy whenever a helper needs index-mutating git
  commands (`add -N`, a stat refresh): there is then nothing to restore.
- `git rev-parse --git-path index` refuses an unreadable path before the helper's own
  check runs; the helper's `lstat` branch only covers a race.
- `eval { ...; 1 } or ...` is required wherever a die can be a false object; three new
  tests (TC-B1, TC-C10, the phase-set case) prove it.
- `is_task_shaped` is loose on purpose: the gap between it and `parse_dirname` is what
  turns a malformed task directory into a `bad-name` breach rather than a silent skip.

### Process Learnings
- Read the grammar before asserting what a name can contain (see
  `feedback_read_identifier_glossary_first`).
- Stop iterating on deferred-design wording after one round; record the remaining
  findings against the backlog item instead.

### Risk Mitigation Strategies
- Every test built its own repo (`isolate_git`/`tempdir`); none touched the live index.
- Mode-based cases skip as root, so they stay honest under a uid-0 sandbox.

## Recommendations
### Process Improvements
- For a backlog entry spawned during a review, record it, take one review round, and
  leave the rest to the follow-up task's own plan reviews.
- When a review fix converts a value into a code path (`require`, `exec`, a filename),
  guard it in the same edit.

### Tool and Technique Recommendations
- Use the private-index pattern for any future helper that needs `git add -N` or a
  stat refresh.

### Future Work
- BACKLOG "Task slug grammar accepts any character on read" (new, Medium).
- Item 3 (quarantine a sha-mismatched file) stays parked: it needs a design for
  CwF-developing-CwF.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-04
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Plans: `a-task-plan.md` … `e-testing-plan.md`; results: `f-implementation-exec.md`,
  `g-testing-exec.md`.
- Review reports: `changeset-reviews/implementation-exec/`, `changeset-reviews/testing-exec/`.
- Checkpoints: the task's checkpoints branch (created at squash).
