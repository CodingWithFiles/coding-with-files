# Objectives and tradeoffs assessment model - Design
**Task**: 312 (feature)

## Task Reference
- **Tracker ID**: internal-312
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/312-objectives-and-tradeoffs-assessment-model
- **Template Version**: 2.2
- **Review Anchor**: 41a074d8b938d0ba506dc50e97258d7e6791ef0a
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Decide how 312's requirements (`b-requirements-plan.md` FR1–FR5) land: where the model
lives, what the spliced block says, its identifiers, which surfaces change, and how the
subtasks are created. 312 is docs-and-tests only; no helper's code changes
(b- Constraints: no compatibility path).

## Design Priorities
Retired by DD5. Designs here are judged by the model (Useful > Correct > Simple >
Efficient), each decision stating its trade-off.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
Each decision states its trade-off against the model this task introduces (Useful >
Correct > Simple > Efficient), as FR1.3 asks of every decision.

### DD1 — The model's home is the existing convention, unrenamed
- **Decision**: `.cwf/docs/conventions/standing-requirements.md` stays the sole
  definitional home (b- Open Decision 1's default). It is not renamed.
- **Rationale**: it already declares itself the sole home, is spliced, compared and
  hash-tracked, and `CWF::Common::standing_requirements_path` resolves it; that path is
  also the single resolution point the `.cwf.local/` backlog entry builds on.
- **Trade-off**: the name "standing requirements" undersells a model that will also
  govern reviews and resolution (Simple to understand, slightly worse). A rename would
  touch the resolver, two tests, the glossary and every citation for no Correct gain,
  and a second file would be a second home. Rejected.

### DD2 — The identifiers are the objectives' names
- **Decision**: cite the objectives by name in backticks — `Useful`, `Correct`,
  `Simple`, `Efficient` — and by `**Useful**` etc. in the block. No numbered tokens.
- **Rationale**: b- FR2 rules out reusing `R1`–`R4`. A name cannot invert if the order
  is later changed or a task states its own factors; a number can. Each name is one
  word, so NFR2's "short citable token" holds.
- **Trade-off**: "Correct" and "Simple" are ordinary words, so a prose use is not always
  a citation (Simple to understand, slightly worse). Backticks mark a citation, as `R3`
  is marked today. New numbered tokens (`O1`–`O4`) were rejected: they keep the
  inversion risk and add a namespace to explain.
- **Consequence (existing code not exempt)**: the "`R` is its own namespace" sentences
  in `.cwf/docs/skills/cwf-agent-shared-rules.md`,
  `.cwf/docs/workflow/phases/requirements.md` and `.cwf/docs/glossary.md` § standing
  requirement exist only to separate `R1`–`R4` from `FR`/`NFR`. With no `R` tokens they
  have nothing to do and are deleted, not rewritten.
- **Term**: the four are *objectives*; each one is a *standing requirement*. The glossary
  entry `standing requirement` says so in its first sentence, so the block's "Four
  objectives" uses a defined term rather than coining a second name.

### DD3 — The spliced block holds the model; the convention holds how to apply it
- **Decision**: the `## Standing Requirements` section (spliced, compared) carries FR1
  points 1–3 and a one-line pointer to 4–7. A new section above it, `## Applying the
  model`, carries points 4–7 in full. The spliced section stays last in the file, so
  `md_section`'s extent is unchanged.
- **Rationale**: NFR2 bounds the spliced block at today's length (22 lines, convention
  lines 55–76, heading to EOF). Points 4–7 are rules for applying the model, read by authors and
  reviewers through the convention, which `cwf-agent-shared-rules.md` already sends
  them to.
- **Trade-off**: a b- author sees points 4–7 only as a pointer (Correct risk: they are
  missed). Accepted: the block's comment names the file, and the subtasks 312.1/312.2
  put the prompts where the decisions are made, which is where they bind.
