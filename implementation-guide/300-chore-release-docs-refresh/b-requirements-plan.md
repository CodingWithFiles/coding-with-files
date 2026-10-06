# Release docs refresh - Requirements
**Task**: 300 (chore)

## Task Reference
- **Tracker ID**: internal-300
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/300-release-docs-refresh
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for Release docs refresh.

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

## Scope Source
An audit of Tasks 258–299 (`v1.1.257..9c760d73`) ran at requirements time. It took the
removed or renamed identifiers from each CHANGELOG `### Impact` line and grepped the living
docs for them, and it checked README's concrete claims against the tree. Its findings are the
item lists below. Docs it found clean: `.cwf/templates/install/claude-md-preamble.md`,
`docs/conventions/{perl,git-path-output,commit-messages,cross-doc-references}.md`.
CHANGELOG.md and `implementation-guide/` are history and were not audited.

## Functional Requirements
### Core Features
- **FR1 — README is accurate.** Every concrete claim in README.md holds at the task's tip.
  Known stale items:
  - (a) The per-type phase chains (README:156–171) are wrong twice over. Bugfix, Hotfix
    and Chore omit requirements (since Task 260 every type has `b-`), and every chain
    puts implementation exec before testing plan when the order is d→e→f→g. The source
    of truth is `.cwf/templates/<type>/` (see NFR3).
  - (b) The `cwf-manage` command list omits `check-merges`, `approve-phase-set`,
    `update-phase-baseline` and `validate --verbose`.
  - (c) `autoload.yaml` (README:188, :203, :204): no reader under `.cwf/` loads it,
    although `.cwf/autoload.yaml` exists in the tree. Verify it, then correct or remove
    all three mentions.
- **FR2 — the audited BACKLOG entries reflect the current code.** Each entry (a)–(k) below
  ends in one of three outcomes, recorded in f- with its evidence:
  - **retired**: obviated or delivered;
  - **deleted and re-added**: corrected body; title, type, priority, status and
    identified-in preserved;
  - **unchanged**: only when verification shows the audit's staleness claim is wrong.
    An entry that does describe removed code as current is never left unchanged.

  **Every BACKLOG change goes through `backlog-manager`; BACKLOG.md is never hand-edited.**
  The mechanism is an owner decision taken in this phase. `modify` supports `--priority`
  only, so a body is corrected by delete then add.
  - This is a deliberate exception to `delete --help`'s "use retire instead unless this is
    a typo cleanup".
  - A re-added entry moves to the end of the file because `add` appends. The move is
    expected.

  Entries are identified by exact title. The line numbers below point into the baseline
  `9c760d73` only, and go stale after the first mutation.

  Named by the owner:
  - (a) "Add validate_temp_path_allowlist for transient-file callers" (baseline line 1382):
    **retire** under Task 300 as obviated. Temp and scratch paths are owned by the
    `CWF::Common::scratch_dir` / `tmp-paths` convention (Task 229), and the free-text read
    path by `read_free_text_file` (Task 299).
  - (b) "Make path-allowlists overridable in cwf-project.json" (baseline line 1326):
    **delete and re-add** with a body scoped to what still exists: the write-side list in
    `validate_write_path_allowlist`. Remove the read and temp lists, the dependency on the
    split, and the `base-path`-relocation rationale (relocation has been refused since Task
    292). The re-added body must state the security condition:
    - an override may only **narrow** the default list, never widen it;
    - the absolute-path and `..` refusals are not overridable.

    A committed project file must not be able to widen where manifest-driven writes land.

  Also flagged by the audit. d- records the outcome chosen for each:
  - (c) :1294 "Resolve symlinks in validate_path_allowlist": **delete and re-add, not
    retire.** The read side is closed, because `read_free_text_file` (Task 299) is
    confined to the scratch leaf and accepts no symlinks. The write side is still open:
    `validate_write_path_allowlist` (renamed from `validate_path_allowlist` in Task 140)
    does a string-prefix check without resolving symlinks, and it guards
    `cwf-apply-artefacts` and `cwf-claude-settings-merge`. The re-added body is narrowed
    to that function and its two callers.
  - (d) :1127 "Standardize Exit Codes…": names helpers that no longer exist.
  - (e) :1643 "Prune vestigial blocks…": cites the deleted `CWF::WorkflowFiles::V21 %WORKFLOW_FILES`.
  - (f) :5856 "Versioned command-helpers duplicate…": the title still names template-copier.
  - (g) :6074 "CWF::Common has run_quiet but no run_capture…": `capture_git` landed in Task 272.
  - (h) :8230 "Five task-tree enumerators…": likely delivered by Task 289. Verify `TaskLayout.pm`.
  - (i) :8238 "resolve_num now dies on an unreadable ancestor…": possibly superseded by
    Tasks 289/290 (`CWF::TaskPath::Unreadable`).
  - (j) :8648 "Expand backlog-manager modify beyond --priority": cites the list-form rule
    that Task 299 removed. **Re-add, never retire.** The Constraints below defer `modify`
    work to this entry. The re-added body points at the `--<key>-file` mechanism, and
    notes that `modify --help`'s "other fields can be edited manually" contradicts the
    no-hand-edit rule.

  **Per-entry check.**
  - A retired entry no longer appears in `backlog-manager list`.
  - A re-added entry has no active-entry match for the stale identifier its item names:
    `validate_temp_path_allowlist`, `validate_read_path_allowlist`,
    `validate_path_allowlist` (as current), `hierarchy-resolver`, `%WORKFLOW_FILES`,
    `run_capture` (as missing), `subagentstop-payload-capture`, the list-form rule, and
    template-copier in (f)'s title.

  **Loss guard.**
  - Before each delete, capture the entry's title, body, status and identified-in to
    scratch files.
  - If the following `add` refuses, restore BACKLOG.md with `git checkout -- BACKLOG.md`
    (not a hand edit), then rework the body.
  - The task's tip never has an entry deleted without being re-added.
  - (k) :10460 "Payload-capture caps conflate…": treats `subagentstop-payload-capture` as live.
    It was removed in Task 279.
