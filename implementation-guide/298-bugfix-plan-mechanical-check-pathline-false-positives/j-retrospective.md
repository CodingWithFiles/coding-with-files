# plan-mechanical-check path:line false positives - Retrospective
**Task**: 298 (bugfix)

## Task Reference
- **Tracker ID**: internal-298
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/298-plan-mechanical-check-pathline-false-positives
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-05
- **Review Anchor**: 268f8e733f5e2e7d9d87b3fcca94cfba5bed799f

## Executive Summary
- **Duration**: 0.7 active hours measured, against 2.25 estimated.
- **Scope**:
  - **Asked for**: stop `plan-mechanical-check` reporting `path:line` citations as missing
    files, which closes five duplicate BACKLOG entries.
  - **Delivered**: that, plus two fixes the owner approved during the review:
    - `plan-round-resolve` adopts the same cited-path rule (FR5);
    - the existence probe no longer follows `..` or any working-tree symlink out of the
      repository.
- **Outcome**: an adopter-visible release fix. The task's own plans went from 93–100%
  false positives on conforming citations to none. A mistyped `path:line` is now
  classified on its real basename, so it can be reported as high-signal.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 298` on 2026-10-05 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.25 | 0.0 | -0.25 |
| b Requirements | 0.25 | 0.1 | -0.15 |
| c Design | 0.25 | 0.1 | -0.15 |
| d Implementation plan | 0.25 | 0.1 | -0.15 |
| e Testing plan | 0.25 | 0.0 | -0.25 |
| f Implementation | 0.5 | 0.4 | -0.1 |
| g Testing | 0.25 | 0.0 | -0.25 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.25 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 2.25 | 0.7 (open phase) | -1.55 |

- **Variance**: under on every phase. The estimate priced human-paced phases. Most of the
  wall-clock went into parallel reviewer rounds (three plan rounds, two exec rounds, one
  testing round), and those do not register as active hours.

### Scope Changes
- **Additions**:
  - **FR4, out-of-tree guard.** Raised by the requirements security review: the probe
    followed `..`, so whether a finding appeared revealed whether a file outside the
    repository existed.
  - **Symlink walk (`escapes_via_symlink`).** The owner first accepted the symlink route as
    a risk, on the premise that it needed a *committed* symlink. The exec security review
    showed the probe follows any working-tree symlink, so the owner chose to close it.
  - **FR5, `plan-round-resolve` adoption.** An owner decision. The same root cause was
    silently dropping the history of every `path:line` citation.
- **Removals**: line-number range validation was left out of scope, at a-plan; it was never
  requested.
- **Impact**: about 15 lines and one TC for the symlink walk, plus one extra security-only
  review round.

### Quality Metrics
- **Test Coverage**:
  - 18 new TCs, plus TC-298-19 for the symlink walk. TC-40 is unchanged in both files.
  - Every FR acceptance criterion has a passing TC. NFR1, NFR3 (defined once) and the
    NFR4 hash refresh are checked by inspection or `validate`, as recorded in g-.
- **Defect Rate**:
  - 9 regression TCs were shown failing before their fix.
  - No defects found at g-.
  - One process defect at f-: the review sections were nested at `###`, so the closure gate
    read the round as evidence-free. Fixed by moving them to the documented `##` level
    (see Process Learnings).
- **Performance**: one `git ls-files -z` call per run, as before, plus one `lstat` per
  component for in-tree citations that do not already resolve to a finding.

## What Went Well
- **Plan reviews caught real defects before any code existed:**
  - the `..` existence leak;
  - the shared-extractor conflict, where bare-citation admission would have fed basenames
    into `plan-round-resolve`'s history cap;
  - the dotfile-extension rule;
  - the `$1` capture fragility;
  - `./` citations becoming new false positives.
- **Test-first with recorded pre-fix failures (AC2).** Each regression demonstrably tests
  the defect it targets.
- **Owner decisions were surfaced, not resolved silently:** FR5, the FR4 narrowing and the
  symlink risk. When the exec security review showed the symlink premise was wrong, the
  decision went back to the owner rather than being smoothed into the record.

## What Could Be Improved
- **The symlink risk went to the owner with an unchecked premise.** "Needs a committed
  symlink" was wrong, because `-e` follows any symlink in the working tree. It took an exec
  review round to correct it.
- **I misdescribed the environment while re-presenting that risk.** I cited sandbox
  `/dev/null` bind mounts as files on the owner's disk, although the project memory already
  records that they are sandbox artefacts.
- **The exec review sections were hand-written one heading level too deep.** The closure
  gate refused the commit (exit 4), which is the gate working as designed.
- **A security-relevant change was made after the five-lens exec round.** It needed a
  security-only re-review round, which the procedure covers only loosely.

## Key Learnings
### Technical Insights
- **A "textual" path rule and a "probe" are different trust levels.** Sharing only the
  textual derivation (`cited_path`) let the two callers keep their different admission
  and refusal policies.
- **A lexical containment check is not containment.** Any existence probe on a
  model-authored path needs either a symlink-aware walk or an accepted, correctly scoped
  risk. A dangling link must give the same finding as an existing one, or the finding
  itself becomes the oracle.

### Process Learnings
- **Check a risk's premise before asking an owner to accept it.** The question to ask is
  what the probe actually follows.
- **Exec review sections are `##`-level headings that the closure gate parses.** Do not
  nest them under a wrapper heading.

### Risk Mitigation Strategies
- **Corrupting the git index in a test.** TC-298-23 does this, so the security review asked
  that the fixture repo be named explicitly. It is: the test writes only inside the
  `new_repo` tempdir.

## Recommendations
### Process Improvements
- When a design or exec decision accepts a security risk, state its precondition as the
  behaviour of the code ("`-e` follows any symlink"), not as a scenario ("a committed
  symlink").

### Tool and Technique Recommendations
- None new.

### Future Work
- No new BACKLOG items. Two advisory points were considered and not recorded:
  - the duplicated backtick-span walk, at two copies, which is below the Rule of Three;
  - `plan-round-resolve` not probing a real `:N` filename literally first. That is
    documented as the gate's concern; colon-suffixed filenames are rare and the failure is
    graceful.
- Stale BACKLOG entries noticed during release triage, outside this task's scope:
  - "Status sweep picks one aggregator version…" was largely addressed by Task 265.
  - "t/backlog-roundtrip-live.t CHANGELOG round-trip fails" now passes; its real cause is
    the backlog-manager canonicalisation entries.

  Both were raised with the owner during triage.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-05
**Sign-off**: the maintainer, with Claude Opus 5.5

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Plans: `a-` to `e-` in this directory. Reviews: `plan-reviews/`, `changeset-reviews/`.
- Checkpoints branch: created at Step 10.
