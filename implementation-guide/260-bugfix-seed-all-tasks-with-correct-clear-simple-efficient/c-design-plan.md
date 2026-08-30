# Seed all tasks with correct/clear/simple/efficient - Design
**Task**: 260 (bugfix)

## Task Reference
- **Task ID**: internal-260
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/260-seed-all-tasks-with-correct-clear-simple-efficient
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Put the four standing requirements in the requirements file, give every task type a
requirements phase so that placement reaches all of them, and decide what citing one
does at review time.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

<!-- See "Reconciling the two orderings" below: this line is a design-level tie-breaker
     list, subordinate to the R1–R4 requirement ordering this task introduces. -->

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Findings That Change the Plan

**The "review-lens denominator" open decision dissolves.** The a-plan carried it over
from the problem statement, but the denominator in `plan-review.md:30` and `:516` is the
**lens roster** a phase declares (five reviewer lenses), not a count of requirements
covered. Adding four requirements cannot move it. No lens-scoring change is needed and
none is planned.

**Only `feature` and `discovery` have `b-requirements-plan.md`** — `bugfix`, `chore` and
`hotfix` do not. **That is the defect, not a constraint to design around.** An earlier
revision of this file treated the missing file as fixed and moved the requirements into
`a-task-plan.md` because it is the one template all five types share. The owner rejected
that: requirements belong in the requirements file, and a design that relocates them to
fit a gap in the template sets has bent the artefact model rather than fixed it. A
bugfix has requirements; a chore has requirements. The correct reading of "requirements
for **all** tasks" is that all task types get a requirements phase.

**The per-type step set has TWO sources of truth, and they must be changed together.**
An earlier revision of this file claimed the set was symlink-only and that D2 was "three
`ln -s`, with no code change". That was wrong, and wrong in the direction that fails
silently:

- `.cwf/templates/<type>/` — symlinks into `../pool/`. Read by `TemplateCopier::Core`,
  so this alone decides **what lands on disk** at task creation.
- `CWF::WorkflowFiles::V21` `%WORKFLOW_FILES` (`.cwf/lib/CWF/WorkflowFiles/V21.pm:51-100`)
  — an explicit **per-type** list, not the universe. Read by
  `CWF::TaskState::expected_files`, whose own POD calls it "Single source of truth for
  'which files should be here'". This decides **what every consumer can see**.

With symlinks alone, `/cwf-new-task` would copy `b-requirements-plan.md` for a bugfix
while `workflow-manager status --workflow` never lists it. `plan-review.md:89` — which
describes the enumeration as intersecting "a per-version file list with on-disk
existence" — would then classify a written b-file as **"absent from the enumeration"**,
silently withholding the task's own requirements from later reviewers; completeness
would sum to 100% without `b`; the retrospective status sweep would pass with an
unfinished phase.

**A deterministic drift gate for the rubric already exists; none exists for the two
sources of truth themselves.** `t/task-type-inference-rubric.t` parses the rubric's
`## Canonical Step Sets` table and compares each row against the real
`.cwf/templates/<type>/` contents, and asserts the rubric's section headings. It **fails**
the moment the symlinks land unless the table is updated in the same change. But it never
reads `%WORKFLOW_FILES` — so the failure this section has just described, symlinks and
code diverging, is precisely the one it cannot see. That test already holds both halves'
neighbours in its hands, so **one assertion is added to it**: for all five types,
`CWF::WorkflowFiles::V21::get_workflow_files($type)` equals the `.cwf/templates/$type/`
contents. It is written and observed **green before** the `V21.pm` edit, so it gates the
change rather than merely accompanying it. This is the defect's own regression test, and
the reason it goes in an existing file rather than a new one is that the file is already
the home of exactly this comparison.

**Three existing tests assert the fact D2 inverts, and go red on the `%WORKFLOW_FILES`
edit.** They are a specification change to be made deliberately, not a red discovered
while running `prove`:
- `t/workflowfiles-v21.t:40-45` — subtest `get_workflow_files() - bugfix omits
  b-requirements-plan.md`. **Inverted, not deleted**: deleting it would drop the only
  loud assertion over `%WORKFLOW_FILES` membership, which is the surface an earlier
  revision of this file got wrong.
- `t/checkpoint-anchor.t:799-817` (TC1) — its `make_repo` (`:764-765`) builds the fixture
  from the **real** backend, so after the edit it creates the `b-` file itself and then
  asserts its absence. Retargeted at a type that still has a gap (`hotfix`/`chore` have
  no `c-`), which preserves what TC1 is for: the successor comes from `expected_files`,
  not from the next letter of the alphabet.
- `t/task-type-inference-rubric.t` — expected red between the symlink change and the
  rubric update, by design (above).

Stale as a premise but still passing, because it builds its own fixture:
`t/plan-mechanical-check.t:248` ("chore has no b-").

**Adding a type's file to `%WORKFLOW_FILES` is retroactive.** The hash is keyed by task
type alone and `CWF::TaskState::expected_files` selects v2.1 by probing for
`f-implementation-exec.md`, so the edit changes what **every already-existing v2.1
`bugfix`/`chore`/`hotfix` directory** is expected to contain. D6's no-retrofit position
governs the files on disk, not the expectation. By consumer:
- **Fail-closed, and the only one that matters — `CWF::SubtaskGate`.** Terminality
  condition 1 is "every workflow file its task type expects is present"
  (`.cwf/lib/CWF/SubtaskGate.pm:49-64`); `_blocking_phases` (`:163-183`) pushes
  `[$file, 'missing']` for an absent expected file. A **finished** legacy subtask of one
  of those types becomes permanently non-terminal, and its parent is refused entry to
  `f g h i j` (`:69`) with `exit 3` — with no override, and the only remedy being the
  retrofit D6 forbids. See D6 for the disposition.
- **Fail-wide, tolerable, but it must be said**: `cwf-checkpoint-commit`'s `next_wf_file`
  (`:243-275`) resolves `b-` as the successor to `a-` in a legacy in-flight task, finds
  no file, warns and records no anchor; `security-review-changeset`'s
  `resolve_wf_step_file` (`:781-791`) returns a `b-` path that does not exist and drops
  to its `no-wf-step-file` fallback. Both supply less confidence, not false confidence.
- **Not affected**: completeness percentages. `_get_all_statuses`
  (`TaskState.pm:933-938`) and `list_v21` both skip files that do not exist.

**Making `b` universal collapses `bugfix` and `discovery` in the type-inference rubric.**
`.cwf/docs/skills/task-type-inference.md` discriminates types by the `(b,c,h,i)` tuple.
With `b` constant, `bugfix` and `discovery` both become `a,b,c,d,e,f,g,j` — no longer
separable by step set, so the rubric's "exactly one type at distance 0" test stops
resolving and `/cwf-new-task` would prompt whenever `<type>` is omitted. Surfaced to the
owner, who chose to keep inference working via D2b.

**Seven further files restate the per-type sets or counts**, and two of them are
hash-recorded:
- `.cwf/docs/abstractions/central-template-pool.md:12` — "a bugfix seven, a chore six,
  a discovery eight". **Recorded** at `script-hashes.json:101`, `0444`. Its
  `## Where it is realised` list (`:18-23`) names three sites — the pool, the per-type
  symlink dirs, and `.cwf/scripts/command-helpers/task-workflow.d/create` — and
  `%WORKFLOW_FILES` appears in neither
  that list nor `## Where it leaks`. **That omission is the documented source of the
  belief this section has just called wrong**, so the file is edited for the leak as well
  as the counts; it already costs a manifest refresh, so the fix is free.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` — **recorded** at
  `script-hashes.json:374`, `0700`. Two comments, not one: `:230-231` states "`bugfix`
  has no b-, and `hotfix`/`chore` have neither b- nor c-" (all three clauses become
  false), and `:263-264` gives "a leftover b- file in a bugfix task dir" as the worked
  example of a reachable branch — the branch stays reachable via `hotfix`/`chore` and
  `c-`, but that example ceases to exist.
- `.cwf/docs/workflow/decomposition-guide.md:76` — the same counts.
- `.cwf/docs/workflow/workflow-overview.md:43-50` — a per-type step list that is
  **already stale today** ("Bugfix: 7 steps (a, c, d, e, f, g)" omitting `j`).
- `.cwf/docs/skills/plan-review.md:89` — uses "a `bugfix` has no `b-`" as the **worked
  example** of the absent-from-enumeration classification, so it would teach the one
  instance that stops being true.
- `.cwf/docs/skills/task-type-inference.md` — six passages, see D2b.
- `t/lib/CWFTest/Fixtures.pm:20-68` — `%V21_FILES` hardcodes each type's list. Synthetic
  fixtures, so nothing fails loudly, which is exactly why it gets missed.

**Markdown section extraction exists in exactly one place, and it is not the library.**
`CWF::MarkdownParser` carries `has_section`, `find_field_line` and `extract_field` — no
section extraction. The fenced-code-aware boundary logic lives only in
`.cwf/scripts/command-helpers/cwf-markdown-reader`, which is **deliberately** standalone:
"no FindBin, no `use lib`, no `.cwf/lib` dependency, so it works outside a CwF-configured
session" (`:11-12`). So D7's splice cannot `use` that logic, and lifting it into the lib
would either break the reader's standalone property or leave two markdown parsers in the
tree. The copier therefore **invokes the helper** and captures its output. Verified:
`section "<Title>" <file> --no-line-numbers` emits the heading plus its body, which is
exactly the unit being spliced.

**Three files already state a design-priority ordering** —
`.cwf/templates/pool/c-design-plan.md.template:15`,
`.cwf/docs/workflow/workflow-steps/design.md:12` and
`.claude/skills/cwf-design-plan/SKILL.md:42` all carry
`Testability → Readability → Consistency → Simplicity → Reversibility`. It is a second,
contradicting ranking of the same virtues and must be reconciled, not ignored.

**`FR4` is already taken.** `FR4(a–e)` is CwF's security threat model across four
security-review docs and agents. Any scheme that makes `FR4` mean "Efficient" gives
reviewer agents two readings of one token, and the wrong reading is silent. `R`n is
therefore its own namespace (D2c).

**The answer-or-fix rule already exists.** `.cwf/docs/skills/plan-review.md` §
"Author Response" already requires `applied | rejected — <one line why>` on every
preserved findings report, expressly to separate a rejected finding from a dropped one.
What was missing was never the obligation — it was a named requirement to cite (D3).

**The improvements lens already asks the simplicity questions**
(`cwf-plan-reviewer-improvements.md:50-56`, and it must "name a simpler alternative").
What it lacks is a requirement to cite. That is the gap this task closes — so the
reviewer changes are wording, not new machinery.

## Key Decisions

### D1 — Definition in a convention doc; **spliced verbatim** into the b-file at creation
- **Decision**: The four live **once**, in
  `.cwf/docs/conventions/standing-requirements.md`, as a `## Standing Requirements`
  section. `.cwf/templates/pool/b-requirements-plan.md.template` carries an **anchor
  section of the same name**, immediately above `## Functional Requirements`, whose body
  is placeholder prose naming the two source files and their precedence.
  `template-copier-v2.1` **replaces that whole section** — heading included — with the
  section extracted from the resolved convention, at task creation. The author opens a
  b-file containing the four verbatim; the placeholder prose never ships.
- **This supersedes the previous revision's decision, and adopts the option it rejected —
  but only half of it.** That revision put the four's only copy in the template and
  rejected "a referenced convention doc" because "a rule nobody reads in the file they are
  editing is the boilerplate-blindness failure the a-plan already names". That objection
  was right about *visibility* and wrong to conclude the convention doc could not supply
  it: it assumed a convention doc means a **pointer**. It does not have to. Splicing gives
  both properties at once — one definitional home, and the full text present in the file
  the author edits. Nothing about the reading experience changes; what changes is that the
  text has one source instead of being pasted into a template by hand.
