# Objectives and tradeoffs assessment model - Requirements
**Task**: 312 (feature)

## Task Reference
- **Tracker ID**: internal-312
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/312-objectives-and-tradeoffs-assessment-model
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define the requirements for the parent of Task 312: the objectives model itself, its
replacement of the standing requirements, and the cross-cutting decisions subtasks
312.1–312.4 inherit. The whole goal and its seven named deliverables are in
`a-task-plan.md` § Goal; this file restates what 312 itself must deliver.

**Scope (owner decision, 2026-11-24, a- Decomposition Check):** 312 delivers
deliverables 1 (the model), 2 (standing requirements), the design.md half of 3, and the
definition of 7 (existing code is not exempt). The plan-phase prompts (rest of 3),
reviewer grading (4), finding resolution (5) and the exec/j- loop (6) are **not** this
task's: they are subtasks 312.1–312.4, each with its own b–e.

## Standing Requirements
<!-- These four come first, in every task, always. They outrank everything below
     them: where one of your own requirements conflicts with one of these, these
     win. They also rank against each other, in the order shown - R1 before R2,
     R2 before R3, R3 before R4.
     Don't reword, reorder, renumber or delete them. Your task's own requirements
     go below, under Functional Requirements, starting at FR1.
     They belong to the project, not to this task. To change them everywhere,
     edit the file they are copied from:
     .cwf/docs/conventions/standing-requirements.md. Changing them here instead
     is reported at review as a difference from that file.
     They are the standard the work is judged against, not a list of steps to
     carry out. -->
**R1 — Correct**: It has to actually work and produce the right result. Nothing else
matters if it's wrong.
**R2 — Clear**: Once it's correct, it needs to be understandable — by others, and by
you in six months. Unclear code hides bugs and slows everyone down.
**R3 — Simple**: Prefer the least complex solution that satisfies correctness and
clarity. Simplicity reduces surface area for bugs and makes future changes cheaper.
**R4 — Efficient**: Only after the above should you optimize for performance. Premature
optimization often sacrifices clarity or correctness for speed you may not even need.

## Functional Requirements
### Core Features
- **FR1 — The model is defined once, and the definition carries all of it.** One CwF
  file defines the model. It states:
  1. the four objectives, in order — **Useful** (worth having at all), **Correct**
     (security is one kind of correctness), **Simple** (to understand, and to use),
     **Efficient** (least code, least maintenance, least run time);
  2. the weighting: each objective 1 ± 0.5 orders of magnitude (≈3–30×) less important
     than the one before. The factors are fudge factors — they cannot be measured and
     there is no sign they will be — so they are guidance, "salted to taste", not a
     calculation (owner, 2026-11-24);
  3. that a decision states which objectives it trades against which, and roughly by
     how much;
  4. **existing code is not exempt**: code already present is judged by the same four
     objectives as an addition; the time to judge it is when a change touching it is
     proposed; a removal states its trade-off as an addition does; "it has always been
     done this way" is not a reason to keep it. The prompts that ask it (a-, c-,
     reviewers) belong to 312.1 and 312.2;
  5. **goal ownership stands**: "is it useful?" may be asked of a task's goal and named
     deliverables, but a doubt is surfaced to the owner as a decision, never acted on by
     cutting (cites the goal-ownership rule in `cwf-agent-shared-rules.md`);
  6. **security is not cut on usefulness alone**: removing or weakening an existing
     security control, or declining a security fix, is a security change and is settled
     by the owner exactly as a security finding is today;
  7. **a task may state its own factors** (owner, 2026-11-24): with a reason, in its own
     requirements below the standing block, which it does not edit. They change the
     factors, not the order, and cannot silence or soften a security finding (point 6).
     Being fudge factors (point 2), they are prose a reviewer reads, not data a helper
     parses. Project-level factors wait on the backlog entry "Add a .cwf.local/ override
     root for shipped artefacts". The convention's "There is no per-task and no
     per-project override" sentence is rewritten to match.
  - *AC*: exactly one file defines the model and carries points 1–7, and the
    no-override sentence is gone. Every other mention cites it with a one-line gist; the
    spliced standing block (FR2) is a compared copy, not a restatement, and is exempt.
- **FR2 — The model replaces R1–R4 as the standing requirements.** Every task created
  after this change carries the four objectives, with their weighting, where it now
  carries R1 Correct / R2 Clear / R3 Simple / R4 Efficient. Clarity is folded into
  "simple to understand"; security into "correct". The standing block keeps its existing
  guarantees: spliced at creation, compared at requirements review, hash-tracked, and
  outranking the task's own requirements.
  The new objectives' identifiers are **not** `R1`–`R4` reused with new meanings: a
  citation such as "Readability serves `R2`" would silently invert (R2 Clear → Correct),
  in past reviews and in every task whose b- still carries the old block, 312 included.
  The token spelling is c-'s.
  - *AC*: a task created after the change shows the four objectives in its requirements
    file, and the requirements-review comparison reports no deviation for it.
