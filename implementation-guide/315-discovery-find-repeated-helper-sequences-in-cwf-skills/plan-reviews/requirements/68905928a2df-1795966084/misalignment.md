<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 315
     Window start: 200d4d3549c9be8ced097769ee4012ef2f99f1ad   Run key: 68905928a2df-1795966084
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — FR1 now cites `CWF::ActiveHours` and the glossary as the starting point and settles subagent handling; NFR5 adds detection of a format change (Correct)
- misalignment-2: applied — "residue" is now "unattributed" throughout (Simple)

Misalignment review of the requirements plan at ./implementation-guide/315-discovery-find-repeated-helper-sequences-in-cwf-skills/b-requirements-plan.md.

I checked the alignment set at <scratch>/task-315/alignment-set-plan.out. Its header shows one defect: the `central-template-pool` applies-when line is truncated, but that entry does not apply to this plan. Three entries do apply:
- `standing-requirements.md`: the block is verbatim and the trade-offs are stated, so it is satisfied.
- `glossary.md`: one finding, below.
- `tmp-paths.md`: it is touched by the "scratch" wording, which is fine at requirements level.

BACKLOG.md has no item that overlaps controller scripts or helper sequences. The one input supplied for the plan's citations covers its only citation, `.cwf/docs/workflow/phases.md`, which the plan cites only for status values. Nothing in that history bears on this lens.

The main gap: the repo already has a reader for Claude Code session transcripts, and the requirements never mention it.

## Findings

1. **FR1, NFR4 and Constraints ignore the existing transcript reader `CWF::ActiveHours`.**
   `./.cwf/lib/CWF/ActiveHours.pm`, used by `cwf-active-hours`, already settles most of what FR1, NFR4 and the Constraints describe as if new:
   - It finds the transcripts: `encode_project_dir` maps a repo to its project directory, and `list_transcripts` lists main-session files and each session's subagent files.
   - It excludes other repositories at read time: `cwd_confined` skips any entry whose cwd is not inside this repo.
   - It refuses to measure if the harness changes the transcript format: `read_entries` checks every key it reads on every entry and stops at the first one that has moved.
   - It never prints transcript-derived text.

   The glossary's "active hours" entry also lists what transcripts cannot show: pruned sessions, cloud or other-machine sessions, and worktrees outside the repo root. The plan's Constraints only partly restate these.

   Against that precedent the requirements leave three things open:
   - whether subagent transcripts, where reviewer tool calls live, are part of the corpus;
   - whether the harness-format change is detected;
   - how other-repo entries are filtered. NFR4 allows other CwF-using repos as unnamed aggregates, but the existing reader keeps only entries whose cwd is inside this repo.

   Fix: in FR1, cite `CWF::ActiveHours` and the glossary's "active hours" entry as the starting point for discovery, exclusion of other repos, and the list of known blind spots. State whether subagent files are in the corpus. Make the format check part of NFR5. Decide, and say, whether the scratch tooling reuses the module or copies its rules.

   Grade: Correct, important

2. **"Residue" duplicates the glossary's word "unattributed".**
   FR1 and AC1 introduce "residue" for tool calls that cannot be tied to a skill run. The glossary's "active hours" entry already says *unattributed* for activity that cannot be assigned. A second word for the same idea is drift the glossary exists to prevent.

   Fix: use "unattributed calls" in FR1, AC1 and the trade-offs, or add a glossary entry if this really is a different idea.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: requirements re-specify transcript discovery, other-repo exclusion and format checking that CWF::ActiveHours already implements, and leave open whether subagent transcripts are in the corpus; "residue" duplicates the glossary's "unattributed"
```