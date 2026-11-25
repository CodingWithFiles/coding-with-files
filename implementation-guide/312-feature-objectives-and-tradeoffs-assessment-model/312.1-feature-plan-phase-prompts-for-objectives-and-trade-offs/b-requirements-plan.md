# Plan-phase prompts for objectives and trade-offs - Requirements
**Task**: 312.1 (feature)

## Task Reference
- **Tracker ID**: internal-312.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.1-plan-phase-prompts-for-objectives-and-trade-offs
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Make the plan phases ask the author to judge their own plan against the standing
requirements before review: a- asks whether the task and each deliverable is worth
having, and asks it of the existing code the task touches; b-, c- and d- state their
trade-offs. Why: nothing asked whether an addition, or existing code, should exist at
all, so plans grew every round (312 a- § Why). Reviewers (312.2) and authors resolving
findings (312.3) now weigh by the model, but the plan itself states nothing for them
to weigh against.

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

## Functional Requirements
A "new task" below is one created from `.cwf/templates/` after this task ships.
Existing phase files are not changed. "Guidance" means the phase doc each plan skill
reads at Step 5 (`.cwf/docs/workflow/phases/<phase>.md`).

### Core Features
- **FR1 — Usefulness in a-**: a new task's a- asks, of the task and of each deliverable
  in its `Explicit request`, whether it is worth having. The answer names what having
  it costs or what the alternative is.
  - AC1: each deliverable's answer sits beside its `Explicit request` item. The task's
    own answer sits directly under the list, and is required even when the request is
    "none stated". The guidance says a bare "yes" is not an answer. For a deliverable judged not
    worth having, it points to the template's existing goal-ownership comment and does
    not restate it.
- **FR2 — Touched existing code**: a new task's a- asks the author to name the existing
  code the task expects to touch. A later plan phase answers, for that code, whether it
  stays, changes or goes, with its trade-off. That is c- where the task type has one,
  and d- for types without c- (chore and hotfix).
  - AC2: a- names the touched code, or says "none" and why. For every task type, some
    later plan phase's guidance asks for a stay, change or go answer with a trade-off for
    the code a- named. The format is left to that phase. The guidance cites
    `standing-requirements.md` § "Applying the model" for the "existing code is not
    exempt" and "security is not cut on usefulness alone" bullets, without copying
    them. Next to the link, one clause says that a go or weaken answer on a security
    control goes to the owner.
- **FR3 — Trade-off statement in b-**: a new task's b- asks for one statement of which
  standing requirements this task's own requirements trade against which, and roughly
  by how much. That statement is also where any task-specific weighting factors go
  (`standing-requirements.md` § "Applying the model", the "A task's own factors"
  bullet).
  - AC3: b- has that one place, below the standing block and outside it, so the block
    stays byte-equal to the convention. It does not add a second place for factors.
- **FR4 — Trade-off statement in d-**: a new task's d- asks for one statement of what
  the planned change spends and buys against the standing requirements. The statement
  includes an expected size in **production edit-lines**: added plus deleted
  production lines, as `security-review-changeset` counts them
  (`security-review.md` § "Counting basis and cap value"), over the whole f- phase
  from its review anchor, not one round's window.
  - AC4: d- has that place, and its guidance asks for the expected size as one number
    on that basis and names the basis, so 312.4 can compare it with the measured f-
    total. How 312.4 obtains the total is 312.4's.
- **FR5 — One source for the model**: the added prompts cite
  `.cwf/docs/conventions/standing-requirements.md`. They do not copy its weighting
  sentence or its "Applying the model" rules.
  - AC5: no a-, b-, c- or d- pool template (`.cwf/templates/pool/`) or phase doc
    contains the literal strings
    "3–30×", "orders of magnitude" or "always been done this way" (checked over whole
    files; none does today, and `requirements.md:29`'s "the way it's always been done"
    is a different string and stays). It is not checked on created task files: a
    created b- carries the spliced standing block, which contains "3–30×". Each of the
    four phase docs links `standing-requirements.md`.