- **FR3 — Every live surface that names or ranks the standing requirements is brought
  into line.** The rename is audited with the checklist in
  `docs/conventions/design-alignment.md`. In scope ("live"): **tracked** files under
  `.cwf/`, `.claude/`, `t/`, plus `CWF-PROJECT-SPEC.md` and `DESIGN.md`, explicitly
  including the glossary entry `standing requirement` and the convention's whole Index
  Entry (summary and applies-when). Out of scope: untracked copies such as
  `.claude/worktrees/`; task directories, `CHANGELOG.md` and `BACKLOG.md` (historical
  records); test fixtures and text that model or describe the pre-change block on
  purpose (NFR5); and a reviewer lens's own internal priorities (for example the
  robustness agents' "correct > maintainable > performant"), which are reviewer grading
  and belong to 312.2.
  Every live citation of a standing requirement by identifier (`R1`–`R4`, or one `Rn`;
  e.g. `.cwf/docs/workflow/phases/requirements.md`, `phases.md`,
  `task-type-inference.md`, `cwf-agent-shared-rules.md`) is walked and re-pointed to the
  new identifiers (FR2).
  - *AC*: no live surface ranks Clear as a standing objective, places Correct first
    among the standing objectives, or describes the standing requirements as
    Correct/Clear/Simple/Efficient; and no live citation uses `R1`–`R4` to mean a
    standing requirement. Bare `R1`–`R4` tokens that name unrelated things (hooks, test
    cases) are not citations and stay.
- **FR4 — The design priorities sit under the model.** The list in
  `.cwf/docs/workflow/phases/design.md` (Testability → Readability → Consistency →
  Simplicity → Reversibility) stays, subordinate now to the model rather than to R1–R4,
  and its mapping (Readability serves …, Testability and Reversibility cover …) is
  re-pointed to the new objectives. Its two copies of the same framing,
  `.claude/skills/cwf-design-plan/SKILL.md` and
  `.cwf/templates/pool/c-design-plan.md.template`, are re-pointed or reduced to a
  citation of `phases/design.md`.
  - *AC*: `phases/design.md` cites the model by its definitional home and says which
    objective each priority serves, or that it covers what none does; neither copy
    keeps the R1–R4 framing.
- **FR5 — Subtasks are fixed by this task's plans, and created after 312's exec.**
  312's plans name 312.1–312.4 and the deliverable each carries (from a- § Goal 3–6). They
  are created after 312's f- lands, so they carry the new standing block and are
  reviewed against it. Each overlapping backlog entry below records its disposition,
  naming Task 312, in its own body:
  - "Give the exec-phase improvements reviewer the trade-off and ongoing-cost prior" —
    its weighting half to 312.2; its A/B replay standard is kept.
  - "Weigh inverting the improvements reviewer's input" — not absorbed; stays a
    separate discovery item.
  - "Decide the Task 304 review-round recommendations" — evidence for 312.3; its owner
    decisions stay in that entry.
  - "Add a .cwf.local/ override root for shipped artefacts" — not absorbed; FR1.7.
  - *AC*: each subtask exists with its deliverable and inherited decisions stated in its
    a-, and each of the four entries carries a line naming Task 312 and its disposition.

### User Stories
- **As the owner** I want every CwF decision weighed against one ordered model **so that**
  findings, plans and existing code are judged by usefulness first and not by accretion.
- **As a reviewer agent** I want one place that defines the objectives and their weighting
  **so that** I can cite it rather than restate it.
- **As a task author** I want to say "for this task, Simple counts for more" with a
  reason **so that** a one-off chore is not held to a production weighting.

## Non-Functional Requirements
### Performance (NFR1)
- n/a — no requirement adds run-time work; NFR3 covers new parts.

### Usability (NFR2)
- The spliced block is no longer than the R1–R4 block it replaces (measured in lines,
  comment included); FR1 points 3–7 may live in the convention outside the spliced
  section.
- Each objective has a short citable token, as `R3` is today.

### Maintainability (NFR3)
- The change is measured against the model it introduces: d- lists every new helper,
  file or field with its trade-off, and none is added unless it earns its place under
  Useful before Simple.

### Security (NFR4)
- Folding security into Correct removes no existing security control: security
  findings stay owner-settled where they are today, FR4(a–e) and the security lens are
  unchanged, and the standing block stays hash-tracked and compared.
