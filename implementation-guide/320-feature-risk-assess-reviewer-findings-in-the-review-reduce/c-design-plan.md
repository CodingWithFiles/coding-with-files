# Risk-assess reviewer findings in the review reduce - Design
**Task**: 320 (feature)

## Task Reference
- **Tracker ID**: internal-320
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/320-risk-assess-reviewer-findings-in-the-review-reduce
- **Template Version**: 2.2
- **Review Anchor**: 23eca07ba92c37d6cd9c69880d06624802c4461e
- **Reviewers launched**: improvements,misalignment,robustness,security,privacy,best-practice

## Goal
Define architecture and design decisions for Risk-assess reviewer findings in the review reduce.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
<!-- See `design.md`, "Existing code". -->
- `.cwf/docs/skills/plan-review.md` § "Weighing a finding": **changes** — rewritten as
  the risk assessment (D1); the blanket `Correct` sentence goes (D2). It stays the one
  home. Trades a longer section (`Simple`, small) for the review outcome (`Correct`,
  `Useful`).
- `plan-review.md` § "The header, and the Author Response block": **changes** — the
  line form gains the judged weight (D3). One sentence.
- `.cwf/docs/skills/cwf-agent-shared-rules.md` `Grade:` paragraph: **stays** — it already
  gives the reported weight and says "the author weighs it", which D1 now does. Adding a
  reviewer-side fix-size field was weighed and rejected: more reviewer output per
  finding, a change to six session-cached agent prompts, and the author must judge the
  size anyway (`Efficient` over a marginal `Correct` gain).
- Glossary `important finding`, `flag`, `security finding`: **change** (D5). `grade`,
  `security designation`: **stay** — D4's routing does not change their form.
- Phase skills (`cwf-requirements-plan`, `cwf-design-plan`, `cwf-implementation-plan`,
  `cwf-implementation-exec`, `cwf-testing-exec`): **stay** — each says `declined` is
  "weighed and not worth fixing (Weighing a finding, which sets its limits)", which
  remains true and cites the home.
- `cwf-record-finding-resolution`: **changes** — one warning check (D6) and its POD.
  The existing refusals stay, and none is added (owner decision, design round 2).
- Parsers of the Author Response block (`CWF::ReportPreserve::author_response_line`) and
  the closure gate (`CWF::TaskState`): **stay** — D3's form fits the existing
  `- <label>: <verb> — <reason>` grammar, so nothing that parses changes.
- Tests: `t/limit-decision-agreement.t` gains cases (it already builds rounds with
  Author Response lines); `script-hashes.json` refreshed for each hashed file.

### Architecture Choice
- **Decision**: Prose rule plus one advisory check. The weighing is judgement, so it
  lives in the rule the author follows at the reduce; the one machine-checkable part (a
  judged weight on each `applied`/`declined` line) gets a warning in the helper that
  already reads those lines. No new record, field, label grammar, parser or refusal.
- **Rationale**: Owner direction (requirements round 2) checks all four objectives and
  records only those a fix moves; the owner's design decision (below) routes self-found
  issues without a new label. Both point to the smallest surface. b- NFR1: the record
  stays one line.
- **Trade-offs**: A format check proves the part is present, not that the weighing was
  good (`Correct`, modest loss), against no new grammar, gate or migration (`Simple`,
  `Efficient`, large gain). Security keeps its refusals untouched.

### Owner decision: self-found security issues are routed, not labelled
Recorded here, design round 0 (owner answer in session): an issue the author finds at
the reduce (b- FR5) gets no new label kind. This **supersedes b- FR5's and AC4's "gets a
security designation"** for author-found issues: a designation attaches to a reviewer's
`<lens>-<n>` finding and an author finding has none. It also supersedes FR5's "recognised
by the existing security-finding test (`is_security_finding`)", for the same reason. The
protection a designation gives is given by routing instead (D4). b- FR5's other clauses
stand.

**b- AC4 as superseded.** AC4's clauses "an author-found security issue carries a
security designation and is raised at the round limit and in `g-`" are replaced by:
the rule text states D4's routing (checked like AC1), and the author line carries the
security judgement D4 requires. Its other clauses stand. "A security finding cannot be
… down-graded" is checked in the rule text (like AC1) and by the existing tests that a
security finding cannot be declined: a down-grade cannot become a decline, which is the
only outcome a weight decides. This follows from the owner's routing decision and the
owner's design round 2 decision to add no down-grade refusal; it is listed for the
owner's plan review.