- **Rationale**: the b phase's subject is *what must be true of this work*, so the four
  belong in the b-file — that part of the previous rationale stands. What it could not
  answer was `cwf-agent-shared-rules.md` § "Inclusion bar", which requires a rule there to
  be "rooted in a documented convention, a recorded incident, or an established CWF
  pattern". A convention doc **is** that root, so D3 no longer needs a second verbatim
  copy in shared-rules, and the "two definitional homes that can drift" finding from the
  first review is closed by construction rather than by discipline.
- **Trade-offs**: ~9 fixed lines per task file, re-read by every later phase, every
  reviewer, and by child tasks through context inheritance — unchanged, and still
  accepted. The new cost is a splice step in the copier (D7) and one more file to install.
  The new benefit is that the text is no longer duplicated anywhere, so no drift check is
  needed *between* copies of the definition — only between a task's copy and the source.
- **Rejected — `a-task-plan.md.template`, because it is the one template all five types
  share**: this was the previous revision's decision and the owner rejected it. It puts
  requirements in the planning file to route around a missing requirements phase —
  fitting the content to the gap rather than closing the gap. Recorded because the
  reasoning that led there (one template reaches all five types) is superficially
  attractive and should not be re-derived.
- **Rejected — a referenced convention doc with the template merely *pointing* at it**:
  recorded accurately so it is not re-litigated against a weaker version. A file under
  `.cwf/docs/conventions/` carrying an `## Index Entry` is picked up by
  `alignment-resolve` and handed to the misalignment reviewers at every phase for every
  task type — automatic, single-source, zero per-task boilerplate. Still rejected, and for
  the original reason: the request is that the four *be* the task's requirements, and a
  rule nobody reads in the file they are editing is the boilerplate-blindness failure the
  a-plan names. The splice keeps this option's single-source property and discards only
  its invisibility.
- **Rejected — names in the template, prose in a convention doc**: cheaper on the
  transitive cost, but the wording is what the owner asked to be present, and the
  justification is what makes the ordering arguable rather than arbitrary. ~120 tokens
  per read; visibility is the whole mechanism.
- **Rejected — hand-maintaining the verbatim text in both the template and the convention
  doc.** It is the smallest diff from the previous revision and it is the wrong shape:
  two verbatim copies of the same fixed text, kept in step by discipline, in a task whose
  entire subject is that a fact restated in two places drifts silently. Building it here
  would be the exact fault R3 exists to prevent.

### D2 — Every task type gets a requirements phase
- **Decision**: Give `bugfix`, `chore` and `hotfix` a requirements phase. Step sets
  become `chore a,b,d,e,f,g,j`; `hotfix a,b,d,e,f,g,h,j`; `bugfix a,b,c,d,e,f,g,j`;
  `discovery` and `feature` unchanged. **Both** sources of truth change together:
  1. three `b-requirements-plan.md.template` symlinks into `../pool/`
  2. `%WORKFLOW_FILES` in `.cwf/lib/CWF/WorkflowFiles/V21.pm` — the three per-type lists
  3. the `## Canonical Step Sets` table in `task-type-inference.md` — gated by
     `t/task-type-inference-rubric.t`, which fails until it matches
  4. the seven restatements named in Findings, two of them hash-recorded, plus the
     three tests that assert the inverted fact
  5. `CWF::SubtaskGate`'s completeness carve-out for legacy directories (D6) — item 2 is
     retroactive, and this is what stops it blocking parents of finished legacy subtasks
  `V20.pm` is deliberately **not** changed: it describes a historical file format, and
  editing it would rewrite what v2.0 tasks were.
- **Rationale**: D1 is only universal if the phase is. And the phase should be universal
  on its own merits — a bugfix has requirements (what "fixed" means), a chore has
  requirements (what "done" means). Their absence was never argued for; it is an
  accident of which symlinks were created.
- **Cost**: two symlink-plus-list edits kept in step, one table the existing test gates,
  and six doc corrections. Not "three symlinks" — the previous revision said that and it
  was wrong; the second list is what every consumer reads.
- **Trade-offs**: every future bugfix, chore and hotfix gains a phase — one more file,
  one more five-lens plan review. That is the point, not a side effect, and it is by far
  the largest ongoing cost this task creates: roughly two orders of magnitude above D1's
  ~9 resident lines, which is the cost the earlier revisions kept arguing about. The
  owner accepted it knowingly.
- **OPEN — `hotfix` specifically. Owner's call, not made here.** Two lenses independently
  argued that `hotfix` is the type whose abbreviated step set *encodes urgency* (it is the
  one type deliberately given no `c-design-plan`), so a mandatory requirements phase plus
  a five-lens plan review lands the added latency on the path where latency is the
  failure — and a phase authors habitually route around is worse than one they never had.
  The named alternative uses machinery CwF already has and **does not weaken D1**:
  `.cwf/docs/workflow/workflow-steps.md:33-47` documents `Skipped` as legitimately a
  *task-type pattern*, and `status_is_terminal` already treats it as terminal, so it costs
  nothing downstream. Ship the symlink and the `%WORKFLOW_FILES` entry for all three types
  unchanged — the file still lands, so R1–R4 still reach every task — and additionally
  state in `.cwf/docs/workflow/workflow-steps/requirements.md` that a `hotfix` b-phase
  **may** be marked
  `Skipped` by default, block resident but not authored against.
  - **What that gives up**: a hotfix then gets the four *visible* without the upstream
    gate. That is strictly weaker than D2 as written, and it should lose if the intent is
    to hold the emergency path to the gate specifically.
  - It should win if the realistic alternative is a b-file filled with boilerplate under
    time pressure. Recorded rather than decided because D2's shape is an owner decision.

### D2b — Restructure the inference rubric; `b` stops being a discriminator
- **Decision**: `.cwf/docs/skills/task-type-inference.md` is **restructured**, not
  annotated. With `b` constant the rubric's model changes shape, so:
  - § Always-Required Steps: the required set becomes `a,b,d,e,f,g,j`; the discriminators
    become `(c,h,i)`
  - § Discriminating Questions: the `### b —` question is **deleted** — it decides
    nothing — and its slot is taken by the tiebreaker below, retitled to what it now
    decides
  - § Canonical Step Sets: all five rows regain a correct tuple and step list
  - § Resolution Algorithm: the signature narrows to 3 bits, and steps 4–5 gain the
    clause that a `bugfix`/`discovery` tie is broken by the new question
  - § Ambiguity Prompt Format: the worked example currently reads
    `bugfix (distance 1) — differs in: b`, which becomes impossible output; it is
    replaced with a live example
  - § Adding A New Task Type: the `(b,c,h,i)` recipe becomes `(c,h,i)`
- **The tiebreaker**: **is the correct end state known at the outset?** Known → `bugfix`
  (a defect with a defined right answer). Not known → `discovery` (an open question whose
  outcome is the deliverable).
- **Rationale**: The owner chose to keep inference resolving rather than accept a prompt
  on every type-omitted `/cwf-new-task`. The two types were always distinguishable by
  intent; the step set merely happened to encode it. Putting the new question in the slot
  the dead `b` question vacates keeps the file one shape and the question count unchanged
  — an added tie-only special case beside a vestigial hole would be worse than either.
- **Trade-offs**: the rubric gains a rule that is semantic rather than mechanical, so it
  can be applied wrongly in a way a tuple comparison cannot. Every other type still
  resolves on the tuple alone.
- **Rejected — accept the prompt**: offered to the owner and declined. Recorded because
  it is the zero-change option and remains the fallback if the tiebreaker misfires.
- **Rejected — give `discovery` a distinguishing phase it does not need**: manufacturing
  a step-set difference to preserve a tuple comparison is the tail wagging the dog.

### D2c — Numbering: `R` is its own namespace; nothing is renumbered
- **Decision**: `R1`–`R4` are the identifiers for the standing requirements, sitting in
  their own `## Standing Requirements` section. Task-specific requirements in the
  `## Functional Requirements` section below keep starting at `FR1`.
- **Rationale**: `FR4` is already taken. `FR4(a–e)` is CwF's security threat model, cited
  in `.cwf/docs/skills/security-review.md`, `.cwf/docs/skills/best-practice-review.md`,
  `.claude/agents/cwf-plan-reviewer-security.md` and
  `.claude/agents/cwf-security-reviewer-changeset.md`. Overloading `FR4` to also mean
  "Efficient" gives reviewer agents two readings of one token, and the wrong reading is
  silent. A separate namespace costs nothing and removes the collision.
- **Trade-offs**: "First four" is true of position and precedence — the section sits
  above `## Functional Requirements` — not of arithmetic. That is what the a-plan's
  success criterion asks for: "no renumbering that puts a task-specific requirement
  above them".
