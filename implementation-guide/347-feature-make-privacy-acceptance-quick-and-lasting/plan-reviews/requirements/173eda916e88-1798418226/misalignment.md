<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 347
     Window start: 173eda916e88ea9e012c0b3765ca3cb0d6b5dcfe   Run key: 173eda916e88-1798418226
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — important; the owner chose one message only, so a new kind of entry is allowed and tested (Correct)
- misalignment-2: applied — important; the project key and the owner's decision on it move to their own backlog entry in this phase (Useful)
- misalignment-3: applied — important; FR4 now names the shared summary rule and makes the privacy lens its exception (Correct)
- misalignment-4: applied — minor; FR2 extends the existing grouped confirmation and shares its listing (Simple)

I checked the requirements plan against the alignment set and the existing privacy code: `cwf-privacy-accept`, `cwf-privgrep`, `CWF::Privacy`, `cwf-privacy-check`, both privacy reviewer agents, the glossary and the backlog.

Set degradation: the header shows `dropped: 0`, `defects: 1` (`central-template-pool`, applies-when truncated). That entry covers template and phase-set changes, which this plan does not make, so nothing was lost.

The rest is aligned:
- The standing requirements block is in place, and each requirement has its *Dropped* line.
- FR5 matches the scanner's existing refusal of clear findings (`accepted` in `cwf-privgrep`).
- FR1 needs no new notation. The scanner's `**` already matches every path at any depth, and the `:message` name used for commit messages. Leaving `*` as the scanner reads it now is consistent with AC5.

## Findings

1. **"Just this once" for a commit message cannot be expressed in the record format the plan keeps**
   - Where: Terms ("only in the file, or the commit message, where it was found"), FR3, and the first Constraint (line format kept). The Trade-offs section also says "nothing new is stored".
   - What is wrong: the scanner gives every commit message the same name, `:message` (`scan_unit` and `read_allow` in `.cwf/scripts/command-helpers/cwf-privgrep`). The glossary's acceptance record is `id<TAB>path glob<TAB>reason` (`.cwf/docs/glossary.md`). A `:message` line therefore accepts the finding in every later commit message, not only the one where it was found. The owner would be told the answer is narrow when it is not. AC1 does not catch this, because it tests the narrow answer only against another file.
   - What to do: either define the message case as what `:message` does ("in commit messages, not in files") and have the ask say so, or drop the claim that no new storage or format is needed. Add the message case to AC1. If the owner's "just this once" must mean one message, put that choice to the owner.

   Grade: Correct, important

2. **The shared project key has no backlog entry of its own**
   - Where: Constraints, "A shared project key has its own backlog entry". `a-task-plan.md` says the same under its constraints.
   - What is wrong: in `BACKLOG.md` the project key is a subsection ("A project key beside the user key") of "Privacy acceptance takes one id per confirmation and never suggests accepting everywhere". That is the entry this task delivers. I found no separate entry for it. The next entry, "Split project privacy items into project-private and project-public (cleanliness) kinds", mentions a committed project key only as a condition. Retiring the source entry would drop an owner request, along with the owner's recorded decision on it. The other claim holds: the tapped-answer route is in a different entry.
   - What to do: move the subsection, with the owner decision, into its own backlog entry before this task retires the source entry, then name that entry by title here.

   Grade: Useful, important

3. **FR4 conflicts with the shared report contract's rule for `summary:`**
   - Where: FR4 ("in its findings, its reasons or its summary") and AC4, which changes only the two reviewers' instructions and the author-response guidance.
   - What is wrong: `.cwf/docs/skills/cwf-agent-shared-rules.md`, "`summary:` is mandatory", tells every reviewer to give "Substance, not label: name what is wrong, not where it is written". FR4 asks a privacy reviewer for the reverse: the place and the kind of knowledge, without the fact. A privacy reviewer reads both files. The summary is also the one line carried into later phases, so a restated fact there spreads furthest.
   - What to do: have FR4 or AC4 say that the privacy lens is an exception to that rule, and state it where the shared rule is, so the two do not contradict each other.

   Grade: Correct, important

4. **FR2 does not mention the grouped confirmation that already exists**
   - Where: FR2 and AC2.
   - What is wrong: `cwf-privacy-accept --baseline` already lists several entries (id, glob, reason), takes one typed `accept <n>`, and restores the record if the owner declines. `CWF::Privacy::record_acceptance` already takes a list of lines. The plan reads as if grouped confirmation were new, which invites a second list-and-confirm path beside the first.
   - What to do: add a line saying FR2 extends the existing list-and-confirm behaviour to findings the owner chooses, and that both forms share one listing and one confirmation.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 4
summary: a one-message-only privacy acceptance cannot be stored in the kept record format, since one marker covers all commit messages; the shared project key request sits inside the backlog entry this task will retire; the shared rule for report summaries contradicts the new no-restating rule; an existing grouped confirmation goes unmentioned
```