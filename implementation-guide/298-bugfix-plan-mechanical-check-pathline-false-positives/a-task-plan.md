# plan-mechanical-check path:line false positives - Plan
**Task**: 298 (bugfix)

## Task Reference
- **Tracker ID**: internal-298
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/298-plan-mechanical-check-pathline-false-positives
- **Baseline Commit**: f422a98f4d0ed344a1627d5c59256b9690ee3169
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Stop `plan-mechanical-check` reporting valid `path:line` citations as missing paths.

**Why (intent):** `path:line` and `path:line-range` are CwF's own sanctioned citation forms
(`docs/conventions/cross-doc-references.md`, which lists them among the preferred intra-repo
forms). The path check probes them literally, so every conforming citation is reported as
missing: measured runs were 93–100% false positives (Tasks 240, 248, 254, 269, 275.2). Every
adopter's plan review pays this noise, and it trains reviewers to skim the path findings, which
is how a real wrong path gets waved through. Being an adopter-visible defect, it is a
release-polish fix.

**Explicit request:** "plan-mechanical-check reports valid path:line citations as missing paths
(size S)" — create a task for it. The proposal it accepted named four parts:
- strip `:\d+(-\d+)?` before the existence probe and before the basename lookup;
- admit bare `file.ext:NN` tokens as candidates;
- suppress the basename suggestion when the basename is shared by more than one file;
- refresh the helper's hash.

It also named the five BACKLOG entries this task retires (BACKLOG.md lines 1911, 4445, 5396,
8304, 10018 at task creation).

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
- [ ] A plan citing an existing file as `path:N` or `path:N-M` yields no path finding for that
      citation.
- [ ] A plan citing a non-existent path in `path:N` form is still reported, and, where exactly
      one tracked file shares its basename, in the stronger "likely a wrong path" class with
      that file named.
- [ ] A path whose basename several tracked files share is never answered with one arbitrary
      file named as the likely intended target.
- [ ] A bare `file.ext:N` citation whose file does not exist anywhere is reported; one whose
      file does exist is not reported.
- [ ] `prove -r t/` green and `cwf-manage validate` clean; the five BACKLOG entries retired
      to CHANGELOG under Task 298.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.25 h · b Requirements: 0.25 h · c Design: 0.25 h · d Implementation plan: 0.25 h
- e Testing plan: 0.25 h · f Implementation: 0.5 h · g Testing: 0.25 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.25 h · **Total**: 2.25 h
**Complexity**: Low
**Dependencies**: None external.

## Major Milestones
1. **Plans reviewed by the owner**: b–e written and reviewed before any code changes.
2. **Fix landed with tests**: the four parts above, covered in `t/plan-mechanical-check.t`.
3. **Backlog closed out**: five entries retired; gates green.

## Risk Assessment
### High Priority Risks
- **Risk 1: the token extractor is shared.** `CWF::MarkdownParser::extract_path_tokens` also
  feeds `plan-round-resolve`'s source-history derivation, which has the same
  anchor-only strip (`plan-round-resolve:876`). Widening the selector there changes which
  tokens that helper captures history for.
  - **Mitigation**: decide the scope explicitly (Open Decisions); keep the extractor's
    existing refusal set (TC-40 in `t/plan-mechanical-check.t`) passing unchanged.

### Medium Priority Risks
- **Risk 2: over-stripping.** A real path may end in `:<digits>`.
  - **Mitigation**: only accept a stripped form when the literal token does not resolve; the
    literal probe stays first.
- **Risk 3: widening admits noise.** Admitting tokens without a `/` could pull in non-path
  backticked literals (`n/a`, version strings, `key:value` prose).
  - **Mitigation**: widen only to the `file.ext:N` shape; test a set of known non-path
    literals stays silent.

## Dependencies
- `plan-mechanical-check` is hash-recorded in `.cwf/security/script-hashes.json`; any
  module edited may be too.

## Constraints
- Core Perl only; existing fail-open posture of the scan is unchanged (advisory, never blocks).
- No change to the helper's output format, exit codes or run-boundary behaviour.

## Open Decisions
**Resolved 2026-10-05 by the owner:** FR5 adopted (`plan-round-resolve` uses the shared
cited-path rule); FR4 narrowed to `..` and empty interior segments; symlink escape
first accepted as a recorded risk, then reversed at exec the same day and closed in code
(see `b-requirements-plan.md` NFR4). Line numbers past end-of-file: out of scope.

- Does the `:line` normalisation also apply to `plan-round-resolve`'s source-history path list,
  which strips anchors the same way and so looks up history for `path:N` as a non-existent
  path? **Owner decision** — it widens the goal beyond `plan-mechanical-check`. Recommended:
  yes, by putting the citation-to-path normalisation in one shared place both callers use, so
  the two cannot drift again.
- Where does the normalisation live: in `extract_path_tokens` (changes what every caller
  receives) or as a separate normaliser applied by callers?
- Should a `:N` past end-of-file be reported as its own finding class, or accepted silently?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — one path-normalisation concern
      plus a small classification rule.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? Not usefully; they share one code
      path and one test file.

0 signals triggered — no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All five success criteria are met.
- The goal grew by owner decision: FR5 `plan-round-resolve`, and FR4 with the symlink walk.
- 0.7 active hours against 2.25 estimated.
- See `j-retrospective.md`.

## Lessons Learned
Check a risk's premise against what the code actually follows before asking the owner to
accept it.
