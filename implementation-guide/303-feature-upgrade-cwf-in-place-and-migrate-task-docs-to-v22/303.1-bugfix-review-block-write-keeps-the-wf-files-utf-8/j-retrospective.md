# Review block write keeps the wf file's UTF-8 - Retrospective
**Task**: 303.1 (bugfix)

## Task Reference
- **Tracker ID**: internal-303.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: bugfix/303.1-review-block-write-keeps-the-wf-files-utf-8
- **Template Version**: 2.2
- **Retrospective Date**: 2026-10-18
- **Review Anchor**: 656fab7967dd939436dc4510c97483ad41feda26

## Executive Summary
- **Duration**: 15.7 active hours on 303.1 itself against 12.8 estimated; the
  sub-subtasks add 14.7 (1.4 + 4.3 + 3.8 + 5.2).
- **Scope**: the defect fix plus the owner's "one consistent method" request, delivered
  as four sub-subtasks where d- planned three: 303.1.4 took the `t/` conversion.
- **Outcome**: success. Review-block writes keep UTF-8; all file and process IO in
  `.cwf/` and `t/` goes through `CWF::IO`; `cwf-manage validate` fails a bypass;
  `PERL5OPT` is no longer needed. 3524 tests pass in all three FR5 environments.

## Variance Analysis
### Time and Effort
Measured by: `cwf-active-hours 303.1` on 2026-10-18 (advisory; see `.cwf/docs/glossary.md#active-hours`)

| Phase | Estimated (h) | Actual (h) | Variance |
|---|---|---|---|
| a Planning | 0.3 | 0.0 | −0.3 |
| b Requirements | 0.5 | 0.3 | −0.2 |
| c Design | 1 | 1.0 | 0 |
| d Implementation plan | 1 | 0.3 | −0.7 |
| e Testing plan | 0.5 | 0.0 | −0.5 |
| f Implementation | 8 | 0.5 | −7.5 |
| g Testing | 1 | 0.0 | −1.0 |
| h Rollout | n/a | – | – |
| i Maintenance | n/a | – | – |
| j Retrospective | 0.5 | 0.1 (open) | −0.4 |
| Unattributed | – | 13.5 | – |
| Total | 12.8 | 15.7 | +2.9 |

- **Variance**: the per-phase figures are low and the unattributed 13.5 h is high.
  Most of it is probably 303.1's own review rounds (b- 4, c- 9, d- 4) and the time
  between sub-subtasks, which the helper cannot tie to a phase. The estimate's 8 h for f-
  went to the sub-subtasks: they estimated 44.6 h and took 14.7 h.

### Scope Changes
- **Additions**:
  - 303.1.4, the `t/` conversion and the boundary rules walking `t/`: the owner's
    request after 303.1.3's retrospective, since a boundary that exempts the tests
    is not one.
  - The d- round-2 owner decision that 303.1.1 carry the reported defect only, so the
    corruption stopped before `CWF::IO` existed.
- **Removals**: none.
- **Impact**: one more sub-subtask and its reviews; the result covers all CwF Perl, as
  the a- scope decision asked.

### Quality Metrics
- **Test Coverage**: every AC has a passing case (g-); no coverage tool (core Perl only).
- **Defect Rate**: no failures at g-. Reviewers in the sub-subtasks found real defects,
  among them a disabled install-manifest pin check and JSON key injection in the Stop
  hooks (303.1.2), and four scanner edge cases (303.1.4).
- **Performance**: not measured against a baseline (below).

## Code Review That Did Not Happen
The status walk reports four waived phases in 303.1 itself; each sub-subtask's own
waivers are reported in its own j-.
- **b- WAIVED, round `1ee158190912-1791925434`**: "rounds converged; round-4 fixes
  tighten acceptance tests only; c- review sees them". Superseded: one re-review. Still
  sound: c- had nine rounds over the result.
- **c- WAIVED, round `a3424a04dcb5-1791977131`**: "converged: security clean two
  rounds; narrow test-pinned fixes; f- verifies Pod::Text utf8 option, code review sees
  pod_usage". Superseded: six re-reviews and **waived round
  `23a7912d3dc7-1791969891`**, taken and then re-opened. Still sound, with one
  qualification: `pod_usage` was verified on perl 5.38 only (below).
- **d- WAIVED, round `e8c0cd550963-1792007423`**: "two small Step 1 additions (Cf summary
  gate, undecodable-report test) applied as the reviewers worded them". Superseded: one
  re-review. Still sound: 303.1.1's own reviews covered both.
- **f- WAIVED, over-cap window `af57030..ec0b1c5`** (6171 production lines, cap 2000,
  702 files): "303.1.1-303.1.4 make up the whole window, each reviewed in its own f- and
  g-". The g- security reviewer checked that each sub-subtask has committed security
  reports; it did not check that their windows tile this one exactly. Still sound.

## What Went Well
- Pulling the reported defect into 303.1.1 alone stopped the corruption first, so
  every round after it needed no scratch repair.
- One module for reading, writing and spawning, enforced by `validate`, replaced five
  open modes and 88 manual `encode`/`decode` calls; the rule no longer depends on
  `PERL5OPT`.
- Reviews in the sub-subtasks found security defects outside the original bug
  (the pin check, the JSON key injection), fixed in-task.

## What Could Be Improved
- No suite wall time was taken before 303.1.1, so NFR1 (≤10% slower) cannot be
  checked. The owner will watch it as the code is used.
- `pod_usage` rendering was checked on perl 5.38 only, not 5.20–5.36. Current users run
  newer Perl; covered if it comes up.
- g-'s NFR1 note cites "TC-16", 303.1.3's case, which doesn't resolve from 303.1's files;
  left, because an edit after the review round blocks closure.
- The three FR5 suite runs ran one after another (21 minutes).
- The paste-ready waive command was too wide to copy from the terminal; it had to be
  re-issued as a script, and its first reason was refused for starting with `window `.

## Key Learnings
### Technical Insights
- Inside a module a plain `open` yields bytes whatever the script's `PERL5OPT` says; the
  only robust fix is one place that decodes on the way in and encodes on the way out.
- A boundary is only a boundary if the checker walks every tree, tests included.

### Process Learnings
- A parent's f- over its sub-subtasks always breaches the cap; the waive route fits, and
  the reason must not begin with `window ` or `digest `.
- A "before" performance figure has to be taken when the NFR is written.

### Risk Mitigation Strategies
- Classifying every site as text or bytes before converting (the site inventory) kept
  byte sites (hashes, `-z` paths, blobs) from being decoded.

## Recommendations
### Process Improvements
- When an NFR compares against "before", record the baseline in b-.

### Tool and Technique Recommendations
- Run the FR5 suites in parallel, one worktree each (backlog entry below).

### Future Work
- "Run the test suite under several environments in parallel, one worktree each"
  (backlog, Low).
- "Scanner reads an unspaced multiplication before a paren-less runner as a glob"
  (backlog, from 303.1.4).
- 303's paused plan phases resume.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None identified
**Completion Date**: 2026-10-18
**Sign-off**: Claude Opus 5.5 with the maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Phase files a–g in this directory; `site-inventory.md`; review reports under the
  plan-review and `changeset-reviews/` directories.
- Sub-subtasks 303.1.1–303.1.4, squashes `60ece248`, `3f12b997`, `ab493b08`, `aefad3b6`,
  each with its own checkpoints branch.
- Checkpoints branch `bugfix/303.1-review-block-write-keeps-the-wf-files-utf-8-checkpoints`.
