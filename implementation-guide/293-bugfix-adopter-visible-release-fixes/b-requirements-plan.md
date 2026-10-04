# Adopter-visible release fixes - Requirements
**Task**: 293 (bugfix)

## Task Reference
- **Tracker ID**: internal-293
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/293-adopter-visible-release-fixes
- **Template Version**: 2.1
- **Reviewers launched**: security,improvements,robustness,misalignment,best-practice

## Goal
Define functional and non-functional specifications for Adopter-visible release fixes.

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
One FR per backlog entry named in `a-task-plan.md` § Goal. Facts below were observed on
the baseline commit `7eff1a89` during this phase.

- **FR1 — Section-citation check covers shipped skills in an adopter layout.** In a
  repository where each `cwf-*` skill directory is installed as a directory symlink under
  `.claude/skills/` (the layout `INSTALL.md` documents), the section-citation check must
  read every shipped skill body and report a broken citation in one. Observed: the scan
  set selects no skill body in that layout, because git tracks a directory symlink as one
  mode-`120000` entry.
  - FR1.1: A file reachable by two tracked paths (the `.claude/` symlink and its staging
    copy) is checked and reported once, not twice — deduplicated on the realpath key
    `CWF::Validate::SectionRefs` already computes, not a second normalisation.
  - FR1.2: The set of files scanned in this repository after the fix is a superset of the
    set scanned on the baseline. The pathspecs' recursive `*` (no `:(glob)` magic) is
    load-bearing and stays.
  - FR1.3: Every file the scan reads — citing side included, not only citation targets —
    must resolve inside the repository. A skill path that resolves outside it, or does not
    resolve, is not read and is reported through the existing unscanned-files channel,
    never dropped silently.
  - FR1.4: If `cwf-*` skill entries exist under `.claude/skills/` but no skill body was
    scanned (e.g. an install path that leaves the staging copy untracked), the check says
    so rather than passing.

- **FR2 — A disengaged preserved-evidence gate is announced (warn-only).** When the
  effective cutover is CwF's shipped default because the project has no **valid**
  `workflow.closure.preserve-cutover-task` value (absent or malformed — a malformed value
  already falls back to the default), and the project's highest existing task number is
  below that default (including a project with no tasks yet), the project must be told,
  with the config key to set.
  - FR2.1: No warning when the key holds a valid value, nor when the highest existing
    task number reaches the default (CwF's own repository is the latter).
  - FR2.2: Warning only; gate behaviour is unchanged. The version-stamp fix is out of
    scope (owner decision, `a-task-plan.md`).
  - FR2.3 (stated residual): a project whose task numbers are not monotonic (external
    tracker IDs) can have a high task and still create a low one; the predicate above does
    not warn for it. That case is what the out-of-scope version stamp fixes.

- **FR3 — A single-task status query shows the per-phase view.** `workflow-manager status
  <task-num>` must produce the per-phase view the `/cwf-status` skill documents, without
  `--workflow`; an explicit `--no-workflow` still gives the one-line summary. Observed:
  `workflow-manager status 293` printed one line. Skill text and helper must agree
  afterwards.
  - FR3.1: `status` with no task argument is unchanged.
  - FR3.2: `--format=json` for a single task either keeps its shape or every in-repo
    caller is updated in the same change.
  - FR3.3: Holds for both the v2.0 and v2.1 status routes; an unknown task number still
    errors as on the baseline.

- **FR4 — The suggested next phase is one the task actually has.** When a phase is
  finished, the next skill suggested to the user is derived in code from the task's phase
  set by the existing `CWF::TaskLayout::next_phase` (already used by
  `cwf-checkpoint-commit`), surfaced by the `workflow-manager control` call every phase
  skill already makes on finishing, and every phase skill's next-step text defers to it
  rather than naming a fixed successor. No new next-phase source is introduced.
  Observed: `cwf-testing-exec` always names `/cwf-rollout`, which only `feature` has;
  `cwf-requirements-plan` always names `/cwf-design-plan`, which `chore` and `hotfix`
  lack; `workflow-manager control` on a finished step prints only "Suggest next workflow
  step" and names none.
  - FR4.1: All four `next_phase` answers are told apart: a next phase (named as its
    skill); last phase (the existing "Task complete" wording); phase not in this task's
    set; set undeterminable. The last two say so rather than guess.
  - FR4.2: The output names a skill only from the fixed `cwf-<phase-stem>` set; no text
    taken from the task directory or a wf file (slug, title, status) appears in it.
  - FR4.3: A next phase already marked `Skipped` is **not** passed over: the suggestion is
    the next phase in the set. Deciding to skip happens at that phase, and passing over
    would make the answer depend on wf-file content (FR4.2).

- **FR5 — Restart notice after install or update.** After `install.bash` or `cwf-manage
  update` completes successfully, the output must tell the user that Claude Code must be
  restarted (or a new session started) before newly installed or changed skills, agents,
  hooks and rules take effect. Printed on success only — including a no-op update — as the
  last line of that run's normal output; not printed on failure.
  - FR5.1: The update path is documented the same way the install path already is
    (`INSTALL.md:77` covers install only).
  - FR5.2: No automatic re-exec of `claude` (owner decision).

### User Stories
- **As an** adopter **I want** `cwf-manage validate` to check the skill files I actually
  have **so that** an OK means something.
- **As an** adopter below CwF's shipped cutover **I want** to be told the evidence gate is off **so
  that** I can turn it on.
- **As a** user on a bugfix task **I want** to be pointed at the phase that comes next
  **so that** I don't invoke a skill with nothing to write.
- **As a** user who just updated CwF **I want** to be told to restart **so that** I don't
  think the new skills are broken.

## Non-Functional Requirements
### Performance (NFR1)
- No measurable change: FR1 adds at most one pathspec set to an existing `git ls-files`
  call; FR2 is a config read already performed.

### Usability (NFR2)
- Every new message names the action to take (FR2: the config key and what value means
  what; FR5: restart or new session).
- Messages use the existing `[CWF]` prefix and warning conventions of the emitting tool.

### Maintainability (NFR3)
- Each code change carries a regression test that fails on the baseline.

### Security (NFR4)
- FR1 containment covers every read, citing side included (FR1.3).
- FR4 output is bounded to fixed skill names (FR4.2).
- FR2 does not alter when the gate engages; a malformed config value still falls back to
  the shipped default, never to "off".
- Edited hashed files are re-registered through `hash-updates.md`; recorded permissions
  stay a ceiling.

### Reliability (NFR5)
- FR2's warning must not fire on every helper invocation that loads the config; it is
  emitted where a user reads health (one place, decided in design), so it is not noise.

## Constraints
- Perl core modules only; existing shebang and `use utf8;` conventions.
- Skill and agent edits are session-cached: FR4/FR5 skill-text changes cannot be
  live-tested in this session; tests exercise the helpers.
- Out of scope: the wf-file CwF-version stamp (FR2), auto re-exec (FR5), and the other
  backlog items surfaced alongside these (e.g. `fix-security` on drifted content).

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes — five small ones.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [x] **Independence**: Can parts be worked on separately? Yes.

Same conclusion as `a-task-plan.md`: a deliberate bundle of small fixes; kept as one task.

## Acceptance Criteria
- [ ] AC1 (FR1): in a fixture repo built to the adopter symlink layout, a broken citation
      in a skill body is reported; a file reachable by two paths is reported once; a skill
      symlink pointing outside the repo is not read and is named as unscanned; skill
      entries with no scanned body are reported; the live repo's scanned file set is a
      superset of the baseline's.
- [ ] AC2 (FR2): the chosen health surface warns, naming
      `workflow.closure.preserve-cutover-task`, when the key is unset or malformed and the
      highest task is below the default, and when there are no tasks; it is silent when
      the key is valid and in this repository; gate decisions match the baseline in every
      case.
- [ ] AC3 (FR3): `workflow-manager status <num>` prints per-phase lines;
      `--no-workflow` prints the summary line; no-argument `status` output is unchanged;
      single-task JSON either keeps its shape or its callers are updated; a v2.0 task
      and an unknown task number behave as specified; `/cwf-status` text matches.
- [ ] AC4 (FR4): for each task type, finishing each of its phases yields the next file in
      that task's set as a `/cwf-<stem>` skill (bugfix after `g-` → `/cwf-retrospective`;
      chore after `b-` → `/cwf-implementation-plan`); `j-` yields the task-complete
      message; a stem not in the set and an undeterminable set each yield their own
      message; no phase skill names a fixed successor.
