# Shared review rounds for every reviewed phase - Requirements
**Task**: 302.6 (feature)

## Task Reference
- **Tracker ID**: internal-302.6
- **Task URL**: N/A (internal task)
- **Parent Task**: 302
- **Branch**: feature/302.6-shared-review-rounds-for-every-reviewed-phase
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Every reviewed phase — the plan reviews of `b-`, `c-`, `d-` and the changeset reviews of `f-`,
`g-` — records its review rounds the same way, gives a fix round its previous round, and closes
under the same rules, with the number of rounds before the owner is asked set in
`cwf-project.json` — in a new wf-file format, v2.2, with a mechanical migration from v2.1. See
`a-task-plan.md` § Goal for the why and the owner's words.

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
"Reviewed phase" below means `b-`, `c-`, `d-` (plan phases) and `f-`, `g-` (exec phases): the
phases whose skill runs a review round. `a-`, `e-`, `h-`, `i-`, `j-` run none and are
unaffected. FR1–FR8 apply to tasks in wf-file format v2.2 (FR10); a v2.1 task keeps today's
rules. "Per family" means one plan phase and one exec phase, plus the FR8 case showing each
reviewed phase reaches the shared behaviour.

Every requirement below fails closed as NFR5 states; each restates only what is specific to it.

- **FR1 — Every review round is recorded the same way.** Every review round in every reviewed
  phase, an all-`no findings` round included, has a window with a start and an end, built and
  recorded the same way for plan and exec rounds, and leaves a round record (the glossary's
  `round record`, 302.2) naming that window. A phase file's identity leaves out only the lines
  the workflow itself writes: the review lines CwF records (heading, run key, `**State**:`,
  `Summary:`, `Report:`), the `Reviewers launched`/`Reviewers skipped` lines, the Review Anchor,
  and the `**Status**:` / `**Next Action**:` fields in the form the skills write them. Any other
  text, inside the review block or outside it, is content.
  *Acceptance*: per family, a round leaves a verifying record with a start and an end; a record
  moved to another task or phase does not verify; changing only the listed lines leaves the
  identity unchanged; free text added under a lens heading, or a non-skill value on the Next
  Action line, changes it.

- **FR2 — The reviewed version is kept until the retrospective.** The end a round reviewed — the
  glossary's `review end`, kept alive by a `cwfref` (302.1) — is kept the same way for plan and
  exec rounds, committed or not, and removed by the sweep that removes a task's `cwfref`s once
  its retrospective has finished (302.5); after that, `git gc` may delete it.
  *Acceptance*: after a round on an uncommitted plan and on an uncommitted exec changeset, the
  next round retrieves the reviewed end; after the sweep, no ref keeps either.

- **FR3 — A fix round sees its previous round, in every reviewed phase** (widens parent FR16).
  A fix round receives its previous round's per-lens report and the change since the end that
  round reviewed, whether or not anything is committed; plan and exec reviewers receive that
  change the same way. `none: first round` is claimed only when the phase has no round at all;
  a round that opened but recorded nothing usable makes the next round's inputs
  `not supplied: <why>`. In v2.2 every disposition field is written `<state>: <why>`, with no
  em dash; v2.1 tasks keep today's wording.
  *Acceptance*: per family, with two rounds and nothing committed, the third round's inputs name
  round 2's reports and the change from round 2's end; with no round, `none`; with an
  unverifiable record, a missing end, or an interrupted round, `not supplied`; no v2.2
  disposition contains an em dash.

