# Design

> Part of the [Workflow Steps](../workflow-steps.md) reference.

**Purpose**: Document architecture decisions, component design, and interface contracts that satisfy requirements while following design priorities.

**Focus on**:
- Architecture choice with rationale and trade-offs
- Component overview with clear responsibilities
- Data flow showing component interactions
- Interface design (API endpoints, data models)
- Design priorities: Testability → Readability → Consistency → Simplicity → Reversibility
- Architecture preferences: Composition over inheritance, interfaces over singletons, explicit over implicit
- Technical constraints influencing design

**The design priorities are subordinate to the standing requirements.** `R1`–`R4`
(Correct → Clear → Simple → Efficient, defined in
`.cwf/docs/conventions/standing-requirements.md`) rank the *outcome*; the list above
ranks *how to get there* within that. Where the two appear to conflict, `R1`–`R4` win:
a more testable design that is wrong is still wrong.

They are not a restatement of each other, and neither list is redundant:

- **Readability** serves `R2`, **Simplicity** serves `R3`, and **Consistency** serves
  both — matching existing patterns is how a reader who knows the codebase understands
  a new part of it cheaply.
- **Testability** and **Reversibility** cover concerns `R1`–`R4` do not. Testability is
  how correctness is *demonstrated* rather than asserted, and `R1` says nothing about
  evidence. Reversibility is about the cost of being wrong later — a property of the
  decision, not of the artefact, and outside all four.

So consult both: `R1`–`R4` to judge the result, this list to choose between designs
that satisfy them equally.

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