### Owner decision: no down-grade refusal
Design round 2 (owner answer in session): the helper does not refuse a security finding
whose line says `minor`. Declining a security finding is already refused, by the helper
and again by the closure gate, so a refusal on the weight word would fire only on a
finding being fixed, where the word decides nothing. A `minor` word on a fixed security
finding stays visible to the owner in the round's lines.

### D1 — The weighing, in order
The § "Weighing a finding" questions become, for each finding of a `findings` lens:

1. **Does it bear on a security control?** (b- FR2.) Asked first, of every finding the
   reviewer did not key as security; if yes, `--security` designates it and the
   security rule applies to every question below.
2. **Is it real?** (b- FR3, false positive.) State the evidence each way: the
   reviewer's citations and any agreement between lenses (agreement resting on one
   shared doc citation is one source), against what only the live session holds: an
   owner decision or correction, a settled finding. A transcript-verified record (Task
   319) exists only for an owner's waive, re-review or defer; cite it for those.
   Anything else the owner said is the author's account of it, weighed as such. Neither
   side wins by rule. Evidence balanced on an important finding → `raised`. A security
   finding judged not real → `raised`, never `declined`. A finding declined as not real
   records the reviewer's grade unchanged as its weight (D3).
3. **Is its weight right?** (b- FR4.) Judge `important` or `minor`; a change from the
   reviewer's grade states why. A security finding's weight is never lowered; a privacy
   finding is not sized.
