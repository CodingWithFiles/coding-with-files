# Apply the FR8 review-round stopping rule - Requirements
**Task**: 305 (feature)

## Task Reference
- **Tracker ID**: internal-305
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/305-apply-the-fr8-review-round-stopping-rule
- **Template Version**: 2.2
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Keep code quality and security up while reducing how often the owner is asked. "FR8" is
the stopping rule Task 304's report recommends (its requirement FR8): keep the limit a
number, and let the agent close a phase at the limit on its own cost/benefit judgement.

**Owner clarification (2026-11-11, at the start of c-; supersedes the narrower reading in
FR4 and FR6 of the round-4 text).** The agent assesses each finding's cost and benefit and
resolves it itself. It involves the owner only when a finding is **important** and either
(a) a security issue that cannot easily be resolved, or (b) truly ambivalent: genuinely
ambiguous, or a trade-off that is costly on both sides.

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
Terms used below. The shipped definitions go in `.cwf/docs/glossary.md` (FR15); Task 304's
`report.md` is the source of the decision, not of the definitions.
- **Author**: the agent that writes the phase and resolves its findings. "Agent" below
  means the author.
- **At the limit**: the phase has run as many review rounds as the limit recorded with
  its latest round allows, and no owner Re-review record opens another. A change to the
  configured limit after the latest round therefore changes nothing.
- **Agent close**: the author closing a phase at the limit with no owner act and no
  further round (FR7). It is neither a reviewed round nor a waiver.
- **Flag**: the resolution `cwf-record-finding-resolution` records for one finding of the
  phase's latest round (today `applied`, `backlog <UID>` or `raised`), in that round's
  verified `resolutions` record.
- **Settled finding**: one flagged `backlog` with its `BACKLOG.md` entry, except a
  security finding at the limit (FR4). Every other finding of the latest round is
  **unsettled**; applying a fix does not settle it.
- **Important**: a finding about correctness, security, or outsized performance. Anything
  else is **minor**: maintainability, style, doc drift, trivial performance,
  gold-plating.
  - *Outsized performance* exemplar: a change that makes a command or hook run in time
    growing with the whole task tree or history where it ran in constant time, or adds a
    network or process spawn per call to a hot path.
  - *Trivial performance* exemplar: a constant-factor saving in a command that runs once
    per phase.
- **Security designation**: a record that one finding is a security finding. A reviewer
  makes one in its verdict block (FR5); the author makes one in the round's
  `resolutions` record (FR2). Once recorded it cannot be withdrawn.
- **Security finding**: any finding of the security lens, and any finding with a security
  designation.
- **Integrity-relevant file**: a file recorded in `.cwf/security/script-hashes.json`
  (`.cwf/docs/conventions/hash-updates.md`), and the harness settings
  (`.claude/settings.json`, `.claude/settings.local.json`). The round limit is protected
  by recording it with each round (FR6), not by listing the config files.
- **Finding**: each numbered item of a report's findings, including an item the reviewer
  puts to the owner as a decision rather than as a defect.

### Core Features
- **FR1 — The limit stays a number.** The round limit, its configuration and its default
  of 3 are unchanged. Below the limit, rounds open and close as before; only the raise
  criterion (FR16) changes.
- **FR2 — The author records its judgement by flag, and security by designation.** At the
  limit, the author resolves each finding with the existing flags or one of two new ones:
  - *fixed unreviewed*: a finding, important or minor, fixed with no further round in
    this phase (FR8b: the next reviewed phase reviews it). Design (c- D3) records this as
    `applied` on a round at the limit, not as a separate flag;
  - *minor, dropped*: a minor finding left unfixed, with a one-line reason (its Author
    Response line, c- D3).
  An important finding cannot be dropped: it is fixed, backlogged or raised; this is the
  author's judgement, not a gate check (c- D3). `dropped` is not accepted below the
  limit. At any round the author may also record a security
  designation. All of these live in the round's `resolutions` record. plan-review.md's
  "never simply declined" rule changes for minor findings at the limit, and nowhere else.
