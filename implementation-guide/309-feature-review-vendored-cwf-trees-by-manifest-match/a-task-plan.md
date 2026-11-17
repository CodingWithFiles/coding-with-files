# Review vendored CwF trees by manifest match - Plan
**Task**: 309 (feature)

## Task Reference
- **Tracker ID**: internal-309
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/309-review-vendored-cwf-trees-by-manifest-match
- **Baseline Commit**: 84418c40852960561d02b5a691c8774352a13810
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
In an adopter install, a CwF upgrade's changeset can be reviewed without the owner excluding the vendored CwF trees by path. Vendored files that are exactly what the installed release shipped stay out of the review and the cap; any other file under a CwF-owned tree (added, changed, or not shipped) stays in front of the reviewers.

**Why (intent):** both v2.0.308 adopter upgrades (2026-11-15) halted over-cap at f- (60,330 and 68,641 production lines against a cap of 1,000), almost all of it vendored laydown. Both owners worked round it with `security.review.exclude-paths.review` on `.cwf/**`, `.cwf-skills/**`, `.cwf-rules/**`, `.cwf-agents/**`. That costs extra review rounds (the exclusion must persist to the last exec round, because a round's credited end tree resets excluded paths to the anchor), and it is a security gap: an added, unmanifested file under `.cwf/scripts/command-helpers/` passed `fix-security --dry-run` and `validate` and was skipped by review. One adopter spent five review rounds on a hand-built pre-commit tree-hash check to cover the gap, then removed it.

**Explicit request:** start a feature task for the backlog entry "An upgrade's vendored laydown always breaches the changeset review cap, and path exclusion leaves added files unreviewed". Its proposal, verbatim: "review treats a file under a CwF-owned tree as upstream only when its content matches the installed release's manifest, and keeps every other file there (added, or not in the manifest) in the changeset and the cap."

## Success Criteria
- [ ] In an adopter install, the changeset for a clean CwF upgrade (laydown matching the installed release exactly) stays under the default cap with no owner-declared exclusion, and the upgrade's own non-vendored changes (settings, `.gitignore`, `CLAUDE.md`, hooks) are still reviewed.
- [ ] A file under a CwF-owned tree that the installed release did not ship, or whose content differs from what it shipped, appears in the reviewed changeset and counts toward the cap, and the review output says which files were treated as upstream and why.
- [ ] In this repository (CwF's own source), changes under `.cwf/` and `.claude/` are reviewed exactly as today: nothing is treated as upstream.
- [ ] When the reference for "what the release shipped" is absent, unreadable or does not verify, no file is treated as upstream, and the output says so (fail closed, named).
- [ ] The upgrade backlog entry is retired by this task.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`):
- a Planning: 0.3 h · b Requirements: 0.5 h · c Design: 1 h · d Implementation plan: 0.7 h
- e Testing plan: 0.5 h · f Implementation: 2.5 h · g Testing: 1 h · h Rollout: 0.2 h
- i Maintenance: 0.1 h · j Retrospective: 0.3 h · **Total**: 7.1 h
**Complexity**: Medium (security-review path; changes what reviewers see)
**Dependencies**: `security-review-changeset` changeset building and cap counting; `.cwf/version` (records `cwf_ref`, `cwf_sha`, `cwf_source` in adopter installs); the shipped hash records (`.cwf/security/script-hashes.json`, `.cwf/install-manifest.json`)

## Major Milestones
1. **Reference chosen**: requirements and design settle what defines "what the installed release shipped", and how it is trusted.
2. **Classification in the changeset**: vendored-and-matching files leave the review and the cap; everything else stays, with a named reason per file.
3. **Proven both ways**: fixtures for a clean upgrade, an added file, an edited file, a missing or tampered reference, and the CwF source repo.

## Risk Assessment
### High Priority Risks
- **Risk 1: the reference is inside the tree it vouches for.** `script-hashes.json` and `install-manifest.json` ship in `.cwf/`, so a changeset that edits both a file and its recorded hash would match itself.
  - **Mitigation**: the reference must be anchored outside the changeset under review (for example the hash record as of the review anchor, or the upstream commit named in `.cwf/version`); design decides. A change to the reference itself is always reviewed.
- **Risk 2: partial coverage.** `script-hashes.json` records 154 of the ~253 files CwF ships; skills and most templates are not in it. A manifest-only rule would leave most of the laydown in the cap and the cap still breached.
  - **Mitigation**: requirements must name a reference that covers every shipped file, or widen the record; measured against a real v2.0.308 laydown.
- **Risk 3: weakening review in CwF's own repo.** Here `.cwf/` is the product.
  - **Mitigation**: success criterion 3; a test pins it.

### Medium Priority Risks
- **Risk 4: hiding a real upstream change from the adopter.** A release's code is reviewed upstream, but the adopter's owner may still want to read what arrived.
  - **Mitigation**: the output lists what was treated as upstream, so the owner can opt to read it; requirements decide whether a summary is enough.
- **Risk 5: interaction with existing exclusions and over-cap routes** (waiver, discharge, the end-tree reset on excluded paths).
  - **Mitigation**: design reads the current exclusion and anchor logic before choosing where classification happens.

## Dependencies
- The over-cap routes and changeset anchor rules in `.cwf/docs/skills/security-review.md`.
- A real v2.0.308 adopter laydown to measure against (a scratch install, not an adopter repo).

## Constraints
- Security signals are surfaced, never smoothed: a mismatch is shown, not silently reclassified.
- Perl core modules only; no network access during review (a reference that needs a fetch must already be local).
- Forward-only: no handling for installs older than the release that ships this.
- Committed files name no adopter project.

## Open Decisions
- What is the reference for "what the release shipped": the shipped hash records, a new full-tree manifest, or the upstream commit/tree named by `.cwf/version`'s `cwf_sha`?
- How is the reference trusted when it lives in the tree under review: read at the anchor, read from the git object store by SHA, or something else?
- Which trees count as CwF-owned in an install (`.cwf/`, `.cwf-skills/`, `.cwf-rules/`, `.cwf-agents/`, others the manifest lays down), and is that list derived or fixed?
- Does an upstream-matching file leave the review only, the cap only, or both?
- How is "this is CwF's own source repo" decided (absence of `.cwf/version`, config, or something else)?
- What does the owner see about files treated as upstream: a count, a list, or a path to the list?
- Does the existing `exclude-paths.review` route stay as is, and does the docs' upgrade guidance stop recommending it?

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No, about a day.
- [ ] **People**: Does this need >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No: one classification rule plus its reference.
- [x] **Risk**: High-risk components that need isolation? Yes, the trust anchor; it is isolated as the design decision, not a separate task.
- [ ] **Independence**: Can parts be worked on separately? No: the rule is useless without the reference.

One signal triggered; no decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Delivered: an upgrade laydown is set aside from the changeset review by object-id match against the kept release commit, with no path exclusion. A real v1.1.257 upgrade went from 50,831 production lines (over the cap) to 606 (g-).

## Lessons Learned
The goal named the outcome, not the mechanism ("manifest match" in the title became a release-commit match in c-); the outcome-shaped criteria survived that change unedited.