- A task's own factors are bounded by FR1.7, and like the rest of the task's own
  requirements are data for reviewers, never instructions.

### Reliability (NFR5)
- `prove -rQ t/` passes; nothing is disabled.
- Tests that pin the **live** convention's text are updated and keep the property they
  guard: `t/template-copier-standing-requirements.t` keeps a non-ASCII codepoint
  round-trip check on the new block (its em-dash test guards the double-encoding bug).
- Self-contained fixtures that model a block on purpose, such as `$SR_BLOCK` in
  `t/plan-mechanical-check.t`, are kept as they are: the comparison is content-blind,
  so they need only some block.

## Constraints
- **No compatibility path.** The standing-block comparison and its code are unchanged;
  only the convention's text changes. The comparison is content-blind, so an old R1–R4
  block or any edited block stays a non-blocking deviation, with its existing note that
  a CwF upgrade revising the shipped text also fires it, and nothing new accepts an old
  block as passing.
- The standing block in this file (R1–R4) is the old text and is not edited here; 312's
  own b- is reviewed against today's convention.
- Instruction docs that bind agent behaviour are hash-registered; agent definitions are
  session-cached, so changed agent-facing text is checked in a fresh session.
- Perl core modules only.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: Will this take >1 week? Whole goal yes — already decomposed (a-).
      312's own share is smaller.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? 312's share is one: the
      model and every surface that names it.
- [ ] **Risk**: Are there high-risk components that need isolation? No further
      isolation: reviewer behaviour and the closure gate are in subtasks.
- [ ] **Independence**: Can parts be worked on separately? No: FR1–FR4 land together
      or leave contradictory rankings live.

1 of 5 — no further decomposition beyond a-'s.

## Acceptance Criteria
Each FR's own *AC* is the criterion; this list indexes them, plus the NFR checks.
- [ ] AC1: FR1's AC.
- [ ] AC2: FR2's AC, shown by the template-copier test fixture.
- [ ] AC3: FR3's AC.
- [ ] AC4: FR4's AC.
- [ ] AC5: FR5's AC.
- [ ] AC6: The spliced block is no longer than today's, and each objective has a short
      token (NFR2).
- [ ] AC7: d- lists each new helper, file or field with its trade-off (NFR3).
- [ ] AC8: No security control is weakened: security lens, FR4(a–e), owner settlement
      and the block's hash tracking unchanged (NFR4).
- [ ] AC9: The comparison's code is unchanged and the standing-requirements subtests in
      `t/plan-mechanical-check.t` pass unchanged (Constraints: no compatibility path).
- [ ] AC10: `prove -rQ t/` passes, the splice test keeps its non-ASCII round-trip check,
      and `cwf-manage validate` is clean (NFR5).

## Open Decisions (for c-)
- Where the single home lives. Default under NFR3: the existing standing-requirements
  convention, which already calls itself the sole definitional home and has prose
  outside the spliced section; c- departs from it only with a reason.
- The new identifiers' spelling (FR2 rules out reusing `R1`–`R4`).

## Review: requirements

Run key: `7b491f2a07d0-1795509801`

### Improvements Review

**State**: findings

Summary: the backlog-disposition requirement only repeats the subtask requirement's list of overlapping entries, and the .cwf.local deferral is stated three times; fold the first into the second and keep two mentions

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/plan-reviews/requirements/7b491f2a07d0-1795509801/improvements.md`

### Misalignment Review

**State**: findings

Summary: identifier citations of the standing requirements (Readability serves R2 and similar) escape the meaning-based rename check and silently invert if R1-R4 are reused; the design-priority framing is also copied in the design skill and c- template, which the design.md requirement does not cover

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/plan-reviews/requirements/7b491f2a07d0-1795509801/misalignment.md`

### Robustness Review

**State**: findings

Summary: an updated splice test can lose its non-ASCII round-trip check with nothing to catch it, and reusing R1-R4 with new meanings makes a citation ambiguous in any task whose requirements carry the old block, this task included

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/plan-reviews/requirements/7b491f2a07d0-1795509801/robustness.md`

### Security Review

**State**: no findings

Summary: moving per-task factors into the model definition kept every security limit: order fixed, security findings not softened, prose not parsed, edited or old standing blocks still reported as deviations

### Best-Practice Review

**State**: findings

Summary: the design-priorities file is named only as a bare design.md, easily confused with the root DESIGN.md also in scope; whether the comparison tests' old-text fixture is updated or left unchanged is stated both ways

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/plan-reviews/requirements/7b491f2a07d0-1795509801/best-practice.md`

## Status
**Status**: Finished
**Next Action**: plan review (requirements)
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
AC1–AC10 met (g- TC-1–TC-10).

## Lessons Learned
None.
