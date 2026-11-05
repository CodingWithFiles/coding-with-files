# Review block write keeps the wf file's UTF-8 - Plan
**Task**: 303.1 (bugfix)

## Task Reference
- **Tracker ID**: internal-303.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: bugfix/303.1-review-block-write-keeps-the-wf-files-utf-8
- **Baseline Commit**: 9afcecabcab8da9b885cfb6af45012750d5716c3
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Stop CwF's v2.2 review-block write from double-encoding a workflow file's UTF-8, and make
CwF read and write files one consistent way, so text is decoded once on the way in and
encoded once on the way out.

**Why (intent):** Task 303's first v2.2 review round silently corrupted every non-ASCII
character in the phase file it wrote to (`CWF::TaskState::review_block_set` reads with a
plain `open`, which yields bytes inside a module, then encodes again). The module already
documents this trap and works around it in some writers but not others: file I/O is done
five different ways (`<`, `<:raw`, `<:encoding(UTF-8)`, `>`, `>:encoding(UTF-8)`, with 88
explicit `encode`/`decode` calls), so each new writer can repeat the bug. Every later v2.2
round in 303 hits it until fixed.

**Explicit request:** "Fix it first, as subtask 303.1" (owner, at 303's b- round 3), and:
"when fixing make sure we use one consistent method of reading / writing files so that we
do encoding/decoding once and do it correctly."

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A v2.2 review round leaves every non-ASCII character in the phase file unchanged
- [ ] CwF's Perl, tests included, reads and writes text files, and reads git output,
      through one method each way, which decodes and encodes exactly once whatever
      `PERL5OPT` or the locale says
- [ ] A test fails if a text read or write in CwF code bypasses that method
- [ ] Every round-trip of a non-ASCII file through a CwF writer is byte-identical outside
      the part it meant to change; `prove -rQ t/` and `cwf-manage validate` pass

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.3 h · b Requirements: 0.5 h · c Design: 1 h · d Implementation plan: 1 h
- e Testing plan: 0.5 h · f Implementation: 8 h · g Testing: 1 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 12.8 h
**Complexity**: Medium (about 63 opens across `.cwf/lib` and 61 Perl scripts, plus git
pipes and `t/`; mechanical per site, but many hashed files)
**Dependencies**: none outside 303

## Major Milestones
1. **Defect pinned**: a failing test reproduces the double encoding
2. **One method**: a single reader and writer, with the rule stated where CwF's Perl
   conventions live
3. **Every site moved**: all text I/O in CwF code goes through it; the guard test passes
4. **Parent resumes**: 303's plan reviews run with no repair

## Risk Assessment
### High Priority Risks
- **A converted site changes behaviour**: some sites read bytes on purpose (hashing,
  git output, binary blobs, byte offsets).
  - **Mitigation**: classify each site as text or bytes before converting; bytes sites keep
    an explicit `:raw` and are named in the guard's allowlist.
- **Many hashed files change**: every edited script needs its hash refreshed in the same
  commit.
  - **Mitigation**: per `.cwf/docs/conventions/hash-updates.md`; validate after each commit.

### Medium Priority Risks
- **Size**: a broad refactor for a one-line defect (R3, and the "juice worth the squeeze"
  rule).
  - **Mitigation**: the owner asked for it; measure the net line change and keep the
    method small.
- **Plan reviews in this subtask hit the bug before the fix lands.**
  - **Mitigation**: repair each phase file after its round with a scratch script, until f-.

## Dependencies
- Parent 303's plan phases wait on this subtask.

## Constraints
- Core Perl modules only; macOS system Perl.
- Behaviour must not depend on `PERL5OPT` or the locale.
- Never merge, tag or release.

## Open Decisions
Decided by the owner (2026-10-13): scope is all CwF Perl, `.cwf/lib`, `.cwf/scripts`
(helpers, hooks, migrations) and `t/`; git command output gets the same decode-once rule,
with `-z` path output kept as bytes where it is used as paths. Still open:
- Where does the one method live: an existing module that already writes atomically, or
  a new one?
- How does the guard recognise a bypass: a source scan, or a convention the existing
  Perl-conventions validator checks?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one concern, file I/O
- [x] **Risk**: Are there high-risk components that need isolation? Yes: byte-reading
      sites
- [ ] **Independence**: Can parts be worked on separately? Partly, per site, but they share
      one method

One signal; no further decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All four success criteria met across 303.1.1–303.1.4 (g- TC-1–TC-12). The decomposition
check said "no further decomposition"; d- then split the work three ways and the owner
added a fourth.

## Lessons Learned
One signal (risk) understated the size: the site count (~1050 in `t/` alone) was the
signal that mattered, and only d- acted on it.
