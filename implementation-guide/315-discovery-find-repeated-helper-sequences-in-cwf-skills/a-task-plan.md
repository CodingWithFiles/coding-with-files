# find repeated helper sequences in cwf skills - Plan
**Task**: 315 (discovery)

## Task Reference
- **Tracker ID**: internal-315
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/315-find-repeated-helper-sequences-in-cwf-skills
- **Baseline Commit**: 200d4d3549c9be8ced097769ee4012ef2f99f1ad
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Find where the `/cwf-*` skills make the agent run the same helper scripts in exactly, or
very nearly, the same order, measured statistically from recorded chat sessions. The aim
is a composability layer: a skill runs one deterministic "controller script", and that
script calls the existing lower-level component scripts.

**Why (intent):** Cut the number of tool-call turns a skill costs to the minimum, and move
as much deterministic work as possible out of the model and into scripts. Both lower the
model's workload and latency. Every tool call is a model turn: its latency, its context
and its chance of a mis-step.

**Explicit request:**
- "a discovery task" to "discover when we're re-using the same scripts in exactly the same order or very close to the same order when using our `/cwf-*` skills"
- "we don't want to **necessarily** combine the scripts / code that we use (unless we know for sure 1) that it is used only once by the one skill and 2) and it is used by only one skill); instead what we want is a composibility layer, a skill can run a deterministic "controller script" than calls the "lower level" component scripts"
- "this discovery task should take a statistics approach" over the recorded chat sessions (owner, later: use both the Claude Code chat logs and the owner's chat-session memory store; internal tool names withheld by the owner's instruction)
- "the results of the chat sessions statistics analysis should be in the phase worflow files but not the tooling"

**Useful?** Yes, if the sequences are frequent. A skill run today costs many sequential
helper calls (a reviewed exec phase alone runs prep, roster, preserve, classify and
control). The alternative is to guess controller boundaries from reading the skill text.
That misses what agents actually do, such as retries, skipped steps and reordering. It also
cannot rank candidates by turns saved. The cost is an analysis pass over the transcripts,
and no shipped code.
- "a discovery task …": the deliverable is the evidence and analysis, which is the input
  to any later controller-script task.
- "we don't want to necessarily combine the scripts … composibility layer": this sets what
  the recommendations may say. A merge is recommended only when both conditions hold
  (single use, single skill). Every other case gets a controller that composes the
  existing scripts unchanged.
- "statistics approach" / both sources: both are allowed. Each
  covers what the other lacks: the local transcripts hold exact tool-call order, and the
  memory store spans sessions the local logs may no longer hold.
- "results … in the phase workflow files but not the tooling": the committed phase files
  carry the statistics and the analysis. The extraction tooling, the internal tool names
  and any other repo's data stay out of git.

**Existing code touched:** none. This is a discovery task: it reads the skills
(`.claude/skills/cwf-*/SKILL.md`) and helpers (`.cwf/scripts/command-helpers/`) to map
calls to skills, and writes only phase files. Analysis scripts live in the task scratch
directory and are not committed.

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
- [ ] For each `/cwf-*` skill with enough recorded runs, the phase files report the helper
      sequences its runs actually make, with counts and a stated similarity measure for
      "very close to the same order".
- [ ] Repeated sequences are ranked by tool-call turns a single controller call would save
      (frequency × calls removed), and each is attributed to the skills that use it.
- [ ] Each candidate is classified either as a controller over unchanged components or as
      a merge. A merge is allowed only with evidence of single use by a single skill.
- [ ] The deterministic work the model currently does between calls in a sequence
      (parsing one helper's output to build the next call) is identified for each
      top candidate.
- [ ] Committed files contain no internal-only tool names, no data from other repos and no
      session text. Only aggregate statistics about CwF skills and helpers are committed.

## Original Estimate
**Effort** (active hours — see `.cwf/docs/glossary.md#active-hours`; n/a for phases this
task type lacks):
- a Planning: 0.5 h · b Requirements: 0.5 h · c Design: 0.75 h · d Implementation plan: 0.5 h
- e Testing plan: 0.25 h · f Implementation: 2.5 h · g Testing: 0.75 h · h Rollout: n/a
- i Maintenance: n/a · j Retrospective: 0.5 h · **Total**: 6.25 h
**Complexity**: Medium
**Dependencies**: local Claude Code session transcripts for this repo; the owner's
chat-session memory store

## Major Milestones
1. **Corpus**: the CwF skill runs in the recorded sessions are identified, each with its
   ordered helper calls.
2. **Sequences**: repeated exact and near-exact helper sequences are counted per skill and
   across skills.
3. **Recommendations**: the controller and merge candidates are ranked by turns saved,
   with the deterministic glue each would absorb.

## Risk Assessment
### High Priority Risks
- **Leaking private data into git**: the transcripts and the memory store cover the
  owner's other repos and internal tooling.
  - **Mitigation**: filter to this repo's CwF helper calls before anything is aggregated.
    Commit only aggregates. Scan the staged diff for other repo names, paths and tool
    names before each commit.
- **Attribution errors**: a helper call is mis-assigned to a skill. A skill run has no
  explicit end marker, and sessions interleave skills, so sequences may merge across
  skill boundaries.
  - **Mitigation**: segment runs on the skill-invocation events and report the
    unattributed residue rather than forcing it into a skill.

### Medium Priority Risks
- **Corpus drift**: older sessions used helpers or skill steps that have since changed, so
  frequent old sequences may no longer exist.
  - **Mitigation**: date the runs, and weight or cut the corpus to the current skill
    shape. Check the top candidates against the current SKILL.md text.
- **Near-order measure chosen to flatter**: a loose similarity threshold inflates matches.
  - **Mitigation**: fix the measure in design, before counting, and report results for
    the exact matches alongside the near ones.

## Dependencies
- Session transcripts readable from this machine; the memory store reachable.
- The current skill and helper inventory in this repo, to map each call to a component.

## Constraints
- No shipped code. Analysis tooling stays in scratch and is never committed.
- Committed phase files must not name internal-only tools or include other repos' data.
- Perl core modules only for any helper script (owner convention), even in scratch.

## Open Decisions
- What does "very close to the same order" mean, as a measurable similarity: an edit
  distance, a shared subsequence, or order-insensitive sets within a window?
- What is the unit of a run? A whole skill invocation, or a numbered step inside it?
- How far back does the corpus go: every session, or only those since the current skill
  shapes (e.g. since the v2.2 review rounds)?
- Which tool calls count as "helper" calls: only `.cwf/scripts/command-helpers/*`, or also
  `git`, `Read` and other glue calls the skill makes the model issue?
- What is the minimum support (runs, sessions) for a sequence to be reported?
- What role does the memory store play: a corpus of its own, or a cross-check on the local
  transcripts?

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No, about 6 hours.
- [ ] **People**: Does this need >2 people? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one corpus, one analysis.
- [ ] **Risk**: Are there high-risk components that need isolation? No. The leak risk is
      handled by a pre-commit check, not by isolating a component.
- [ ] **Independence**: Can parts be worked on separately? No: each stage feeds the next.

No signals triggered; no subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Met. One controller is recommended (the retrospective close); the four findings are in f- § "Findings (summary)". 2.6 active hours against 6.25 estimated.

## Lessons Learned
See j- § "Key Learnings". The estimate was high for an agent-run analysis; g- review rounds are the variable cost.