- **FR4 — An edit after the last round blocks closure, in every reviewed phase** (widens parent
  FR8/FR14). A reviewed phase does not close while its content (FR1's identity) differs from
  what its latest round reviewed, until a further round reviews the difference or the owner
  waives it.
  *Acceptance*: per family, an edit after the round refuses; a further round clears it; the
  skill's own closing edits (recording the round, Status, Next Action, Review Anchor) do not
  refuse.

- **FR5 — Every finding is resolved before closure, in every reviewed phase** (widens parent
  FR15 to `b-`, `c-`, `f-`). "Resolved" keeps parent FR15's meaning: backlogged, fixed and
  reviewed by a later round, or answered by the owner (waive, or re-review). A raised question
  without an owner answer, and a fix not yet reviewed, are not resolution. The owner's answers
  are taken only through the prompting owner route.
  *Acceptance*: per family, a finding with no resolution refuses; all-backlogged closes with no
  question; a raised finding refuses until the owner answers; a waiver clears it.

- **FR6 — The round limit is configurable** (replaces parent FR15's fixed two rounds). After N
  rounds in a phase, another round opens only at the owner's choice, and each owner choice opens
  one more round. N is set in `cwf-project.json` through its existing per-phase settings block
  and checked by its existing config validation — no second per-phase scheme, no second
  validator: one value for every reviewed phase, and optionally a per-phase value overriding it.
  With neither set, N is 3. **This loosens today's stop**, which asks before a third round; the
  tests asserting the two-round stop change on purpose. A value that is not a positive integer
  (a string such as `"3"` included), a per-phase key for a phase that is not reviewed, or an
  unreadable settings file is reported naming the key, and no round opens until it is fixed. A
  round that opened, whatever its record's state, counts towards N.
  *Acceptance*: unset → a fourth round needs the owner, a third does not; a global 2 → a third
  needs the owner; a per-phase value overrides the global for that phase only; each invalid case
  above is reported by key and blocks the round, first included; an owner choice opens exactly
  one round.

- **FR7 — v2.1 tasks keep today's rules until migrated.** A task in wf-file format v2.1 — 302,
  its subtasks and this task among them — is read, gated, resumed and closed exactly as before
  this task, apart from FR12's deprecation warning, until a CwF upgrade migrates it (FR11).
  Records written before this task (round records, resolution flags, owner records) read as
  they did.
  *Acceptance*: replayed on 302.2–302.5's preserved rounds and phases, each reads and closes as
  before; a v2.1 `b-` with a review block and no round record closes as today.

- **FR8 — Every reviewed phase runs the same steps.** In a v2.2 task the skill of every reviewed
  phase runs the same review sequence, including the resolve-then-follow-`control` step, and
  `control` gives the same answer for the same state in every reviewed phase.
  *Acceptance*: each reviewed phase's skill carries the resolution step and the `control`
  follow-up; `control` returns `ask-user` with the owner choice for an unresolved finding in each
  of the five phases.

- **FR9 — The archived chore plan is removed.** `refs/archive/302.6-chore` (the deleted chore's
  plan, kept as source material) is deleted in this task's `i-`, which confirms it no longer
  resolves.
  *Acceptance*: `git show-ref --verify refs/archive/302.6-chore` fails at `i-`.

- **FR10 — Wf-file format v2.2.** CwF generates only its current format: a new top-level task
  is created in v2.2, and a new subtask takes its parent's version, so a task tree has one
  version, fixed when its top-level task is created. Creating a subtask under a parent whose
  version is not the current one is refused, naming both versions: format upgrades happen
  between top-level tasks, never inside an open tree (owner, 2026-10-13). The version is the
  existing `**Template Version**` header, extended to `2.2`; v2.2 is never inferred from file
  names. A task whose phase files disagree on version is refused with a named reason, never read
  under another version's rules. A header that differs from the version its tree was created
  with, checked against history a file edit cannot change, is reported by `cwf-manage validate`,
  as recorded phase sets are (owner, 2026-10-13): status calls stay cheap and history checks
  stay in `validate`. v1.0/v2.0 detection is unchanged.
  v2.2 has its own version vocabulary, so a v2.2 task's recorded phase set and type are
  well-formed. In a v2.2 task, plan and exec phase files record their reviews in one
  review-block format, and its headings and fields contain no em dash.
  *Acceptance*: a new top-level task is v2.2 and its plan and exec phase files carry the same
  block format; a new subtask of a v2.2 task is v2.2; creating a subtask under a v2.1 parent
  once the current format is v2.2 is refused; a task with mixed versions is refused naming the
  files; a committed task whose headers were all lowered to 2.1 is reported by `cwf-manage
  validate`; a v2.2 task's phase set
  is well-formed and `cwf-manage validate` is clean.

- **FR11 — A CwF upgrade migrates v2.1 tasks to v2.2, deterministically where it can.** The
  migration is a step of a CwF upgrade, run by the agent (owner, 2026-10-13). Every deterministic
  part is code; the code lists what it cannot decide as judgement items, and the agent resolves
  only those.
  - **Scope**: every v2.1 task by default, finished ones included, so the v2.1 path can be
    dropped (FR12); a task left unmigrated is a stated exception.
  - **Code does**: the version headers; each review block rewritten into the v2.2 format,
    keeping every state, summary and report pointer; owner records and earlier round records
    rewritten into v2.2 form and **re-sealed**, each listed with its file, old digest and new
    digest; a field that was never recorded becomes fixed, self-documenting text rather than an
    invented value; for each Finished reviewed phase that ran rounds without a v2.2 record, a
    blank record with the fixed fields `this record intentionally blank` and
    `reason v2.2 migration backfill`, bound to its task and phase. Skipped, Cancelled and
    not-started phases get no blank record.
  - **Judgement items**: anything the code cannot decide (a phase In Progress, Testing or
    Blocked; text it cannot classify; a phase the closure gate refuses) is listed with its file,
    what was found and the options, and nothing is written for that tree until every item is
    resolved. The agent resolves each, writing a one-line reason into the migration record, and
    never edits a record or a review state. Resolved items stay in the record with their
    reasons.
  - **Records that fail their check** are never repaired or re-sealed as valid: code replaces
    them with fixed text, `this record could not be verified`, which grants nothing. Only records
    that verify at HEAD are re-sealed, and the set of owner records is the same before and after.
  - **Permission**: the write mode is not pre-approved; running it prompts the owner once per run
    (owner, 2026-10-13).
  - **Recorded in git in steps**: the code's changes and the migration record in one commit, the
    agent's judgement edits in separate commit(s), so the deterministic part can be told from
    the judgement part; the upgrading top-level task's retrospective squashes them.
  - **Migrated rounds**: every reviewed phase that ran rounds gets a fixed-text migrated-rounds
    record, `rounds before this were migrated from v2.1` with `reason v2.2 migration backfill`
    (owner, 2026-10-13), naming the runs it covers. Those runs do not count towards the v2.2
    round limit; a later real round, when a migrated phase is reopened, is that phase's first
    v2.2 round, and the migrated history stays valid beside it. Migrated-rounds and blank records
    are matched exactly and grant nothing; one not added by its tree's migration is reported by
    `cwf-manage validate`.
  - **Report mode** writes only the migration record, listing every judgement item with a line
    for the agent's reason; the write mode keeps those reasons. Before writing, the write mode
    re-applies the closure gate to every reviewed phase it will migrate as finished, and lists
    any it refuses as a judgement item.
  - **Older formats**: v1.0/v2.0 tasks inside a v2.1 tree are left unchanged and listed; task 303
    decides them.
  - **Re-runs**: an interrupted migration completes on re-run; a task already v2.2 is left
    unchanged with a plain message; a refusal before any write leaves the tree byte-identical.
  - **This task builds and tests the migration**; running it on this repository is task 303
    (`BACKLOG.md` UID `O7ezr1E_MNIJkfVYvw1klQ`), which also decides whether v1.0/v2.0 tasks are
    migrated.
  *Acceptance*: on fixtures, a v2.1 task tree migrates with no judgement items and reads under
  v2.2; review blocks keep their states, summaries and pointers; every owner record and earlier
  round record is re-sealed, listed and verifies; Finished phases show their blank records as
  written; a not-started phase's first v2.2 round is `none: first round`; a phase In Progress
  produces a judgement item, not a silent conversion; mechanical and judgement changes land in
  separate commits; an interrupted run completes on re-run; a second run changes nothing; a
  dry run over a copy of this repository completes and lists its judgement items.

- **FR12 — The v2.1 path is deprecated.** Reading, gating or writing a v2.1 task still works but
  warns, once per run, that v2.1 is deprecated and will be removed in the next large release,
  naming the migration. The removal itself is not this task.
  *Acceptance*: an operation on a v2.1 task prints the deprecation warning once and otherwise
  behaves as before.

### User Stories
- **As the maintainer** I want a design or requirements fix round to see what the previous
  round said and what I changed since, so that reviewers stop re-judging settled findings.
- **As the maintainer** I want one rule set and one review record for every review, so that I
  learn one set of steps and one gate.
- **As the maintainer** I want to set how many rounds run before I am asked, globally or per
  phase, so that the stop suits the phase.
- **As the maintainer** I want to move an older task to the new format without it pretending to
  history it never recorded.

## Non-Functional Requirements
### Performance (NFR1)
- Recording and keeping a round adds no step a user waits on that is noticeable beside the
  review agents themselves (seconds, not minutes, on this repository).

### Usability (NFR2)
- Every refusal and every `not supplied: <why>` names its cause in plain words and what it
  affects; no CwF-internal jargon.
- The same state reads the same in every reviewed phase.
- When the round limit stops a phase, the message states the N in force and the key that set it.

### Maintainability (NFR3)
- One implementation for recording, keeping and gating v2.2 rounds; the plan-only and
  exec-only paths it replaces serve v2.1 tasks only, are deprecated (FR12) and are not
  extended. The aim is a way out of permanent backward compatibility.

### Security (NFR4)
- A run key is constructed from a verified record, never taken from a wf file's text.
- The owner's answers stay on the unseeded, prompting route; the author's flag helper may stay
  seeded (parent D-J).
- Kept versions stay inside this repository's object store and are reachable only through this
  task's own refs; nothing is pushed.
- A blank migration record grants nothing: it never satisfies a gate and never counts as a
  review.
- A v2.2 task never silently falls back to the v2.1 rules: mixed version headers are refused on
  every call, and a lowered header is reported by `cwf-manage validate` (FR10).
- The migration is open to audit: every re-sealed record is listed with its old and new digest,
  every judgement item with its reason, and the code's changes and the agent's judgement edits
  are separate commits (FR11). A re-seal outside the migration is detectable from that list
  and the commits, not prevented (see the accepted risks below).
- **Accepted risks, stated** (single-developer scope; in-repo controls detect, they do not
  prevent):
  - The round limit is a setting an agent can edit to postpone the owner's choice. A change to
    `cwf-project.json` is shown to reviewers in the window it falls in. NFR2's message naming N
    and its key is the control.
  - Deleting round directories lowers the count. Round records are staged as they are written,
    so a deletion shows in `git status` and in the checkpoint diff.
  - A changed version header, and a migrated-rounds or blank record written by hand (which could
    name a real v2.2 run to stop it counting), are reported by
    `cwf-manage validate` from history, not refused on every call; before a task's first
    commit there is no history to check against, and the `a-` checkpoint diff shows any edit.
  - Record digests are unkeyed: the migration's listed old and new digests and its separate
    commits are how a re-seal is checked, not a cryptographic guarantee.

### Reliability (NFR5)
- Fail closed, stated once for every requirement above: every unreadable, unverifiable or
  missing input produces a named refusal or a `not supplied: <why>`, never a first round and
  never clean. A record that does not verify denies, never grants: it never narrows a review
  window and never satisfies a gate.
- A damaged record, or a round that opened and recorded nothing usable, counts towards the
  round limit, so damage pushes towards asking the owner; the only exception is a run named in
  its phase's migrated-rounds record (FR11).

## Constraints
- Perl core only; `git … -z`; arguments to git in list form.
- Hash-recorded files refresh in the commit that changes them.
- Never merge, tag or release. Whether v2.2 makes the release a major one is the owner's call at
  tagging.
- Amends parent `b-` FR8, FR14, FR15, FR16 and parent `c-` D-E, D-I, D-J, D-K for v2.2 tasks.
  The amendments are recorded here and in this task's `c-`, and written into the parent's
  `a-`–`e-` through their skills, reviewed in this task's own review round (owner, 2026-10-13);
  the parent itself stays v2.1 (FR7). Running the upgrade on this repository is task 303.
- Builds on 302.1–302.5 as merged.

## Decomposition Check
- [ ] **Time**: no — about three days of active work.
- [ ] **People**: no.
- [x] **Complexity**: yes — record and storage, inputs, gates, setting, format version,
      migration, skills.
- [ ] **Risk**: no isolable high-risk part.
- [x] **Independence**: partly — FR11's migration depends on FR10's format but nothing depends
      on it.

Two signals. Owner decision (2026-10-13): keep the migration in 302.6 for now, and move it to a
302.6.X subtask if 302.6 grows too big.

## Acceptance Criteria
- [ ] AC1: FR1–FR6 and FR8 acceptance cases pass per family in a v2.2 task, with FR8's case for
      each of the five reviewed phases.
- [ ] AC2: FR7 replay on 302.2–302.5's preserved rounds and phases: each reads and closes as
      before.
- [ ] AC3: FR10, FR11 and FR12 acceptance cases pass, including the dry run over a copy of this
      repository.
- [ ] AC4: `prove -rQ t/` passes and `cwf-manage validate` is clean.
- [ ] AC5: FR9 — the archive ref no longer resolves after `i-`.

## Plan Review — requirements

Plan revision reviewed: `9a1d968a2fb499cedaa2ca834539b7d5896c96f2`
Run key: `9a1d968a2fb4-1791872164`

### Improvements Review

**State**: findings

Summary: the fail-closed rule is stated four times and the uniformity requirement repeats the resolution and usability requirements; acceptance scope is inconsistent (per phase vs per family); the replay of pre-task records targets parent 302, which has none (they live in 302.2–302.5)

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/requirements/9a1d968a2fb4-1791872164/improvements.md`

### Misalignment Review

**State**: findings

Summary: round-limit setting should reuse the existing per-phase config block and its validator (which today rejects non-booleans); round record and kept-version lifetime already exist and should be named as what is widened, not rebuilt

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/requirements/9a1d968a2fb4-1791872164/misalignment.md`

### Robustness Review

**State**: findings

Summary: plan identity ignores skill-written status edits so closure could self-block; ACs test only one plan and one changeset phase and omit the shared-steps requirement; invalid round-limit config, no-record phases and interrupted rounds lack defined outcomes

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/requirements/9a1d968a2fb4-1791872164/robustness.md`

### Security Review

**State**: findings

Summary: plan identity mask risks widening to the whole review block, and the round limit that triggers the owner prompt can be raised, made invalid, or dodged by deleting records with no fail-safe rule

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/requirements/9a1d968a2fb4-1791872164/security.md`

### Best-Practice Review

**State**: no findings

Summary: requirements fail closed with named errors, derive trust only from verified records, and route decisions to the owner, consistent with the Perl error-handling and Claude Code security/skill guidance

## Plan Review — requirements

Plan revision reviewed: `90587e75730e7954a89f8dff3d85240508d67a05`
Run key: `90587e75730e-1791877923`

### Improvements Review

**State**: findings

Summary: the migration's acceptance case for a migrated phase's next round is unreachable for finished phases and would wrongly turn a not-started phase's first round into a shortfall; blank backfill records should be written for finished phases only

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/requirements/90587e75730e-1791877923/improvements.md`

### Misalignment Review

**State**: findings

Summary: v2.2 format requirement ignores the existing Template Version header and the format detector (which guesses from file names and would warn on every v2.2 task), and omits that the recorded phase set is only well-formed for versions with a vocabulary; the migration should follow the existing migrations directory pattern and shared writers

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/requirements/90587e75730e-1791877923/misalignment.md`

### Robustness Review

**State**: findings

Summary: the v2.1-to-v2.2 migration has no all-or-nothing or safe-rerun rule, so a migration that fails partway leaves a task with mixed file versions that the version check then refuses with no way back; mixed versions, Skipped/Cancelled/Blocked phases, tasks holding owner records, and new subtasks of a v2.1 parent lack defined outcomes or acceptance cases

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/requirements/90587e75730e-1791877923/robustness.md`

### Security Review

**State**: findings

Summary: a v2.2 task can drop to the weaker v2.1 rules by editing its model-editable version header, with no refusal or accepted-risk statement; the migration's route, whether it keeps existing review blocks, and where blank records are valid are unstated

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/302.6-feature-shared-review-rounds-for-every-reviewed-phase/plan-reviews/requirements/90587e75730e-1791877923/security.md`

### Best-Practice Review

**State**: no findings

Summary: the v2.2 format keeps v2.1 tasks working and adds an owner-run migration that refuses rather than guesses and invents no history; invalid config is refused with named errors — consistent with the versioning, Perl error-handling and Claude Code security guidance

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The FR/NFR set held through f- unchanged.

## Lessons Learned
Owner decisions recorded with the phase stopped them being re-opened later.
