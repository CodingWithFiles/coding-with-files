# Requirements

> Part of the [Phases](../phases.md) reference.

**Purpose**: Define what the system must do (functional) and how well it must do it (non-functional) with clear acceptance criteria.

**Every task has this phase.** All five task types include `b-`, because the standing
requirements reach a task through its requirements file. A task with nothing of its own
to elicit still has a b-phase; it is short.

**Focus on**:
- **Standing requirements (`Useful`, `Correct`, `Simple`, `Efficient`)** — the block at the top of the file, above
  `## Functional Requirements`. It is spliced in at task creation from
  `.cwf/docs/conventions/standing-requirements.md`, and it is **not yours to edit**:
  do not reword, reorder or delete it. It belongs to the project, not to this
  task; to change it everywhere, edit that convention file. `plan-mechanical-check`
  reports a difference between the two at requirements review.
  Your task's own requirements go beneath it: first `## Trade-offs`, then `FR1` onward.
- **Trade-off statement** — under `## Trade-offs`, state once which standing
  requirements this task's own requirements trade against which, and roughly by how
  much. Task-specific weighting factors go here too, each with its reason, never in
  the standing block ([Applying the model](../../conventions/standing-requirements.md#applying-the-model),
  the "A task's own factors" bullet).
- Functional requirements (FR1-FRn) with specific acceptance criteria
- Non-functional requirements across 5 dimensions:
  - NFR1: Performance (response time, throughput, resource usage)
  - NFR2: Usability (learning curve, error recovery, consistency)
  - NFR3: Maintainability (code clarity, modularity, testability)
  - NFR4: Security (authentication, authorization, data protection)
  - NFR5: Reliability (availability, error handling, data integrity)
- User stories capturing user perspective
- Acceptance criteria as testable checkpoints
- Constraints (technical, integration, resource)
- **Simplicity — every requirement earns its place**: under each requirement, functional or not, write `*Dropped — purpose*: … *Task*: …`: what the "why" in a- would lose without it, and separately what this piece of work would lose. The purpose loses only what nothing existing, and nothing simpler, would give; count what another requirement would lose with it. If the purpose loses nothing, delete the requirement, however usual it is. Note the cost to build or keep it where that is high for what it brings. The goal, a deliverable the owner named and a security requirement are the owner's to strike, never yours ([Applying the model](../../conventions/standing-requirements.md#applying-the-model)).

**Avoid**:
- Implementation approaches or "how" details
- Code structure or architecture decisions
- Deployment strategies
- Specific technology choices
- Design patterns

**Structure**: Defined in workflow file template (`.cwf/templates/pool/`).

**Checkpoint Commit**: See `.cwf/docs/skills/checkpoint-commit.md`. Stage: `b-requirements-plan.md`

**Transition Triggers**:
- **Primary → Design**: Requirements clear and approved
- **Alternative → Planning**: Requirements reveal scope issues, return to planning
- **Alternative → Decomposition**: Requirements too complex: go on planning, plan subtasks, and list them in `d-implementation-plan.md` ([the order](../decomposition-guide.md#parent-first-then-subtasks-in-turn))
