# upgrade runbook in INSTALL.md - Retrospective
**Task**: 313.1 (bugfix)

## Task Reference
- **Tracker ID**: internal-313.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 313
- **Branch**: bugfix/313.1-upgrade-runbook-in-installmd
- **Template Version**: 2.2
- **Retrospective Date**: 2026-11-25
- **Review Anchor**: db3a412596a4d34963993844416e88cac751d4fb

## Executive Summary
- **Duration**: see Time and Effort
- **Scope**: planned one runbook section and aligned passages; finished with that plus
  two undo procedures, a `mktemp` sweep of every `INSTALL.md` command and a matching
  amendment to `tmp-paths.md`.
- **Outcome**: success. `INSTALL.md` now holds one upgrade path, from `cwf-manage
  update` to migration, with a stated destination for each failure, and a walk-through
  upgrade from `v2.0.308` follows it cleanly.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 313.1` on 2026-11-25 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.2 | 0.0 | -0.2 |
| b Requirements | 0.2 | 0.3 | +0.1 |
| c Design | 0.2 | 0.2 | 0.0 |
| d Implementation plan | 0.2 | 0.2 | 0.0 |
| e Testing plan | 0.1 | 0.0 | -0.1 |
| f Implementation | 0.5 | 0.6 | +0.1 |
| g Testing | 0.2 | 0.1 | -0.1 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.2 | 0.0 (open) | – |
| Unattributed | – | 0.0 | – |
| Total | 1.8 | 1.5 (j open) | -0.3 |

- **Variance**: close to estimate. Active hours undercount this task: most wall time
  was review rounds running in background subagents (three rounds in each of b, c, d,
  f and g), which the measure does not attribute.

### Scope Changes
- **Additions**:
  - Two undo procedures (uncommitted, committed): every failure line needed one place
    to send the reader, and review rounds kept finding gaps in ad-hoc restore text.
  - `mktemp` for every installer file and clone in `INSTALL.md`, and the
    `tmp-paths.md` § Out of scope amendment (owner decision), with its hash refreshed.
  - Step 3 stages the whole update: `update` stages only the laid-down trees and
    `.cwf/version`, which TC-9 confirmed.
- **Removals**:
  - `cwf-manage`'s `$refuse_tampered` message still prints the overlay restore; moved
    to 313.3 by owner decision (BACKLOG "cwf-manage refusal message restore leaves
    added files staged").
- **Impact**: production size 329 edit-lines against 260 planned (within).

### Quality Metrics
- **Test Coverage**: eleven cases, all pass; every AC has one. The sha256-refusal
  entry, `fix-security` exit 1 and the recovery re-install are covered by reading only.
- **Defect Rate**: no test failures. Reviews found the defects: the uncommitted
  restore as first written left files the release added on disk and staged; the
  first word-split form did nothing under zsh; staging left `settings.json` out of the
  upgrade commit.
- **Performance**: n/a.

### Overrides
- **Code review not completed in-phase** (Step 6a):
  - b-: owner WAIVED round `acb4767dec90-1795629058` (round limit; the improvements
    report lacked a `findings:` count), superseded by a re-review. Still looks right: the
    next phase re-reviewed the requirements.
  - c-: owner RE-REVIEW after round `e563e178389a-1795640878`.
  - c-: AGENT-CLOSED at round `e1a424abfabb-1795642523`, 10 fixes unreviewed in c-,
    3 security. d-'s first round confirmed them applied.
  - d-: AGENT-CLOSED at round `0afcf7281bc3-1795643143`, 3 fixes unreviewed in d-,
    2 security. f-'s first round reviewed them as implemented.
  - f-: AGENT-CLOSED at round `7b8148c09f8b-1795646665`, 9 fixes unreviewed in f-,
    3 security. g-'s security review confirmed both security fixes closed, and TC-11
    ran the changed commands.
- **Owner decisions**: keep `mktemp` and amend `tmp-paths.md`; fix `$refuse_tampered`
  in 313.3; git-only source; narrow the committed undo; keep `fix-security` in the
  runbook.

## What Went Well
- Running the runbook in scratch repos (TC-9, TC-11) settled questions that reading
  could not, such as what `update` stages and whether the hook restore brings an owner
  hook back.
- Testing `reset`/`checkout` against a `HEAD` missing a directory before writing the
  command into the doc caught the pathspec abort first.

## What Could Be Improved
- Each fix round in f- widened what was being described, and review then found the
  next gap in the widened text. Step 3's staging list was copied into four places, and
  the copies drifted within one round. One named list from the start would have saved
  a round.
- I extended the `mktemp` fix to Method 1 without asking the owner first. Misalignment
  then found it contradicted a shipped convention, which needed an owner decision
  after the fact.

## Key Learnings
### Technical Insights
- `git checkout HEAD -- <dir>` is overlay mode: it never removes files the index
  gained. A restore needs `reset` first, then `clean`.
- zsh does not word-split unquoted parameters, so a "safe" `$D` list silently does
  nothing there while its own `git status` check passes.
- `update` leaves `CLAUDE.md`, `.gitignore`, `.gitattributes`, `.githooks/` and
  `settings.json` unstaged.

### Process Learnings
- Before writing a command into user-facing docs, check it against every convention
  that governs the same thing (here `tmp-paths.md`).
- A fact the doc states more than once gets a single named home from the first draft.

### Risk Mitigation Strategies
- Owner questions were batched after each review round, not asked per finding.

## Recommendations
### Process Improvements
- For doc tasks with shell procedures, plan a scratch-repo run of each failure path
  in e-, not only the success path.

### Tool and Technique Recommendations
- `undo-test*.sh`, `tc9.sh`, `tc11.sh` pattern: install an old tag from this clone over
  `file://`, update to the branch commit, and assert the result.

### Future Work
- 313.3: `$refuse_tampered` restore (BACKLOG entry above), alongside the planned
  `update` fixes.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-11-25
**Sign-off**: Claude Opus 5.5, with the maintainer's decisions

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Archived Materials
- Phase files a–g in this directory; review reports under `plan-reviews/` and
  `changeset-reviews/`.
- Checkpoint commits preserved on the `-checkpoints` branch.
