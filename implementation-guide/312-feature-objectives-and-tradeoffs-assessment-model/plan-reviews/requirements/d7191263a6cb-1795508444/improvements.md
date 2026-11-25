<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 312
     Window start: d7191263a6cb402d7eba20fd4fb2e32b0ab7c05d   Run key: d7191263a6cb-1795508444
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — NFR5 now keeps today's non-blocking deviation finding; the pre-change-task open decision is deleted.
- improvements-2: applied — the task route is prose in the task's own requirements; the project route is deferred to the .cwf.local entry (owner decision), not a project docs convention, which Task 260 rejected.
- improvements-3: applied — FR1, FR5 and FR6 are merged into FR1 points 1–6 with one AC.
- improvements-4: applied — NFR1 is n/a and NFR3's first bullet is deleted.
- improvements-5: applied — FR3 defines "live" and puts BACKLOG.md out of scope and DESIGN.md in; the AC is by meaning, not by tokens.

## Inputs

- **Prior plan files:** I read `a-task-plan.md` in full. No other prior plan files were given.
- **Prior round:** none (first round).
- **Changeset:** I read the header records. The window holds only this task's plan files, and the c–j stubs are excluded as derived stubs, so there was no code to apply a changeset rubric to.
- **Source history:** I did not read the history for `.cwf/docs/workflow/phases.md`. The only citation of it is the template's status-values link, and none of the findings below depends on it.
- **Code checked:** `.cwf/docs/conventions/standing-requirements.md`, `plan-mechanical-check` `standing_requirements_check` (lines 521–598), `CWF::Common::standing_requirements_path`, `.cwf/docs/workflow/phases/design.md` lines 16–32, and `.cwf/docs/skills/alignment-review.md` (`provenance: project`). I also searched the repo for references to the standing requirements.

The goal and its scope split come from the owner, and the FRs follow them. The findings below cut requirements that already exist or that repeat each other. None of them touches a named deliverable.

## Findings

1. **NFR5's "does not fail closed" first half, and Open Decision 4, are already met by current code**
   - **What is wrong:** `standing_requirements_check` is documented as "a finding, never a gate". On a mismatch its text already says "a CwF upgrade revising the shipped text also fires this on b-files written before the upgrade — check that file's last change". So a pre-change task is already never blocked, and its report already says the definition may have changed upstream.
   - **Where:** NFR5's first bullet, and Open Decision 4 ("What the requirements-review report says for a pre-change task").
   - **What to do:** Reword NFR5 to "pre-change tasks keep today's non-blocking deviation finding" and delete Open Decision 4. The current message is generic. That costs a reader of an old task a look at the file's history (R2-style clarity), but it avoids designing and testing a new code path (R3). The existing message already names that check, so keep it.

2. **FR4's project-level surface already exists and should be named, not left open**
   - **What is wrong:** The user story wants a project to set its own weights "without editing a hash-tracked shipped file". Project-owned conventions already do that: the alignment set roots `<project-docs-path>` as `provenance: project`, which is project-owned and untracked by CwF. For the task level, prose in the task's own requirements needs no new mechanism either. The spliced block stays untouched, so the comparison passes unchanged.
   - **Where:** FR4, its user story, and Open Decision 3.
   - **What to do:** State in FR4 that the task route is the task's own requirements, with a reason, and the project route is a project convention. Then either narrow Open Decision 3 to confirming those two routes or delete it. The alternative is a new config field or a new override path in `standing_requirements_path`, which is currently a fixed path. That adds a field, its parsing, its tests, and a second place weights can live. NFR3 itself says it must earn its place under Useful first, and nothing in a- or b- shows that it does.
   - **Trade-off:** a prose override cannot be machine-checked to see whether it changed the order (the second NFR4 bullet). A reviewer reads it instead. If c- judges that bullet needs mechanical enforcement, that is the case for a field. The plan currently gives no reason to think it does.

3. **FR1, FR5 and FR6 are one requirement: the content of the definition**
   - **What is wrong:** All three are of the form "the definition states X", each with its own AC, and AC4 then repeats FR5 and FR6.
   - **Where:** FR1, FR5, FR6 and AC4.
   - **What to do:** Merge them into FR1 as a list of what the definition carries: four objectives in order; weights, marked approximate; a decision states its trade-off; the existing-code rule; the goal-ownership caveat that cites the existing rule. Use one AC, and drop AC4. This loses nothing, and it gives c- and the NFR2 one-minute budget one list to fit, not three.

4. **NFR3's first bullet and NFR1 restate requirements already in the plan**
   - **What is wrong:** "One definitional home (FR1); every other surface cites it" is FR1's AC word for word in substance. NFR1 (no added run time) constrains nothing, since no requirement proposes run-time work, and NFR3's second bullet ("no new helper, file or field unless it earns its place") already covers it.
   - **Where:** NFR3 bullet 1, and NFR1.
   - **What to do:** Delete both. If the template needs the Performance heading, write "n/a — covered by NFR3".

5. **FR3's search scope pulls BACKLOG.md and DESIGN.md into a rewrite the goal did not ask for**
   - **What is wrong:** The search excludes only task files and CHANGELOG. `BACKLOG.md` has 12 matching lines and `DESIGN.md` has 1. Backlog entries are historical requests, and rewriting their wording is scope with no stated problem behind it. There is also a related trap: if c- keeps the `R1`–`R4` tokens with new meanings, a search by identifier cannot tell old from new.
   - **Where:** FR3's AC and AC2.
   - **What to do:** Define "live" as the surfaces CwF ships or that bind agents: `.cwf/`, `.claude/`, `t/` and the templates. Name BACKLOG.md and DESIGN.md as either in or out, explicitly. Phrase the AC as a search for the old names (Clear, and Correct ranked first), not the bare tokens. The cost is one sentence. It prevents an f- phase spending time on, or arguing about, a dozen backlog edits.

The rest of the plan is not over-built for the requirements phase. FR2, FR3's design.md clause (design.md lines 16–32 already put the list under `R1`–`R4`, so this is a re-pointing), FR7 and NFR4 each carry their own weight.

```cwf-review
state: findings
findings: 5
summary: requirements re-specify what exists — pre-change tasks already get a non-blocking deviation note, project conventions already give an upgrade-safe override surface — and three definition-content FRs plus two NFRs duplicate each other
```