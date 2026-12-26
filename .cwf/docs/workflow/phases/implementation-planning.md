# Implementation Planning

> Part of the [Phases](../phases.md) reference.

**File**: `d-implementation-plan.md`

**Purpose**: Plan the implementation approach following approved design, defining steps, files to modify, and validation criteria.

**Focus on**:
- Files to modify (primary and supporting changes)
- Implementation steps as numbered, actionable checklist
- Code changes illustrated with before/after examples
- Test coverage (unit, integration, regression)
- Validation criteria before marking complete
- Workflow: Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

**Avoid**:
- Design rationale (covered in design phase)
- Business requirements (covered in requirements)
- Deployment strategies (covered in rollout)
- Performance optimization not required by NFRs
- Gold-plating or scope creep

**Trade-offs and size**: under `## Trade-offs`, `**Spends / buys**` says which
standing requirements (`.cwf/docs/conventions/standing-requirements.md`) the planned
change spends and which it buys. `**Expected size**` is the expected number of
production edit-lines for the whole f- phase, counted from the exec chain's tip seal. An
edit-line is an added or a deleted production line, as `security-review-changeset`
counts them (the "Counting basis and cap value" paragraph of `.cwf/docs/skills/security-review.md`). Write one
non-negative integer, or `unknown: <reason>`, and nothing else in the value. Chore and hotfix have no design phase, so
for them `**Existing code (from a-)**` answers for a-'s touched code in the way
`design.md`'s **Existing code** paragraph describes. Other task types write "see c-".

**Planned subtasks**: under `## Planned Subtasks`, list the subtasks this plan calls for, in the order they
are to be done, or write `none`. CwF reads the section and holds the exec phases until each one has ended; its
form and the order are in [the decomposition guide](../decomposition-guide.md#parent-first-then-subtasks-in-turn).

**Key Questions**:
- What files need creation or modification?
- What is step-by-step implementation approach?
- What tests verify functionality?
- How do we validate requirements are met?
- What are validation criteria before completion?
- Are we following patterns from existing codebase?

**Structure**: Defined in workflow file template (`.cwf/templates/pool/`).

**Checkpoint Commit**: See `.cwf/docs/skills/checkpoint-commit.md`. Stage: `d-implementation-plan.md`

**Transition Triggers**:
- **Primary → Testing Planning**: Plan complete; the planned subtasks, if any, come after `e-` and before the exec
- **Alternative → Design**: Planning reveals design gaps
- **Alternative → Decomposition**: Planning shows task too complex: list its subtasks under `## Planned Subtasks`
