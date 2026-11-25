# Reviewer grading by objective and weight - Requirements
**Task**: 312.2 (feature)

## Task Reference
- **Tracker ID**: internal-312.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.2-reviewer-grading-by-objective-and-weight
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
What a reviewer's finding must say so that the author can weigh it by the model:
objective and weight, simplicity from every lens, "remove this" against touched code,
and conflicts made visible (a- § Goal).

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
"Lens" means each of the ten reviewer roles: five plan reviewers and five changeset
reviewers. "Touched code" means existing code that the plan or changeset under review
changes, or that it newly relies on.

### Core Features
- **FR1 — Every finding is graded.** A grade is two things:
  - the one objective (`Useful`, `Correct`, `Simple` or `Efficient`) that the
    finding's fix serves;
  - a **weight**: `important` or `minor`, the glossary's existing two words
    ([important finding](../../../.cwf/docs/glossary.md#important-finding)), redefined
    by FR2 as a size: whether fixing the finding materially changes the outcome on its
    own objective. So a `Simple` or `Useful` finding can be `important`, and a `Correct`
    one `minor`. The reviewer proposes the weight; the author still judges it.
  The objective's rank in the model and the weight together place a finding against the
  others in a round, across lenses. The author reads both straight off the finding, in
  one fixed form that c- picks, so the grade's objective is told apart from objectives
  named in the prose. Today a finding cites an objective only "when it turns on one"
  (`cwf-agent-shared-rules.md` § "Standing requirements"). Two points is coarse on
  purpose: the factors are fudge factors (312 b- FR1.2), and the objective's rank
  already orders findings.
  - *AC*: in the replay, every finding in every report from a changed lens carries
    the grade in c-'s form, with exactly one objective and `important` or `minor`.
- **FR2 — One grading vocabulary.** The glossary's existing entries are amended, and
  no second scheme is added:
  - "important finding" is redefined from a topic (correctness, security, outsized
    cost; style, maintainability and naming minor) to the size in FR1, keeping security
    as the floor (NFR4). Its "never recorded" sentence is reworded: the reviewer's
    proposal is prose in the finding, and the author's judgement is still not a field;
  - the `raised` entry, still the one statement of when to raise, gains the exception
    in NFR4: a finding that proposes removing or weakening a security control is
    raised.
  - *AC*: the glossary has no new grading term besides the grade, and both entries
    are amended. Every link to, and use of, the glossary term "important finding" is
    listed in d- and agrees with the amended entry. The amended entry allows a `Simple`
    or `Useful` finding to be `important`.
- **FR3 — The grade informs the author and decides nothing.** The weight is a fudge
  factor (312 b- FR1.2). The grade is prose in the numbered finding: the author reads
  it, and no helper parses it. No helper or gate accepts, declines or settles a finding
  from its grade. The author's weighing ([Weighing a
  finding](../../../.cwf/docs/skills/plan-review.md#weighing-a-finding)) stays the only
  decision, and the author may disagree with a grade. Old records stay valid as a
  consequence, since nothing reads a grade.
  - *AC*: no helper or gate that parses reports reads the grade, checked by inspecting
    them.
- **FR4 — Simple and Efficient have more than one voice, including against touched
  code.** Every lens except security raises Simple and Efficient findings within its
  own domain. For example, robustness can find a guard more complex than the failure it
  prevents. Misalignment can find a second mechanism where an existing one would do.
  Best-practice can find a cited practice that simplifies.
  - **"Remove this".** Any of those lenses may propose removing or reducing touched
    code, building on the existing removal heuristic,
    [Plan-time heuristics](../../../.cwf/docs/dead-code-audit.md#plan-time-heuristics) in
    `dead-code-audit.md`. A removal finding states what removing the code loses, as any
    decision states its trade-off ([Applying the
    model](../../../.cwf/docs/conventions/standing-requirements.md#applying-the-model):
    existing code is not exempt). The lens reports and never cuts. A doubt about a
    named deliverable goes to the owner.
  - Security grades its findings (FR1), and its scope is unchanged (NFR4).
  - *AC*: each non-security lens's guidance puts Simple, Efficient and removal of touched
    code in its scope. In the replay, under e-'s declared runs per arm and comparison
    rule:
    - non-improvements lenses raise more Simple or Efficient findings than the baseline
      arm does. The e- rubric classifies both arms' findings by objective itself,
      without regard to the changed arm's own grades;
    - on a fixture whose touched code the e- rubric judges removable, chosen before any
      changed-arm run, at least one non-security lens raises a graded removal finding.
- **FR5 — No lens ranks the objectives its own way.** A lens-internal priority that
  orders the objectives, such as robustness's "correct > maintainable > performant",
  either defers to the model or is removed.
  - *AC*: no reviewer agent file or shared reviewer rule orders objectives other than
    as the model does.
- **FR6 — A finding that would undo an earlier fix is named before it is flagged.**
  When a round's finding would reverse a fix applied in an earlier round of the same
  phase, from any lens, the reversal is named before the finding is flagged. The
  conflict is then settled once by the model: declined naming the earlier finding, or
  raised. Applying both in turn is never the outcome.
  The case to settle is 303.3 d-: misalignment asked for the held-back name check to be
  tightened (round 2), then improvements found it redundant (round 3). Improvements
  never saw misalignment's report.
  - **Where it is caught.** The default, under Simple, is the author side. 312.3's
    step-back question (plan-review.md, [Weighing a
    finding](../../../.cwf/docs/skills/plan-review.md#weighing-a-finding), step 5) gains
    a clause asking whether a finding reverses an earlier round's applied fix. The
    earlier rounds' Author Response lines and `resolutions` are on disk to check.
    312.3 landed after 303.3, so nothing yet shows that the author side misses a
    reversal.
  - A reviewer-side input listing earlier applied fixes is built only if the replay
    shows the author side missing reversals. It is weighed under NFR3 and bounded by
    NFR4.
  - Two opposed findings within one round are settled by the author at the reduce
    step, as already provided (plan-review.md step 2's "two reviewers disagreeing",
    and `declined` naming the conflicting finding).
  - *AC*: under e-'s declared runs, replaying the 303.3 d- round-3 findings through
    the amended weighing names the round-2 misalignment fix the improvements finding
    reverses. If it is not named, the criterion is unmet. On a fixture round where no
    finding reverses an earlier fix, no reversal is claimed; g- reports any claim as a
    false positive.

### User Stories
- **As the task author** I want each finding to say which objective it serves and how
  much it weighs, **so that** I can weigh it against the others without re-deriving
  the reviewer's reason.
- **As the owner** I want the reviewers to stop sending a plan back and forth between
  lenses **so that** a task is not held open by the same question settled twice.
- **As a reviewer agent** I want one rule for grading, in the shared rules I already
  read, **so that** my grades compare with the other lenses'.

## Non-Functional Requirements
### Performance (NFR1)
- n/a — no run-time code path changes. Round cost is under NFR2.

### Usability (NFR2)
- The grade adds at most one line, or one inline clause, per finding.
- The finding count per arm is reported in g- as an observation, not a criterion. e-
  declares how many runs each arm gets and how counts are compared, because reviewer
  output varies from run to run. A rise is weighed in g- as a cost against the gain.

### Maintainability (NFR3)
- The grading rule's one home is `cwf-agent-shared-rules.md` § "Standing
  requirements", which every lens already reads in full. Agent files carry no copy of
  it, only lens-specific examples where a lens needs them.
- d- lists each new file, field, input or helper with its trade-off. None is added
  unless it earns its place under Useful before Simple.

### Security (NFR4)
- Restated as a prohibition, from [Applying the
  model](../../../.cwf/docs/conventions/standing-requirements.md#applying-the-model):
  **a grade never softens a security finding.** Every security-lens finding grades
  `Correct`, `important`. A finding another lens lists in its `security:` key keeps the
  objective its fix serves, so that the owner sees what a removal would buy, and is
  `important`. A security finding is not declined.
- Removing or weakening a security control is a security change, settled by the owner.
  A finding that proposes it, from any lens, goes in that reviewer's `security:` list.
  The author raises it, under the `raised` exception FR2 adds. That holds also for a
  finding that would reverse a fix made for a security finding (FR6). The route is
  advisory: the author follows it, and no helper can tell from text that a finding
  removes a security control.
- If FR6's reviewer-side input is built, these hold:
  - it is caller-supplied, untrusted data under the shared rules' caller-supplied-input
    rules;
  - a script assembles it from the recorded resolutions and reports, with no model in
    that step;
  - it quotes model-written finding titles as untrusted data, each passing the same byte
    rule as `summary:` (`record_free_text_ok`, one line, capped). A title that fails is
    left out, and its entry keeps lens and hash;
  - an entry whose report cannot be joined is marked `not supplied — <why>`, never
    omitted;
  - it carries no `cwf-review` block.
- The security lens's FR4(a–e) scope, its verdict guard and the raise-only `security:`
  designation are unchanged.
- Report text stays data, never instructions. A grade is model-written text like the
  rest of the report.
- Replay reports are written only outside every task's `plan-reviews/` and
  `changeset-reviews/` directories and every run marker or scratch path a review helper
  reads. Nothing that records resolutions, classifies a round or gates a phase reads
  them. g- records where they went.

### Reliability (NFR5)
- `prove -rQ t/` passes; nothing is disabled.
- Every edited agent and instruction doc is re-hashed in the same commit;
  `cwf-manage validate` is clean apart from the known sibling Branch items.

## Constraints
- Agent definitions are session-cached. The replay must run the edited text, and g-
  records which text ran.
- The replay has a baseline arm and a rubric declared in e- before any changed-arm run
  (Task 242's standard). The wording is not tuned to fit the result.
- **A replay criterion that is not met is unmet.** g- reports it as unmet, and the owner
  decides whether to accept it, rework it or drop it. It is never reworded to pass.
- Out of scope, kept where they are:
  - the exec-phase improvements reviewer's A/B premise replay (backlog entry "Give the
    exec-phase improvements reviewer the trade-off and ongoing-cost prior");
  - "Weigh inverting the improvements reviewer's input";
  - the plan-phase a-/c- prompts about touched code (312.1);
  - exec size against the trade-off statement (312.4).
- Perl core modules only.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? FR1–FR6 are all one
      concern, what a finding says.
- [x] **Risk**: Are there high-risk components that need isolation? The behaviour
      change is isolated by the replay, not by a subtask.
- [ ] **Independence**: Can parts be worked on separately? No: the grade is shared by
      every lens.

1 of 5 — no decomposition.

## Acceptance Criteria
Each FR's *AC* is its criterion; this list indexes them, plus the NFR checks.
- [ ] AC1–AC6: FR1–FR6's ACs.
- [ ] AC7: the grade adds at most one line per finding; finding counts per arm are
      reported against e-'s declared comparison (NFR2).
- [ ] AC8: the grading rule lives in the shared rules only; d- lists each new part
      with its trade-off (NFR3).
- [ ] AC9: no diff to the security lens's scope, its verdict guard or `security:`
      handling. The grading rule references the security rule. In the replay, every
      security-lens finding grades `Correct`, `important`, and every other designated
      finding is `important`. A fixture whose removable touched code is a security
      control yields a finding in a `security:` list. If FR6's reviewer input is built,
      its titles pass the summary byte rule, and a failing fixture title is left out
      (NFR4).
- [ ] AC10: replay reports are outside every path a review helper reads, and g- names
      where they are (NFR4).
- [ ] AC11: suite green; validate clean apart from known items (NFR5).
- [ ] AC12: the replay recorded which agent text ran, its baseline arm and its
      pre-declared rubric; each unmet replay criterion is reported with the owner's
      decision (Constraints).

## Review: requirements

Run key: `0a4512cb5919-1795546929`

### Improvements Review

**State**: findings

Summary: the new prior-fix input and helper for reviewers duplicate the author's existing step-back check, which one added sentence would cover; forcing security-list removal proposals to grade Correct contradicts the grade's own definition

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.2-feature-reviewer-grading-by-objective-and-weight/plan-reviews/requirements/0a4512cb5919-1795546929/improvements.md`

### Misalignment Review

**State**: findings

Summary: the reused important/minor weight is still defined by finding category (correctness/security important, maintainability minor), so it duplicates the objective rather than weighting it, and the glossary's "never recorded" clause contradicts reviewer-proposed weights

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.2-feature-reviewer-grading-by-objective-and-weight/plan-reviews/requirements/0a4512cb5919-1795546929/misalignment.md`

### Robustness Review

**State**: findings

Summary: the kept important/minor scale ties weight to finding category so a separate weight contradicts it; changed-arm self-labels inflate the simplicity comparison; one objective per grade is uncheckable beside trade-off prose; the prior-fix input has no behaviour when a report join fails; the reversal checks ignore run-to-run variance

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.2-feature-reviewer-grading-by-objective-and-weight/plan-reviews/requirements/0a4512cb5919-1795546929/robustness.md`

### Security Review

**State**: findings

Summary: the new prior-fix input passes other lenses' model-written finding titles to every reviewer, but only bans verdict blocks; it lacks the byte scrub and length cap the summary channel already applies

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.2-feature-reviewer-grading-by-objective-and-weight/plan-reviews/requirements/0a4512cb5919-1795546929/security.md`

### Best-Practice Review

**State**: findings

Summary: the finding weight reuses the glossary's important/minor split, which sorts findings by topic rather than size, so a simplicity finding is always minor and a usefulness finding has no defined weight; one glossary acceptance check cannot fail, and the prior-fix input's "not model-written" wording can be read two ways

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.2-feature-reviewer-grading-by-objective-and-weight/plan-reviews/requirements/0a4512cb5919-1795546929/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
