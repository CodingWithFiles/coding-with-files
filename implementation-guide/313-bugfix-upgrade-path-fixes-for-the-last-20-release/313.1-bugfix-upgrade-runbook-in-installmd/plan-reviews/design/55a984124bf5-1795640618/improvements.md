<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 313.1
     Window start: 55a984124bf5cefd1a05bf63d80ad52dc9f516f4   Run key: 55a984124bf5-1795640618
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — "Reviewing an update" and the recovery section move under the new section, heading text unchanged; Quick Install covers installing only (Simple)
- improvements-2: applied — no new subsection; § "Installing from a local clone" gains the update paragraph and FR5's conditions beside the HEAD-default note (Simple)
- improvements-3: applied — 72–75 stays the one home of the sandbox reason; step 2 and the recovery re-install link it (Simple)

## Improvements review: 313.1 c-design-plan.md (design, first round)

**What I read:** I read the 313.1 a- and b- plans in full. I did not read the parent 313 a-task-plan.md: its b- and c- are unwritten, and the 313.1 plans quote what this review needs from it. I read last phase's improvements report, and its marker names this lens. Its one finding was put to the owner, who kept `fix-security` for a different reason (a checkout rewrites modes), so I do not raise it again. I read the changeset's path list: BACKLOG.md, the b- plan and this plan. None of them is code, so there was nothing to apply the code rubric to. I did not need `phases.md`'s history. I checked `INSTALL.md`'s headings and lines 28–157 and 245–358. I also grepped for anchor links into `INSTALL.md`: the only one is `README.md:222` → `#format-v22-migrating-phase-files`, and nothing links `#recovering-an-install-stuck-…`, `#installing-from-a-local-clone` or `#reviewing-an-update`.

The plan keeps its edits small: one clause per passage, the v2.2 and v2.0 subsections kept where they are, and the "Reviewing an update" text not rewritten. I have three findings.

## Findings

1. **Upgrade material stays split between Quick Install and the new section. Move it into the new section instead of cross-linking it.**
   - Where: Key Decisions, the "Reviewing an update" bullet and the recovery-section bullet; Architecture Choice.
   - What is wrong: two of the passages the runbook points to are about upgrading, yet stay under `## Quick Install (Script)`:
     - the "Reviewing an update" text (92–107), which becomes a new `###` heading;
     - `### Recovering an install stuck on an old cwf-manage` (109–146).
   - So a reader of the runbook jumps back into the install section for runbook step 3, and again for every "If it fails" destination. The recovery section also sends them back to step 3 (Data Flow item 3).
   - The fix: put both under `## Upgrading an existing install`, after the numbered list, with their headings unchanged. GitHub builds an anchor from the heading text, not its position, and I found nothing that links these headings from outside the file, so the move breaks no link. Quick Install then covers installing only.
   - Trade-off:
     - Cost: the diff grows by about 55 moved lines, which review has to confirm are unchanged.
     - Gain: one section holds the whole upgrade, the links inside the file get shorter, and the next editor has one place to change. This is the same argument the plan makes for a top-level section, carried one step further. Simple gains, Correct is unaffected.

2. **A new `### Updating from a local clone` beside the existing `### Installing from a local clone` gives the source rules two homes.**
   - Where: Architecture Choice ("then a short `### Updating from a local clone` subsection"); Component Overview, the local-clone and recovery bullets; Interface Design (the new anchor).
   - What is wrong: the source conditions would live in the new subsection, and the recovery bullet says it repeats them "as in the local-clone subsection".
   - The existing § "Installing from a local clone" (44–62) already holds the `file://` source, `CWF_SOURCE`, and the `git archive --remote=… scripts/install.bash` command that FR4 reuses. It also says `CWF_REF` defaults to `HEAD` for a `file://` source, and that default clashes with the new "at a released tag" condition if the two sections stay apart.
   - The fix: add to the existing section one paragraph saying that `cwf-manage update <tag>` takes the same `CWF_SOURCE`, followed by the conditions:
     - a git clone of the upstream repository, at a released tag it has fetched, with no local commits;
     - an unpacked release is not a valid source;
     - the manifest check does not prove where a source came from.
   - The runbook and the recovery section then link `#installing-from-a-local-clone`. Do not create a new subsection or a new anchor. One home also lets the `HEAD` default sit next to the condition that overrides it.
   - Trade-off:
     - Cost: the section's title says "Installing", which is now slightly narrow.
     - Gain: one fewer heading and anchor, and one copy of the security-relevant conditions instead of two that could drift apart.
     - If the title matters, rename it and update the one internal link. Nothing outside the file links it.

3. **The "own terminal" paragraph (72–75) already covers `update`, and the design neither lists it nor narrows it.**
   - Where: Key Decisions › Existing code (no bullet for 72–75); Component Overview, step 2 and its unwritable-`.claude/` failure line.
   - What is wrong: lines 72–75 say to run the installer and `cwf-manage update` in your own terminal, and give the sandbox reason. Runbook step 2 and its failure line say it again, which goes against FR7's "No step is stated in two places".
   - The fix: add a Key Decisions bullet that narrows 72–75 to the installer, so the runbook holds the `update` half, or that links 72–75 from step 2. One clause either way.
   - Trade-off: a one-clause edit, against two copies of the reason a refusal happens, which are what a reader needs when `update` refuses.

```cwf-review
state: findings
findings: 3
summary: upgrade review and recovery text stays under the install section, and a second local-clone subsection plus a second own-terminal paragraph leave the source conditions and the sandbox reason stated twice
```