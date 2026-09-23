<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Plan type: requirements   Task: 280
     Plan revision: eaafaa6f4bd9d432c8add38388fe49afd58daa89   Run key: eaafaa6f4bd9-1790102345
     Over cap: n/a
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 No merge-vs-sum rule for concurrent time: applied — FR3 merges overlaps, with an AC.
- 2 Hook events as a human-wait source: rejected — surfaced to the owner, who chose transcript parsing with key-shape detection (D2, D7); hooks record only from install onwards, so history (including this task's early phases) would be unmeasured.

Best-practice review: Task 280 `b-requirements-plan.md` (requirements)

Prior lens review: none was supplied. The input said "absent — no previous reviewed phase" but gave no path, so I had nothing to read and nothing to compare against. This is the first round on this plan file. I did not read the workflow-steps.md history artefact, because nothing in this lens depends on it.

**Sources consulted**
- **claude-code:** from `best-practice-analysis/` I read `security-requirements.md`, `workflow-patterns-requirements.md`, `tool-use-requirements.md` and `hooks-requirements.md`, plus the event table in `hooks-design.md`. I also read `explainers/session-token-economics.md` and grepped both directories for transcript and retention material. They contain none.
- **perl:** I checked the section structure of `command-line.md`, `testing-debugging.md`, `io.md`, `error-handling.md` and `modules.md` against the plan.
- **golang and postgres:** I listed both directories but did not read them. The task contains no Go and no Postgres, so they don't apply to this plan. That is an applicability judgement; every source could be read.

**Where the plan is consistent**
- NFR3 requires core Perl modules only and tests against fixtures (perl `modules.md` §227, `testing-debugging.md` §233).
- NFR4 treats transcript content as untrusted, reads only structural fields and never echoes content (claude-code `security-requirements.md` § "Untrusted Input Is Instruction, Not Data").
- The plan says cloud sessions can't be seen and that worktree sessions exist (`workflow-patterns-requirements.md` § "Parallel Workflows").

**Findings**

1. **Concurrent time has no counting rule (FR3/FR4).** FR4 counts time spent in subagents and says each interval belongs to one phase. It never says whether overlapping intervals within one task are added together (agent-hours) or merged (wall-clock active time). The sources treat parallel subagents and sessions as the normal case: `workflow-patterns-requirements.md` § "Parallel Workflows", and `explainers/session-token-economics.md` line 122, "Subagents and parallel sessions each carry their own". This repo also launches five reviewers at once. Adding them together would inflate a review phase roughly fivefold against merging them, so the FR3 check against hand-computed values has no defined correct answer. The prior art merges overlaps, but only across top-level sessions. **Action:** add a requirement that picks one counting rule and the reason for it (D1's "active hours" suggests wall-clock), plus a check with two overlapping subagents.

2. **The human-wait question leaves out the documented signal.** The plan's Constraints avoid dependence on undocumented harness behaviour, and NFR5 accepts that the transcript format is unstable. Yet the Open Question on human-wait detection only considers reading transcripts. Claude Code documents deterministic hook events for exactly these moments: `Stop` (turn ended) and `Notification` (carrying a notification type) in `hooks-design.md` lines 38–40, and the "Hooks are deterministic" section of `hooks-requirements.md`. Hook-recorded timestamps would be a documented alternative or cross-check for spotting pending permission prompts, which the plan itself flags as possibly impossible to detect. The catch is that hooks only record from installation onwards, so past tasks and this task's earlier phases would stay unmeasured. **Action:** list hook-recorded events as a candidate in the Open Question and in FR5's "cases the rule cannot detect". The decision itself stays with `d-implementation-plan.md`.

```cwf-review
state: findings
summary: time in concurrent subagents has no rule for adding versus merging overlaps, so "actual hours" is undefined for parallel reviewers; the human-wait question also ignores the documented Stop/Notification hook events
```