# Release prep for v2.0 - Requirements
**Task**: 308 (feature)

## Task Reference
- **Tracker ID**: internal-308
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/308-release-prep-for-v20
- **Template Version**: 2.2
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define what "ready for the `v2.0.x` release" means: v2.0 task-format support removed
with v2.0 tasks refused, the format statements corrected, the Task 306 terminology
applied, and the docs swept against Tasks 301–308. Carried from `a-task-plan.md`
§ Goal, restated because each is a prohibition or a decision:
- **Do not remove the Task 306 old-name aliases.** They stay one more release.
- **Do not write a v2.0 → v2.1 migration.** v2.0 tasks are detected and refused.
- **Do not tag, push tags, create a release or merge to `main`.**

**Owner decisions taken at requirements review (2026-11-14):**
- The v1.0 → v2.0 migration pair is removed in this task (FR2).
- The last release that reads v2.0 tasks is **`v1.1.307`**, which the owner tags on
  `b141fc40` (this task's baseline) before this task merges. The refusal names it.

**Terms** (glossary § "format version and layout version"): *layout version* is the
file-name set and phase set; *format version* is the `Template Version` header. A
**v2.0 task** here means a task whose phase files are in the v2.0 **layout** (the
eight-file `a-plan.md` … `h-retrospective.md` set), as FR3 pins it.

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
- **FR1 — No live v2.0 support.** No CwF command reads, routes, creates, inherits
  from, aggregates or migrates a task in the v2.0 layout. Code, helpers, docs and
  tests that exist only for that are removed. Two exceptions stay: the v2.0 name
  mapping history reads need (FR4) and the detection the refusal needs (FR3).
  The `-v2.1`-suffixed helpers keep their names: adopters' settings grant them by
  name, so renaming them is an external-contract change (`design-alignment.md` §4)
  this release does not need. Whether the version router survives as the detection
  point or collapses is a design decision.
  - *Acceptance*: the full list of names to remove is recorded in `c-design-plan.md`
    before `f-` begins; the removal audit in `docs/conventions/design-alignment.md` §3
    (repo grep, templates and symlinks, validate, output artefacts) is clean for each
    name on that list; removed hashed files are gone from
    `.cwf/security/script-hashes.json`.
- **FR2 — The v1.0 → v2.0 migration is removed** (owner decision, above). Its only
  output is a v2.0 task, which nothing reads after FR1. In scope:
  `.cwf/scripts/migrate-v1-to-v2.sh`, `.cwf/scripts/rollback-migration.sh`,
  `.cwf/docs/migration.md` and the committed `.cwf/migration-backup/` state.
  - *Acceptance*: as FR1, for these names.
- **FR3 — A v2.0 task is refused, by name.** A command that meets a v2.0 task says
  the task uses the old file names CwF no longer reads, and that `v1.1.307` is the
  last release that reads them. Every refusing command prints the same message. It
  does not report the task as missing, as v2.1, or as an unknown format, and does not
  crash. From the existing broken-task-tree refusal (glossary § "broken task tree")
  it takes only the shape: one detection point, one message, and callers that keep
  their own posture. It does **not** take that refusal's behaviour: it never stops a
  whole sweep, never uses exit 65 or the `BROKEN TASK TREE` banner or its repair
  advice, and is never treated as a breach by the code that handles broken trees.
  - **What counts as a v2.0 task**: one the format detector at `b141fc40` reads as
    layout 2.0. Its verdict on every FR3 fixture is recorded in `e-testing-plan.md`
    before code changes, and those verdicts are the definition. So v2.1 names win when
    both sets are present, and the detector's existing refusals (e.g.
    `format-version-mismatch`) keep precedence. A task with no v2.0 evidence (for
    instance a v2.1 task missing its `a-` and `f-` files) keeps its current treatment
    and is never called v2.0.
  - **Three tiers**, matching how validate already reports unmigrated tasks:
    - *A command naming one task* (task resolution and everything that goes through
      it: `context-manager hierarchy`/`inheritance`, `workflow-manager control`,
      `task-stack` push, and the phase skills, which call these): refuses with the
      message on stderr and one documented non-zero exit code, not 65.
    - *A whole-project sweep* (`status`, `cwf-manage validate`, the v2.1 → v2.2
      migration's listing): reports each v2.0 task as unsupported, carries on with the
      others, and exits as it would without them. JSON output stays well-formed and
      marks the task unsupported. `validate` reports it as "reported, not a
      violation".
    - *A hook*: every hook (and the `post-checkout` task-stack githook) that resolves
      a task, i.e. the same set that handles a broken task tree today. A hook never
      blocks an action that does not write a v2.0 task's phase files: a v2.0 sibling
      of the task in use, or a v2.0 task on top of `.cwf/task-stack`, costs at most a
      one-line notice and the hook carries on as if there were no current task. A
      write to a v2.0 task's phase files is denied by the planning-write guard with
      the one message.
  - **Mixed hierarchies**: a v2.0 subtask under a v2.1/v2.2 parent is refused alone;
    the parent is unaffected. A v2.1/v2.2 subtask under a v2.0 parent runs without
    inherited parent context: the notice goes to stderr, the exit stays 0, and JSON
    output marks the parent unsupported.
  - *Acceptance*: (a) over fixtures for every case above (single v2.0 task, mixed
    tree, damaged v2.1, both name sets, both mixed-hierarchy directions), the refusal
    path returns the stated result and the one message; (b) each named command, run
    over the single v2.0 fixture, prints the message and exits with the documented
    code; (c) each hook in the tier, with a v2.0 task on the task stack and with a
    v2.0 sibling of a v2.2 task in use, does not deny; a write to a v2.2 task under
    `enforce` with a v2.0 sibling present is allowed; a write to the v2.0 task's
    phase files is denied with the message.
- **FR4 — Historical reads keep working.** Anything that reads past commits (phase-set
  history) still recognises the v2.0 file names in history. Refusal applies to a task
  as it is now, not to its history.
  - *Acceptance*: phase-set history over a fixture task whose first commit used
    `a-plan.md` returns the value captured at the baseline commit `b141fc40`, recorded
    in `e-testing-plan.md` before any code changes.
- **FR5 — Adopter settings carry no grant for a missing CwF script.** After
  `cwf-manage update`, an adopter's merged Claude settings hold no CwF-owned allow
  entry or hook registration that points at a CwF script path which does not exist, and
  the update reports each one it removed. This is Task 239's existing rule for hooks,
  extended to command helpers. A CwF-owned entry is one in the exact shape the merge
  itself writes; any other entry, including an adopter's own that mentions the same
  path, is left alone.
  - *Acceptance*: the merge over settings holding the `context-inheritance-v2.0` and
    `status-aggregator-v2.0` `Bash(…:*)` grants removes both and reports each; over
    settings without them it succeeds and reports nothing removed; an adopter entry
    naming the same path in another shape is left unchanged.
- **FR6 — Format statements are true.** Every top-level doc (`README.md`, `INSTALL.md`,
  `DESIGN.md`, `CWF-PROJECT-SPEC.md`, `CLAUDE.md`, `COMMANDS.md`) and every installed
  doc under `.cwf/docs/` that states a version says, in glossary terms: format v2.2
  current; format v2.1 deprecated (migrate with the v2.1 → v2.2 tool); the v2.0 layout
  unsupported, last read by `v1.1.307`. None says a removal is still to come that this
  task has done.
  - *Acceptance*: a fixed search of those docs for `v2.1`, `2.1`, `v2.0`, `a-plan.md`
    and "deprecated" finds no statement contrary to the above; the search, its hits
    and each hit's disposition are recorded in `g-testing-exec.md`.
- **FR7 — Task 306 terminology.** Those same docs say "phase" / "phase files" where
  Task 306 settled them, and do not call a task's phase files a "tree" or "task tree".
  Glossary terms are used; none is coined. `INSTALL.md` § "Format v2.2: migrating task
  trees" is the known instance.
  - *Acceptance*: a fixed search of those docs for "task tree", "trees" and "workflow
    step" finds only uses the glossary permits: the Task 306 alias names; "task tree"
    meaning the hierarchy of tasks, including the glossary term "broken task tree"
    and its runtime banner; and "tree" meaning a directory hierarchy. The search, its
    hits and each hit's disposition are recorded in `g-testing-exec.md`.
- **FR8 — Docs sweep.** The same docs, plus `docs/conventions/design-alignment.md`,
  name no command, flag, config key or helper that does not exist after this task,
  and every table that lists commands or task types matches the tooling. The Task 306
  aliases are not stale: where a doc names one, it names it as the deprecated alias,
  and `design-alignment.md` §4 records that they stay for one release past `v2.0.x`
  (owner decision) rather than "the next minor".
  - *Acceptance*: the command, flag and helper names in those docs, extracted and
    compared against `cwf-manage help`, the `.cwf/scripts/` listing, the config keys
    `CWF-PROJECT-SPEC.md` defines and the per-type symlink sets, have no unmatched
    entry; the comparison and its result are recorded in `g-testing-exec.md`.

### User Stories
- **As an** adopter with old v2.0 tasks **I want** CwF to tell me those tasks are no
  longer read and which release still reads them **so that** I am not left guessing
  why they vanished from `status`.
- **As a** new user reading the README and INSTALL **I want** the format and command
  statements to match the tooling **so that** I trust the rest of the docs.

## Non-Functional Requirements
### Performance (NFR1)
- None specific: the change removes work and adds no new kind of check.

### Usability (NFR2)
- The refusal (FR3) says what to do (keep the task as history, or read it with
  `v1.1.307`), and uses no term that is not in `.cwf/docs/glossary.md` or plain
  English.

### Maintainability (NFR3)
- Covered by FR1 and its two exceptions; nothing further.

### Security (NFR4)
- Covered by FR1 (hash entries, and this repo's settings via the §3 audit's grep),
  FR5 (adopter settings) and the `cwf-manage validate` gate; nothing further.

### Reliability (NFR5)
- Tests for shared v2.1/v2.2 paths that used v2.0 fixtures are kept with v2.1/v2.2
  fixtures, not deleted. The list of tests using v2.0 fixtures at `b141fc40` is
  recorded in `e-testing-plan.md` before `f-`.
- An upgrade of an install holding v2.0 tasks completes and leaves those tasks'
  files unchanged.

## Constraints
- No v2.0 → v2.1 migration (owner decision). No alias removal (owner decision).
- v1.0 handling other than the FR2 pair is out of scope: v1.0 is already unroutable.
  **Checked fact (2026-11-14)**: of the 17 sibling installs under `~/repo/`, one v1.0
  task exists (ultra-code-agent task 1); it is unread today, and this task does not
  change that.
- **Assumption**: `v1.1.307` exists on `b141fc40`. It is the owner's tag to create;
  this task only names it, and checks it (AC12).
- A sweep finding that needs more than a doc edit is put to the owner as
  fold-in-or-backlog, never deferred silently.
- Core Perl only; linear history; no tagging, releasing or merging to `main`.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Borderline: code removal (FR1–FR5) and
      three doc concerns (FR6–FR8).
- [ ] **Risk**: High-risk components needing isolation? No; the suite gates it.
- [ ] **Independence**: Can parts be worked on separately? The sweep must follow the
      removal.

One signal; no decomposition.

## Acceptance Criteria
- [ ] AC1: FR1 — §3 removal audit clean for every name on the c- list.
- [ ] AC2: FR2 — §3 removal audit clean for the v1 → v2.0 migration pair.
- [ ] AC3: FR3 — (a) the refusal path over every fixture case, (b) each named
      command, and (c) each hook over the task-stack and sibling cases, behave as
      stated.
- [ ] AC4: FR4 — phase-set history over the `a-plan.md`-era fixture equals the
      baseline value.
- [ ] AC5: FR5 — the merge removes and reports both v2.0 grants, reports nothing when
      they are absent, and leaves a non-CwF entry alone.
- [ ] AC6: FR6 — the version-statement search finds nothing contrary, recorded in g-.
- [ ] AC7: FR7 — the terminology search finds only permitted uses, recorded in g-.
- [ ] AC8: FR8 — the name comparison has no unmatched entry, recorded in g-.
- [ ] AC9: NFR5 — every test on the e- list is either re-fixtured or recorded as
      v2.0-only and removed under FR1.
- [ ] AC10: NFR5 — an upgrade of a fixture install holding a v2.0 task exits 0 and
      leaves that task's files byte-identical.
- [ ] AC11: NFR2 — the refusal message uses only glossary terms and plain English,
      names `v1.1.307`, and offers both options (keep as history; read with
      `v1.1.307`).
- [ ] AC12: Constraint — before merge, `git rev-parse v1.1.307^{commit}` equals
      `b141fc40…`; an owner step at g-, recorded there.

## Review: requirements

Run key: `3e5e05a814db-1794674888`

### Improvements Review

**State**: findings

Summary: the security NFR and its acceptance criterion repeat checks already made by the removal audit, the adopter-settings requirement and the validate gate

Report: `implementation-guide/308-feature-release-prep-for-v20/plan-reviews/requirements/3e5e05a814db-1794674888/improvements.md`

### Misalignment Review

**State**: no findings

Summary: v2.0 removal requirements now reuse the existing format detector, broken-task-tree refusal, removal audit and hook-pruning settings rule; alias-period convention update and glossary-safe terminology sweep are required

### Robustness Review

**State**: findings

Summary: the refusal is modelled on the broken-task-tree stop, which aborts whole sweeps, makes the write guard deny and exits 65 with repair advice that does not apply, contradicting the carry-on tiers; the hook tier names two hooks and is never tested with a v2.0 task on the task stack or as a sibling of the task in use

Report: `implementation-guide/308-feature-release-prep-for-v20/plan-reviews/requirements/3e5e05a814db-1794674888/robustness.md`

### Security Review

**State**: no findings

Summary: stale prompt-free grants for removed helpers are now cleared using the existing missing-script rule, which works because update deletes removed files; the v2.0 refusal keeps the planning-write guard denying, as for a broken task tree; no new attack surface

### Best-Practice Review

**State**: findings

Summary: v2.0-task definition anchored to detector behaviour that this task changes; hook refusal condition and expected result undefined; kept-tests reliability need has no check or baseline list; settings-cleanup and refusal-wording needs only partly tested; v1.0 out-of-scope rests on an unmarked, unchecked assumption

Report: `implementation-guide/308-feature-release-prep-for-v20/plan-reviews/requirements/3e5e05a814db-1794674888/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