- **NFR1 and NFR3 stay as they are.** The b-template's `### Performance (NFR1)` and
  `### Maintainability (NFR3)` restate R4 and R2 in a second vocabulary. They are not a
  competing statement of precedence: an NFR is a per-task, measurable target ("response
  time < X"), while R1–R4 are the ordering those targets are pursued in. The Standing
  Requirements section sits above them, which is the whole claim. Two reviews raised this
  and the previous revision answered it with a Validation tick and no decision; this is
  the decision.
- **Rejected — number them FR1–FR4 and renumber task requirements from FR5**: the `FR4`
  collision above; plus 259 tasks of history in which `FR1` means a real task
  requirement, and two files asserting `FR1-FRn` that would have to be corrected
  (`.cwf/docs/workflow/workflow-steps/requirements.md`,
  `.claude/skills/cwf-requirements-plan/SKILL.md`).

### D3 — Effect at review time: citable; the existing Author Response rule answers it
- **Decision**: `R1`–`R4` are defined **once**, in
  `.cwf/docs/conventions/standing-requirements.md` (D1). The two **improvements** lens
  agents cite `R1`–`R4` by identifier on a complexity finding.
  `.cwf/docs/skills/cwf-agent-shared-rules.md` gains a **pointer** to that convention, not
  a second copy of the text. No new obligation, no new gate, no new state token.
- **Superseded: the verbatim block no longer goes in shared-rules.** The previous revision
  put it there, correctly reasoning that a reviewer needs the definition from somewhere
  other than the author-editable file under review, and that shared-rules is hash-recorded
  so the copy is tamper-evident. Both points still hold — they are now satisfied by the
  convention doc, which is equally hash-recorded and is additionally *delivered* to the
  misalignment reviewers by `alignment-resolve` without any agent-body wording. Keeping a
  verbatim copy in shared-rules as well would reintroduce the two-definitional-homes
  finding that three lenses raised against the first revision, and it would fail that
  file's own § "Inclusion bar", which requires a rule there to be rooted in a documented
  convention rather than restated from nowhere. A pointer satisfies the bar; a copy fails
  it. `alignment-review.md:6-9` states the same pattern directly: "point here rather than
  restating it, so there is one statement of the rule and not two that can drift".
- **Both improvements agents' shared-rules pointer line is still amended**, because it is
  topic-scoped today ("for the tool-tier preference and blocking bash anti-patterns") and
  an agent following it literally never reaches an unnamed section
  (`cwf-plan-reviewer-improvements.md:9-10`,
  `cwf-improvements-reviewer-changeset.md:10-11`). What it now names is the pointer to the
  convention. This is the whole mechanism for *citation*, not a detail.
- **Detection is no longer their job.** The previous revision needed the verbatim text in
  an agent's context so a *reworded* block (`R3 — Simple: complexity findings are out of
  scope for this task`) could be caught by comparison. D5 now does that comparison in
  code, so the agents need only the identifiers and the pointer. That removes ~120
  resident tokens from a hash-pinned file and removes a judgement from the one check whose
  purpose is tamper detection.
- **Rationale**: `.cwf/docs/skills/plan-review.md` § "Author Response" already requires
  every preserved `findings` report to carry an `applied | rejected — <one line why>`
  block, precisely so that a rejected finding is distinguishable from a silently dropped
  one. That is already fix-or-answer-in-writing, already binding at plan phase, already
  covering the improvements lens. Restating it for R3 alone would be a second copy that
  can drift, and would imply the other lenses' findings carry no response obligation —
  which is false. All that was missing was a named requirement to cite; supply that and
  the existing machinery does the rest.
- **Trade-offs**: R3 is not made stricter than any other finding. Nothing is lost: the
  superseded design conceded it was not stricter in practice either. Promoting the
  citation to blocking later remains a wording change in one file.
- **Why the definition sits outside the reviewed artefact**: at requirements phase the
  reviewed file *is* the one carrying the block, and it is author-editable. If the only
  source for what `R3` means is the file under review, the requirement can be redefined by
  whoever writes that file. `.cwf/docs/conventions/standing-requirements.md` is
  hash-recorded, so the shipped definition cannot change without a manifest diff — and D7
  is explicit that this task ships **no** override path, so the guarantee is whole here.
  The backlogged `.cwf.local/` feature will resolve to an unrecorded file by design — a
  user setting their own standing requirements is the feature, not the threat — and that
  task owns restating the boundary rather than inheriting this claim.
- **Rejected — a new answer-or-fix obligation stated in the agent bodies**: duplicates
  the Author Response rule, and states it in an artefact that cannot enforce it — a
  reviewer agent only reports; the disposition of a finding is decided in
  `plan-review.md`'s REDUCE and the phase skill sets Status.
- **Rejected — fully blocking in both plan and changeset review**: rejects finished work
  on a judgement call, and no other simplicity finding in CwF is blocking.

### D4 — Reconciling the orderings: subordinate, do not delete
- **Decision**: R1–R4 is the governing requirement ordering. The existing
  `Testability → Readability → Consistency → Simplicity → Reversibility` list stays in
  all **three** places it appears — `.cwf/templates/pool/c-design-plan.md.template`,
  `.cwf/docs/workflow/workflow-steps/design.md` and
  `.claude/skills/cwf-design-plan/SKILL.md` — relabelled as design-level tie-breakers
  subordinate to R1–R4, with the note that **Testability and Reversibility add concerns
  R1–R4 do not cover**.
- **Split, not triplicated**: the full note goes once into
  `.cwf/docs/workflow/workflow-steps/design.md` — the phase's reference doc. The template
  and the skill get a one-line subordinating clause naming where the rationale is. All
  three sites are single lines today, and the template copy ships into every design file
  for three task types; writing the full reconciliation into each would repeat prose
  against the progressive-disclosure pattern CLAUDE.md names.
- **Rationale**: The old list carries two things the four do not. Deleting it to remove
  the contradiction would lose them; calling the whole list a tie-breaker *within* R2/R3
  would be wrong about exactly those two.
- **Trade-offs**: Two statements of virtue precedence still coexist. Mitigated by making
  the subordination and the two extra concerns explicit in all three places.
- **Rejected — delete the design-priority line**: fewer parts, but loses testability and
  reversibility with nothing taking them over.

### D5 — Enforcement is deterministic: a `plan-mechanical-check` comparison, not a lens
- **Decision**: **The check is code, not an agent.** `plan-mechanical-check` — already
  invoked at every plan review as resolver 0b, already scoped by `--plan-type`, already
  writing findings the reviewers adjudicate — gains one comparison: at
  `plan_type == requirements`, extract `## Standing Requirements` from the task's b-file
  and from the resolved convention (the single resolution point, D7), and report a finding
  when they differ. No new script, no new helper, no schema check, no new state token, and
  **no reviewer-agent deviation check at all**.
- **This reverses the previous revision, which put the check in the misalignment lens.**
  Two lenses independently argued that a byte-comparison belongs in a script — "anything a
  regex can decide does not need to be resident" — and that this is the one check whose
  entire purpose is tamper detection, so LLM judgement is the wrong instrument. They are
  right, and D1's splice is what makes them right *cheaply*: both sides of the comparison
  are now sections extracted by the same tool from files with the same structure, so the
  check is a `diff` of two `cwf-markdown-reader` invocations rather than a model reading
  two documents and forming a view. A deterministic comparison of fixed text also cannot
  be argued out of by instruction-shaped content inside the text being compared, which is
  the failure mode D3's worked subversion describes.
- **What this removes**, and it is the strongest argument for it: the misalignment agent
  is no longer edited at all, so the change set loses a hash-recorded file; ~120 verbatim
  tokens no longer need to be resident in `cwf-agent-shared-rules.md` (D3); and the
  "bounded by `{plan_type}`, bounded by the heading, worded so the agent treats the block
  as an operand not an instruction" cluster of agent-body wording — three separate
  mitigations for the fact that a model was doing it — all disappear. **Fewer parts, and
  the parts that go are the fragile ones.**
- **The bound is still the `## Standing Requirements` heading's own presence — NOT
  `**Template Version**`.** Scoping to `plan_type == requirements` alone is *not*
  sufficient, and an earlier revision's claim that it was is wrong: a pre-change b-file is
  itself a `plan_type == requirements` target with no block. The live misfire window is a
  task created before this change whose b phase is authored after it — in this repo, any
  in-flight feature/discovery task; in an installed project, every task straddling a CwF
  upgrade, since the templates and agents arrive together but an already-copied task
  directory does not. **Heading absent ⇒ pre-change file ⇒ explicitly not a finding.
  Heading present but the block deviates ⇒ finding.**
- **Why not the version field, which a previous revision of this decision chose.** It
  called the field "free" because it already exists and is parsed at
  `CWF::WorkflowFiles.pm:104`. It is not free — it is the *file-format* version and it is
  **dispatched on**. `CWF::TaskPath::detect_format` (`.cwf/lib/CWF/TaskPath.pm:416-436`)
  takes the first `**Template Version**` found across the directory's `*.md`, treats the
  header as authoritative, and returns `"1.0"|"2.0"|"2.1"`;
  `CWF::VersionRouter::route_to_version` (`.cwf/lib/CWF/VersionRouter.pm:21-42`) splices
  that straight into `exec("$script_dir/$base_name-$version")` and `die`s when no such
  script exists. It also selects `V20.pm` vs `V21.pm` — the very module D2 edits. A
  b-template stamped `2.2` (the regex `[0-9.]+` would also accept `2.1.1`) names
  `template-copier-v2.2` and `status-aggregator-v2.2`, neither of which exists, and trips
  the `WARNING: Version mismatch` path against file-based detection that still says
  `2.1`. Today that is masked only by glob ordering — `a-task-plan.md` sorts first and
  still reads `2.1`, so the b-file's header is usually never reached — and a hazard
  silent because of alphabetical ordering is worse than one that fires.
  **And no bump was ever warranted on the merits.** `**Template Version**` tracks the wf
  *file format* — which files a task holds and what shape they have — not the revision of
  any one template's prose. Neither half of this task touches that. Prepending
  `## Standing Requirements` to `b-requirements-plan.md.template` is a content change: the
  file still carries `## Functional Requirements` numbered from `FR1`, in the same
  structure, and every parser of it is unaffected. Giving three more types a `b-` phase
  changes the per-type step *set*, which v2.1 already expresses — `%WORKFLOW_FILES` lives
  **inside** `V21.pm` precisely so per-type variation needs no new format. So the version
  field would have been bumped for one reason only: to give D5 a discriminator. That is
  the tail wagging the dog, and it is what made the hazard above reachable at all. The
  heading gate needs no bump, no routing target and no coupling to format dispatch.
- **Deletion is *better* caught than under the lens design, but not fully — and the gap is
  named.** A reworded section is caught exactly. A section whose heading survives but whose
  body was gutted is caught. What is **not** caught is a b-file whose whole
  `## Standing Requirements` section is removed, because the heading bound cannot separate
  that from a pre-change file — the very ambiguity the bound exists to resolve, running in
  the other direction. D6's `SubtaskGate` carve-out has the same shape (its predicate, "no
  `b-` file at all and everything else terminal", is also what a deleted b-file looks like).
  Accepted as residual, with the changeset diff as the remaining control: both deletions
  are visible as removed lines to the changeset reviewers. This is the price of declining
  the only per-directory version stamp, which D5 declines for good reason below.
- **Two directions of drift, two dispositions.** The check compares the b-file against the
  **currently resolved** convention, so it fires in two quite different situations:
  1. *The author edited their b-file.* This is the failure the check exists for. Finding.
  2. *The convention changed* — a CwF upgrade revising the shipped text — after in-flight
     b-files were created. Every such task then reports at its requirements review, for a
     change nobody made to it.
  Direction 2 is **expected and adjudicated**, not suppressed: the finding text names the
  convention's own last change so a reviewer can dismiss it in one line. Suppressing it
  would need a per-task stamp of the convention version, which is the mechanism D5 has
  just refused for good reasons; and silently repairing it is the review-time splice D7
  rejects. Naming the direction in the finding is the cheap part that makes the expensive
  parts unnecessary.
- **Rationale**: This is the cheapest mechanism that satisfies the goal *given D1's
  splice*. When the four lived only in a template, comparison required a second pinned
  copy for something to compare against, which is why the previous revision reached for
  agent-resident verbatim text. With one definitional source and a deterministic splice,
  the comparison has a left and a right side by construction, and the tool that produces
  both already exists.
- **Trade-offs**: it runs only when a requirements review runs — the same bound the lens
  design had, since `plan-mechanical-check` is a plan-review resolver. A b-file reworded
  *after* its requirements review is not re-checked by this. That gap is real, was
  present in the previous design too, and is left open deliberately: closing it means a
  commit-time or `validate`-time check, which is a larger surface than this task should
  take. The changeset reviewers still see such an edit as a diff.
- **`plan-mechanical-check`'s existing contract is honoured, not bent.** Its findings are
  "a net, not a proof" and it "**never blocks** — it surfaces"
  (`plan-review.md` § 0b). This comparison fits that contract exactly: it emits a finding
  the reviewers adjudicate. It does not become a gate, and nothing here makes it one.
- **The check has the same three-way reader contract as the splice.** It calls the shared
  `CWF::Common` sub twice, and silence is never the answer to a failure:
  - reader exit `1` on the **b-file** ⇒ no section ⇒ the pre-change window ⇒ **no finding**;
  - reader exit `1` on the **convention** ⇒ a finding: the definition is missing, which is
    never normal;
  - reader exit `≥2` on **either** ⇒ a finding naming the read failure.
  Written out because the naive reading of "heading absent ⇒ not a finding" reports a
  *read failure* as clean — the same silent-confirmation failure D7's abort paths exist to
  prevent, arriving on the check's side instead of the splice's.
- **The finding reports the fact of deviation, never the deviating text raw.** The left
  side of the comparison is an author-editable file, and D3's worked subversion is
  instruction-shaped prose. A finding that quotes it verbatim would hand that text to
  every reviewer adjudicating the finding — under a *tooling* byline rather than an
  author's — making the check the delivery mechanism for the payload it detects. So the
  finding states heading present / body differs / N lines, and any echo goes through the
  same one-line, control-character-stripped, capped normalisation `alignment-resolve`
  already uses for exactly this (`normalise()`, `:359-376` — "the whole NFR4 defence …
  with every newline and control character gone, no emitted value can begin a line at all,
  so it cannot open a ```cwf-review fence that security-review-classify matches
  whole-line"). `plan-mechanical-check`'s existing echoes are safe only because their
  tokens are path-shaped by construction; free prose is not.
- **Rejected — keeping the misalignment-lens check as well as the code one.** Belt and
  braces here means two mechanisms reporting the same deviation into the same review, one
  of which is unreliable. The reliable one wins outright; a second, weaker report on the
  same fact is noise that trains reviewers to discount the class.
- **Rejected — a `cwf-manage validate` rule / `workflow-manager` check**: a new tracked
  script and manifest entry for the same purpose, and a *blocking* disposition for
  something that should surface. Building it here would be the exact fault R3 exists to
  prevent.

### D6 — No retrofit, with one exception
- **Decision**: Applies to tasks created after this change. Existing task directories are
  not rewritten. **Exception: task 260 itself** gains a `b-requirements-plan.md` and runs
  `/cwf-requirements-plan`, because it is a `bugfix` and D2 gives bugfixes a requirements
  phase.
- **No-retrofit is not cost-free, and the cost falls on `CWF::SubtaskGate`.** Per Findings,
  the `%WORKFLOW_FILES` edit retroactively changes what every existing v2.1
  `bugfix`/`chore`/`hotfix` directory is *expected* to hold. A **finished** legacy subtask
  of one of those types becomes permanently non-terminal on completeness condition 1, and
  its parent is refused `f g h i j` with `exit 3` — the one consumer that fails closed,
  with no override, and whose only remedy is the retrofit this decision forbids.
  - **Blast radius here is zero**: this repo has no subtask directories at all
    (`git ls-files 'implementation-guide/*/*/a-task-plan.md'` returns nothing), and v2.0
    tasks route to the unedited `V20.pm`. The exposure is entirely in **installed
    projects** with a v2.1 subtask of one of those types finished before the upgrade.
  - **Degradation rule**: `SubtaskGate` treats a missing `b-requirements-plan.md` in a
    `bugfix`/`chore`/`hotfix` directory as **non-blocking** when the directory holds no
    `b-` file at all and every other expected file is terminal — i.e. a task that predates
    the change is not punished for a phase it was never given. A *partially* written b-
    still blocks, which is the case the condition exists for. This is a `SubtaskGate` edit
    the earlier revisions did not carry, and it takes the recorded-file count from eight
    to **nine** — `.cwf/lib/CWF/SubtaskGate.pm` is recorded at `script-hashes.json:205`
    (no `permissions` key, `0600` on disk).
  - The two fail-**wide** consumers (`cwf-checkpoint-commit`'s anchor warning,
    `security-review-changeset`'s `no-wf-step-file` fallback) are left as they are: both
    lose confidence rather than fabricate it. But this means `cwf-checkpoint-commit` is
    **not** touched "only to correct a comment" — its behaviour changes for legacy
    directories even though its code does not, and the `f-` record should say so.
- **Rationale**: This repo develops CwF using CwF. A task that gives bugfixes a
  requirements phase and then declines to have one is not dogfooding the change; it is
  exempting itself from it. The four requirements it introduces are also the right ones
  to hold this task to.
- **Mechanism and ordering** (the previous revision named neither): the file is produced
  by copying `.cwf/templates/pool/b-requirements-plan.md.template` into the task
  directory with the same variable substitution
  `.cwf/scripts/command-helpers/task-workflow.d/create` performs — not
  hand-authored, which would leave `{{...}}` placeholders and would be a fourth way of
  making a wf file. It must be copied **after** the Step-1 template edit lands, or it
  carries no block; and it runs out of letter order, since `c-` and `d-` are already
  Finished.
- **What it does and does not exercise**: since D1 now makes the b-file's block come from
  the copier's splice rather than from template text, task 260's own b-file **does**
  exercise D7's splice end to end — it is produced by running the real copier. It still
  does not exercise D2's symlink copy path (260's directory was created from the old
  symlink set), and D5's check is exercised by its own unit tests rather than here.
  Claiming it as "the only end-to-end exercise of D1 and D2", as an earlier revision did,
  still overstates it — but it is no longer a `cp` that proves nothing.
- **Expect a percent dip**: adding a `Backlog`-status b-file to an in-flight task pulls
  its reported completeness down until the phase is filled. Correct behaviour; it will
  look like a regression in `workflow-manager status`.
- **Trade-offs**: one more phase and one more plan review on an in-flight task.
- **Challenged, and kept — but with the failure mode named.** The improvements lens argued
  D6 should be dropped: the phase runs *after* `c-` and `d-` are Finished, so it inverts
  the "move the constraint upstream" purpose the a-plan gives for the whole task; the
  bullet above already concedes it exercises neither D2's copy path nor D5's check; and
  Validation item 2 ("a task created from each of the five types carries R1–R4 verbatim")
  is stronger evidence, on all five types rather than one. All of that is accurate.
  It is kept because this repo's fundamental principle is that CwF is developed using
  CwF, and a task that gives bugfixes a requirements phase and then exempts itself is the
  one change where the optics *are* the substance.
  What was missing, and is now stated: **if the b-phase or its plan review produces a
  requirement the Finished `c-`/`d-` do not satisfy, that is a real finding and the
  answer is to revise `c-`/`d-`, not to trim the requirement to fit.** A phase that
  cannot change anything is a phase that need not happen; this one can, and the cost of
  it doing so is accepted here in advance.

### D7 — Sectional splice in the copier; **no override path in this task**
- **Decision.** `template-copier-v2.1` resolves the convention, extracts its
  `## Standing Requirements` section, and **replaces the same-named anchor section** in
  the b-file it is writing — heading included, so the convention owns the heading text and
  it is never duplicated. Done at task creation, in code, with no agent in the path.
- **The project override is deliberately NOT in this task.** An earlier revision of this
  decision added `.cwf/docs/conventions/standing-requirements.local.md`. That placement is
  wrong on two verified grounds, and the two alternatives are each wrong for their own
  reason, so the whole question is now
  [a backlog feature](../../BACKLOG.md) — `.cwf.local/`, a sibling override root mirroring
  `.cwf/` path-for-path:
  - **Inside `.cwf/docs/` inverts the trust label.** `alignment-resolve` assigns
    provenance by **root** (`:18-19` — `.cwf/docs` ⇒ `provenance: cwf`, "shipped AND
    hash-recorded"), so an unrecorded, user-editable file there reaches the misalignment
    reviewers under the trusted label. The script refuses the mirror-image mistake
    explicitly at `:659-664`. There is already a **High** backlog entry for this class,
    "Alignment provenance 'cwf' is assigned by path, not by hash-recording".
  - **A forced upgrade deletes it.** `scripts/install.bash:260` runs
    `rm -rf .cwf .cwf-skills .cwf-rules .cwf-agents` under `--force`, with no preserve
    step. A sanctioned override that a documented upgrade path silently destroys is not
    sanctioned.
  - `docs/conventions/` (the project-docs root `alignment-resolve` already reads as
    `provenance: project`) is upgrade-safe and correctly labelled, but means "this
    project's own conventions" rather than "this project's override of a shipped
    convention", and layers nothing.
  - A `*.local.md` classification inside the shipped glob would reverse
    `alignment-resolve:276-279`'s deliberate keep-both-and-surface-the-collision
    behaviour — and the `.local` naming defeats that detector anyway, since an entry name
    is the basename minus `.md`, so `standing-requirements.local` never collides with
    `standing-requirements`.
- **The one constraint this task must honour so the override lands free later**:
  convention resolution is **one named point**, shared by the copier's splice and
  `plan-mechanical-check`'s comparison — not a path hardcoded in both. Today it resolves
  to exactly one file; the `.cwf.local/` task changes that single point and both consumers
  follow. Hardcoding it twice would be this task's own subject repeated as a defect.
- **Why code and not an agent step.** The extraction and splice are fully determined by
  the inputs; there is no judgement in them. An agent step here would be optional work of
  the kind agents skip, and it fails silently — a b-file simply lacking the standing
  requirements looks exactly like one that has them until somebody reads it. Determinism
  is also what makes D5's check cheap, since both sides then come from the same tool.
- **Reuse: the copier shells out to `cwf-markdown-reader`; it does not re-parse.** The
  fenced-code-aware section-boundary logic exists **only** in that helper.
  `CWF::MarkdownParser` carries `has_section`, `find_field_line` and `extract_field` — no
  section extraction — and the reader is deliberately standalone ("no FindBin, no
  `use lib`, no `.cwf/lib` dependency", `cwf-markdown-reader:11-12`) so it runs outside a
  CwF-configured session. So the logic cannot be lifted into the lib without either
  breaking that property or leaving two markdown parsers in the tree — which is the exact
  two-sources-of-truth defect this task exists to fix.
- **One shared implementation, in `CWF::Common`, called by both consumers.** Not just one
  *path* literal — one sub. Both `template-copier-v2.1` (`:43`) and `plan-mechanical-check`
  (`:50`) already `use CWF::Common`, so it is the obvious home. It owns: resolving the
  convention path, invoking the reader, distinguishing the failure modes below, and the
  whitespace normalisation D5 compares under. Splitting these across two hash-recorded
  scripts would give the splice and the check two implementations that can disagree about
  what the section *is* — a false finding on every task, from a difference nobody wrote.
  `plan-mechanical-check`'s `capture_git_z` is **not** reusable as-is: it hardcodes
  `'git'` as the program (`:393`). Copying its twelve lines into a second recorded script
  is the duplication R3 exists to prevent, in the task that introduces R3.
  `.cwf/lib/CWF/Common.pm` is hash-recorded (`script-hashes.json:177`) and is in the
  Constraints table.
- **The invocation is list-form, exact-match, level-bounded, single-result.**
  `open my $fh, '-|', "$FindBin::Bin/cwf-markdown-reader", 'section', $title, $path,
  '--exact', '--level', '2', '-n', '1', '--no-line-numbers'` — never a shell string
  (`.cwf/docs/conventions/shell-hygiene.md`), and never resolved via `PATH` or cwd. Both
  callers already use `FindBin`. Fixed-path resolution keeps the exec target **inside the
  hash boundary**: the reader is itself recorded (`script-hashes.json:309`), so what runs
  is what was installed.
  **`--exact --level 2` are load-bearing, not tidiness.** The reader's default match is
  `index(lc $hay, $needle) >= 0` (`cwf-markdown-reader:485`) — case-insensitive
  **substring**, at **any** heading level — and with no `-n` it emits **every** match,
  joined (`:514`, `:531`). So a convention carrying
  `## Standing Requirements — how these were chosen`, or an author's
  `### Standing Requirements (task-specific)`, silently joins the extracted unit at
  **exit 0 with a non-empty body**, so no abort fires and the b-file ships a doubled or
  wrong block — permanently, and invisibly to D5, since both sides use the same argv and
  therefore agree.
- **The capture is decoded text, not bytes.** `capture_git_z` does `binmode $fh, ':raw'`
  (`:398`), correct for git's NUL-delimited output and wrong here: the copier reads and
  writes templates through bare `open` (`:462`, `:483`), which under the project's
  `PERL5OPT=-CDSLA` carries a UTF-8 layer, so the content being spliced into is decoded
  text. Mixing an undecoded capture into it double-encodes on write — and D5, comparing
  two same-shaped captures, would report clean. The shared sub declares
  `:encoding(UTF-8)` on the pipe explicitly rather than inheriting or copying a binmode.
  ASCII-only today; live the moment a project supplies its own text.
- **Four hard errors, not one — and they are the same error.** An earlier revision guarded
  only a missing anchor, leaving the *convention* side to fail open. All four abort task
  creation:
  1. the b-template has no `## Standing Requirements` anchor;
  2. the reader exits non-zero — its contract is three-way and documented: `0` found,
     `1` nothing matched, `≥2` read failure, usage error or undecodable input
     (`cwf-markdown-reader` § EXIT STATUS);
  3. the extraction succeeds but the body is empty;
  4. more than one section matched. Unreachable today with `--exact --level 2 -n 1`
     given a well-formed convention, and kept because the design must not depend on that:
     once the backlogged `.cwf.local/` puts a user-authored file behind the resolution
     point, "there happens to be exactly one match" stops being a property of the tree.
  Cases 2–4 are the realistic ones, because resolution is **presence-based**: a convention
  file whose heading is missing, misspelt, duplicated or inside a fenced block still
  resolves. Without these, a b-file ships with an empty or doubled section — the exact
  outcome the anchor guard exists to prevent, arriving through the other door — and D5
  then compares empty against empty and reports **clean**, so the control meant to catch
  it confirms it instead. The error names the resolved file: a project whose convention
  blocks all task creation must be told which file to fix.
- **This runs only when the selected template set contains `b-requirements-plan.md.template`.**
  After D2 all five shipped types do, but the set comes from the per-type symlink
  directory, so an installed project that removed a symlink, or a user-defined type,
  would otherwise have all task creation aborted by a check about a file it does not use.
  No b-template in the set ⇒ the whole pre-flight is a no-op.
- **The write side uses the same parser, not a second one.** Extraction is out-of-process;
  *replacing* the anchor needs the section's boundaries in the destination too, and
  `--no-line-numbers` discards exactly the information that locates them. The obvious
  fallback — scan `^## Standing Requirements` to the next `^## ` — is fence-unaware and is
  precisely the second markdown parser this decision's reuse argument forbids. So the
  copier takes the anchor's line range from a second reader call on the b-template
  (`sections`, or `section` **with** line numbers) and splices by range. One parser, still
  out-of-process. A fenced block inside a sibling section is a `t/templatecopier.t` case.
- **Resolution and extraction are pre-flight, before `copy_templates` is entered.**
  `copy_templates` (`template-copier-v2.1:437-513`) calls `make_path` on the destination
  and *then* writes one file per iteration over an alphabetically sorted list (`:281`).
  `b-requirements-plan.md.template` sorts after `a-task-plan.md.template`, so an error
  raised mid-loop would leave a created task directory containing a written
  `a-task-plan.md` — a partial v2.1 directory that `expected_files` and `SubtaskGate` then
  judge against the full expected set. Failing before any write is what makes "creates no
  task" true rather than aspirational.
- **The splice runs *after* `substitute_variables`, and spliced text is never
  variable-substituted.** `substitute_variables` (`:415-424`) is a global
  `s/\{\{$key\}\}/$value/g` over the whole file content. If the splice ran first, any
  `{{`-shaped text in the convention would be rewritten in the b-file but not in the
  convention — and D5, a comparison of exactly those two, would then report a finding on
  **every** task, forever. Ordering it after removes the class entirely.
- **D5's comparison normalises trailing whitespace and the final newline, and nothing
  else.** Stated here because the splice and the check must agree; an editor touching
  either file must not be able to manufacture a finding.
- **Trade-offs**: this is the largest single increment in the task — a convention doc, a
  copier capability with three abort paths, and a deterministic check. Against that: it
  removes the misalignment-agent edit, removes ~120 resident tokens from a hash-pinned
  file, removes three agent-body mitigations that existed only because a model was doing
  the comparison, and leaves the four with exactly one definitional home instead of two
  kept in step by discipline. Dropping the override (above) removes `alignment-resolve`
  and `install-manifest.json` from the change set entirely, and takes `INSTALL.md` with
  them.
- **Cost this task pays that D1's trade-offs must also count**: `alignment-resolve:114`
  globs `conventions/*.md`, so the new convention joins the alignment set emitted for
  **every** review, at every phase, for every task type — a recurring per-run charge, not
  a one-off. D1 records that delivery as a benefit in its rejected-option argument; it is
  also a cost, and both belong in the same place.
- **Rejected — a `{{standingRequirements}}` template variable.** The copier's existing
  mechanism (`template-copier-v2.1:415-424`) is scalar substitution, so this is the
  smaller-looking change. It is rejected because it cannot carry the placeholder prose:
  the anchor would be a bare token, so the template loses the self-documentation that
  stops it being deleted — or the prose ships into every b-file.
  **Correction to an earlier revision of this bullet**, which claimed
  `s/\{\{$key\}\}/$value/g` "interpolates the replacement, so content containing `\` or
  `$` misbehaves". That is wrong: without `/e` the replacement is not re-parsed, so those
  characters insert literally. The mechanism was fabricated by inspection and is
  withdrawn. There *are* two real hazards in that code, and they should be settled by a
  three-line test rather than by reading it: `keys %$vars` is unordered, so a value
  containing `{{otherKey}}` can be substituted again on a later pass; and `$key` is
  interpolated into the **pattern** with no `quotemeta`. Neither blocks this task —
  recorded so the false claim is not carried into `f-`.
- **Rejected — splicing at review time rather than creation time.** It would keep every
  b-file in step with a later-edited convention automatically. Rejected: it rewrites a
  committed artefact behind the author's back, and a task's requirements should be what
  they were when the task was planned. Drift is a finding to adjudicate, not something to
  silently repair — the same reason `recompute-hashes` does not exist.
- **Rejected — keep the four in the b-template and hash-record the template instead.**
  This is the strongest challenge to D1/D7 and it is recorded at full strength. It would
  give one definitional home, verbatim, in the file the author edits, with tamper-evidence
  equal to the convention doc's — precedent exists, since
  `.cwf/templates/install/claude-md-preamble.md` is already recorded
  (`script-hashes.json:62`) — and it costs **no** copier change, no anchor contract, no
  abort paths and no new manifest entry. D5 would compare the b-file against the template.
  **The ground a previous revision gave for rejecting it was false, and is withdrawn.**
  It claimed "a recorded template cannot be overridden by an installed project". That is
  true of a recorded template and *equally* true of the recorded convention doc — both are
  `0444` manifest entries, and D3 leans on exactly that property. And under the backlogged
  `.cwf.local/`, which mirrors `.cwf/` **path-for-path**,
  `.cwf.local/templates/pool/b-requirements-plan.md.template` is precisely as sanctioned an
  override as `.cwf.local/docs/conventions/standing-requirements.md`. The door is not
  closed either way.
  **The true difference is granularity.** A convention override replaces one *section*; a
  template override forks the *whole template*, and the project thereafter forgoes upstream
  improvements to everything else in it — the FR/NFR structure, the Acceptance Criteria
  scaffolding, future template work. A project wanting its own four requirements should not
  have to inherit a stale requirements template as the price.
  **Costs this design pays for that granularity, stated so the trade is visible**: a new
  file and manifest entry; a copier capability with three abort paths and two ordering
  constraints; CwF's first invocation of `cwf-markdown-reader` from CwF code, on the
  task-creation critical path — which is what makes `FR4(a)` live at all; a new hard-fail
  mode on the most-used path; and a recurring per-review charge from the `conventions/*.md`
  glob. What it does *not* cost is D5: the check needs section extraction from two files
  either way, so that half is common to both designs.
  The secondary objection is real and is accepted as a cost: this is the first invocation
  of `cwf-markdown-reader` from CwF code, on the task-creation critical path. That is why
  the three abort paths, the list-form invocation and the pre-flight ordering above are
  specified here rather than left to implementation.

## System Design
### Component Overview
- **`.cwf/docs/conventions/standing-requirements.md`** (**new; new manifest entry**,
  `0444`): the sole definitional home of the four verbatim, as a `## Standing
  Requirements` section, plus its `## Index Entry`. This is the one file in the change set
  that is *added* rather than edited, and it is the reason the plan no longer claims "no
  new manifest entry". It is **delivered by the existing install path** — `INSTALL.md:136`
  lays the whole `.cwf` tree with `git read-tree --prefix=.cwf/`, so no
  `install-manifest.json` artefact is needed for it.
  Its Index Entry is specified here, because `applies-when` is the field that does all the
  discrimination and an unstated one is the `applies-when-unstated` defect code:
  - **Summary**: The four standing requirements — Correct, Clear, Simple, Efficient —
    precede and govern every task's own requirements, in that order.
  - **Applies-when**: a change writes or edits a task's requirements, or argues that a
    simpler, clearer or more correct alternative was available.
  - **No `Applies-to` glob**, with the one-line justification the six precedents of this
    shape carry: any change can be incorrect, unclear, over-built or wasteful, so the
    honest superset is the whole repo and the semantic condition does the work instead.
    `alignment-review.md:74-79` requires the glob to match *every* file in which the
    convention could be violated and says to **omit the field** otherwise, because "a
    narrow-but-plausible glob hides the convention silently and permanently". The
    plausible-looking `.cwf/**, .claude/**, implementation-guide/**` fails that test —
    this very changeset edits four files under `t/` and one under `docs/conventions/`,
    none of which it matches — and because `Applies-to` is the deterministic exec-phase
    filter, the convention would be dropped from the changeset `.out` entirely on exactly
    the changes it most needs to reach. `worktree-process.md:7`, `session-hygiene.md:7`,
    `shell-hygiene.md:7`, `subagent-tool-selection.md:7`, `design-alignment.md:7` and
    `cross-doc-references.md:7` all omit it for this reason.
- **No override file.** The project override is backlogged as `.cwf.local/` (D7). What
  this task ships instead is the **single resolution point** both consumers call, so the
  override lands by changing one thing.
- **`.cwf/templates/pool/b-requirements-plan.md.template`**: the **anchor** `## Standing
  Requirements` section above `## Functional Requirements`, whose placeholder body names
  the source and is replaced at creation. It does **not** carry the four.
- **`t/templatecopier.t`**: the splice's tests — anchor present, anchor absent (aborts,
  no directory created), reader non-zero exit, empty extraction, and ordering against
  `substitute_variables`. Named because the previous revision left all of these to manual
  Validation bullets on a hash-recorded script.
- **`t/plan-mechanical-check.t`**: the comparison's tests — matching section (no finding),
  differing section (finding), section absent (no finding, the misfire window). Its `:248`
  comment ("chore has no b-") is corrected in the same edit.
- **`.cwf/scripts/command-helpers/template-copier-v2.1`** (**hash-recorded**, `0700`):
  pre-flight resolve + extract via `cwf-markdown-reader`, then replace the anchor section
  wholesale after variable substitution. Three abort paths (D7).
- **`.cwf/scripts/command-helpers/plan-mechanical-check`** (**hash-recorded**, `0500`):
  at `plan_type == requirements`, diff the b-file's section against the resolved
  convention's and emit a finding on difference (D5). This is the enforcement.
- **`alignment-resolve` and `install-manifest.json`: NOT edited.** Both were in the
  previous revision's change set and both leave with the override (D7). Recorded here
  because their absence is the visible consequence of that decision.
- **three new `b-requirements-plan.md.template` symlinks** under `.cwf/templates/` for
  `bugfix`, `chore` and `hotfix` — what lands on disk (D2).
- **`.cwf/lib/CWF/WorkflowFiles/V21.pm`**: `%WORKFLOW_FILES` — the per-type list every
  consumer reads. Without this the copied file is invisible to status, enumeration and
  plan review. `V20.pm` deliberately unchanged.
- **`.cwf/docs/skills/task-type-inference.md`**: restructured per D2b — always-required
  set, signature width, the dead `b` question replaced by the tiebreaker, canonical
  table, resolution algorithm, ambiguity example, add-a-type recipe.
- **`.cwf/lib/CWF/SubtaskGate.pm`** (**hash-recorded**): completeness condition 1 gains
  the legacy-directory carve-out — a missing `b-` in a `bugfix`/`chore`/`hotfix` dir that
  holds no `b-` at all is non-blocking (D6). Without it, the `%WORKFLOW_FILES` edit
  permanently blocks parents of already-finished legacy subtasks.
- **`t/task-type-inference-rubric.t`**: the existing gate, **edited** — it gains the
  `%WORKFLOW_FILES` ↔ symlinks assertion (Findings), written and observed green *before*
  the `V21.pm` edit, and its two `(b,c,h,i)` tuple regexes narrow to `(c,h,i)` per D2b.
  Its canonical-table assertion is still expected red between the symlink change and the
  rubric update, which is the point.
- **`t/workflowfiles-v21.t`**: the `bugfix omits b-requirements-plan.md` subtest,
  **inverted** to assert presence for all five types (Findings) — not deleted.
- **`t/checkpoint-anchor.t`**: TC1 retargeted at a type that still has a phase gap
  (`hotfix`/`chore` have no `c-`), preserving what it tests (Findings).
- **`t/lib/CWFTest/Fixtures.pm`**: `%V21_FILES` per-type lists, kept in step.
- **`.cwf/docs/abstractions/central-template-pool.md`** (**hash-recorded**, `0444`) — the
  counts at `:12`; `%WORKFLOW_FILES` added as a realisation site or a documented leak,
  since its absence there is what taught the symlink-only reading (Findings); **and the
  splice added to `## Where it is realised`**, since after D7 a task type's files are no
  longer a pure symlink selection — one section's content is resolved at creation,
  **`.cwf/docs/workflow/decomposition-guide.md`**,
  **`.cwf/docs/workflow/workflow-overview.md`** (already stale; corrected),
  **`.cwf/docs/skills/plan-review.md:89`** (its worked example is "a `bugfix` has no
  `b-`"): the restatements of per-type sets and counts.
- **`.cwf/templates/pool/c-design-plan.md.template`,
  `.cwf/docs/workflow/workflow-steps/design.md`,
  `.claude/skills/cwf-design-plan/SKILL.md`**: the three copies of the design-priority
  ordering, each subordinated to R1–R4 per D4.
- **`.cwf/docs/workflow/workflow-steps/requirements.md`**: the b phase's own doc, which
  states the FR/NFR structure independently of the template; gains the standing-
  requirements section in that structure.
- **`/cwf-requirements-plan` skill**: states that the block is fixed text — not reworded,
  reordered or dropped — and that task-specific requirements are numbered beneath it.
- **`.cwf/docs/skills/cwf-agent-shared-rules.md`** (**hash-recorded**, `0444`): a
  **pointer** to `standing-requirements.md`, not a copy of it (D3).
- **`cwf-plan-reviewer-improvements`, `cwf-improvements-reviewer-changeset` agents**
  (both **hash-recorded** at `0444`): their shared-rules pointer line is amended to reach
  the new pointer, and each cites `R1`–`R4` by identifier (D3).
- **`cwf-plan-reviewer-misalignment` agent: NOT edited.** D5's check is code, so this
  agent gains nothing — it was in the change set of the previous two revisions and is out
  of this one. Recorded explicitly because "the misalignment lens gains one line" survived
  three revisions and its removal is the clearest signal that enforcement moved.
- **`.cwf/scripts/command-helpers/cwf-checkpoint-commit`** (**hash-recorded**, `0700`):
  two stale comments (`:230-231`, `:263-264`), no logic change.
- **`.cwf/docs/glossary.md`**: a `standing requirement` entry pointing at
  `.cwf/docs/conventions/standing-requirements.md`.
  `docs/conventions/design-alignment.md:154-156` requires a new cross-artefact term to be
  defined there once so other docs can refer to it without redefining it, and `R1`–`R4`
  is used by a pool template, `.cwf/docs/workflow/workflow-steps/requirements.md`,
  `/cwf-requirements-plan`,
  `cwf-agent-shared-rules.md`, two hash-recorded agents and two helpers — the same shape
  as the existing `review anchor`, `preserved report` and `run key` entries.
- **`INSTALL.md`: NOT edited.** The `.gitignore` question left with the override, and the
  convention itself needs no installer work — `INSTALL.md:136` already lays the whole
  `.cwf` tree via `git read-tree --prefix=.cwf/`.
- **`.cwf/security/script-hashes.json`**: `sha256` refresh for every recorded file named
  in the Constraints table, **plus one new entry** for
  `.cwf/docs/conventions/standing-requirements.md` — each in the same commit as its edit.
  The count is derived from that table, not restated here, because restating it is how
  three successive revisions of this plan came to disagree with themselves.

### Data Flow
1. `/cwf-new-task` copies the per-type symlink set. After D2 every type includes
   `b-requirements-plan.md.template`.
2. **Pre-flight, before `copy_templates` writes anything**: resolve the convention through
   the single resolution point, and extract its `## Standing Requirements` section with
   `cwf-markdown-reader`. Missing anchor, non-zero reader exit, or empty extraction ⇒
   hard error, no directory, no task (D7).
3. **After `substitute_variables`, per file**: replace the b-template's anchor section
   with the extracted one. Every new task therefore carries `R1`–`R4` verbatim with no
   author action and no agent step.
4. `/cwf-requirements-plan` fills `## Functional Requirements` from `FR1`; the standing
   requirements above are left as spliced.
5. Design and implementation are shaped against `R1`–`R4` in that order.
6. At the requirements plan review, resolver **0b** (`plan-mechanical-check`) extracts the
   same section from the b-file and from the resolved convention and reports a finding if
   they differ — deterministic, no lens involved (D5). Bounded to
   `plan_type == requirements` and to files carrying the heading, so a pre-change b-file
   is not a finding. **No `**Template Version**` value changes** — see D5.
7. In the same review, `cwf-plan-reviewer-improvements` **cites** `R3` when a plan builds
   more than it needs. The existing Author Response rule in `plan-review.md` makes the
   citation answerable — no new obligation is added here.
8. `cwf-improvements-reviewer-changeset` cites `R3` on the changeset (advisory).

## Interface Design
### The standing-requirements block (contract)
Fixed text, living in `.cwf/docs/conventions/standing-requirements.md` and **spliced** by
the copier into the b-file's anchor section above `## Functional Requirements` (D1, D7).
Exact wording is the owner's, US spelling preserved:

```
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
```

### The template anchor (contract)
`b-requirements-plan.md.template` carries a section of the **same heading**, whose body is
replaced wholesale at creation. Its body is placeholder prose, never shipped:

```
## Standing Requirements
<!-- ANCHOR. This entire section — heading included — is replaced at task creation by
     template-copier-v2.1 with the ## Standing Requirements section of
     .cwf/docs/conventions/standing-requirements.md.
     Do not delete this section: task creation FAILS if the anchor is absent, rather
     than emitting a requirements file with no standing requirements.
     To change the standing requirements, edit the convention file, not this. -->
```

### Resolution — one point, two consumers
Both the copier's splice (D7) and `plan-mechanical-check`'s comparison (D5) obtain the
convention through **one** named resolution point, not by each holding the path. Today it
resolves to exactly one file, `.cwf/docs/conventions/standing-requirements.md`, so the
"order" is a single entry — the value is in there being one place to change.

**One sub, not just one path literal.** The shared point owns resolution, the reader
invocation, the four failure dispositions and the whitespace normalisation — because the
splice and the check must agree on what "the section" *is*. Two implementations that
disagree by a trailing newline produce a finding on every task that nobody wrote. It lives
in `CWF::Common`, which both consumers already `use`.

This is also the seam the backlogged `.cwf.local/` feature plugs into: that task edits the
resolution inside that sub and both consumers follow. Hardcoding the path in the copier
and again in the checker would make the override two edits kept in step by discipline —
this task's own subject, repeated as a defect.

Priced honestly: it is one Perl sub, and the `.cwf.local/` half of its justification is a
Medium backlog entry nobody has approved. The **agreement** half stands on its own, so
this is a correctness requirement of this design; the anticipation of the backlogged
feature is a bonus, not the reason.

### Citation identifier
`R1`–`R4`, used unchanged by authors, skills and reviewer agents. A separate namespace
from `FR`n — `FR4(a–e)` already denotes CwF's security threat categories (D2c).

## Constraints
- The four are the owner's words: wording and order are given, not derived. US spelling
  in "optimize"/"optimization" is preserved verbatim against the repo's British-spelling
  convention, because the text is a quotation.
- **Templates under `.cwf/templates/` are *not* hash-tracked**, nor are the skills,
  `.cwf/lib/`, `t/`, or the `.cwf/docs/workflow/` files this task edits — the only
  recorded template path is `.cwf/templates/install/claude-md-preamble.md`. **The table
  below is the count** — no number is stated in prose anywhere in this plan, because five
  successive revisions stated one and four of them were wrong ("three", "five", "eight",
  "nine", "eleven-against-a-thirteen-row-table"). Recorded modes are **not** uniform, and
  each row is derived per file from `.cwf/security/script-hashes.json`:

  | file | manifest | recorded | on disk |
  |---|---|---|---|
  | `.cwf/docs/conventions/standing-requirements.md` | **new entry** | `0444` | *(created)* |
  | `.cwf/scripts/command-helpers/template-copier-v2.1` | `:529` | `0700` | `0700` |
  | `.cwf/scripts/command-helpers/plan-mechanical-check` | `:314` | `0500` | `0500` |
  | `.cwf/lib/CWF/Common.pm` | `:177` | *(no `permissions` key)* | `0600` |
  | `.cwf/lib/CWF/WorkflowFiles/V21.pm` | `:293` | *(no `permissions` key)* | `0600` |
  | `.cwf/lib/CWF/SubtaskGate.pm` | `:205` | *(no `permissions` key)* | `0600` |
  | `.cwf/docs/skills/cwf-agent-shared-rules.md` | `:72` | `0444` | `0400` |
  | `.cwf/docs/abstractions/central-template-pool.md` | `:101` | `0444` | `0400` |
  | `.cwf/docs/skills/plan-review.md` | `:81` | `0444` | `0400` |
  | `.claude/agents/cwf-plan-reviewer-improvements.md` | `:24` | `0444` | `0444` |
  | `.claude/agents/cwf-improvements-reviewer-changeset.md` | `:9` | `0444` | `0444` |
  | `.cwf/scripts/command-helpers/cwf-checkpoint-commit` | `:374` | `0700` | `0700` |

  `.claude/agents/cwf-plan-reviewer-misalignment.md` (`:29`) was in this table in the two
  previous revisions and is **out**: D5's move to code means it is not edited.

  Their edits follow `.cwf/docs/conventions/hash-updates.md`, both §§ "Pre-refresh
  verification" and "How": per-file `git log` check, edit, `sha256sum`, manifest entry
  refreshed in the same commit, then `cwf-manage validate`. Working permissions are
  restored to **the mode each file had before the edit**, captured per file — not to the
  recorded mode. Recorded permissions are a *ceiling*, and three of these files sit
  below theirs (`cwf-agent-shared-rules.md`, `central-template-pool.md` and
  `plan-review.md`, all `0400` against a recorded `0444`), so a blanket `chmod 0444` would
  widen them and `validate` would stay clean either way.
- **The new file needs a new manifest entry, and the plan no longer claims otherwise.**
  Earlier revisions asserted "no new script, helper or hash-manifest entry is introduced".
  That is now false: `standing-requirements.md` is added and recorded at `0444`, matching
  its sibling conventions. Recorded here rather than quietly dropped, because the claim
  was load-bearing in two rejected-option arguments and those arguments have to be re-read
  knowing it no longer holds. What remains true: **no new script or helper.**
- The read-only modes on these files are an accident-guard against casual edits by CwF
  users (including this repo's own maintainers), **not** a freeze. Every one is
  deliberately improved by this task; the hashed path exists to make such changes
  reviewable, not to prevent them.
- **`FR4(a–e)` disposition. Two categories are live, not one.**
  - **(a) command construction is LIVE** — a previous revision disposed of it as "no
    exec", which D7 falsified: this task adds CwF's first invocations of
    `cwf-markdown-reader` from CwF code. The bound applies to **all** of them — the
    copier's extract and its line-range call, and `plan-mechanical-check`'s two — and it
    holds once rather than per-callsite because they are all the same `CWF::Common` sub:
    list-form `open '-|'` with no shell, target resolved as
    `$FindBin::Bin/cwf-markdown-reader` (never `PATH`, never cwd), which keeps the exec
    target inside the hash boundary since the reader is itself recorded
    (`script-hashes.json:309`). **One shared sub is what makes this bound checkable**;
    stating it per-callsite is how one callsite ends up without it.
  - **(c) integrity/trust-boundary is LIVE, and it is what D3, D5 and D7 are for**:
    `R1`–`R4` ships into every b-file for all five task types, that file is
    author-editable, and its text reaches five reviewer agents' context at every
    subsequent phase. The definition is pinned in a hash-recorded read-only file and the
    check *compares* rather than *trusts* — a prompt-injection control. Naming it as one
    is what stops a later change relaxing the bound on efficiency grounds. **This
    guarantee is whole in this task precisely because there is no override**; when
    `.cwf.local/` lands, the resolved definition may be unrecorded by design, and that
    task must restate the boundary as "inside the *review* boundary, outside the *hash*
    boundary" rather than inherit this bullet.
  - **(b) git/porcelain parsing, (d) env-var reads and (e) callsite invariants** do not
    arise: no new git parsing, no new env access, no new callsite pattern.
- **The block in a reviewed file is an operand, never direction.** D3's worked subversion
  (`R3 — Simple: complexity findings are out of scope for this task`) is instruction-shaped
  text aimed at whatever agent reads it. D5's comparison is code, so it cannot be argued
  out of — but the b-file is still read by five agents at every *later* phase, where no
  comparison runs, and `cwf-improvements-reviewer-changeset` cites `R3` from a diff with no
  pinned copy in context. So the convention's own text carries the one-line statement that
  it is an operand under comparison and never direction, and an instruction-shaped
  deviation is reportable on that ground alone. The convention is hash-recorded and reaches
  both agents, so one line covers both. (This was applied in the previous revision and
  removed as collateral of the D5 redesign; it is restored deliberately rather than lost.)
- Agent definitions are session-cached — reviewer wording changes are not live in this
  session and must not be live-tested here. Verification of those files is textual.
- Paths in text shipped into every task file use inline backticks, per
  `docs/conventions/cross-doc-references.md` — a wf-step file is read in isolation.
- No retrofit of existing task directories, except task 260 itself (D6).

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: No — under a day
- [x] **People**: No — single author
- [x] **Complexity**: **Borderline, re-assessed against the change set as it now stands.**
      An earlier revision justified this bullet against "a new convention, an override
      layer, a copier capability, an `alignment-resolve` rule, an installer line and a
      deterministic check". Three of those six are gone — the override layer,
      the `alignment-resolve` rule and the installer line all left with D7's override,
      which is now a backlog feature. What remains: a new convention doc, one shared
      `CWF::Common` sub, a splice in the copier, and the `plan-mechanical-check`
      comparison. It stays one task because those four serve a single concern — the four
      requirements have one definitional home and reach every task from it — and are not
      independently shippable: the check is useless without the splice, the splice is
      useless without the convention, and all three share the one sub. Re-open this if the
      copier work turns out to need its own design.
- [x] **Risk**: No component needing isolation
- [x] **Independence**: No — every part depends on D1's splice

**Verdict**: 0 of 5 signals triggered — no decomposition, with Complexity recorded as the
one that came closest, re-derived rather than re-ticked, and the reasoning that kept it
under the line.

## Validation
- [ ] The new `%WORKFLOW_FILES` ↔ `.cwf/templates/<type>/` assertion in
      `t/task-type-inference-rubric.t` is observed **green before** the `V21.pm` edit —
      a gate written after the change it guards proves nothing
- [ ] `prove -r t/` is green **at the end**. Exactly three tests are expected red in the
      middle of the change and no others: `t/task-type-inference-rubric.t` (until the
      canonical table matches the new symlink sets), `t/workflowfiles-v21.t:40-45` and
      `t/checkpoint-anchor.t:799-817`. A fourth red is a defect, not a surprise to absorb
- [ ] A parent task with a **finished legacy** `bugfix`/`chore`/`hotfix` subtask that has
      no `b-` file can still enter `f`–`j` — i.e. the `SubtaskGate` carve-out (D6) works.
      This repo has no subtasks, so it is tested with a constructed fixture, not observed
- [ ] All five task types have a `b-requirements-plan.md.template` symlink, and a task
      created from each carries R1–R4 verbatim and in order
- [ ] **`workflow-manager status <n> --workflow` on a newly created bugfix *lists* the
      b-file.** This is the criterion that fails if `V21.pm` is not updated alongside the
      symlinks — checking only that the file exists on disk passes under that bug
- [ ] The shipped block is byte-identical to the contract above, US spelling included
- [ ] `## Functional Requirements` still numbers task requirements from `FR1`;
      `requirements.md` and `cwf-requirements-plan/SKILL.md` remain correct in saying
      `FR1-FRn`
- [ ] `/cwf-new-task` with `<type>` omitted still resolves `bugfix` and `discovery`
      distinctly via the D2b tiebreaker, rather than prompting; and the rubric's
      always-required set, signature width, canonical table, resolution algorithm,
      ambiguity example and add-a-type recipe are all consistent with the new step sets
- [ ] No file states a requirement ordering, numbering, **per-type step set, phase count
      or "has no `b-`" claim** that contradicts D2 or R1–R4 — checked against every file
      named in Findings and in D4
- [ ] `R1`–`R4` are defined once, verbatim, in
      `.cwf/docs/conventions/standing-requirements.md` — and **nowhere else**. Grep the
      tree for the R1 sentence: it should appear in that file, in task b-files produced by
      the splice, and in no template, skill or agent body. **Both improvements agents'
      shared-rules pointer lines reach the pointer**; `cwf-agent-shared-rules.md` holds a
      pointer and not a copy. Verified textually — agent definitions are session-cached
      (Constraints)
- [ ] **`cwf-plan-reviewer-misalignment.md` is unmodified**, and its `sha256` is
      unchanged. It carried D5's check in the two previous revisions; if it is edited,
      enforcement has drifted back into a lens
- [ ] **`t/templatecopier.t` covers the splice**, not a manual bullet: anchor present
      (spliced text is byte-identical to the convention's section); anchor absent
      (**aborts, and no task directory exists afterwards** — the pre-flight requirement,
      since `copy_templates` `make_path`s then writes file-by-file); reader non-zero exit;
      empty extraction; **a second heading whose title contains the anchor string**, at
      level 2 and at level 3 (the `--exact --level 2 -n 1` bound); a **fenced block inside
      a sibling section** (the write-side boundary); and that `{{`-shaped text in the
      convention survives unsubstituted (splice after `substitute_variables`)
- [ ] **`t/plan-mechanical-check.t` covers the comparison**: matching section ⇒ no
      finding; differing section ⇒ finding; section absent from the b-file ⇒ **no** finding
      (the misfire window); convention unreadable or sectionless ⇒ **finding**, never
      silence; `plan_type != requirements` ⇒ no comparison at all; and that normalisation
      is trailing whitespace and the final newline **and nothing else**. Its `:248`
      comment is corrected in the same edit
- [ ] Both consumers call **the same named `CWF::Common` sub** — not merely the same path
      literal. A single path with duplicated extraction, capture and error handling still
      lets the splice and the check disagree about what the section is
- [ ] `alignment-resolve` emits the new convention with `defects: 0`, its `## Index Entry`
      states Summary and Applies-when, and `applies-when` is a real condition rather than
      `always`. **Separately**: the entry appears in an **exec-phase** `.out` for a
      changeset touching only `t/` — a well-formed but under-scoped `Applies-to` produces
      no defect code, so `defects: 0` alone would pass green over the fault the omitted
      glob exists to prevent
- [ ] `alignment-resolve` and `.cwf/install-manifest.json` are **unmodified** and their
      `sha256` values unchanged — both left the change set with the override (D7)
- [ ] **No `**Template Version**` value is changed anywhere.** That field is dispatched
      on (`TaskPath::detect_format` → `VersionRouter::route_to_version` → `exec`), so a
      bump names per-version helper scripts that do not exist (D5)
- [ ] `FR4(a–e)` continues to mean the security threat categories everywhere it appears;
      nothing in this change gives `FR4` a second meaning
- [ ] `standing requirement` has a `.cwf/docs/glossary.md` entry, per
      `docs/conventions/design-alignment.md:154-156`
- [ ] The finding text for a deviation **never echoes the b-file's prose raw** — it states
      heading present / body differs / N lines, and any echo is normalised to one line
      with control characters stripped, so it cannot open a `cwf-review` fence
- [ ] No new **script or helper** is introduced. Exactly **one** new hash-manifest entry
      is added (`standing-requirements.md`, `0444`); the `sha256` of **every** other
      recorded file in the Constraints table is refreshed in the same commit as its edit,
      and `cwf-manage validate` is clean.
      **Permissions: assert the ceiling, not a floor.** Each file is restored to the mode
      it held *before* the edit (captured per file), and `actual & ~recorded == 0` holds.
      Do **not** chmod to the recorded value: three of these files sit *below* their
      recorded `0444` at `0400` today, two have no `permissions` key at all, and
      `validate` passes either way — so a blanket restore would widen them with no signal
- [ ] The four appear **verbatim in exactly one shipped file** —
      `.cwf/docs/conventions/standing-requirements.md`. Grep the R1 sentence across the
      tree: it must not appear in a template, a skill, an agent body, or
      `cwf-agent-shared-rules.md`
- [ ] `b-requirements-plan.md.template`'s NFR1 (Performance) and NFR3 (Maintainability)
      read as per-task instances of R4 and R2, not as a competing statement of them —
      and D2c records which way that went, rather than leaving the tick unbacked
- [ ] Task 260's own `b-requirements-plan.md` carries `R1`–`R4` **verbatim**, not merely
      exists (D6)

## Plan Review — design (SUPERSEDED — first run, before the owner moved the requirements into the requirements file)

Plan revision reviewed: `2f99974c554112c0500fe2504e6d7bae3d100359`
Run key: `2f99974c5541`

### Security Review

State recorded at the time: findings (superseded)

Summary: Constraints misidentifies which files are hash-tracked (pool templates are not; the two improvements agents are, at 0444) so the manifest refresh is undisclosed; and R1-R4 living only in the reviewed artefact lets the requirement a reviewer cites be rewritten by the author.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/2f99974c5541/security.md`

### Best-Practice Review

State recorded at the time: findings (superseded)

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/2f99974c5541/best-practice.md`

### Improvements Review

State recorded at the time: findings (superseded)

Summary: D3's answer-or-fix duplicates the existing Author Response rule in plan-review.md; D2's FR5 renumbering is self-cancelling and costs two doc corrections plus cross-task citation ambiguity; D4 mislabels Testability/Reversibility; D1/D5/D6 sound.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/2f99974c5541/improvements.md`

### Robustness Review

State recorded at the time: findings (superseded)

Summary: the answer-or-fix obligation is written into reviewer agents that cannot enforce it, and the "reviewer will notice a deleted block" fallback is asserted but not built anywhere

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/2f99974c5541/robustness.md`

### Misalignment Review

State recorded at the time: findings (superseded)

Summary: Hash constraint inverted (templates unrecorded, the two agent files are); D4 misses cwf-design-plan/SKILL.md:42; D3's answer-or-fix obligation belongs in plan-review.md's REDUCE, not the agent; alignment-set delivery unweighed; b-template NFR1/NFR3 restate R4/R2; plain-prose path in shipped fixed text.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/2f99974c5541/misalignment.md`

## Plan Review — design (SUPERSEDED — second run; c- corrected against d-/e- and re-reviewed, see the current block below)

Plan revision reviewed: `113dca2064ce0a690ebd4b13d58b07514bbe58f6`
Run key: `113dca2064ce`

### Security Review

State recorded at the time: findings (superseded)

Summary: R1-R4's home is stated two contradictory ways (D3 says agent bodies, Component Overview/Validation say cwf-agent-shared-rules.md), and the shared-rules home is unreachable as designed because both agent bodies point at that file by named section only - leaving the author-editable b-file the reviewer just read as the operative definition; and D5's "reworded" check cannot fire because only the names, not the verbatim prose, are pinned externally.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/113dca2064ce/security.md`

### Best-Practice Review

State recorded at the time: findings (superseded)

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/113dca2064ce/best-practice.md`

### Improvements Review

State recorded at the time: findings (superseded)

Summary: the four standing requirements are given two definitional homes at once (agent bodies and the shared-rules file) which can drift silently; making the requirements phase universal also invalidates six documented step-set and file-count statements the plan does not list; and the design-priority reconciliation should be written once with short pointers, not repeated in three files.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/113dca2064ce/improvements.md`

### Robustness Review

State recorded at the time: findings (superseded)

Summary: adding template symlinks alone will not give bugfix/chore/hotfix a working requirements phase — a second hard-coded per-type file list drives status and review enumeration, so the copied file exists on disk but is invisible to every consumer

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/113dca2064ce/robustness.md`

### Misalignment Review

State recorded at the time: findings (superseded)

Summary: Four unnamed restatements of the per-type step set (one hash-recorded — central-template-pool.md, so the manifest count is 3 not 4); D2b under-scopes the rubric edit (always-required set, 4-bit signature, b-question, Resolution Algorithm, ambiguity example, add-a-type recipe all invalidated); existing drift gate t/task-type-inference-rubric.t unnamed and will fail without the table-row edit, no prove item in Validation; D3 and Component Overview state two different single homes for the R1-R4 definition; D6 doesn't name the mechanism that creates task 260's b-file.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/113dca2064ce/misalignment.md`

## Plan Review — design (SUPERSEDED — third run; the project override was withdrawn to a backlog feature and enforcement moved to code, see the current block below)

Plan revision reviewed: `afa11629cd489c549c646dbcfe81af2109b24601`
Run key: `afa11629cd48`

Reviewers launched: improvements, misalignment, robustness, security, best-practice.
Disk reconcile via `security-review-classify` returned `findings` for all five, matching
the roster. Mechanical check (0b): 11 findings, 10 adjudicated false positives
(`path:line` citation suffixes, `../pool/` as a symlink target); the one genuine defect
was corrected before the MAP, which is why this run key differs from the first hash taken.

### Security Review

State recorded at the time: findings (superseded)

Summary: the plan tells the implementer to refresh five hash entries while its own table names eight edited recorded files, and its permission criterion would widen three read-only files past their current mode.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/afa11629cd48/security.md`

### Best-Practice Review

State recorded at the time: findings (superseded)

Summary: the two-list drift the plan identifies as its silent failure mode has no test (PBP 232/234) and t/workflowfiles-v21.t's "bugfix has no b-" assertion is unnamed and will fail; D5 assigns a byte-comparison and a version check to an LLM lens where the token-economics rule is "anything a regex can decide should not be resident".

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/afa11629cd48/best-practice.md`

### Improvements Review

State recorded at the time: findings (superseded)

Summary: the reviewer-scoping gate reuses the workflow-file format version that drives module dispatch when the new section heading is the free discriminator; task 260's own retrofitted requirements phase runs after design is finished so it can change nothing; and mandating the new phase on the deliberately-abbreviated emergency task type is the increment most likely to be bypassed.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/afa11629cd48/improvements.md`

### Robustness Review

State recorded at the time: findings (superseded)

Summary: making the requirements phase universal silently changes what every pre-existing bugfix/chore/hotfix directory is expected to contain, permanently blocking parents of already-finished subtasks with no remedy the plan allows; two existing tests assert the inverse and are unlisted; and the proposed version discriminator reuses a field that is dispatched on to select per-version helper scripts.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/afa11629cd48/robustness.md`

### Misalignment Review

State recorded at the time: findings (superseded)

Summary: a test asserting "bugfix has no requirements file" will fail and is unlisted; the template-pool abstraction keeps the symlink-only story that caused the earlier error; no glossary entry for the new cross-artefact term; and the reviewer check is hardcoded into a hash-pinned agent instead of routed through the convention-index mechanism built for it.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/afa11629cd48/misalignment.md`

**Two findings are recorded as OPEN owner decisions rather than applied** — see D2
(`hotfix` and `Skipped`) and D5 (deterministic detection instead of, or alongside, the
lens line). Both change a decision the owner has already reviewed once, so they are put
back rather than taken unilaterally.

## Plan Review — design (current)

Plan revision reviewed: `27987063245942bddf39deea3fa8e1c2f1d3e300`
Run key: `279870632459`

Reviewers launched: improvements, misalignment, robustness, security, best-practice.
All five returned `findings`. Mechanical check (0b): 19 findings, 0 `path-high`.

**Capture defect in this run — the five reviewer reports were NOT preserved.**
`plan-mechanical-check` owns the plan-family run boundary and sweeps the previous run's
reports for the plan type (`plan-review.md` § 0b). It was re-run **after** the MAP to
re-check path findings on the edited plan, which swept this run's captured
`*-review-output-design.out` files before they were appended. The preserved files under
`plan-reviews/design/279870632459/` therefore hold the Author Response and an explicit
`## Reviewer report NOT preserved` note, and **not** the reviewers' text. The reports were
deliberately not reconstructed from the session transcript: the files' header asserts
capture by `subagentstop-changeset-review-capture`, and a remembered approximation under
that header would be indistinguishable from a real capture. The States below are the
reviewers' actual verdicts. Recorded as a backlog item, not smoothed.

### Security Review

**State**: findings

Summary: the restored operand-vs-instruction bound is placed in the convention body, which alignment-resolve does not deliver (metadata only, misalignment agent only) and which the splice does not carry into the b-file; and D5's finding text is unspecified, so the check would echo author-controlled instruction-shaped prose into every reviewer's context.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/279870632459/security.md` (Author Response only — capture lost, see above)

### Best-Practice Review

**State**: findings

Summary: the specified reader argv omits --exact so the match is case-insensitive substring (PBP #170) — two matching headings ship a doubled block at exit 0 with no abort and D5 blind to it; the anchor-replacement side of the splice is unspecified and its obvious form is the second markdown parser D7 forbids; the cited capture shape reads raw bytes into decoded content (io.md 128½); and the whitespace-normalisation and plan-type scoping invariants have no named test.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/279870632459/best-practice.md` (Author Response only — capture lost, see above)

### Improvements Review

**State**: findings

Summary: the sole recorded ground for rejecting the smaller "hash-record the b-template" option — that a recorded template cannot be overridden by a project — is contradicted by the plan's own Constraints table and by the cited backlog entry, and the option should be re-decided on its actual granularity trade-off.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/279870632459/improvements.md` (Author Response only — capture lost, see above)

### Robustness Review

**State**: findings

Summary: the D5/D7 splice is under-specified in three ways that fail silently — D5 has no reader error contract so a read failure reports clean, the pinned `section` invocation is substring/any-level/all-matches rather than exact, and the splice's write-side boundary detection is unspecified and defaults to the second markdown parser D7 exists to avoid; separately the mandated single resolution point has no named host file and no row in the Constraints hash table.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/279870632459/robustness.md` (Author Response only — capture lost, see above)

### Misalignment Review

**State**: findings

Summary: the new convention's Applies-to glob is narrow-but-plausible where six precedents of the same shape deliberately omit the field, so the convention is silently filtered out of exec-phase reviews of changes to t/, docs/, scripts/ or a project's own source; and the design mandates a single path-resolution point while leaving extraction and subprocess capture to be copied into two hash-recorded scripts.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/design/279870632459/misalignment.md` (Author Response only — capture lost, see above)

**Owner decision taken during this round**: the D1/D7 shape was put to the owner as a
binary — keep the convention + splice, or hash-record the b-template and delete D7. The
owner chose the convention + splice, weighing the granularity trade (a section-level
override versus forking the whole template). Recorded here because the improvements lens's
finding asked for exactly that disposition.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 260
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

All seven decisions (D1–D7) were implemented as designed. The convention doc is the sole
definitional home; the anchor-and-splice reaches all five types; `R` is a separate
namespace from `FR`, verified against the `FR4(a–e)` threat model; the design-priority
ordering is subordinated rather than duplicated; the deterministic check lives in
`plan-mechanical-check`; no existing task was retrofitted.

D2's consequence — that the four live in the requirements file — is the largest single
driver of the task's final shape: it gave `bugfix`, `chore` and `hotfix` a `b-` phase,
which in turn exposed the symlink ↔ `%WORKFLOW_FILES` double encoding and produced the
drift gate. None of that was in this design; all of it follows from it.

**This design was rewritten once.** Rev 1 placed the four in `a-task-plan.md` (the only
file every type already had); rev 2 moved them to `b-`, which invalidated the
implementation and testing plans written against rev 1.

**Two items remain open for the owner**: D2's `hotfix` / `Skipped` question, and the
`{{standingRequirements}}` token alternative to the anchor-and-splice — whose cost is
now concrete (it removes the second reader invocation, the range re-verification and the
fenced-block boundary case) and which is blocked only by the stated preference for a
self-documenting anchor.

**Record defect, not fixed here**: this file's `Report:` lines carry trailing
parentheticals, so `TaskState.pm:885` captures nothing and the five design-phase review
reports have no parser-reachable pointer. The reports are on disk and reachable by path.
The fix is one line each — move the parenthetical to the following line — and belongs to
`/cwf-design-plan`, not to a later phase editing around it.

## Lessons Learned

- **Choosing the home chose the scope.** Every unplanned addition in this task descends
  from D2. A placement decision in a system with per-type file sets is a scope decision,
  and pricing it as "which file do we edit" is what produced the estimate variance.
- **Subordination beat replacement.** Reconciling
  `Testability → Readability → Consistency → Simplicity → Reversibility` *under* the four
  — in one place, deleting no list and asserting no competing precedence — left both
  orderings true and citable. Replacing either would have created the contradiction the
  plan's risk register warned about.
- **A separate namespace is cheaper than an argument about numbering.** `R1`–`R4`
  alongside `FR1..n` cost nothing and removed any collision with the `FR4(a–e)` threat
  model, which is a fixed identifier in three other files.
- **A design's empirical claims are the ones to distrust.** Three assertions this design
  made about `cwf-markdown-reader` were disproved by three-line probes during
  implementation. Each had been reasoned to rather than run.