- **FR3 — Importance never comes from reviewer free text.** No importance or class is
  read from a report's prose. A reviewer's only structured inputs are its count of
  findings and its security designations, both in its verdict block (FR5); both can
  only send a phase to the owner, never away from it.
- **FR4 — Security findings the agent cannot easily resolve go to the owner.**
  - FR4a: a security finding cannot be dropped. The agent may fix it unreviewed when the
    fix is easy, except in `g-`, where no later review would see the fix.
  - FR4b: at the limit, a security finding is unsettled even when flagged `backlog` (not
    resolved); only the owner settles it, by waiving the round. The waive route is
    unchanged; the owner's waiver is the owner's approval of the backlog entry.
  - FR4c: no route the agent can take alone closes a phase at the limit over an unsettled
    security finding.
- **FR5 — Every finding is accounted for.** The reviewer's verdict block, as defined in
  `.cwf/docs/skills/cwf-agent-shared-rules.md` § Report contract, gains a count of
  findings and an optional list of the finding numbers it designates security. The
  contract also requires findings to be numbered 1 to count in a form a parser can read;
  finding `n` is labelled `<lens>-<n>`. At capture, a report whose numbering does not
  match its count is treated as having no readable count. The count and designations
  FR6 and FR9 use are protected as each lens's state is today: editing the report later
  does not change them, and a report that differs from them goes to the owner. At the
  limit, an agent close needs, for every lens:
  - `findings` with a readable count of at least 1, flags for exactly `<lens>-1` to
    `<lens>-<count>`, and designations only within that range, each at most once; or
  - `no findings` with a count of 0 or no count at all, and no designations (a
    `no findings` report from a reviewer that predates the count is accepted).
  Anything else sends the phase to the owner, including a `findings` lens with a missing
  or unreadable count.
- **FR6 — When the phase goes to the owner.** At the limit, the phase goes to the owner's
  existing choice (waive or re-review) when any of these holds:
  - an unsettled security finding (FR4);
  - a finding is flagged `raised` (FR16);
  - a finding has no flag that FR2 allows for it;
  - any lens of the latest round is not `no findings` or `findings`;
  - an integrity-relevant file changed after the latest round (owner decision: changes
    inside a review window were seen by the security reviewer);
  - an integrity-relevant file the reviewed changeset cannot show (one git ignores, such
    as `.claude/settings.local.json`) changed between the phase's first round and its
    latest, since no reviewer saw that change;
  - the round limit recorded with the latest round is below the default of 3, or differs
    from the one recorded with the phase's first round.
  Each round records the limit in force, and enough about the ignored integrity files to
  detect a change, so these checks never depend on the current config or on git history
  alone.
- **FR7 — Otherwise the agent closes the phase.** At the limit, when no FR6 condition
  holds, the agent closes the phase with no owner question and no further round.
- **FR8 — What an agent close covers.**
  - FR8a: closure is refused if the tree changes after the agent close, as it is for a
    change after the round today.
  - FR8b: an agent close never counts as a review of its fixes, so the next reviewed
    phase's review includes them, plan phases included (a b- close's fixes are in c-'s
    review). After `g-`, the last reviewed phase, they stay unreviewed.
  - FR8c: an agent close can be told apart from a reviewed round and from a waiver
    wherever either is reported.
- **FR9 — Eligibility is re-derived, not trusted.** The closure gate, the status walk and
  `cwf-manage validate` each decide from the round records (verdicts, counts,
  designations, recorded limit) and the flags whether an agent close was allowed. A
  well-formed close over a round that was not eligible is refused. A later change to the
  configured limit does not make a valid close invalid.
- **FR10 — An agent close is reported.** The status walk and the retrospective's "code
  review that did not happen" list each agent close, beside waivers, with its round and
  the findings fixed unreviewed or dropped.
- **FR11 — The next action is stated.** At the limit, `workflow-manager control` prints
  one of two cases (agent may close; owner choice, naming the FR6 condition) and the next
  command.