- [ ] AC5 (FR5): a successful install or update (including a no-op update) ends with
      the restart notice; a failed one does not; `INSTALL.md` states it for update.
- [ ] AC6: `prove -r t/` green; `cwf-manage validate` OK; the five BACKLOG entries retired.

## Plan Review — requirements

Plan revision reviewed: `e7d3cb79679d232269e7b0e157cbfb7f390acdc7`
Run key: `e7d3cb79679d-1791112024`

### Security Review

**State**: findings

Summary: scanning through tracked skill-directory symlinks leaves the scanned files themselves unchecked against the repository boundary, a malformed cutover setting would keep the evidence gate off without a warning, and next-phase helper output is not limited to a fixed set of skill names

Report: `implementation-guide/293-bugfix-adopter-visible-release-fixes/plan-reviews/requirements/e7d3cb79679d-1791112024/security.md`

### Best-Practice Review

**State**: no findings

Summary: requirements plan follows applicable Claude Code and Perl best practice — next-phase choice moved from skill prose into code, each code change has a regression test that fails on the old code, restart notice matches how Claude Code loads skills at session start

### Improvements Review

**State**: findings

Summary: next-phase requirement restated three times and leaves a new helper open, though TaskLayout::next_phase already exists and every phase skill already calls workflow-manager control on finish — make control name the next skill instead

Report: `implementation-guide/293-bugfix-adopter-visible-release-fixes/plan-reviews/requirements/e7d3cb79679d-1791112024/improvements.md`

### Robustness Review

**State**: findings

Summary: several fixes leave the bug's failure mode open in edge cases: the citation check can still pass having scanned no skill files, the gate warning has an undefined "task number reaches the default" test (fresh projects, non-monotonic tracker numbers) and malformed-config loophole, the next-phase lookup does not say which phase set and ignores Skipped phases, and the citation-count criterion is unmeasurable

Report: `implementation-guide/293-bugfix-adopter-visible-release-fixes/plan-reviews/requirements/e7d3cb79679d-1791112024/robustness.md`

### Misalignment Review

**State**: findings

Summary: next-phase requirement would build a second source beside the existing TaskLayout next_phase and copier stem-to-skill mapping; it also covers only one of next_phase's four answers and re-derives realpath dedupe SectionRefs already does

Report: `implementation-guide/293-bugfix-adopter-visible-release-fixes/plan-reviews/requirements/e7d3cb79679d-1791112024/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR5 met; AC1–AC6 verified in g-. TC-5.6 is code-read only.

## Lessons Learned
The FR2 "advisory never changes the outcome" property held until a review fix broke it; restored after re-review (j-).
