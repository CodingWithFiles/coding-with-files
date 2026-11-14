# Baseline all validate deviation types - Requirements
**Task**: 307 (feature)

## Task Reference
- **Tracker ID**: internal-307
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/307-baseline-all-validate-deviation-types
- **Template Version**: 2.2
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Define functional and non-functional specifications for Baseline all validate deviation types.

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

## Context
Task 287 added the phase baseline: an owner-written, committed store
(`implementation-guide/phase-baseline.json`, written by the human-only
`cwf-manage update-phase-baseline`) that `cwf-manage validate` reads to stop printing
acknowledged warnings. It covers three kinds (off-set phase files, `no-templates`,
`root-commit`). A plain run prints `N warning(s) baselined (reported, not a violation);
--verbose lists them`, and `--verbose` applies no baseline at all. Everything else
validate reports as "reported, not a violation" prints in full on every run. The
matching and the record shape (`{kind, task, item}`, task a task-path, item one scalar)
live in the generic layer `CWF::WarningBaseline`; FR2's file subjects and multi-part
items widen that shape and its parse, rather than adding a parallel record type. On this
repository today a plain run prints the 28-task owner-approved-difference line, the
`not-committed` line for the in-flight task, and the baseline count line.

## Owner Decisions (carried from `a-task-plan.md` § Owner Decisions)
Restated verbatim, because each is a decision this phase executes:
- **OD1 — Approved differences are baselinable.** This reverses Task 287 b- P1, which
  made the owner-approved-difference line never baselinable. Its reason was the Task 286
  D6 control "every applied approval is listed on every validate run". The owner's
  reason for overriding it: the owner reads that line at every human stop, it is static
  noise, and a 29th approval is lost in a list of 28. A baseline prints only an approval
  that is not baselined, so a new one stands out, and the count line still leaves a
  trace on every run. The other leg of the approvals control is unchanged: an approval
  counts only once committed, so it is in a reviewable changeset.
- **OD2 — Scope: per-task shape/history lines, plus CONFIG and SECTION_REFS.**
  Baselinable: what Task 287 already allowed (off-set phase files, `no-templates`,
  `root-commit`); approved differences (OD1); the unrecorded phase-set,
  malformed type-header and unmigrated-tree counts; widened tasks; retired and renamed
  CONFIG keys; SECTION_REFS coverage notes.
  **Never baselinable, and this task must not make them so:**
  - every SECURITY line, including below-recorded-permission drift;
  - every approvals-store and baseline-store integrity line (stale, unreadable,
    uncommitted, naming no task);
  - the repo-wide "history not checked" lines;
  - `not-committed` (transient: it names the in-flight task and clears on commit);
  - any violation, and the exit status.

  **The cost of this scope, recorded for the owner (requirements review):** on this
  repository today none of the unrecorded, malformed-header, unmigrated, CONFIG or
  SECTION_REFS lines prints. Covering them means the three count-only Workflow reports
  and the SECTION_REFS unresolved-target count must report their items rather than a
  number, and an entry's subject must be able to be a repository file as well as a
  task (CONFIG and SECTION_REFS items have no task). The lines for the count-only kinds
  already name their own fix (`record-phase-sets`, `migrate-v2.1-to-v2.2`), and the
  renamed-key line is time-limited. The narrower alternative was approved differences
  plus the summary and `--verbose-baseline`, which removes every static line on this
  repository. The owner chose the wider scope at planning; the plan review is where to
  confirm it or narrow it.

## Terms
- **Static report line**: a "reported, not a violation" line whose every item is
  baselinable under OD2. `not-committed` is not static: it names the in-flight task,
  prints until that task is committed, and is never baselinable.