- **FR12 — The owner keeps every override.** The owner can re-review or waive any round,
  at the limit or before it, including after an agent close and before the phase is
  committed. A waiver then stands in place of the close. A Re-review opens a new round;
  a close over an earlier round no longer applies, and FR6–FR7 apply to the new round,
  which is again at the limit.
- **FR13 — Scope of phases.** The rule covers every phase of a v2.2 task that keeps review
  rounds (b, c, d, f, g). v2.1 tasks keep their current limit and behaviour.
- **FR14 — The inversion conditions are kept.** The four conditions under which the rule
  is revisited (Task 304 `report.md` § Recommendations, item 1) are written in this
  task's `i-maintenance.md`, each with its measure, data source, threshold and next check
  date, and a `BACKLOG.md` entry carries the next check date. "Major", "escape", "E3/E4"
  and "rework class" are Task 304's terms, defined in its `report.md` and
  `implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/analysis/scope.md`,
  and cited from there:
  1. owner-checked grades show the round 3+ major (valid and worth its fix) rate below
     0.20;
  2. a fresh owner sample of agent closes shows fewer than 80 % of the findings flagged
     minor are minor;
  3. once escapes are validated and the E3/E4 windows are full, the escape rate of
     waived or agent-closed phases is at or below that of re-reviewed phases;
  4. more than half of later-round findings with a known rework class hit old code
     rather than the previous round's fix.
- **FR15 — One home for the rule.** The glossary's "round limit" entry is the one place
  that states the rule's conditions (FR4–FR7). Each term above gets its own glossary
  entry; "agent close" sits beside "code-review waiver", each linking to the other. The
  glossary's "mark", "review end" and "code-review waiver" entries agree with FR8. Each of
  these states
  only its own step's action at the limit (what to run, what to stop on), agrees with
  the glossary, and links to it rather than restating the conditions:
  - `.cwf/docs/skills/plan-review.md`, `security-review.md`, `checkpoint-commit.md`,
    `retrospective-extras.md` and `cwf-agent-shared-rules.md` § Report contract;
  - the reviewer agent definitions and the verdict-block parser;
  - the `cwf-*` phase skills for b, c, d, f, g and j;
  - `cwf-record-finding-resolution`'s POD and `control`'s lines.
  Any other file a search for "round limit", "third-round", "max_review_rounds" or
  "cwf-review" finds is checked too.
- **FR16 — The raise criterion is ambivalence.** At every round, the author raises a
  finding (`raised`) only when it is important and truly ambivalent: genuinely ambiguous,
  or a trade-off costly on both sides. Every other finding the author resolves on its own
  cost/benefit judgement: fix, backlog when out of scope, or (minor, at the limit) drop.
  The skills' Step 8a text and `cwf-record-finding-resolution`'s POD state this
  criterion in place of "not clearly out of scope".

### User Stories
- **As the** owner **I want** to be asked only about important findings that are security
  issues the agent cannot easily resolve, or truly ambivalent **so that** quality and
  security stay up while I am asked less.
- **As the** owner **I want** every agent close listed in the retrospective **so that** I
  can check its judgement and measure inversion condition 2.
- **As the** agent **I want** `control` to tell me which case applies at the limit **so
  that** I neither ask a routine question nor skip a required one.

## Non-Functional Requirements
### Usability (NFR2)
- Each `control` line and refusal names the case and the next command, using only
  glossary terms (no internal labels such as decision IDs or route names).
- A waiver today is one owner command. An agent close is the flags plus at most one
  closing command.

### Maintainability (NFR3)
- The closure gate, the status walk, `control` and `cwf-manage validate` give the same
  answer for the same records; a test asserts it over every condition that sends a phase
  to the owner (FR5, FR6, NFR5).

### Security (NFR4)
- No agent route records an owner act; the owner's routes still prompt.
- No flag drops a security finding, none fixes one unreviewed in `g-`, and the helpers
  refuse to withdraw a security designation (FR2, FR4a).

### Reliability (NFR5)
- Fail closed: each of these sends the phase to the owner and refuses the new flags: an
  unreadable round, verdict, count, designation or resolutions record; a change since the
  round that cannot be computed; an integrity set that cannot be read; a round count that
  fails; an invalid, unreadable or unrecorded limit.