- **Block text** (the bytes f- writes, within NFR2's bound):

  ```
  ## Standing Requirements
  <!-- These come first, in every task, and outrank this task's own requirements.
       Don't reword, reorder or delete them; your own go below, from FR1. A task
       may state different weighting factors, with a reason, in its own
       requirements; it does not edit this block.
       They belong to the project. To change them everywhere, edit
       .cwf/docs/conventions/standing-requirements.md, which also says how to
       apply them (existing code, goal ownership, security). Changing them here
       is reported at review as a difference from that file.
       They are the standard the work is judged against, not steps to carry out. -->
  Four objectives, in order. Each is roughly 3–30× less important than the one
  before; the factors cannot be measured, so treat them as fudge factors and salt
  to taste. A decision says which objectives it trades against which, and roughly
  by how much.
  **Useful** — Is it worth having at all? Ask it of what exists, not only of what is added.
  **Correct** — Does it work and give the right result? Security is part of this.
  **Simple** — Is it simple to understand, and simple to use?
  **Efficient** — Least code, least maintenance, least run time.
  ```
  18 lines including the heading. The em-dash (U+2014) and × (U+00D7) keep the block
  non-ASCII, so the splice test's codepoint check still has something to guard (NFR5).

### DD4 — `## Applying the model` content
- **Existing code is not exempt** (FR1.4): judged by the same four objectives; judge it
  when a change touching it is proposed; a removal states its trade-off; "it has always
  been done this way" is not a reason.
- **Goal ownership stands** (FR1.5): one sentence and a citation of
  `cwf-agent-shared-rules.md` § "Goal integrity and scope changes".
- **Security is not cut on usefulness alone** (FR1.6): removing or weakening a security
  control, or declining a security fix, is a security change settled by the owner as a
  security finding is.
- **A task's own factors** (FR1.7): below the block, with a reason, factors not order,
  never softening security; prose for reviewers, not parsed. Project-level factors wait
  on "Add a .cwf.local/ override root for shipped artefacts".
- The `## Index Entry` summary and applies-when, the "To change… There is no per-task and
  no per-project override" paragraph, and `## Why`'s "Four sentences" are rewritten to
  match (FR1 AC, FR3).

### DD5 — The design-priority list is retired (owner decision, 2026-11-24)
- **Decision**: the list Testability → Readability → Consistency → Simplicity →
  Reversibility is deleted from `.cwf/docs/workflow/phases/design.md`, the
  `/cwf-design-plan` skill and the c- template. The model is the only ranking; designs
  are chosen by it, each decision stating its trade-off (FR1.3). `phases/design.md`
  keeps two sentences of guidance: Testability is how `Correct` is shown rather than
  asserted, and Reversibility (the cost of being wrong later) is part of `Efficient`
  (least maintenance).
- **Supersedes**: b- FR4 ("the list stays, subordinate now to the model") and the
  "design.md half" of a- deliverable 3. The owner took this decision on the c- review,
  so FR4's AC is read as: `phases/design.md` cites the model as the only ranking, and
  neither copy keeps a priority list or the R1–R4 framing. e- restates the amended
  AC, which g- verifies against, and d- cites this DD, so a literal reading of b- FR4 does not
  fail it. The 312 backlog entry gets the same note (DD7), and 312.1's Goal leaves the
  design.md clause out, citing this DD.
- **Rationale (evidence)**: Task 304's census (299 phases, 7742 findings) grades
  correctness classes highest (fail-open error handling 0.95 major, state logic 0.94)
  and test-quality lowest of the large classes (0.64, half minor). A third of moot
  findings were over-engineering, which nothing asked "is it useful?" of. In 303.3 d-, a
  Testability-first rule ("one failing fixture per refusal cause") multiplied findings.
  With Clear folded into `Simple`, three of the five entries named one objective. A
  second ranking beside the model is the kind of parallel standard that let lenses pull
  in different directions.
- **Trade-off**: past c- plans cite a list that no longer exists (Simple to understand,
  slightly worse for readers of history). No Correct cost: no rule checks the list.

### DD6 — The rename surface, by file
From a `git grep` of FR3's scope (tracked files only). Each is re-pointed to the names or
reduced to a citation; none restates the weighting.

| File | Change |
|---|---|
| `.cwf/docs/conventions/standing-requirements.md` | DD3, DD4 |
| `.cwf/docs/glossary.md` § standing requirement | "one of the four objectives", by name, in order; cites the convention; namespace sentence deleted (DD2) |
| `.cwf/docs/skills/cwf-agent-shared-rules.md` § Standing requirements | names; "cite it by name (`Simple`)"; namespace paragraph deleted (DD2) |
| `.cwf/docs/workflow/phases/design.md` | DD5: priority list and its mapping deleted; cites the model as the only ranking; the Testability and Reversibility sentences; the `**Purpose**` line's "while following design priorities" becomes "stating each decision's trade-off against the standing requirements" |
| `.cwf/docs/workflow/phases/requirements.md` | the four by name; namespace sentence deleted (DD2) |
| `.cwf/docs/workflow/phases.md`, `.cwf/docs/skills/task-type-inference.md` | "`R1`–`R4`" → "the standing requirements" |
| `.claude/skills/cwf-design-plan/SKILL.md` | the "Apply design priorities…" line becomes "judge designs by the standing requirements; state each decision's trade-off (see `phases/design.md`)" |
| `.cwf/templates/pool/c-design-plan.md.template` | `## Design Priorities` section deleted, no replacement section; the per-decision `**Trade-offs**:` placeholder becomes "which standing requirements (b-) this trades against which, and roughly by how much" |
| `.cwf/scripts/command-helpers/template-copier-v2.1` | the comment stops quoting the block: "the spliced block's text is non-ASCII (an em-dash)" (comment only; no code change; the next block edit will not touch this script) |
| `t/template-copier-standing-requirements.t` | TC-L and the PERL5OPT subtest pin `**Useful** \x{2014}`; TC-H anchors on `**Efficient**`; the comment at line 162 is updated with them |

Unchanged, and why: `plan-mechanical-check` (content-blind; its messages say
"standing requirements", which stays the term); `t/plan-mechanical-check.t`'s
`$SR_BLOCK` (self-contained fixture, b- NFR5); `DESIGN.md:47` and
`workflow-overview.md:48` (name the term, no ranking); the robustness agents' lens
priorities (312.2, b- FR3).

Changing the hashed files follows `.cwf/docs/conventions/hash-updates.md`.

### DD7 — Backlog dispositions in f-; subtasks at the end of g-
- **Decision**: f- edits the four backlog entries (b- FR5) through `backlog-manager
  modify --append-body-file`, one line each naming Task 312, and adds to 312's own entry
  ("Make 'objectives and their tradeoffs' a first-class assessment model…") a line that
  its design.md bullet is superseded by DD5. Subtasks 312.1–312.4 are
  created with `/cwf-new-subtask` as g-'s last step, after its checks pass, so the block
  they splice has survived f-'s exec review and g-'s tests. Each a- Goal states its
  deliverable verbatim from 312 a- § Goal 3–6 and **cites** what it inherits ("inherits
  312 c- DD1–DD5 and b- FR1.2/FR1.7"), since `/cwf-new-subtask` already loads the
  parent's context. The task stack is returned to 312.
- **Repair**: if the block changes after a subtask exists, copy the convention's
  `## Standing Requirements` section into that subtask's b- over the old one (it is a
  copy by definition). If a `/cwf-new-subtask` call fails partway, create only the
  missing subtasks.
- **Rationale**: b- FR5 needs the subtasks to carry the final block; the splice reads
  the working-tree convention at creation.
- **Trade-off**: four directories in 312's g- commit with a- files started, not
  finished (Simple, slightly worse). Accepted: each subtask finishes its own a- when it
  starts, which is when its owner decisions are taken.

| Subtask | Deliverable (312 a- § Goal) |
|---|---|
| 312.1 | 3, less its design.md clause (DD5): plan-phase prompts (a- usefulness, b-/c-/d- trade-off statements, touched existing code) |
| 312.2 | 4: reviewer grading by objective and weight, lens conflicts, "remove this" findings, the lens-internal priorities b- FR3 carved out |
| 312.3 | 5: finding resolution — weighing, declined-with-reason, step back on chained findings |
| 312.4 | 6: exec size against trade-off statement; j- records overrides |

## System Design
### Component Overview
- **Convention** (`standing-requirements.md`): defines the model (DD3, DD4).
- **Splice** (`template-copier-v2.1`, unchanged): copies `## Standing Requirements` into
  each new b-.
- **Comparison** (`plan-mechanical-check`, unchanged): reports a b- block that differs
  from the convention's, non-blocking.
- **Citing surfaces** (DD6): cite the convention by name, restate nothing.

### Data Flow
1. f- edits the convention → `script-hashes.json` re-recorded.
2. Task creation splices the new block into b- (312.1–312.4 first, at the end of g-,
   DD7).
3. Requirements review — and only requirements review; the check runs when
   `plan_type` is `requirements` — compares b-'s block with the convention: equal for
   new tasks; a non-blocking deviation for a pre-change task whose requirements review
   is run again.

## Interface Design
### Data Models
The spliced block is the only interface, as prose (DD3). There is no new field, file,
flag or helper (NFR3: d- has nothing to list beyond this sentence).

## Constraints
- Hashed instruction docs change through the hash-update convention; agent-facing text
  is re-read in a fresh session (agent definitions are session-cached).
- 312's own b- keeps the old block (b- Constraints). Its requirements review is done,
  so no later 312 phase reports a deviation; that absence is expected, not a fault.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No — ~11 files of prose plus two tests.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — one rename.
- [ ] **Risk**: Are there high-risk components that need isolation? No — no code
      changes; the integrity surface is the normal hash update.
- [ ] **Independence**: Can parts be worked on separately? No — partial landing leaves
      two rankings live.

0 of 5.

## Validation
- [ ] Design review completed
- [ ] Every b- FR maps to a DD: FR1→DD3/DD4, FR2→DD2/DD3, FR3→DD6, FR4→DD5 (as
      superseded), FR5→DD7
- [ ] Integration points verified: splice and comparison unchanged

## Review: design

Run key: `a3680ed42568-1795525873`

### Improvements Review

**State**: findings

Summary: the amended acceptance criterion replacing the retired design-priority requirement is to be copied into both the implementation and testing plans, though only the testing plan is what testing verifies against; keep it there and have the implementation plan cite the design decision

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/plan-reviews/design/a3680ed42568-1795525873/improvements.md`

### Misalignment Review

**State**: findings

Summary: the task's own design plan still opens with the design-priority list and R1-R4 framing that its decisions retire, and the subtasks inherit this file by headings, so they meet a ranking that contradicts what they are told to inherit

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/plan-reviews/design/a3680ed42568-1795525873/misalignment.md`

### Robustness Review

**State**: no findings

Summary: earlier gaps closed; every live copy of the retired design-priority list is in the change surface, nothing parses the removed template section, and stale-block and partial subtask-creation repairs are stated

### Security Review

**State**: no findings

Summary: the round's edits only reword the template, the design-phase doc and backlog text; no new attack surface, hash-tracked edits and owner settlement of security cuts still stand

### Best-Practice Review

**State**: no findings

Summary: the previous stale-reference gaps are closed; every live instruction naming the retired design-priority list is now covered by the planned edits

## Status
**Status**: Finished
**Next Action**: plan review (design)
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
DD1–DD6 built as designed. DD7 created the subtasks at g-, which the subtask gate then blocked until they closed.

## Lessons Learned
Check the gates a design decision runs into before placing it in a phase.