## Proposals for owner confirmation (at plan review)
- **P1 — `--verbose` keeps its meaning.** `--verbose` still applies no baseline,
  prints every warning with its extra detail, and lists what the baseline would cover
  (today's "N warning(s) baselined in <store>: …" line), as since Task 287.
  `--verbose-baseline` is the plain run with the listing: the baseline applied, deltas
  only, plus every covered item. That is why it is a second flag: `--verbose` cannot
  show which lines a plain run hides without also unhiding them. Reason for not
  changing `--verbose`: an existing flag's contract is outside the request.
  Alternative for the owner (requirements review): `--verbose` drops its listing and
  `--verbose-baseline` becomes the one place covered items are listed. That leaves one
  listing, but `--verbose` no longer answers "what would a plain run hide".
- **P2 — Keep the store and command names.** `phase-baseline.json` and
  `update-phase-baseline` keep their names although the store now also covers CONFIG
  and SECTION_REFS lines. Reason: the owner's deny rules name both, so a rename would
  silently drop that friction until the rules are updated, and renaming buys only a
  more accurate name. The glossary entry is widened instead.
- **P3 — One command, every kind.** `update-phase-baseline` keeps its shape (Task 287
  P3): no arguments; it makes the store match everything baselinable that is reported
  now, lists each add and drop, then writes. There is no per-kind selection.
- **P4 — Widened tasks need nothing.** OD2 names widened tasks, but their line prints
  only under `--verbose` (`cwf-manage`, `_phase_set_lines` returns before it otherwise),
  and `--verbose` applies no baseline, so there is nothing to cover. No requirement is
  written for them. Not a cut in effect; recorded so it is not mistaken for one.
- **P5 — Also never baselinable: validate's own fault lines.** The internal-error lines
  and the "baseline not applied" line are added to OD2's never-baselinable list. A
  baseline that could hide its own failure would make fail-open (NFR5) invisible.
- **P6 — Also never baselinable: a containment escape.** A SECTION_REFS unscanned file
  whose reason is "outside the repository" or "not a regular file" is never
  baselinable: it is the only report of a tracked doc or skill link resolving outside
  the repository, which is agent-loaded text outside the hashed tree, and a baselined
  one could be retargeted unseen. The other unscanned reasons (unreadable, unclosed
  fence, unscanned skill link) stay baselinable.

## Functional Requirements
### Core Features
- **FR1 — Every in-scope kind is baselinable.** Each kind listed as baselinable in OD2
  can be recorded by the update command and, once committed, is covered on a plain
  run.
- **FR2 — Per-item coverage.** An entry covers exactly one reported item. An entry's
  subject is a task-path or, for CONFIG and SECTION_REFS, a repository file. Each kind's
  item is fixed here, so that any change to what the line would say is a new,
  uncovered item:
  - approved difference: one task, the approved phase set, and the created-as type
    where the approval names one (a re-approval to a different set or type is new);
  - `no-templates`, `root-commit`, unrecorded phase set, malformed type header,
    unmigrated tree: one task;
  - off-set: one task and one file name (unchanged);
  - CONFIG retired key: one config file and one key;
  - CONFIG renamed key: one config file, one key, and whether the new key is also set;
  - SECTION_REFS unresolved target: one citing file and one target;
  - SECTION_REFS unscanned file: one file and the reason it was not scanned (the
    reason is new state: the source records none today); P6's reasons excluded.

  A report that today prints only a count reports its items so each can be covered. If
  design finds a kind's item cannot be both exact and printable, that is put to the
  owner as a scope decision; design does not drop the kind.
- **FR3 — Deltas print as today.** An uncovered item prints in the line it prints in
  today, with today's wording and a count of the uncovered items only. A line whose
  items are all covered is not printed. A count-only line (unrecorded, malformed
  header, unmigrated, unresolved target) names its uncovered items, so a delta can be
  traced to its item, but only when at least one item of its kind is covered, and at
  most 10 with "and N more". With no store, or no entry of that kind, the line is
  exactly today's.
- **FR4 — One summary line.** When any item is covered, a plain run prints exactly
  one line for all of them, across every kind, after the other report lines:
  `[CWF] validate: BASELINE - N item(s) baselined (reported, not a violation); view with --verbose-baseline`.
  It replaces Task 287's `validate: WORKFLOW - N warning(s) baselined (reported, not a
  violation); --verbose lists them`. It is the owner's wording ("X number of items are
  baselined; view with --verbose-baseline") in validate's report-line form; the owner
  approves the exact text at plan review. When nothing is covered, the line is not
  printed.
- **FR5 — `--verbose-baseline`, and the four flag combinations.**
  - plain: baseline applied; deltas; the summary line.
  - `--verbose-baseline`: as plain, then every covered item by kind, subject and item,
    with the store path.
  - `--verbose`: no baseline applied; every warning with its extra detail; the
    existing listing of what the baseline would cover (P1).
  - both: `--verbose` wins; output as `--verbose` alone.
- **FR6 — Stale entries.** An entry that matches no current item is reported as
  stale, with the remedy (run the update command), as Task 287 does for its kinds,
  and only when its source ran completely for that item. The "entries name no task
  (withheld)" line becomes "name no existing subject". Stale lines are not folded into
  the summary: each is a change to act on.
- **FR7 — The never-baselinable set is enforced.** A store naming any kind outside
  the baselinable set is refused as a whole, as today. No store content can hide a
  line from OD2's never-baselinable list or, if confirmed, P5's and P6's.
- **FR8 — Violations and exit status are untouched.** No baseline changes a
  violation, the violation count or the exit status.
- **FR9 — Existing stores keep working.** The committed store on this repository (5
  off-set entries, task-keyed) is read and applied unchanged after the change.
- **FR10 — Help text.** `cwf-manage help` documents `--verbose-baseline` and the
  widened scope of `update-phase-baseline`.
- **FR11 — Store changes always reach the reviewer.** Now that a baseline can hide an
  approval, every change to the baseline store or the approvals store is always present
  in the security changeset a reviewer sees, so an approval added and baselined in one
  commit is seen as a diff, not only as a count going up. No project exclusion rule or
  cap setting removes it. Both stores are located through the configured base-path,
  at both the window's start and its end, and a base-path change is itself present.
  The mechanism is design's; the changeset helper's never-excludable floor (which
  already keeps `cwf-project.json` in) is the precedent.
- **FR12 — The update refuses on a partial run.** `update-phase-baseline` refuses,
  writing nothing, when the source of any baselinable kind did not run to completion
  (as Task 287's command does for its sources), so an update never drops entries it
  could not see.
- **FR13 — Retiring a kind.** When CwF stops reporting a kind (the renamed-key line is
  time-limited), the kind stays declared, so a store holding its entries reports them
  stale rather than being refused as malformed. A retired kind's source counts as
  complete with no items: its entries are stale (counted, per NFR4), and the update
  command drops them rather than refusing (FR12).

### User Stories
- **As the** owner **I want** validate's plain output at a human stop to show only what
  changed since I last acknowledged it **so that** I can see a new deviation at a glance.
- **As the** owner **I want** to see every acknowledged deviation on request **so
  that** the baseline is auditable without editing or reading the store.

## Non-Functional Requirements
### Performance (NFR1)
- The baseline adds no git process beyond Task 287's single HEAD read of the store.

### Usability (NFR2)
- A plain run on this repository, once baselined, prints no static report line.
- `--verbose-baseline` names each covered item in the same terms its uncovered line
  uses, so it can be matched to the line it came from.
- The update command's listing names each add by kind, subject and item. A drop comes
  from the store, so it follows the stale-entry naming rule (NFR4).

### Maintainability (NFR3)
- One list of baselinable kinds, read by both the filter and the update command.
- If P1 stands, `--verbose` and `--verbose-baseline` list covered items through one
  rendering, so the two listings cannot drift.

### Security (NFR4)
- **The compliance record is extended.** The record of why the baseline complies with
  `hash-updates.md` § "What NOT to build" (Task 287 NFR4) is extended to each new kind:
  none is an integrity or tamper signal, every waiver is shown to a person before it is
  written, only the committed copy applies, the summary line leaves a trace on every
  run, and a store change is flagged at review (FR11).
- **The approvals control is amended, not removed.** The Task 286 D6 statement and
  the glossary's "phase-set approval" entry ("every applied approval is listed on every
  validate run") are updated to OD1's form: an applied approval is listed on every run
  unless baselined; baselined approvals are counted on every run and listed under
  `--verbose-baseline`.
- **Store text is never printed verbatim.** Output carries only values validate
  computed in this run, clamped as today. A stale entry is named only by its kind and
  its subject, and only when that subject exactly matches a subject (task, config file
  or citing file) its source computed in this run; otherwise it is counted. A store
  subject is never resolved against the filesystem. A stale entry's item (file name, key, target, reason,
  approved set) is never printed, since it can only have come from the store.

### Reliability (NFR5)
- **Fail open.** Any fault in reading, matching or rendering the baseline leaves
  every warning printing in full, with the existing "baseline not applied" line and a
  stderr reason. A fault never costs the SECURITY report or a violation.
- **Per-source loss.** A source validator (Workflow, the history check, Config,
  SectionRefs) that failed or was skipped costs coverage of its own kinds only, and
  reports its own failure as it does today. The other kinds stay covered.

## Constraints
- Perl, core modules only, macOS system Perl.
- Writing the baseline is human-only: the update command keeps its terminal guard, and
  only the committed copy at HEAD applies. Agents never write `phase-baseline.json` or
  `phase-set-approvals.json`, and never edit `.claude/settings.json`.
- A future change that removes a declared kind outright must ship with a migration of
  existing stores (recorded beside the kind allowlist; AC12).
- Acceptance on this repository needs the owner to run `update-phase-baseline` in a
  terminal and commit the store, on the task branch (an owner step inside the task).

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one mechanism with
  more kinds and a new output mode.
- [x] **Risk**: Are there high-risk components that need isolation? The
  never-baselinable boundary. It is contained by FR7 and its tests.
- [ ] **Independence**: Can parts be worked on separately? No: the kinds, the summary
  and the flag share the store and the report path.

One signal: no decomposition.

## Acceptance Criteria
- [ ] AC1 (FR1, FR3): for each baselinable kind, a test shows that a committed entry
  hides that item on a plain run, and that an uncovered item of the same kind still
  prints in today's line with the count of uncovered items only; with no store, every
  line is byte-identical to today's.
- [ ] AC2 (FR2, FR3): each of these prints as an uncovered item in its own line (a
  count-only line names it): a new task approved; a baselined task re-approved to a different phase set;
  a new off-set file in a baselined task; a new retired key in a baselined config file;
  a renamed key that now also sets the new key; a new unresolved citation in a
  baselined file; an unscanned file whose reason changed.
- [ ] AC3 (FR4): with covered items of two or more kinds, a plain run prints exactly
  one summary line, the FR4 text with the total, and not Task 287's count line; with
  none, no summary line.
- [ ] AC4 (FR5, P1): each of the four flag combinations prints what FR5 says for it.
- [ ] AC5 (FR6, FR12): an entry for an item that no longer occurs is reported stale
  with the remedy; an entry whose source did not run fully is not; the update command
  refuses, writing nothing, when any source did not run fully.
- [ ] AC6 (FR7, NFR4): for every line in OD2's never-baselinable list (SECURITY,
  approvals-store and baseline-store integrity, "history not checked",
  `not-committed`) and, if P5 and P6 are confirmed, theirs (internal-error, "baseline
  not applied", outside-repository and not-a-regular-file unscanned files), a store
  naming it is refused as a whole and every warning prints.
- [ ] AC7 (FR8): with every warning covered and a violation present, the violation
  prints and the exit status is 1; with no violation, the exit status is 0 and
  `validate: OK` prints.
- [ ] AC8 (NFR4): a stale entry whose subject does not exist and whose text is shaped
  like an instruction is counted, not printed; so is one whose subject is an existing
  file outside the repository, or one its source never reported; a stale entry with a
  computed subject and an instruction-shaped item prints its kind and subject only;
  the update command's drop of such an entry prints its kind and subject only.
- [ ] AC9 (NFR5): a fault injected into the baseline path leaves every warning printed
  and the "not applied" line shown; a failed source prints its own kinds in full and
  leaves the other kinds covered.
- [ ] AC10 (FR9): this repository's committed store is applied unchanged, and
  `t/warning-baseline.t` still passes on task-keyed records.
- [ ] AC11 (owner, on the task branch): after the owner runs `update-phase-baseline`
  and commits the store, a plain validate prints no approved-difference line and no
  other static report line; it prints the summary line and, while Task 307 is
  uncommitted work, the `not-committed` line.
- [ ] AC12 (FR10, FR11, NFR4): these match the new behaviour: help text; the glossary's
  "phase baseline" and "phase-set approval" entries; the approvals-control statement in
  `cwf-manage` above `cmd_approve_phase_set`; `hash-updates.md` § "What NOT to build"
  (which says the update command never covers an approvals line); the NEVER-add comment
  above the kind allowlist in `.cwf/lib/CWF/PhaseBaseline.pm` (gaining the
  remove-a-kind migration rule); the caller-contract comment in
  `.cwf/lib/CWF/WarningBaseline.pm` ("never declare an integrity, security or
  approvals kind"), reworded to OD1's form; and whichever security-changeset artefact
  realises FR11. Tests show a store change is present in the changeset when a project
  exclusion rule matches it, with a non-default base-path, over the cap, and when the
  base-path moves in the window.
- [ ] AC13 (FR13): a store holding an entry of a kind CwF no longer reports is
  applied, that entry is reported stale, and the update command succeeds and drops it.

## Review: requirements

Run key: `9b3e4393d166-1794656066`

### Best-Practice Review

**State**: findings

Summary: the refusal test for validate's own fault lines is unconditional while enforcing them is conditional on the owner confirming; store-change marking under a moved base-path or the cap is untested; the migration rule for removing a kind binds future work and cannot be verified here

Report: `implementation-guide/307-feature-baseline-all-validate-deviation-types/plan-reviews/requirements/9b3e4393d166-1794656066/best-practice.md`

### Improvements Review

**State**: findings

Summary: the requirement to mark baseline and approval store changes in the review changeset could reuse the changeset helper's existing never-excludable floor instead of adding a new mark record

Report: `implementation-guide/307-feature-baseline-all-validate-deviation-types/plan-reviews/requirements/9b3e4393d166-1794656066/improvements.md`

### Misalignment Review

**State**: findings

Summary: plan never names the generic warning-baseline module whose task-only record shape it widens, and that module's stated contract forbidding approvals kinds is missing from the list of texts to update

Report: `implementation-guide/307-feature-baseline-all-validate-deviation-types/plan-reviews/requirements/9b3e4393d166-1794656066/misalignment.md`

### Robustness Review

**State**: findings

Summary: a retired kind has no source, so the stale and partial-run rules could leave its entries never stale or make every later baseline update refuse; store-change marking misses a store moved by a base-path change; one acceptance criterion wrongly calls every delta a count-only line

Report: `implementation-guide/307-feature-baseline-all-validate-deviation-types/plan-reviews/requirements/9b3e4393d166-1794656066/robustness.md`

### Security Review

**State**: findings

Summary: baselining the "not fully scanned" section-citation note would hide a tracked doc or skill link that resolves outside the repository, keyed without its destination so a retarget stays hidden; the plan never says whether a containment escape is a tamper signal

Report: `implementation-guide/307-feature-baseline-all-validate-deviation-types/plan-reviews/requirements/9b3e4393d166-1794656066/security.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
None beyond j-.