- Existing tasks' records (Task 304 and earlier) still read and validate unchanged.

NFR1 (performance) is omitted: the change adds no work outside the phase's own round
records.

## Constraints
- The owner's waive and re-review routes, and their prompting, are unchanged.
- Core Perl only.

## Out of scope
- Below the limit, an agent `backlog` flag still settles a security finding with no owner
  act, as it does today. FR4b closes that at the limit only, as the request words it; the
  owner kept it so at plan review, and the gap is a `BACKLOG.md` entry.
- Rewriting the round or `resolutions` records directly, rather than through the helpers,
  stays detected, not prevented: their digests are unkeyed. This is the same accepted risk
  as forging a `no findings` state today.
- A phase committed without `cwf-checkpoint-commit` escapes the closure gate, including
  the agent close's integrity steps; `validate` judges committed phases from records,
  since a round's end tree is not reachable after the task's squash (c- D6). The gap
  predates this task and is the `BACKLOG.md` entry "Closure gate is bypassed by
  committing a phase without cwf-checkpoint-commit".

## Decomposition Check
- [ ] **Time**: no; about 11 h.
- [ ] **People**: no.
- [ ] **Complexity**: no; FR2–FR12 are one decision (what closes a phase at the limit)
      and its record.
- [x] **Risk**: yes; FR4/FR7 change a security-relevant gate. It is the core of the
      task, so it stays in place, with NFR4.
- [ ] **Independence**: no; FR14 is this task's i- phase.

One signal: no subtasks.

## Acceptance Criteria
- [ ] AC1 (FR1): below the limit, rounds open and close as before; the existing
      round-limit tests pass unchanged.
- [ ] AC2 (FR2): `dropped` is refused below the limit; at the limit, an important or
      minor finding flagged `applied` (fixed unreviewed) lets the agent close;
      withdrawing a security designation is refused; each dropped finding has its
      Author Response line.
- [ ] AC3 (FR3): a report whose prose calls a finding minor changes no routing.
- [ ] AC4 (FR4): at the limit, each of these sends the phase to the owner and every
      agent-only closure refuses: a security finding flagged dropped; a security finding
      fixed unreviewed in `g-`; a security finding the agent alone flagged `backlog`.
      "Security finding" here covers a security-lens finding, one a non-security
      reviewer designated security, and one the author designated security. An owner
      waiver closes the phase. Separately, in `f-` (or a plan phase), a security finding
      fixed unreviewed lets the agent close.
- [ ] AC5 (FR5): at the limit, each of these sends the phase to the owner: fewer or other
      flags than `<lens>-1`…`<lens>-<count>`; a duplicated label; `findings` with count
      0; `no findings` with count above 0 or with designations; a designation outside the
      range, or duplicated; a `findings` lens with no readable count; a report whose
      numbered findings do not match its count; a report edited after capture so that its
      count or designations differ. A `no findings` lens with no count does not stop an
      agent close.
- [ ] AC6 (FR6, NFR5): at the limit, each FR6 condition on its own sends the phase to the
      owner, including a limit lowered mid-phase and an ignored settings file changed
      between rounds; a configured limit lowered after the latest round changes nothing.
      Each unreadable input NFR5 lists sends the phase to the owner and refuses both new
      flags.
- [ ] AC7 (FR7, FR8a): at the limit with every finding flagged as FR2 allows, the agent
      closes the phase with no owner act; a change made after that close refuses closure.
- [ ] AC8 (FR8b, FR8c): after an agent close in `f-`, the `g-` review includes its fixes;
      after one in `b-`, the `c-` review includes them; the status walk shows the close
      as neither a review nor a waiver.
- [ ] AC9 (FR9): a well-formed agent close over a round that was not eligible is refused
      by the closure gate, the status walk and `cwf-manage validate`; raising the
      configured limit after a valid close leaves it valid.
- [ ] AC10 (FR10): the status walk and the retrospective step list an agent close as code
      review that did not happen, with its round and each finding fixed unreviewed or
      dropped.
