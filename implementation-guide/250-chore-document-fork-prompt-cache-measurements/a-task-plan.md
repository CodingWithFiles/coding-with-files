# Document fork prompt-cache measurements - Plan
**Task**: 250 (chore)

## Task Reference
- **Task ID**: internal-250
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/250-document-fork-prompt-cache-measurements
- **Baseline Commit**: 3d7e403434e3cb416283337db04212b6c7c9f43e
- **Template Version**: 2.1
- **Phase Set**: a-task-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Record, in CwF's own documentation, the measured prompt-cache behaviour of forked
subagents (`subagent_type: "fork"`) as observed on 2026-08-22 against Claude Code
build 2.1.240 — time-stamped, version-stamped, and explicitly caveated as a
point-in-time reading rather than a fixed property of the platform.

**Why (intent):** CwF's reviewer architecture is five typed subagents launched as a
flat parallel MAP. The "Forked Prefix Pattern" argues that loading shared context once
in a parent and forking N children would cut token cost by a large factor, which — if
true — would be an argument to collapse the typed reviewers into forks of one parent.
Measurement says it is not true here: fork siblings share only a fixed ~19.5k-token
head, worth roughly 1.5% net, and the *ratio* falls as context grows. That is a
decision-shaping fact, it cost real measurement effort to obtain, and right now it
lives only in a session transcript. Written down, it answers the "why not fork the
reviewers?" question the next time it is asked; unwritten, it will be re-measured or,
worse, the architecture will be changed on the untested claim.

**Explicit request:** "create a chore task to update our docs with our findings. make
sure it's time and version stamped along with a caveat that claude code has changed
its behaviour in the past, so it's a starting point not carved in stone."

Earlier in the same exchange the owner framed the destination: "should we include it
as a timestamped (because claude code has changed behaviour in the past) data point
in our docs?" — i.e. a dated data point in the docs, not a BACKLOG item.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] A reader who asks "why are the reviewers separate typed subagents rather than
      forks of one parent?" finds the measured answer in CwF's shipped documentation
      without needing the session transcript.
- [ ] The recorded finding carries the observation date, the Claude Code build it was
      taken against, and the model/effort/tool configuration in force — such that a
      reader can tell whether their own environment matches the one measured.
- [ ] The record states in its own words that Claude Code's behaviour has changed
      before, that these numbers are a starting point and not carved in stone, and
      what to do about it (re-measure) rather than merely warning.
- [ ] The measurement method is reproducible from the record alone — a reader can
      obtain comparable numbers without recovering the original probe.
- [ ] All six measured facts are present and none is stated more strongly than the
      evidence supports (single session, single build, nine forks across three runs).
- [ ] The finding is stated once and referenced from wherever else it is needed; no
      second copy of the numbers exists to fall out of step.

The six facts to be recorded:
1. Subagents use the 5-minute cache TTL even on a subscription whose main
   conversation uses the 1-hour TTL.
2. Fork siblings share only a fixed ~19,529-token head; each child re-creates
   ~48.3k of the remainder.
3. Staggering fork launch makes no difference (2s and 27s gaps measured identical).
4. Fan-out width makes no difference (2 forks and 5 forks measured identical).
5. Net saving against the unforked baseline is ≈1.5%, not the ≈68% projected.
6. Because the shared head is fixed in absolute size, the sharing *ratio* falls as
   context grows — inverting the "savings scale with context size" claim.

## Original Estimate
**Effort**: <1 day
**Complexity**: Low
**Dependencies**: Measurement data already gathered (three runs, nine forks,
2026-08-22, build 2.1.240); no further experiments required for this task.

## Major Milestones
1. **Placement decided**: the destination for the record is chosen and justified
   against the existing docs split, and the cross-reference from the reviewer
   fan-out rule is identified.
2. **Record written**: the dated, version-stamped note exists with method, raw
   per-fork numbers, the six facts, the architectural conclusion, and the caveat.
3. **Verified in place**: cross-references resolve, no duplicate copy of the
   numbers exists, and the integrity/permission gates pass.

## Risk Assessment
### High Priority Risks
- **Over-claiming from one session**: nine forks in one session on one build, with
  one model/effort/tool configuration, is thin evidence to state as a platform
  property. Stating it flatly would make CwF's docs wrong the moment the platform
  changes.
  - **Mitigation**: the caveat is not decoration — the record is framed throughout
    as an observation with a date and a build attached, and the ~19,529 figure is
    reported as session/config-scoped (it appears in only 6 of 400 subagent
    transcripts; neighbours cluster at other values), not as a constant.
- **The record silently going stale**: a dated note nobody re-checks reads as
  current fact three builds later.
  - **Mitigation**: record the reproduction method well enough that re-measuring is
    cheap, and say plainly that re-measurement is the expected response to a build
    change rather than trusting the stored numbers.

