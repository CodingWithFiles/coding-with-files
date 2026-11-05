# Nudge agents to use cwf-markdown-reader - Plan
**Task**: 248 (feature)

## Task Reference
- **Task ID**: internal-248
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/248-nudge-agents-to-use-cwf-markdown-reader
- **Baseline Commit**: 0f9ead5861238b60409b692cacfbce8d42a1030e
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, b-requirements-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, h-rollout.md, i-maintenance.md, j-retrospective.md

## Goal
Nudge agents to use cwf-markdown-reader

**Why (intent):** Task 247 shipped `cwf-markdown-reader` and wired it into the
*subagent* tool-selection rubric, where it displaced `cat`/`sed`/`grep` over `.md`.
It did **not** touch the main-loop path: CwF's own skills and the docs they
reference still instruct whole-file `Read` of markdown documents, and a phase skill
typically pulls several such documents in full when it needs one heading from each.
That whole-document read is paid on every phase of every task, so the helper's
saving is currently unrealised in the place the workflow spends most of its context.

**Explicit request:** "find all the places in CwF where skills / instructions tell
the agent to read a markdown file (typically our implementation guide docs, etc) and
nudge the agent towards using the more token efficient markdown reader."

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
- [ ] Every CwF-authored instruction that directs an agent to read a markdown file is
      enumerated, and each carries a recorded verdict: partial read, or whole-document
      read with a stated reason.
- [ ] An agent following a phase skill receives only the portion of a referenced
      document that the instruction actually needs, wherever the instruction already
      names the portion.
- [ ] The rule for choosing between a partial read and a whole-document read is stated
      once in a discoverable place, so a future author does not re-derive it per skill.
- [ ] Context consumed by a representative phase invocation is measured before and
      after, and the difference recorded.
- [ ] No converted instruction withholds information the agent previously received —
      demonstrated per converted site, not asserted globally.

## Original Estimate
**Effort**: 1 day
**Complexity**: Medium
**Dependencies**: Task 247 (shipped helper, reference doc, hash registration)

## Major Milestones
1. **Inventory**: every read-a-markdown instruction across skills, agent definitions,
   `.cwf/docs/`, and the template pool, classified by whether the target portion is
   already named.
2. **Rule**: the partial-vs-whole choice written down once, in the tier that binds the
   authors who will next add a read-instruction.
3. **Conversion**: instruction sites updated to match their recorded verdict.
4. **Evidence and drift guard**: the saving measured, and whatever keeps new
   instructions from regressing to whole-file reads put in place.

## Risk Assessment
### High Priority Risks
- **Silent context loss**: converting a whole-document read to a section read can drop
  context the agent used to receive, and the symptom is degraded downstream judgement
  rather than an error. Nothing in CI would catch it.
  - **Mitigation**: convert only where the instruction already names the heading it
    wants; for every conversion, record what the whole-file read supplied that the
    section read does not, and keep the whole-file read where that set is non-empty.
- **Drift back to whole-file reads**: prose-only guidance decays as skills are edited;
  the same nudge would need re-doing in a year.
  - **Mitigation**: treat the drift guard as in scope, not optional — decide its form
    in design (see Open Decisions) and land it in the same changeset.

### Medium Priority Risks
- **Broad, shallow changeset**: the inventory already touches ~24 files across three
  tiers (skills, agent definitions, installed docs), which makes review costly and
  raises the chance a single bad conversion rides through unnoticed.
  - **Mitigation**: group the diff by tier and review per tier; keep each conversion to
    a one-line instruction change so the diff stays legible.
- **Cannot verify live behaviour in-session**: skill and agent definitions load at
  session start, so an edit made now is not what the running session executes.
  - **Mitigation**: defer behavioural verification to testing-exec in a fresh session;
    do not read cached old behaviour as a defect.
