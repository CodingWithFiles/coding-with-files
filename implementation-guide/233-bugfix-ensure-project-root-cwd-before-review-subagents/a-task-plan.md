# ensure project-root cwd before review subagents - Plan
**Task**: 233 (bugfix)

## Task Reference
- **Task ID**: internal-233
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/233-ensure-project-root-cwd-before-review-subagents
- **Baseline Commit**: 938d6e209bb26a9e32d3fc2f51acd6532e9d0339
- **Template Version**: 2.2
- **Phase Set**: a-task-plan.md, c-design-plan.md, d-implementation-plan.md, e-testing-plan.md, f-implementation-exec.md, g-testing-exec.md, j-retrospective.md

## Goal
Ensure the harness is at the project root before it launches review subagents, so
subagents don't inherit a non-root cwd and trip blocking permission prompts.

**Why (intent):** A user running CwF had the harness cwd set to a directory that was
*not* the project root when the review subagents were launched. The subagents inherited
that non-root cwd, so every Bash tool call they made had to prefix a `cd` to the project
root — and each `cd` tripped a blocking permission prompt in the harness. This defeats
the frictionless, unattended-review property the review MAP is supposed to have. Getting
to project root **once**, up front, before any subagent starts, removes the whole class
of per-call `cd` prompts.

**Explicit request:** Two deliverables, preserved verbatim:
1. "before starting any subagents the harness needs to make sure it's in the project root
   dir and it should fix this by calling the bash tool with a cd to the project root as a
   single call (i.e. don't do it as part of a compound tool call or compound bash
   command)"
2. "provide general advice to the agent harness that starting a subagent while not in the
   project root dir is likely to be problematic from the permissions perspective."

<!-- The goal is owner-owned. Do not unilaterally narrow or widen it. Surface any
     scope change (either direction) or goal/why tension to the owner as a decision. -->

## Success Criteria
<!-- Criteria must be outcome-shaped (observable results), never named after a
     not-yet-chosen mechanism. See `planning.md`, "Open-decisions gate & outcome-shaped
     criteria", for the definition and worked examples. -->
- [ ] Every review-subagent launch point instructs the harness to confirm it is at the
      project root, and to correct its cwd first if it is not, *before* issuing any Agent
      call — so launched subagents inherit the project root.
- [ ] The cwd correction is specified as a single, standalone Bash action that does not
      compound with the launch or with any other command (so one approval settles it and
      no per-call `cd` prefixes follow).
- [ ] A general guidance statement — that launching a subagent from outside the project
      root causes permission-prompt friction and should be avoided — is discoverable from
      the shared review/skill guidance.
- [ ] A review MAP started from a non-root cwd produces subagent Bash calls with no
      repeated per-call `cd` prefix and no repeated approval prompts.
- [ ] Existing review MAP behaviour (reviewer selection, single-message parallelism) is
      unchanged.

## Original Estimate
**Effort**: <1 day
**Complexity**: Low
**Dependencies**: None

## Major Milestones
1. **Locate**: Enumerate every review-subagent launch point (plan-time MAP; the
   implementation-exec and testing-exec changeset MAPs) and the shared guidance doc(s)
   they reference.
2. **Preflight**: Add a pre-launch project-root-cwd check plus standalone-`cd` correction
   at each launch point (canonical text in one shared place, referenced — not copied).
3. **Advise**: Add the general convention/advice that launching a subagent from a non-root
   cwd is problematic for permissions.
4. **Validate**: Run a review MAP from a deliberately non-root cwd and confirm subagent
   Bash calls carry no per-call `cd` prefix.

## Risk Assessment
### High Priority Risks
- **Risk 1**: CwF skills are model *instructions*, not executable code — the harness
  cannot be forced to obey a preflight step; a model could still skip it.
  - **Mitigation**: Make the instruction imperative and place it at the exact launch
    point so it is unmissable; confirm adherence with the behavioural validation
    (criterion 4) rather than assuming compliance.

### Medium Priority Risks
- **Risk 2**: The instruction is duplicated across several skill/doc files and drifts.
  - **Mitigation**: Put the canonical preflight text in one shared doc and reference it
    from each launch point (progressive-disclosure / design-alignment convention).
- **Risk 3**: A naive cwd check itself prompts (e.g. `git rev-parse --show-toplevel`
  command substitution is known to trip a blocking prompt).
  - **Mitigation**: Prefer the already-injected `CWF PATHS` `project_root` value over any
    substitution-based detection; settle the exact expression in design.

## Dependencies
- None external. Relies only on the injected `CWF PATHS` block (already present each turn)
  for the project-root path.

## Constraints
- Instruction-only fix: no new helper script is required to *perform* the `cd` (the
  harness issues it); scope is guidance text at the launch points plus one convention.
- The correcting `cd` must be a single standalone Bash call — explicitly *not* compounded
  (no `&&`, no wrapping in another tool call) — per the user's deliverable.

## Open Decisions
List every surface/mechanism/constraint choice not yet made (transport, storage, layout,
licensing-class, …), each as a question to resolve in requirements/design. Naming ≠ choosing.
- Where does the canonical preflight instruction live — inline at each MAP launch section,
  or centralised in a shared doc (e.g. `cwf-agent-shared-rules.md`) and referenced?
- Where does the "general advice" convention live — extend `shell-hygiene.md`, sit beside
  `worktree-process.md`, or a new convention doc?
- What is the exact "am I at project root?" expression — compare against the injected
  `CWF PATHS` `project_root`, or something else that does not itself prompt?
- Scope: does the preflight apply only to the review-subagent launch points, or to *all*
  subagent launches (Explore, Plan, etc.)? Deliverable 1 says "any subagents"; deliverable
  2 speaks of "a subagent" generally — confirm breadth in design.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — a small guidance change.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No — one concern (cwd before subagent launch).
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? No — the preflight and its advice ship together.

**Decomposition verdict**: 0 signals triggered — no subtasks; proceed as a single bugfix.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Delivered both named deliverables with no scope drift: a worktree-root preflight at every
review-subagent launch surface (one canonical section in `shell-hygiene.md` + three
one-line pointers) and the general "launch from the project root" convention. TC-1..TC-8
pass; all seven changeset reviewers clean. See `j-retrospective.md`.

## Lessons Learned
Skills are model *instructions*, not enforced code — the preflight risk named here (a model
could skip it) was mitigated by placing the instruction at the exact launch point and
validating adherence behaviourally (TC-8), not by assuming compliance. Full analysis in
`j-retrospective.md`.