### Medium Priority Risks
- **Duplication across reviewer docs**: the finding is relevant to both plan-review
  and changeset-review; copying the dated block into both guarantees they diverge.
  - **Mitigation**: one authoritative record, referenced from the others — the same
    pattern CLAUDE.md already applies to the conventions index.
- **Scope creep into an architecture change**: the measurement invites re-litigating
  the reviewer design. This task records a finding; it changes no reviewer.
  - **Mitigation**: hold the boundary explicitly in the implementation plan — no
    agent definition, skill, or fan-out rule changes behaviour in this task.

## Dependencies
- The measurement corpus lives in session transcripts under
  `~/.claude/projects/-home-matt-repo-coding-with-files/` and is not committed;
  the record must stand on its own numbers, not on a link to a transcript.
- Existing reviewer documentation (`.cwf/docs/skills/plan-review.md`,
  `.cwf/docs/skills/security-review.md`, `.cwf/docs/skills/cwf-agent-shared-rules.md`)
  and the conventions/reference split described in `CLAUDE.md`.
- If any file under `.cwf/scripts/` is added, `.cwf/security/script-hashes.json`
  registration and recorded permissions follow.

## Constraints
- Documentation-only task: no reviewer agent definition, skill, or helper script
  changes its behaviour.
- Docs shipped to users live under `.cwf/docs/`; docs binding only on CwF
  maintainers live under `docs/`. The record must be placed by that rule, not by
  convenience.
- Prose uses British spelling and "CwF", never "CWF".
- Numbers are reported as measured. No rounding that flatters either conclusion,
  and no inference presented as measurement.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Which document holds the authoritative record — a new note under
  `.cwf/docs/reference/`, an addition to an existing reviewer doc, or a maintainer-only
  note under `docs/`? The audience test (users vs CwF maintainers) decides it, and the
  answer is not obvious: the finding constrains CwF's own architecture, but any
  CwF-using project fanning out subagents would want the same fact.
- Is the probe method captured as prose, or is a probe script committed under
  `.cwf/scripts/` with hash registration and recorded permissions? (Standing
  inclination stated to the owner: prose — the measurement is a rare diagnostic and
  the code is ~20 lines of "decode the JSONL, sum two usage fields per request".)
- Does the reviewer fan-out rule (`.cwf/docs/skills/plan-review.md`, the
  "single message (parallel execution)" instruction) gain a cross-reference to the
  record, or does the record simply point at the rule one-way?
- Does the record need an `## Index Entry` block? That depends on where it lands —
  conventions, abstractions, and system-metaphors carry one; `.cwf/docs/reference/`
  currently does not.
- Is a BACKLOG entry created for periodic re-measurement, or is the caveat's
  "re-measure on build change" instruction sufficient without a tracked item?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition — **No**, well under a day.
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition — **No**.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition — **No**, a single concern: record one finding.
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition — **No**, documentation-only.
- [ ] **Independence**: Can parts be worked on separately? If yes, consider decomposition — **No**, one record.

**Result**: 0 of 5 signals triggered. No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

All six success criteria met, one of them differently than written.

**Criterion 5 — "all six measured facts present, none stated more strongly than the
evidence supports"** — held, but fact 5 changed. This file recorded it as "≈1.5%". That
figure never reproduced from the nine-fork table and does not appear in the shipped
record. What shipped is **≈17.5%** of first-request write against a realistic baseline,
with ≈21.2% shown as the against-zero-sharing variant and **≈6.8%** as a whole-run
estimate sourced from Task 240's recorded denominator — each with its arithmetic.

The "none stated more strongly than the evidence supports" clause is what caught it: the
first re-derivation gave 21.2% against a baseline crediting today's reviewers with zero
sibling sharing, which the same record measures as false.

Scope widened twice, both by explicit owner decision: the TTL correction folded in (D6),
and the record registered in `script-hashes.json`. The TTL fold-in turned out to cover
**five** sites, not the four the backlog item enumerated.

## Lessons Learned

- **The Open Decisions section did real work.** Five decisions left open here were
  resolved in `d-implementation-plan.md`, and plan review reopened two of them and added a
  sixth. Naming them as questions rather than guessing meant the reopening was cheap.
- **"Outcome-shaped success criteria" earned their keep.** Criterion 5's "none stated more
  strongly than the evidence supports" is what made the 1.5% figure a failure rather than
  a detail. A criterion naming a mechanism instead would have passed while shipping a
  wrong number.
- **The Dependencies section named the transcripts as uncommitted and rotating, which was
  right, and drove Step 0's capture.** It did not occur to me that CwF's own `BACKLOG.md`
  already held the derived figures — that would have been the cheaper dependency to name.