- **Bash-less agents**: the helper is invoked through Bash, so any instruction aimed at
  an agent without Bash must keep `Read`/`Grep` as its primary path.
  - **Mitigation**: `.cwf/docs/conventions/subagent-tool-selection.md` already states
    this; carry the same carve-out rather than restating it.

## Dependencies
- Task 247: `.cwf/scripts/command-helpers/cwf-markdown-reader`, its reference doc, and
  its `script-hashes.json` entry — all prerequisites, all already landed.
- `.cwf/docs/conventions/subagent-tool-selection.md` and
  `.cwf/docs/skills/cwf-agent-shared-rules.md`: the existing statements of the rule for
  subagents; this task must extend rather than duplicate them.

## Constraints
- The helper runs through Bash. Instructions for agents without Bash cannot use it.
- Tier discipline: a rule binding all CwF users belongs under `.cwf/docs/`, a rule
  binding only this repo's maintainers under `docs/`.
- The helper script itself is hash-registered; this task is expected to change
  instructions, not the script. Any script change drags a hash update behind it.
- The user's own harness already blocks `cat`/`sed` on `.md` via a personal hook. That
  is not CwF behaviour and must not be assumed present for CwF users.

## Open Decisions
- Does "read a markdown file" here cover only CwF's own docs, or also the
  `implementation-guide/` task files that the phase skills read and write?
- Is a whole-document `Read` ever the right instruction, and what distinguishes it —
  document size, unknown structure, or the agent needing the whole thing regardless?
- Where does the rule live: extended into the existing subagent tool-selection
  convention, or a separate statement covering main-loop skills as well?
- What form does the drift guard take — a validator check, a test, a hook, or a
  convention entry that `alignment-resolve` surfaces at review time?
- Do the workflow templates in `.cwf/templates/pool/` carry read-instructions that need
  the same treatment, given they are copied into every new task?

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — one day of instruction edits.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes — inventory, the
      partial-vs-whole rule, and the drift guard.
- [ ] **Risk**: Are there high-risk components that need isolation? No — the risk is
      diffuse across conversions, so isolating a component would not contain it.
- [ ] **Independence**: Can parts be worked on separately? No — the rule determines each
      conversion, so they cannot proceed in parallel.

**Verdict**: 1 signal triggered. Below the 2-signal threshold; proceed without subtasks.

## Status
**Status**: Finished
**Next Action**: /cwf-requirements-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Delivered over two days against a one-day estimate. Four of five success criteria met in
full; the fourth (measure context before and after) is met only in the weaker sense the
plan's own risk register had already predicted — the 592 → 379 figure measures what the
instructions *direct*, not what a model consumes.

All five Open Decisions were resolved rather than defaulted: the scope covers CwF's own docs
and not `implementation-guide/` task files; whole-document reads stay where a document is
read end-to-end; the rule extends the existing subagent convention rather than starting a new
one; the drift guard took the strongest available form, a validator (`SectionRefs`), not a
convention entry; and the template pool was found to carry no read-instructions needing
conversion.

The decomposition verdict held. One signal triggered, no subtasks were created, and none were
wanted — the rule genuinely did determine each conversion, exactly as the Independence signal
predicted.

## Lessons Learned

**The risk register earned its keep, and its estimate did not.** Both High risks fired.
Silent context loss was real enough that every converted site ended up carrying a numbered
Gotchas list, and the drift-guard risk is the reason a validator exists at all rather than a
paragraph of advice. The Medium risk about in-session verification also fired and is *still*
unresolved two phases later. What the plan got wrong was time: one day for "instruction
edits" was an estimate of the conversions alone, and the conversions were the small half.

**"Nudge" understated the deliverable, and the goal block is why that was caught.** The
explicit request was to nudge agents toward the helper. Honouring it properly meant defining
a citation form, writing the rule down once, and building a checker — none of which the word
"nudge" implies. Keeping the user's request verbatim in the goal, next to the intent, is what
made the widening visible as a decision rather than a drift.