- **FR3 — Other docs are accurate.** Each item below is corrected, or recorded in f- as
  deliberately left alone with a reason:
  - (a) COMMANDS.md: the `cwf-manage` table has the same gap as FR1(b). The
    `/cwf-new-subtask` example passes a directory name where `<parent-num>` is specified.
  - (b) DESIGN.md:55–59: the claim that the copiers apply a looser filter is inverted.
    Since Tasks 262/263 the copier refuses whatever `phase_entry_name` rejects, and the
    looser reader is `template_phase_entries`.
  - (c) CWF-PROJECT-SPEC.md: `versioning.main_branch` is missing (Task 296), and `trunk`
    is not listed as retired.
  - (d) CLAUDE.md:15: "Test: Manual validation" contradicts the `prove -r t/` suite.
  - (e) INSTALL.md Method 2 (manual copy) omits the `.cwf-rules` and `.cwf-agents` trees and
    the post-copy `fix-security` clamp (Task 292).
  - (f) `docs/conventions/design-alignment.md`:198/203–204: stale version-suffix example
    (`-v2.0` deleted in Task 282) and an incomplete `.d/` subcommand list.
  - (g) `docs/dead-code-audit-perl.md`:8: the "list-form invocations" claim.

### User Stories
- **As an** adopter reading a release **I want** the README and install docs to describe what
  ships **so that** I install and use it without tripping over removed or missing commands.
- **As the** agent planning the next task **I want** BACKLOG entries to describe the current
  code **so that** I don't plan work against functions that no longer exist.

## Non-Functional Requirements
### Performance (NFR1)
- N/A. Documentation only.

### Usability (NFR2)
- Every corrected claim is checkable against a named source of truth (a template symlink set,
  `cwf-manage help`, a module, or a CHANGELOG entry). f- records that source for each item.

### Maintainability (NFR3)
- Prefer removing a duplicated enumeration over re-syncing it where a doc can point at its
  source instead. Two README duplicates:
  - The `cwf-manage` list duplicates COMMANDS.md, the curated command reference.
  - The per-type phase chains duplicate `.cwf/templates/<type>/`. CLAUDE.md sets the
    precedent: "Read the symlinks for the current per-type sets". One generic a→j chain
    plus a pointer keeps the at-a-glance view without five copies.

  d- decides, for each duplicate, whether to remove it or re-sync it.

### Security (NFR4)
- No security-relevant behaviour changes. Any edited file recorded in `script-hashes.json` has
  its hash updated per `.cwf/docs/conventions/hash-updates.md`, and `cwf-manage validate`
  passes. A sha256 violation is surfaced, never smoothed.

