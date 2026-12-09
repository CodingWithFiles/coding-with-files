# privacy path normalisation overrides acceptances - Retrospective
**Task**: 321 (bugfix)

## Task Reference
- **Tracker ID**: internal-321
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/321-privacy-path-normalisation-overrides-acceptances
- **Template Version**: 2.2
- **Retrospective Date**: 2026-12-09
- **Review Anchor**: 57267e32f9b82fd56d1f5d08177529dd46b4dff0

## Executive Summary
- **Duration**: 1.8 active hours against 2.7 estimated.
- **Scope**: as planned. The privacy step's `file://~/...` record of `cwf_source` now
  reads back. The installer records the home form, `cwf-manage` expands it, and a
  source starting with `-` is refused. Review rounds added a fallback for releases that
  predate this change, plus a newline refusal in the version writer.
- **Outcome**: success. TC-1 to TC-17 pass. TC-18 is completed here by the CHANGELOG
  note. The full suite passes (194 files, 4179 tests).

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 321` on 2026-12-09 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.1 | -0.2 |
| b Requirements | 0.3 | 0.5 | +0.2 |
| c Design | 0.3 | 0.3 | 0.0 |
| d Implementation plan | 0.3 | 0.2 | -0.1 |
| e Testing plan | 0.3 | 0.0 | -0.3 |
| f Implementation | 0.5 | 0.4 | -0.1 |
| g Testing | 0.5 | 0.1 | -0.4 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.2 | 0.2 (open) | 0.0 |
| Unattributed | – | 0.0 | – |
| Total | 2.7 | 1.8 | -0.9 |

- **Variance**: active hours came in under the estimate. Production code did not: 256
  lines against the 125 planned. The extra lines came from fixes asked for in the f-
  review rounds. b- ran over because three rounds were needed to pin down which home
  form is canonical.

### Scope Changes
- **Additions**:
  - Old-release fallback (`keep_source_readable`): if an update lays down a release
    that cannot read `~`, the expanded source is recorded instead (f- round 1).
  - The version writer refuses a value holding a newline (f- round 2, security).
  - A `cwf-manage source-record` subcommand, used only by the installer.
- **Removals**: none. Sharing the installer test harness went to the backlog.
- **Impact**: the code doubled in size; the schedule did not change.

### Quality Metrics
- **Test Coverage**: 20 subtests in `t/cwf-source-home-form.t`, covering every planned TC.
- **Defect Rate**: the review rounds found four real defects:
  - three from f- round 1 (the old-release rollback, a source naming the home twice, a
    `-~` false refusal);
  - one important security defect from f- round 2: a one-off `CWF_SOURCE` could
    become the permanent upstream, and a newline in it could add lines to `.cwf/version`.

  The test suite caught none of them.
- **Performance**: n/a.

### Overrides
- f-: the owner waived re-review of the round-3 fixes (`WAIVED phase f round
  5d1fb63205c8-1796822123`). Those fixes were small. The g- changeset covered them and
  found only a weak CR test, which was fixed and re-reviewed clean, so the waiver still
  looks right.
- b-, c- and d- were agent-closed at the round limit with their last fixes unreviewed in
  the same phase (b 4, c 5, d 1, none declined). The fixes were reviewed by the
  following phases' rounds. The c- close carried a security-flagged fix (robustness-4).
  Its code landed in f-, and the f- security review covered it.

## What Went Well
- The exec review rounds paid for themselves: the f- round-2 security finding was a real
  injection path that my round-1 fix had introduced.
- The design sticks to one rule: the writer records the home form and the reader expands
  it. Placeholders that cannot be resolved are refused rather than guessed.

## What Could Be Improved
- My round-1 fix opened a new hole (recording the env value). Fixes made under review
  pressure need the same threat check as the original code.
- The first owner-dialog record failed on the 200-character reason limit, which cost an
  extra owner round trip.

## Key Learnings
### Technical Insights
- A recorded value has to stay readable by every release that might read it, including
  one reached by rollback. A reader-only fix is not enough.
- `CWFTEST_PRIVACY_HOME` overrides the `PrivacyHome=` import argument, so a child
  process needs the environment variable set.

### Process Learnings
- Active-hours estimates for small bugfixes are pessimistic. Size, though, was
  underestimated by about 2×.

### Risk Mitigation Strategies
- Running `source-record` from the laid-down release checks the target release directly,
  so the fallback needs no guess about version numbers.

## Recommendations
### Process Improvements
- Keep a dialog `--reason` under 200 characters from the first attempt.

### Tool and Technique Recommendations
- Run fallback code through a threat check before applying it as a fix.

### Future Work
- Backlog: "Share the installer test harness in CWFTest::Fixtures" (Low, added in f-).

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-12-09
**Sign-off**: Claude Opus 5.5, for the maintainer

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Review rounds: `changeset-reviews/` and `plan-reviews/` under this task directory
- Checkpoint commits: `bugfix/321-privacy-path-normalisation-overrides-acceptances-checkpoints`
