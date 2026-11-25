# Design

> Part of the [Phases](../phases.md) reference.

**Purpose**: Document architecture decisions, component design, and interface contracts that satisfy requirements, stating each decision's trade-off against the standing requirements.

**Focus on**:
- Architecture choice with rationale and trade-offs
- Component overview with clear responsibilities
- Data flow showing component interactions
- Interface design (API endpoints, data models)
- Architecture preferences: Composition over inheritance, interfaces over singletons, explicit over implicit
- Technical constraints influencing design

**Designs are ranked by the standing requirements alone** (defined in
`.cwf/docs/conventions/standing-requirements.md`). Each decision states which of them it
trades against which, and roughly by how much. Testability is how `Correct` is shown
rather than asserted; Reversibility, the cost of being wrong later, is part of
`Efficient` (least maintenance).

**Existing code**: under `### Existing code (from a-)` in Key Decisions, give each item
a- named a line saying whether it stays, changes or goes, with its trade-off. If a-
named none, write `- none: a- named none`. If you find code to be touched that a- did
not name, add it with its own answer. Existing code is judged like new code, and
security is not cut on usefulness alone ([Applying the model](../../conventions/standing-requirements.md#applying-the-model)). A "goes" or weaken answer on a security control goes to the owner as a
decision.

**Avoid**:
- Detailed implementation code
- Specific test cases
- Deployment procedures
- Business requirements justification (covered in requirements)
- Step-by-step implementation instructions

**Key Questions**:
- What architecture pattern best fits requirements?
- What are key components and their responsibilities?
- How do components interact? (Data flow)
- What are critical interfaces? (APIs, data models)
- What constraints influenced design?
- What are trade-offs of this approach?
- Does design satisfy requirements?
- Is design validated and approved?

**Structure**: Defined in workflow file template (`.cwf/templates/pool/`).

**Checkpoint Commit**: See `.cwf/docs/skills/checkpoint-commit.md`. Stage: `c-design-plan.md`

**Transition Triggers**:
- **Primary → Implementation**: Design approved and validated
- **Alternative → Requirements**: Design reveals missing requirements
- **Alternative → Spike**: Design uncertainty high, create investigation task