### Reliability (NFR5)
- `backlog-manager validate` passes after every BACKLOG mutation (canonical form, GLOBAL-003).
- A re-added entry reads back identical to its intended text: title, type, priority, status,
  identified-in and body.

## Constraints
- BACKLOG.md changes only through `backlog-manager`; this is the owner's requirement.
- CHANGELOG.md history is not rewritten. Before j-, the only CHANGELOG change is a retire
  through `backlog-manager`.
- Ordering: `retire --task=300` in f- creates the `Task 300` CHANGELOG entry. In
  `retrospective-extras.md` §8.1, j- then **extends** that entry instead of creating a
  second one. The hand-written §8.1 text and any §8.3 `add` are j-'s and are exempt from
  AC4.
- No tagging, release creation or merge to main. These are human-only.
- Release notes for a GitHub release are not in scope unless the owner asks. The per-task
  CHANGELOG is the record (a-plan open decision, deferred to the owner).
- Extending `backlog-manager modify` is out of scope (owner decision). The existing
  entry "Expand backlog-manager modify beyond --priority" covers it.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No; one concern (doc accuracy).
- [ ] **Risk**: High-risk components? No.
- [x] **Independence**: Separable? Yes, per file, but each part is small.

One signal triggered (<2), so no decomposition.

## Acceptance Criteria
- [ ] AC1: Each FR1, FR2 and FR3 item is resolved (corrected, retired, re-added, or left
      alone with a recorded reason) and recorded in f- with its source of truth.
- [ ] AC2: Each FR2 entry passes its per-entry check. In particular,
      `validate_read_path_allowlist` has no active-entry match.
- [ ] AC3: `backlog-manager validate`, `cwf-manage validate` and `prove -r t/` pass at the tip.
- [ ] AC4: f- logs every `backlog-manager` call in order. Replaying that log against
      BACKLOG.md and CHANGELOG.md at `9c760d73` reproduces the f- commit's two files
      byte-for-byte. j-'s §8.1 and §8.3 changes are exempt (see Constraints).

## Plan Review — requirements

Plan revision reviewed: `66ce94597aa12c5dc1a103b78538e015c4f7d8e5`
Run key: `66ce94597aa1-1791220261`

### Security Review

**State**: findings

Summary: retiring the symlink-allowlist backlog entry drops a live gap - the write-path allowlist still does not resolve symlinks; the re-added allowlist-override entry needs a tighten-only security constraint

Report: `implementation-guide/300-chore-release-docs-refresh/plan-reviews/requirements/66ce94597aa1-1791220261/security.md`

### Best-Practice Review

**State**: no findings

Summary: docs-refresh requirements are consistent with the curated best practices: they fix the stale CLAUDE.md test claim, prefer pointing at a source over duplicating an enumeration, and require a named source of truth for each corrected claim

### Improvements Review

**State**: findings

Summary: README phase chains are a hand-copied duplicate (also wrong in phase order) that the plan re-syncs rather than replaces with a symlink pointer; audit-flagged BACKLOG entries are forced into delete-and-re-add with no leave-alone option, contradicting AC1

Report: `implementation-guide/300-chore-release-docs-refresh/plan-reviews/requirements/66ce94597aa1-1791220261/improvements.md`

### Robustness Review

**State**: findings

Summary: the "backlog-manager only" diff criterion contradicts the retrospective's required hand-edited CHANGELOG entry; delete-then-re-add has no recovery if add refuses the body; the stale-backlog requirement is open-ended and checked by one grep

Report: `implementation-guide/300-chore-release-docs-refresh/plan-reviews/requirements/66ce94597aa1-1791220261/robustness.md`

### Misalignment Review

**State**: findings

Summary: no-hand-edit CHANGELOG rule contradicts the retrospective's hand-written task entry and early retires would pre-create it; delete+re-add contradicts backlog-manager's own guidance; modify-extension deferral points at an entry slated for possible retirement

Report: `implementation-guide/300-chore-release-docs-refresh/plan-reviews/requirements/66ce94597aa1-1791220261/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
FR1–FR4 and AC1–AC4 hold at `c8931f1b` (g- Pass 3).

## Lessons Learned
A requirement on a document is about correctness; reviewers asking for it to be
"tested" added rounds without adding accuracy.
