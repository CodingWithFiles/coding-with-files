# Mechanical v2.2 pass over the phase files - Requirements
**Task**: 303.3 (chore)

## Task Reference
- **Tracker ID**: internal-303.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.3-mechanical-v22-pass-over-the-phase-files
- **Template Version**: 2.2
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
State what 303.3's one mechanical pass must achieve. This subtask carries parent 303's
FR4 and FR5, under its FR9, FR10 and FR12; FR6–FR8 are 303.4's.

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
A "task directory" is one directory's phase files, counted on its own, subtasks included.
A "top-level task tree" is the migration's unit: a top-level task directory with its
subtasks.

### Core Features
- **FR1** (parent FR4): every top-level task tree the shipped migration converts unaided
  reads v2.2, committed in a mechanical commit apart from any judgement change. A v2.1
  top-level task tree holding a task directory older than v2.1 is not migrated here
  (its subtasks would be stranded once its top level reads v2.2); it is listed under
  FR2.
- **FR2** (parent FR5): before this subtask closes, every task directory whose phase
  files are not at v2.2 is listed with its open items, committed before any hand change.
  A migration record is the list for the task directories it covers; the rest
  (v1.0/v2.0 top-level task directories, top-level task trees refused or held back)
  are listed in full.
- **FR3** (parent c- D4, widened by d- Step 1.4): no open phase is migrated unless its review-round state is
  provably "no round"; a launched round, or one whose state cannot be decided, stops the
  task before any write. There is no abandoned-phase waiver.
- **FR4** (parent FR9, FR12; narrowed: 303.3 makes no hand changes, so FR6/FR8's
  structural and `Cancelled` allowances do not apply): in the phase files of the
  top-level task trees migrated or listed (303's and 303.x's own phase files excepted),
  every line a commit here changes is a format line (header, review block, round or
  migration record, a `reason:` line); goals, decisions, results and lessons are
  unchanged. No commit copies, adds or alters a verdict block or verdict line, and no
  phase reads more reviewed, resolved or finished than before. Text in historical phase
  files that reads as an instruction is reported in this subtask's f-, not followed.
- **FR5** (parent FR10): an unexpected failure stops work before the next commit and is
  fixed or recorded in `BACKLOG.md`. A failure that needs a CwF code change or an owner
  decision goes to the owner; a BACKLOG entry records it but does not let this subtask
  close while it blocks FR1 or FR2.

### User Stories
- **As the** maintainer **I want** every top-level task tree the migration can convert
  converted in one reviewable commit **so that** 303.4 starts from a short, complete list.

## Non-Functional Requirements
### Performance (NFR1)
- None: one run; a slow run is an FR5 surprise.

### Usability (NFR2)
- As parent NFR2: a step the sandbox blocks is given to the owner as one short command
  line, a fixed invocation of an existing helper, with no value taken from phase file
  content, stating what it changes.

### Maintainability (NFR3)
- No change to CwF code (parent NFR3, narrowed by parent c- D4). `prove -rQ t/` passes
  after the mechanical commit.

### Security (NFR4)
- Every `migrate-v2.1-to-v2.2 --write` run goes through its own permission prompt on
  its literal command; no allow rule for it is added to any settings file.
- `cwf-manage validate` passes immediately before each `--write`; a content-hash
  mismatch stops the task and is never cleared by recomputing a hash.
- The scratch scripts spawn commands in list form and take no path or argument from
  phase-file content; git path output and their location follow
  `docs/conventions/git-path-output.md`, `.cwf/docs/conventions/shell-hygiene.md` and
  `.cwf/docs/conventions/tmp-paths.md`.

### Reliability (NFR5)
- `cwf-manage validate` passes after every commit, judgement commits included.
- Each commit can be undone by reverting it. Each failure cause of a `--write` run takes
  its own remedy (parent d- Step 1.11); no remedy edits migrated content by hand.

## Constraints
- Nothing is merged, tagged or released here.
- Assumed of the shipped migration, which this subtask cannot change: it composes phase
  files from HEAD, so a hand change must be committed before the run that should see it;
  validate accepts a migrated record only from the commit that wrote it, unchanged since.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? Already isolated
- [ ] **Independence**: Can parts be worked on separately? No

## Acceptance Criteria
- [ ] AC1: the mechanical commit holds every `written` top-level task tree and its record,
      and nothing else; no record reads `writing`; held-back trees are unchanged; no tree
      passed to `--write` held an open phase whose round state was not provably "no
      round", shown by a check proven, by recorded runs, to fail on each refusal cause
      and to name that cause (FR1, FR3)
- [ ] AC2: the FR2 list is committed before any 303.4 hand commit and has a row for every
      task directory a per-directory format census (`detect_format`), run after the
      mechanical commit, reports below v2.2 (FR2)
- [ ] AC3: in FR4's scope, every changed line is a format line; no verdict block or verdict
      line is copied, added or altered, a review block included; no phase reads more
      reviewed, resolved or finished than before; instruction-like text met is listed in
      f- (FR4)
- [ ] AC4: validate passes before each `--write` and after every commit; `prove -rQ t/`
      passes; every failure is recorded with its fix or BACKLOG entry, and none that
      blocks FR1 or FR2 is left open (FR5, NFR3, NFR4, NFR5)

## Review: requirements

Run key: `ce607ba69a4b-1792937869`

### Best-Practice Review

**State**: no findings

Summary: a permission prompt for every migration write with no allow rule, validation before each write, old phase-file text treated as untrusted, and the scratch-script rule now citing conventions instead of restating them all match the Claude Code sources; Go, Postgres and Perl sources do not apply to a no-code pass

### Improvements Review

**State**: no findings

Summary: both earlier cuts are applied (the acceptance criterion states an outcome rather than a test recipe, and the scratch-script rule cites the conventions instead of repeating them); every remaining requirement traces to the parent and none is redundant

### Misalignment Review

**State**: no findings

Summary: both earlier citation gaps are fixed; the scratch-script rule now cites the path and scratch-location conventions, and the open-phase rule cites the parent step that defines its undecidable-round stop

### Robustness Review

**State**: findings

Summary: cutting the test recipe from the open-phase-check criterion also dropped the need for each failing run to name its refusal cause, so a check that crashes on every input now counts as proof

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.3-chore-mechanical-v22-pass-over-the-phase-files/plan-reviews/requirements/ce607ba69a4b-1792937869/robustness.md`

### Security Review

**State**: no findings

Summary: the scratch-script rule now cites the path-output, shell-hygiene and scratch-location conventions instead of restating them, and those conventions are stricter than the old wording; the integrity check before each write, the per-write permission prompt and the ban on following old phase-file text all stay in place

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR3 and AC1–AC4 met; verified in `g-testing-exec.md`.

## Lessons Learned
See `j-retrospective.md`.

## Review: Owner Choice (Waived)

**State**: waived

owner waived round 3: the one finding (AC1 failing runs must name their cause) is applied, restoring wording round 2 reviewed

```text
round ce607ba69a4b-1792937869 digest-of-round ecdf614529b6
digest 2d05ad6d1058
```