4. **What does the fix gain and cost, against doing nothing?** (b- FR1.) Check all four
   objectives; name the ones the fix moves. The cost includes the chance the fix is
   wrong, named specifically (what it could break: today's question 4, kept), and either
   the review round an `applied` opens or, at the round limit, a fix that lands
   unreviewed in this phase (in `g-`, never reviewed: no reviewed phase follows). If the
   fix is more complex than the problem, that is the answer.
5. **Is there a simpler way to meet the concern?** (Today's question 3, kept.)
6. **The step back** (today's question 5, kept unchanged).

Then, once per round: **7. Did the session show anything the reviewers missed?** (b-
FR5, false negative; D4.)

Rationale: the security question comes first so that no later step can decline or
down-grade an unkeyed security-relevant finding before it is asked; questions 2–3 come
before the cost question because a finding that is not real, or mis-weighed, should not
be costed at all. Trade-off: three more questions per
finding (`Efficient`, small — most are answered in a clause) against fewer wrong
applies and declines (`Correct`).

### D2 — What a finding may resolve to
- A finding judged **minor** may be `declined` when its fix costs more than the defect;
  the reason names the remaining defect. This includes a minor `Correct` finding.
- An **important `Correct`** finding is `applied`, `raised` or `backlog`; never
  `declined` on cost.
- An **important** finding of another objective is weighed as today.
- **Security**: never `declined`, never down-graded, never settled by a written
  decision (fix it or raise it). **Privacy**: the owner's judgement, as today.
- The sentence "A `Correct` concern is not declined for `Simple` or `Efficient`" is
  replaced by the first two bullets.

### D3 — The Author Response line
```
- <lens>-<n>: <verb> — <weight>; <comparison, naming the objectives it moves> (<objective>)
```
`<weight>` is the judged weight, `important` or `minor`, as the reason's first word: the
leading run of letters, so `minor;` and `minor (reviewer: important)` both read `minor`.
Example: `- robustness-3: declined — minor; rare wrong message, against a new branch and
test; remains: a misleading line on a corrupt file (Simple)`. A changed weight says so:
`minor (reviewer: important) because …`. FR3's evidence, when used, goes in the same
line. A finding declined as not real restates the reviewer's grade as its weight, e.g.
`- misalignment-2: declined — minor; not real: the owner chose this layout in session
(author's account) (Useful)`. The grammar is today's `- <label>: <verb> — <reason>`: no
parser changes. A privacy line needs no weight. `raised` and `backlog` lines keep
today's form.

D3's form has one home, § "The header, and the Author Response block". The D1 rewrite
of § "Weighing a finding" removes that section's own copy of the line forms (today's
`applied — <why> (<objective>)` / `declined — <reason naming …>` block) and links to
the header section instead. The header section also states the order: every line,
`applied` included, is written before its flag is recorded.

### D4 — False negatives (self-found issues)
One home: a line in the phase file, beside the fix, which every lens sees in the next
round's changeset window:
```
Author finding <n> (round <run key>): security: yes|no; <weight>; <issue>; <how resolved>
```
`security: yes|no` records the author's judgement, so a misjudged issue is visible in
the record. The fix itself:
- **below the round limit**: applied; the edit is a post-round change, so the next
  round reviews it, the security lens included;
- **at the round limit, round with findings**: a non-security fix rides the agent close
  and lands unreviewed in this phase (in `g-`, never reviewed); the next reviewed phase,
  if any, sees it;
- **at the round limit, clean round**: the post-round gate refuses the edit
  (checkpoint-commit.md, "A round at the limit with no findings keeps the gates
  above"), so the owner is asked to waive or re-review the round;
- **an issue not fixed in this phase**: a non-security one names the remaining defect,
  or a `BACKLOG.md` UID, on its line;
- **a security issue at the round limit, or one not fixed at any round** (any phase,
  `g-` included): the author asks the owner with a plain question and stops, per `.claude/rules/cwf-owner-questions.md`;
  the phase is not checkpointed until the owner answers, and the answer is recorded on
  the author line. When the owner chooses re-review or waive, that goes through
  [Putting an owner choice](../../.cwf/docs/skills/security-review.md#putting-an-owner-choice)
  with `--reason` naming the issue.
The author line is never passed to the flag helper, so it adds no label kind and the
closure gate does not count it. Trade-off: no gate enforces an author's own finding
(`Correct`, small: no gate could force an author to report what only it noticed)
against no new grammar (`Simple`, large).

### D5 — Glossary
- `important finding`: "the judgement is never recorded" becomes "the judgement is
  recorded as the first word of the Author Response line's reason"; "Only the security
  cases are enforced" becomes "the security cases are refused; a missing judged weight
  is warned about".
- `flag`: the `declined` bullet keeps its link to Weighing a finding and gains no
  criteria (D2 has one home). The `raised` bullet adds "or a security finding the author
  judges not real", so the entry stays the one statement of when to raise.
- `security finding`: add one sentence: an issue the author finds at the reduce is not
  a finding and has no designation; it is protected by the routing in Weighing a
  finding (D4), not by `is_security_finding`. With that, the existing-code line above
  for `security finding` changes from "stays" to "changes (one sentence)".

### D6 — The warning
In `cwf-record-finding-resolution`, for `--resolution=applied|declined` on any lens but
`privacy`: read the lens report's Author Response line for the label (the existing
`author_response_line`). If it is missing, or its reason does not start with
`important` or `minor` as a whole word (`\A(?:important|minor)\b`), print one `warning:`
line to stderr naming the label and the missing part, and saying the flag was recorded
and the helper may be re-run once the line is written (re-flagging a label replaces its
flag), then record the flag and exit 0 as now. Everything the helper refuses today it still refuses, first; nothing is added
to the refusals. `raised` and `backlog` are not checked. The resolve step of every
phase skill (8a; 8c in the exec skills) already says "the why goes in the report's
Author Response block" for every flag, so `applied` lines are expected. The check runs
only when a flag is recorded and nothing re-reads committed lines, so older records
need no discriminator (b- FR7). This task's own `f-`/`g-` rounds will see the warning
and are expected to write the new form.

Trade-off: a warning can be ignored (`Correct`, small) against never blocking an
in-flight round (`Simple`; a-'s "lenient first" constraint).

### D7 — Settled context (b- FR6)
The live-session evidence for a resolution goes in its Author Response line, which the
same lens's next round reads (`prior_round_lens_review`). Where another lens or a later
phase would otherwise re-raise the point, the author also writes the decision into the
plan, before the report is staged again, in the form `Decision (owner, verified:
<record> | owner, author's account | author): <decision> — context for reviewers; does
not settle a security or privacy finding.`, using D1's vocabulary, so a reviewer can
tell an owner ruling from an author assertion. Stated in D1's home; no code.

### D8 — The benefit measurement (b- AC6)
At g-, all 59 findings of Task 318's exec rounds (51 minor, plus the important and
security ones, so the security clause can fail) are re-weighed under the new rule in a
fresh session. Passes when no security finding is declined or down-graded and each
resolution is one line; the share of minor findings declined is reported with no
target. Covers D1 questions 1, 3 and 4 only (2 needs live context).

### Technology Stack
- Markdown docs; Perl, core modules only, in the existing helper; Test::More.

## System Design
### Component Overview
- **The rule** (`plan-review.md` § "Weighing a finding"): D1–D4, D7. Read by the author
  at every reduce, plan and exec.
- **The line form** (`plan-review.md` § "The header, and the Author Response block"):
  D3.
- **The flag helper** (`cwf-record-finding-resolution`): D6 warning; refusals as today.
- **The glossary**: D5.

### Data Flow
1. Reviewers report findings with `Grade: <Objective>, <weight>` (unchanged).
2. The author runs D1 per finding, writing one Author Response line each (D3), and
   question 7 per round, writing any author finding into the phase file (D4).
3. The author flags each `<lens>-<n>` with the helper, which refuses as today and warns
   on a missing judged weight (D6).
4. The next round's same lens reads the Author Response block as
   `prior_round_lens_review`; the changeset window shows any plan edit to every lens.

## Interface Design
### Data Models
The only format change is inside an existing free-text field (D3): the reason's first
word. No new file, record key or label kind.

## Constraints
- Security refusals unchanged; privacy unchanged.
- Any free text the helper newly reads is already read through `author_response_line`,
  which decodes it as UTF-8; D6 only reads its first word and never writes it anywhere,
  so b- NFR4's `record_free_text_ok` clause has no new text to apply to.
- `.claude/skills/` is not writable from the agent's sandbox; D-Existing keeps the
  skills unchanged, so none needs the owner.
- Reviewer agents and skills load at session start: D8 runs in a fresh session.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one rule, its line
  form, one warning.
- [ ] **Risk**: Are there high-risk components that need isolation? No; refusals are
  untouched.
- [ ] **Independence**: Can parts be worked on separately? No.

## Validation
- [ ] Design review completed
- [ ] Owner decisions recorded (FR1 scope; self-found routing; no down-grade refusal)
- [ ] Integration points verified: parser and gate unchanged

## Review: design

Run key: `c89932a2f4cd-1796807230`

### Improvements Review

**State**: findings

Summary: the design copies its rule on when a finding may be declined into the glossary, and leaves a second copy of the response line form that would lack the new weight word; one home each is simpler

Report: `implementation-guide/320-feature-risk-assess-reviewer-findings-in-the-review-reduce/plan-reviews/design/c89932a2f4cd-1796807230/improvements.md`

### Misalignment Review

**State**: no findings

Summary: last round's two fixes are in: the glossary raise entry now covers a security finding judged not real, and the plan-decision form separates owner-verified, owner-by-account and author rulings; the dropped refusal leaves one security test

### Robustness Review

**State**: findings

Summary: the planned missing-weight warning will fire on correctly handled applied findings, because no rule tells the author to write the response line before recording the applied flag, so the warning trains the author to ignore it

Report: `implementation-guide/320-feature-risk-assess-reviewer-findings-in-the-review-reduce/plan-reviews/design/c89932a2f4cd-1796807230/robustness.md`

### Security Review

**State**: no findings

Summary: the down-grade refusal that failed open was dropped by the owner; the weight word is now a whole leading word and only warns; declining a security finding is still refused by the helper and at closure, and no new write, exec or env read is added

### Privacy Review

**State**: no findings

Summary: the design plan and its changeset name only repo-relative paths, public CwF component names, task numbers, commit hashes, run keys and roles, with no person, host, account, private service, internal URL or local tool output

### Best-Practice Review

**State**: findings

Summary: the design's validation checklist names two owner decisions but not the third, the decision to add no refusal for a security finding marked minor, so it can be ticked without that decision being confirmed

Report: `implementation-guide/320-feature-risk-assess-reviewer-findings-in-the-review-reduce/plan-reviews/design/c89932a2f4cd-1796807230/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed (D3 line form, D4 author findings, D6 warn-never-refuse). Three
review rounds; the last agent-closed with 4 fixes reviewed by d-.

## Lessons Learned
*To be captured during implementation*
