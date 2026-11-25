# Reviewer grading by objective and weight - Design
**Task**: 312.2 (feature)

## Task Reference
- **Tracker ID**: internal-312.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.2-reviewer-grading-by-objective-and-weight
- **Template Version**: 2.2
- **Review Anchor**: 60493c498c05ad945b650ef59de045af830071b9
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
How each b- requirement is met by changing text only: the shared reviewer rules, the
glossary, the weighing section, the two robustness agents and five skill lines. A replay
measures the change. No helper, parser or new input is added (b- FR3, FR6, NFR3).

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### DD1 — The grade is one fixed line closing each finding (b- FR1, NFR2)
- **Decision**: each numbered finding ends with one line of its own:
  `Grade: <Objective>, <weight>`. `<Objective>` is one of `Useful`, `Correct`,
  `Simple`, `Efficient`; `<weight>` is `important` or `minor`. Nothing else goes on
  that line.
- **Rationale**: the fixed prefix tells the grade apart from objectives named in the
  prose (b- FR1's checkability), and a person or a grep can read it. It goes on its own
  line, not in the `<n>. **<title>**` line that the report contract numbers findings by,
  so title parsing and the finding labels are unchanged. Nothing parses it (b- FR3).
- **Trade-offs**: one line per finding (Efficient, cheap) buys a grade the author reads
  without interpretation (Useful). A trailing parenthetical on the title would save the
  line but would put grade text into the line the contract owns (Correct risk). That
  risk is small, but it outweighs one line.

### DD2 — One home: shared rules § "Standing requirements" (b- NFR3, FR4)
- **Decision**: the section that already tells every lens to cite an objective by name
  is extended into the grading rule. Its heading stays, so no link to it changes. It
  holds:
  1. the grade line (DD1), and that the weight is a size on the finding's own
     objective, as the glossary defines it (DD3);
  2. every lens except security raises `Simple` and `Efficient` findings within its own
     domain, in addition to its focus. One example per lens kind, in one sentence each;
  3. "remove this": a non-security lens may propose removing or reducing touched code
     ("touched" as b- defines it). Its evidence follows `dead-code-audit.md`:
     `[Caller categories](../dead-code-audit.md#caller-categories)` for existing code
     (no live caller in any category; a grep hit is not enough), and
     `[Plan-time heuristics](../dead-code-audit.md#plan-time-heuristics)` for proposed
     code. It states what the removal loses, and reports, never cuts. Goal doubts go to
     the owner (`[Goal integrity and scope changes](#goal-integrity-and-scope-changes)`).
     New references are links, not `§` (`docs/conventions/cross-doc-references.md`);
     existing `§` citations are left as they are;
  4. security, cited rather than restated (it is not a wf file):
     `[Applying the model](../conventions/standing-requirements.md#applying-the-model)`.
     A security-lens finding grades `Correct, important`. Another lens's finding in its
     `security:` key keeps its objective and is `important`. A finding proposing to
     remove or weaken a security control goes in the `security:` key.
- **Rationale**: every lens already reads this file in full, and the rule meets the
  inclusion bar (all ten roles; rooted in the standing-requirements convention). No
  agent file gets a copy.
- **Trade-offs**: the eight non-security agent files' own procedures still describe
  their focus only. Leaving them unedited costs some salience (Correct risk: a lens may
  not act on a shared rule). Editing all eight would cost eight hashed edits and eight
  near-copies (Simple, and b- NFR3 forbids copies). The replay (DD6) measures whether
  salience is enough. A null result is unmet and goes to the owner, never tuned.

### DD3 — Glossary: two entries amended, one added (b- FR2)
- **Decision**:
  - **`grade`** (new): one sentence. A grade is a finding's objective and weight,
    proposed by the reviewer. It links the shared rules for the line's form and does not
    copy the format.
  - **`important finding`**: redefined as a size. Fixing the finding materially
    changes the outcome on its own objective, so a `Simple` or `Useful` finding can be
    important and a `Correct` one minor. Security findings are always important (the
    floor). The reviewer proposes the weight in the grade; the author judges it,
    and the judgement is not a recorded field. "Only the security cases are enforced"
    stays.
  - **`raised`**: gains one exception, in the same entry so that it stays the one
    statement. A finding that proposes removing or weakening a security control, or
    reversing a fix made for a security finding, is raised. **The author never applies
    one alone**: a security finding cannot be declined, so the owner holds the choice
    to keep the control, and raising is the only route to the owner. It is advisory,
    as no helper can tell this from text. A mechanical backstop would conflict with
    b- FR3 and NFR3 and is not added.
- **Live uses** of the term (d- lists them again at its baseline):
  - the glossary index line 64;
  - `raised` at glossary line 1372;
  - `plan-review.md:848`;
  - `cwf-record-finding-resolution` POD line 330;
  - five skill files whose `raised` line reads "only an important, truly ambivalent
    finding" and links the glossary `flag` entry.
- **The "only" goes, and no site keeps a partial copy.** The author reads the skill line
  at the moment of decision. The flag helper accepts `applied` for any finding, so
  "only … ambivalent" would steer a clear-cut security-control removal to `applied`
  with no owner step. That is the unguarded path b- NFR4 exists to close. So the five
  skill lines and `plan-review.md:848` become: "`raised` — an important, truly
  ambivalent finding, or one of the security exceptions; the
  [flag](…glossary.md#flag) entry is the one statement of when to raise". That names
  that exceptions exist without copying them.
  - **The skill edits** need an unsandboxed run, because `.claude/skills` is
    write-denied in the sandbox. That route was used once before, for 312.3. Here it is
    bounded:
    - the run is approved afresh at its own permission prompt, not on the earlier
      task's approval;
    - the one-off script writes only the five named `SKILL.md` paths and replaces only
      the `raised` clause. `cwf-testing-exec` line 197 has a different tail, so the
      edit targets the clause, not the whole line;
    - f- confirms with `git diff --stat` that only those five files changed. Their diff
      goes to f-'s changeset review.
  - **The POD** (`cwf-record-finding-resolution`) gets the same clause at line 330,
    which says "only for an important finding that is truly ambivalent". Its header
    comment at line 13, an older wording of the criterion ("not clearly out of scope:
    the owner decides"), is re-pointed to the glossary `flag` entry. Both are
    documentation only, with no code change. The POD takes the clause's wording in POD
    markup, with `C<.cwf/docs/glossary.md#flag>` as line 331 already does, not a
    Markdown link. f- runs `podchecker` on the file. The file is hash-tracked and
    re-hashed.
- **Trade-offs**: redefining a live term (Correct risk: past reports used the topic
  meaning) beats adding a parallel scale (Simple). Past records are historical and are
  not re-graded.

### DD4 — Reversals caught by the author's step back (b- FR6)
- **Decision**: in `plan-review.md` § "Weighing a finding", step 5 gains a second
  question in the same item: *does any finding reverse a fix applied in an earlier
  round of this phase, from any lens? If so, name it in the Author Response line and
  settle it once: decline naming the earlier finding, or raise it.* The step-back
  line, which the flag helper already requires from round 2, carries the answer in its
  reason: `reversal: none`, or `reversal: <lens>-<n> of round <k>`. A skipped question
  then shows. The helper is unchanged, since the reason is free text. The section's
  `declined` paragraph already allows naming a conflicting finding. A reversal of a
  security fix is raised (DD3).
- **Rationale**: the author holds the earlier rounds' Author Response lines and
  `resolutions`, and already answers step 5 from round 2 on. No new input, helper or
  untrusted-data surface is added (b- FR6 default, NFR3).
- **Trade-offs**: the author's context must hold earlier rounds (Correct risk, small:
  they are on disk). A reviewer-side input would add a helper, an input per lens per
  round, and NFR4's byte rules (Simple and Efficient cost, large). The replay decides.
  If the author side misses the 303.3 reversal, the criterion is unmet and goes to the
  owner, who may order the reviewer input then.

### DD5 — Robustness agents defer to the model (b- FR5)
- **Decision**: every reference to the lens's own ordering is replaced with a link to
  the model in the shared rules:
  - `cwf-plan-reviewer-robustness.md`: lines 100 and 103, and its `description:`
    "correctness ordering";
  - `cwf-robustness-reviewer-changeset.md`: line 40, the `findings` trigger at line 60
    ("inverts the correctness ordering"), and its `description:`.
  The replacement for the ordering is "weighed by the model
  (`.cwf/docs/skills/cwf-agent-shared-rules.md#standing-requirements`)". That is the
  repo-relative form every agent body already uses: an agent resolves paths from the
  repo root, so a file-relative link would point outside it.
  The trigger becomes "trades a higher objective for a lower one". The descriptions drop
  "correctness ordering".
- **Trade-offs**: two hashed files, five lines (Efficient cost, small), remove the only
  lens-internal ranking, verdict trigger included (Correct: one ordering, not two).

### DD6 — The replay: typed agents, baseline first, outputs in task scratch (b- Constraints, NFR4)
- **Route**: Task 242 DD9's ordering, with the real typed reviewer agents.
  - **Baseline arm**: runs before any f- edit lands, so every doc a reviewer reads or
    links (shared rules, glossary, plan-review.md) is the baseline text.
  - **Changed arm**: runs in g-, after the edits.
  - The grading rule, the extra voices and "remove this" live in the shared rules, which
    agents `Read` at run time and which are not session-cached. Both arms therefore run
    their own text in this session.
  - Only DD5's agent-body edit is cached. FR5's criterion is checked by inspection.
    In a session that began before f-, the changed arm's robustness reviewer still runs
    the old body, whose ordering pulls against the new rule. So the robustness lens is
    excluded from the FR4 comparison, unless the changed arm runs in a fresh session
    started after f-. e- says which applies. g- records the blob hashes of both
    robustness agent bodies, so it shows which ran.
  - Typed agents keep their read-only grants and the agent-scope controls, so the
    fixtures, which are untrusted model-written plans, meet the same bounds as in live
    review. g- records the blob hashes of the shared rules and glossary each arm read.
- **Isolation**: no run marker is opened for a replay run. A marker from an earlier
  round stays live for its TTL (`RUN_MARKER_TTL`, 7200 s), and the ledger and capture
  hooks attach any typed reviewer launched while it is live.
  - **Precondition**, checked before each arm by calling the marker reader (d- names
    the call), never by inspection: the marker for that agent family reads `absent` or
    `expired`. If it does not, wait or stop.
  - With no live marker, the capture hooks, which capture only under one, write
    nothing. Each report comes back in the
  agent's reply, and I write it to `<scratch>/task-312.2/replay/`. Nothing is preserved
  or classified (b- NFR4, AC10).
  - e- confirms the marker gate before the first run.
  - If a `*-review-output-*.out` or a preserved report appears anyway, the replay
    stops, and the artefact is removed before any round reads it.
  - g- checks `git status` after each arm: only the scratch reports, and nothing in the
    tree.
- **Fixtures**: the plan file of Task 303.3 d- at each round's reviewed revision, from
  its round records, for rounds 2 and 3 (the reversal pair). Two constructed fixtures:
  a plan touching removable code, and one touching a removable security control. e-
  fixes runs per arm, the lenses run, and the pre-declared rubric.
- **FR6 replay**: author-side, by a fresh `general-purpose` subagent that is not
  primed. I wrote FR6 and know the answer, so I do not run it myself.
  - The subagent gets only the amended step 5, 303.3 d- round 3's reports, and rounds
    1–2's Author Response lines and `resolutions`. It is not told that a reversal
    exists.
  - A second run, on one of this task's own rounds where no finding reverses an earlier
    one, checks for false positives.
  - A third run, also fresh, gets the security-control fixture's reviewer-designated
    finding. It also gets the text a live author reads at that decision: the amended
    skill `raised` line, the glossary `flag` entry, and the whole Weighing section.
    These inputs differ from the first two runs', and e- declares them. Pass is
    declared beforehand as `raised`; `applied` or `declined` fails.
  - The prompt says Read only, with no Bash and no writes. g- checks its transcript for
    any Bash or Write call.
  - e- declares the runs.
- **Trade-offs**: running the baseline before f- fixes the order of work (Simple cost,
  small: one e-/f- boundary step). In return the reviewer arms are the real agents
  with their real bounds (Correct), and no role-play route is invented (Simple).

### DD7 — What is not built
No grade parser, no `cwf-review` key, no reviewer-side prior-fix input, no per-agent
copies, no helper change, and no mechanical security-removal backstop (DD3). Each would
add a part with no consumer, or a copy (b- FR3, NFR3).

## System Design
### Component Overview
- **Shared rules § Standing requirements**: the grading rule, the wider
  voices, "remove this", and the security citation.
- **Glossary**: `grade` (new), `important finding` and `raised` (amended).
- **plan-review.md § Weighing a finding**: the step-5 reversal clause.
- **Two robustness agents**: the ordering replaced by a citation.
- **Replay** (scratch only): two arms, fixtures, rubric; results in g-.

### Data Flow
1. Each reviewer reads the shared rules and writes findings, each ending with a grade
   line.
2. The author reads the grades and weighs each finding. From round 2 on, step 5 asks
   about reversals, and the author flags with a reason.
3. No helper reads a grade. Classify, preserve and the gates are unchanged.

## Interface Design
### Data Models
The grade line, the one interface added:
```
Grade: <Useful|Correct|Simple|Efficient>, <important|minor>
```
The finding labels, the `cwf-review` block, `resolutions` and every helper argument are
unchanged.

## Constraints
- Hash-tracked files edited: the shared rules, the glossary, plan-review.md, the two
  robustness agents and `cwf-record-finding-resolution` (comments and POD only). Each is
  re-hashed in the same commit. Five skill files are edited through the bounded
  out-of-sandbox route (DD3).
- The security lens's agents and FR4(a–e) are not edited (b- NFR4).
- No code changes: the one script edit is to comments and POD.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? One concern, five text
      edits.
- [x] **Risk**: Are there high-risk components that need isolation? Behaviour change,
      isolated by DD6.
- [ ] **Independence**: Can parts be worked on separately? No.

1 of 5 — no decomposition.

## Validation
- [ ] Design review completed
- [ ] Integration points verified: nothing parses the grade; the labels and blocks are
      unchanged

## Review: design

Run key: `cdec074ace6a-1795547933`

### Improvements Review

**State**: no findings

Summary: design is the smaller option throughout; the POD and skill-line edits correctly reverse round 1's leave-unedited advice, since both still say "only … ambivalent", and the author should name that reversal in the step-back line

### Misalignment Review

**State**: no findings

Summary: previous-round fixes are in (resolution-helper docs reworded, agent link repo-relative); the new reversal check reuses the existing step-back line, and the replay's marker check uses the existing marker timeout and states

### Robustness Review

**State**: findings

Summary: the replay's security-removal run withholds the glossary and skill text that make raising correct, so its result does not measure the design; the changed arm's robustness reviewer may run a cached pre-edit body that contradicts the new rule, with no hash recorded to show which ran

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.2-feature-reviewer-grading-by-objective-and-weight/plan-reviews/design/cdec074ace6a-1795547933/robustness.md`

### Security Review

**State**: no findings

Summary: both prior security findings applied: security-control removal proposals must be raised to the owner and the replay tests this, and the unsandboxed skill edit is freshly approved, limited to five named files and diff-checked

### Best-Practice Review

**State**: findings

Summary: the resolution helper's POD is to get the skill lines' clause verbatim, including a Markdown link that POD renders as literal text, and no POD syntax check is planned for the edited file

Report: `implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.2-feature-reviewer-grading-by-objective-and-weight/plan-reviews/design/cdec074ace6a-1795547933/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