- [ ] AC11 (FR11, NFR2): `control` prints a distinct line for each case; the owner line
      names the FR6 condition; every line names the next command and uses only glossary
      terms.
- [ ] AC12 (FR12): after an agent close, an owner waiver stands in its place; an owner
      Re-review opens a new round, the old close no longer applies, and the new round is
      again at the limit.
- [ ] AC13 (FR13): a v2.1 task at its limit behaves as before.
- [ ] AC14 (FR14): `i-maintenance.md` gives each inversion condition its measure, data
      source, threshold and next check date, and a `BACKLOG.md` entry carries the date.
- [ ] AC15 (FR15): the conditions appear only in the glossary entry; each listed file and
      every search hit links to it, and its step instruction agrees.
- [ ] AC16 (NFR2): a test agent close runs no more than the flags plus one closing
      command.
- [ ] AC17 (NFR3): one test runs every FR5, FR6 and NFR5 condition through the gate, the
      status walk, `control` and `validate`, and all four agree.
- [ ] AC18 (NFR4): each owner route still prompts; no agent route writes an owner record.
- [ ] AC19 (NFR5): Task 304's committed records still validate.
- [ ] AC20 (FR16): the Step 8a text of the b, c, d, f and g skills and the helper's POD
      state the ambivalence criterion for `raised`.

## Review: requirements

Run key: `0271e2c162bd-1794402757`

### Security Review

**State**: findings

Summary: the owner-approved narrowing of the integrity-file check assumes the security reviewer saw every in-window change, but gitignored files such as the local harness settings are never in the reviewed diff, so a mid-phase change to them can still reach an agent close; compare their per-round digests or accept the gap explicitly

Report: `implementation-guide/305-feature-apply-the-fr8-review-round-stopping-rule/plan-reviews/requirements/0271e2c162bd-1794402757/security.md`

### Best-Practice Review

**State**: findings

Summary: FR5 both allows a no-findings lens with no count to close and sends any missing count to the owner; FR5 and FR6 prescribe how records are stored (digests, copy into round record) instead of stating the outcome; NFR5's refusal of the new flags on unreadable input has no acceptance criterion

Report: `implementation-guide/305-feature-apply-the-fr8-review-round-stopping-rule/plan-reviews/requirements/0271e2c162bd-1794402757/best-practice.md`

### Improvements Review

**State**: findings

Summary: config files are kept in the integrity-file set only to protect the round limit, which each round now records; define "at the limit" by the recorded limit and drop them, closing an ambiguity in which limit counts

Report: `implementation-guide/305-feature-apply-the-fr8-review-round-stopping-rule/plan-reviews/requirements/0271e2c162bd-1794402757/improvements.md`

### Robustness Review

**State**: findings

Summary: the reviewer's own finding count is trusted with no cross-check, so an undercount leaves a finding unflagged and the phase still closes without the owner; an agent close could be credited as reviewed and skip the next review; the four-reader agreement test omits malformed-count and unreadable cases

Report: `implementation-guide/305-feature-apply-the-fr8-review-round-stopping-rule/plan-reviews/requirements/0271e2c162bd-1794402757/robustness.md`

### Misalignment Review

**State**: findings

Summary: the plan puts its new terms inside the round-limit glossary entry instead of giving each its own linkable entry, never defines agent close, and its "covers the tree" wording clashes with the glossary rule that only a review round or waiver advances the reviewed position

Report: `implementation-guide/305-feature-apply-the-fr8-review-round-stopping-rule/plan-reviews/requirements/0271e2c162bd-1794402757/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1-FR16 delivered; FR16 (the raise criterion) added at review. Round 3 waived by the owner.

## Lessons Learned
The limit-only scope for a backlogged security finding was the owner's call, kept in BACKLOG.

## Review: Owner Choice (Waived)

**State**: waived

Owner waived b- after round 4: 11 findings all applied as wording, definition and AC fixes; c- plan review sees the changed b- file.

```text
round 0271e2c162bd-1794402757 digest-of-round 098a86e704ce
superseded re-review
digest 133a24b69438
```