c-'s per-decision `**Trade-offs**:` line is already required (the c- template,
`design.md`, the design skill's Step 6). That meets the goal's "c- states its
trade-offs", and this task leaves it alone apart from FR2's touched-code answer.

### User Stories
- **As a** plan author **I want** each plan phase to ask its objectives question once,
  where I fill the plan in, **so that** I weigh the plan before reviewers do.
- **As a** reviewer **I want** the author's usefulness and trade-off statements in the
  plan **so that** I can grade findings against what the author said they were trading.
- **As** 312.4 **I want** a d- expected size in production lines **so that** exec can
  compare it with the changeset's count.

## Non-Functional Requirements
### Performance (NFR1)
- Not applicable: prose and template text only. No helper's run time changes.

### Usability (NFR2)
- One prompt per question, in a section the author already fills in where one fits. A
  new section is added only where none fits.

### Maintainability (NFR3)
- Each prompt's wording lives in the phase doc. The template carries only the slot and
  a one-line pointer to the doc.
- AC5's checks, and the presence of each FR's slot in a task created from the
  templates, extend `t/template-copier-standing-requirements.t`. It creates feature tasks
  today. The extension adds a chore case (its `create_task` takes a type), because
  chore is the route to FR2's d- answer. No new harness. The checks do not pin prompt
  wording.

### Security (NFR4)
- The prompt wording lives in the hashed phase docs (NFR3), so `cwf-manage validate`
  covers it. The pool templates stay unrecorded, as now: they carry only slots and
  pointers.
- Every changed hashed file is re-recorded in the same commit
  (`.cwf/docs/conventions/hash-updates.md`).

### Reliability (NFR5)
- `prove -rQ t/` passes. Tests that pin template text are updated, never disabled.
- `plan-mechanical-check --plan-type=requirements` reports 0 findings on a b- created
  from the new template.
- `cwf-manage validate` reports no violation in any file this task changes.

## Constraints
- Templates only affect new tasks; no migration of existing phase files.
- Perl core only for any test.
- Out of scope: reviewer agents (312.2), finding resolution (312.3), the exec-size
  check and j- overrides (312.4).

## Decomposition Check
- [x] **Time**: >1 week? No.
- [x] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? No — one concern, four phases.
- [x] **Risk**: high-risk components? No.
- [x] **Independence**: parts separable? Yes per phase, but they share one wording; no split.

## Acceptance Criteria
- [ ] AC1–AC4 above, checked on a feature task and a chore task created from the new
  templates. AC5 is checked over the pool templates and phase docs.
- [ ] AC6: NFR5's three checks pass.

## Review: requirements

Run key: `220ebd1d5503-1795562688`

### Improvements Review

**State**: no findings

Summary: both earlier improvements findings are applied; the plan now meets the owner's named deliverables with minimal requirements and reuses the existing test and c- trade-off line

### Misalignment Review

**State**: no findings

Summary: plan now extends the existing template test, reuses the changeset edit-line counting basis and the existing c- trade-off line, and cites the standing requirements rather than copying them

### Robustness Review

**State**: findings

Summary: the banned-string check would fail on every created requirements file because the copied-in standing block contains the weighting ratio; the test the plan extends creates only feature tasks, so the chore case needs adding

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.1-feature-plan-phase-prompts-for-objectives-and-trade-offs/plan-reviews/requirements/220ebd1d5503-1795562688/robustness.md`

### Security Review

**State**: no findings

Summary: the touched-code prompts route removing or weakening a security control to the owner, and the prompt wording lives in hash-checked phase docs; no new attack surface

### Best-Practice Review

**State**: findings

Summary: the banned-string check is to be run on tasks created from the templates, but every created requirements file copies in the standing block, which contains a banned string, so the check fails by construction

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.1-feature-plan-phase-prompts-for-objectives-and-trade-offs/plan-reviews/requirements/220ebd1d5503-1795562688/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
