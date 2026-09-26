# Recorded phase sets self-contained - Requirements
**Task**: 286 (bugfix)

## Task Reference
- **Tracker ID**: internal-286
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/286-recorded-phase-sets-self-contained
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Make recorded phase sets self-contained: drop the current-template membership rule, add a
git-history check. Restated from a- (the owner's model): a record is (1) correct on its
own terms, checked without git on every `resolve`, and (2) correct for its time in
history, checked against git off the status path, with a difference valid only when
explicitly approved.

**Two parallel methods (owner, 2026-09-26).** The two checks are independent and must
not be conflated.
- **Cheap**: the record in the task plan doc. That is the phase set and the type,
  copied from the templates at creation. It is checked against itself, with no git.
  It is forgeable, and that is accepted.
- **Exhaustive**: git history. It is expensive to run and expensive to forge, and it
  checks the record against the task's creation-time history.

Each method takes its inputs only from its own source. Neither reads a type's *current*
template set, so both keep working if the phases a type gets change later. **The record
is written only by code**: `template-copier-v2.1` at creation, and `record-phase-sets`
for backfill. An agent never edits it by hand.

## Terms
- **Record**: what the carrier plan file (`a-task-plan.md` v2.1, `a-plan.md` v2.0)
  records about the task. It has two parts:
  - the `- **Phase Set**:` line (Task 285);
  - the **recorded type**, which is the header line `**Task**: <num> (<type>)`, written
    by the copier from `{{taskType}}`.

  46 legacy docs (tasks 1–44) have no type header. The backfill supplies it (FR1a).
- **Version vocabulary**: for v2.1, every phase name that some supported type's template
  directory holds as a valid symlink into the pool (`../pool/<name>`) (D-A, decided);
  for v2.0, the frozen `CWF::WorkflowFiles::V20` literal.
- **Reference commit**: the parent of the commit that first added the task's carrier
  plan file, following renames (FR4). Derived from history, never from a field in the
  task's own files.
- **Historical set**: the phase names `.cwf/templates/<type>/` (`.cig/templates/<type>/`
  before Task 59) yields at the reference commit (FR4a).
- **Approval**: an explicit statement that a record may differ from its historical set.
  Two kinds: **operator override** (per task) and **sanctioned rename** (per migration).

## Evidence that shapes the requirements
From Task 285's scratch runs (`crosscheck.pl`, `firstadd.pl`; Task 285 j-):
- 289 tasks; every one has a reference commit.
- 161 baselined tasks: 160 agree; Task 260 records `b-requirements-plan.md`, absent
  from its historical set (it is the task that added `b-` to bugfix).
- 128 first-add tasks: 120 agree (measured without following renames; see below). Eight
  differ:
  - four early v2.0 tasks (three numbered 1, one numbered 2) record fewer phases than
    their historical set, recorded as-is by owner decision in Task 285;
  - tasks 26–29 record `e-testing-plan.md`, `f-implementation-exec.md` where history has
    `e-implementation-exec.md`, `f-testing-plan.md` — the `migrate-v2.1-file-order`
    rename.
- The v2.1 vocabulary is derived from the current type directories (V21's literal was
  deleted in Task 261); v2.0's is a frozen literal (`CWF::WorkflowFiles::V20`).
- **Task directories have been renamed** (robustness review, confirmed):
  `1-bugfix-cig-command-permissions` first appears in Task 4's migration commit
  (`efbf1281`, 2025-12-14); its content dates from 2025-08-24 under
  `implementation-guide/bugfix/`. A first-add search that does not follow renames dates
  such a task to its move, so Task 285's eight differences — in particular the four
  early v2.0 tasks — are re-derived under FR4 before any override is written (FR9).
- **The Baseline Commit is as editable as the record** (security review): a narrowed
  record plus a Baseline pointed at an older matching template set would read
  `agrees`. `.cwf/scripts/command-helpers/task-workflow.d/delete` already refuses to trust the recorded baseline for
  the same reason. Hence FR4 derives the reference from history.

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

**Self-referential rule (no git)**

- **FR1 — Well-formed, without the type's current set.** A record is well-formed when,
  and only when: it is non-empty; every name is in the version vocabulary of the
  carrier's version; names are unique and in letter order; it includes the carrier; and
  the carrier's `**Template Version**` equals that version; and the task's type is a
  supported type.
  - **The task's type, in the cheap method, is the recorded type.** When a doc has no
    recorded type, it falls back to the directory name's type and the task is counted
    as unrecorded, as Task 285 does for a missing phase set. A recorded type outside
    the supported types is refused. So is a directory type the `\w+` charset admits as,
    for example, `Feature`.
  - **Which line is the header** (security and robustness reviews): the first line
    starting `**Task**:` before the carrier's first `##` heading. It is read in the
    same single read, and by the same reader, as the phase-set line
    (`CWF::WorkflowFiles::recorded_phase_set`), so no second parser exists. The line
    must be exactly `**Task**: <num> (<type>)`, where `<num>` equals the task number
    parsed from the directory name.
    - **No such line** → unrecorded, with the directory-type fallback.
    - **A line that does not parse**, a number that differs from the directory's, or
      a second `**Task**:` line before the first `##` → a **malformed** record. It
      falls back and warns, as any malformed record does, and is never read as
      unrecorded.
  - **`resolve` and its callers** (misalignment review): when the record is recorded
    and well-formed, its type wins over a caller-supplied type, and `resolve` returns
    it as `type`. Otherwise the caller's type is used, or failing that the directory
    name's, as today.
  - **Stated limit**: "supported" asks only whether the type exists
    (`supported_types()`). It never reads the type's current phase set.
  - The clause "every name in the type's current template set" is removed.
  - The same predicate serves `resolve` and `record-phase-sets`, so the migration never
    writes a record `resolve` rejects (as in Task 285).
  - *Refuses*: a non-phase name, a duplicate, disorder, a missing carrier, a version
    mismatch, an unsupported type — each a record that cannot be a phase set of that
    version.
  - *Admits, deliberately*: a name off-set for the task's type (e.g. `h-rollout.md` in a
    bugfix). That widens what a task must finish — the fail-closed direction — and FR3
    reports it when history does not support it. Narrowing stays admitted, as in Task
    285 b- D3; FR3 is what now reports an unsupported narrowing.
  - *Accept*: a record naming a phase later removed from its type's templates stays
    in force and is not warned malformed (TC-20b's off-set case is rewritten to this).
- **FR1a — The record is written by code only.**
  - `template-copier-v2.1` writes both parts at creation, as it does today.
  - `record-phase-sets` also backfills the type header on docs that lack it. Its
    default is report-only; `--write` applies it, and each write is read back. The
    backfilled type is the directory name's type, and only a supported type is written.
    A doc that has any `**Task**:` line before its first `##` is never written: a
    malformed header is reported and left for a human.
  - No workflow phase, skill or agent edits the record by hand.
  - A doc with no recorded type counts toward Task 285's **existing** unrecorded count in
    `cwf-manage validate`. There is no second line. It is reported, not a violation.
- **FR2 — Status stays git-free.** No git process runs on the `resolve`/status path
  (Task 285 NFR1). The historical check is reachable only from the validation surface
  chosen in design.

**Historical check (git)**

- **FR3 — Compare each record with its historical set.**
  - **The type check runs first, and for every task whose carrier is committed**,
    whatever state its phase set is in (none, malformed or well-formed; security
    review). A historical type that differs from the recorded type (or, when that is
    unrecorded or malformed, the directory type) is `type-changed`: a violation,
    decided before any `unverifiable` cause (robustness review). A forged header with a
    deleted phase-set line is therefore caught.
  - For every task with a record that FR1 accepts, subtasks included, the check then
    compares the record's names, as a set, with the historical set after sanctioned
    renames (FR6). It classifies the task as exactly one of: `agrees`, `approved` (differs, and an approval covers exactly this
  difference), `differs` (unapproved), or `unverifiable` (FR5). A `differs` task is
  further marked **narrowed** (history holds a name the record lacks) and/or
  **widened** (the record holds a name history lacks), because the two fail in opposite
  directions (D-B). Tasks with no record or a malformed record are out of its scope:
  Task 285 already reports both.
- **FR4 — Reference commit and type, from history only.**
  - **Reference commit**: the parent of the commit that created the task's plan file.
    That is the carrier, or, for a task that predates v2.0, its v1.0 `plan.md` (the
    `@WORKFLOW_MAPPINGS` rename `plan.md` → `a-plan.md` is followed).
  - **Renames are followed** within the task tree, so a task directory moved after
    creation (tasks 1–3 here) is dated to its creation, not its move.
  - **Stated limit**: a rename that git does not detect as one (a move combined with a
    heavy edit) is dated to the move. This is accepted, and a fixture shows it.
  - **The task's type** is also taken from history: from the plan file's path at that
    creating commit (its task directory name, or `implementation-guide/<type>/` for the
    pre-Task-4 layout). A historical type that differs from the **recorded type**
    (FR1, falling back to the directory name only when unrecorded) is `differs` (token
    `type-changed`), never `agrees`. The exhaustive method checks the cheap record
    against history. It never adopts the record's values as its own inputs.
  - **Neither the task's own files nor its current directory name select the
    reference or the historical type**; they are only what history is compared with. **The Baseline Commit is not read by the check at
    all** (D-F): it gates nothing once the reference comes from history, and every
    subtask's Baseline becomes unreachable when its parent is squashed.
  - **FR4a — Historical set derivation.** Entries of `.cwf/templates/<type>/`, or of
    `.cig/templates/<type>/` where the former does not exist at that commit, mapped
    through `CWF::WorkflowFiles::phase_entry_name` (symlink or file entries alike).
    Anything it rejects is ignored. `<type>` is FR4's historical type, checked against
    the supported types before any path is built. A historical type outside the
    supported types gives `no-type`, which is a violation (FR8). A historical set that is empty, or not
    within the carrier version's vocabulary, is `unverifiable`.
- **FR5 — Unverifiable is its own class.** A task is `unverifiable`, never `agrees`,
  with one token for its cause:
  - the carrier is not yet committed (every new task until its first checkpoint);
  - the creating commit is a root commit;
  - there is no template set for the type at the reference commit, which includes
    history from before v2.0 templates existed (tasks 1, 1, 1, 2 and 3 here);
  - the historical set is outside the carrier's version (FR4a).

  **Repo-wide causes** (git absent, not a work tree, a shallow clone) are reported once,
  with a token and the count of tasks affected, not once per task. **A git command
  that fails**, for one task or for the whole run, is not an `unverifiable` cause: it is
  a failed check (FR8).
- **FR6 — Sanctioned renames.** The `migrate-v2.1-file-order` mapping
  (`e-implementation-exec.md` → `f-implementation-exec.md`, `f-testing-plan.md` →
  `e-testing-plan.md`) is applied to a historical set that holds the old names, before
  comparison. The check owns its copy of the mapping, citing the migration as its
  source; the migration keeps its literal. It is a frozen historical fact that cannot
  drift, and sharing it would mean refactoring a hash-recorded, tested migration for
  nothing. No per-task approval is needed for tasks 26–29.
- **FR7 — Operator override.** An operator can approve one task's difference. The
  approval:
  - names the task and is bound to the record's **normalised name list** (not its
    bytes, so a whitespace-only edit does not void it); any change to the names voids
    it, and the task reads `differs` again;
  - lives in a **tracked, committed** file, so every approval appears in the changeset
    a later review sees. **The check reads approvals only as committed at `HEAD`**, never
    the working-tree copy. An approval present only in the working tree is reported as
    not yet committed and is not applied, so an uncommitted edit to the file cannot
    clear a violation (security review);
  - is created only through a dedicated operator tool, never as a side effect of a
    workflow phase, the backfill migration, or the check itself, and is a **human-only**
    action (D-E, decided): the owner runs it in their own terminal;
  - carries no free-text reason: the commit that adds it carries the why;
  - is visible: `approved` tasks are listed, never folded into `agrees`.
  - **Store failures**: an unreadable or unparseable store is treated as "no
    approvals" and reported once (fail closed). An approval whose task no longer exists,
    whose record is now malformed, or whose record now agrees is reported as **stale**.
- **FR8 — Reporting.** One run lists, by task number, every narrowed or `type-changed`
  `differs`, every `unverifiable` (per-task causes) and every stale or
  uncommitted-approval entry. Each lists the names only in history and the names only
  in the record (clamped, NFR4). `approved` tasks are listed. **Widened `differs` lines
  and the per-class counts appear only when verbose output is requested** (D-B); the
  default run is silent about them. Every outcome has one disposition:
  - **Violation** (non-zero exit):
    - narrowed `differs`;
    - `type-changed`;
    - `no-type` (the historical type cannot be determined or is not supported);
    - a failed check: any git command that fails, for one task or the run, or an
      internal error.
  - **Reported only**:
    - widened `differs`, in verbose output;
    - per-task `unverifiable`, including an uncommitted carrier, so validate is not red
      for a new task before its first checkpoint;
    - repo-wide environments that cannot be checked (shallow clone, git missing, not a
      work tree);
    - stale approvals;
    - approvals not yet committed;
    - an unreadable approvals file.
- **FR9 — This repository: zero `differs`, expected `unverifiable`.** Re-derived under
  FR4, the expected outcome (design prototype) is:
  - 284 `agrees`, with tasks 26–29 agreeing through FR6;
  - 5 `unverifiable` (tasks 1, 1, 1, 2 and 3, from before v2.0 templates existed; no
    approval applies to them);
  - Task 260 widened `differs`, which the owner approves.

  The final run shows 0 `differs` and exactly those 5 `unverifiable`. Any other result
  stops for the owner. The per-class counts are recorded in `g-`.

**Adjacent**

- **FR10 — Task 285 D-D closed.** Task 285 c- D-D ("a record cannot survive a phase
  being removed from its type") is settled by FR1. The living docs — the glossary's
  `recorded phase set` entry (now the record's two parts, phase set and **recorded
  type**), the `layout` entry (the type comes from the recorded type first, and the
  directory name only as fallback), a new `version vocabulary` entry (with D-A's
  residual) and
  `.cwf/docs/abstractions/central-template-pool.md` —
  state FR1's rule and name the historical check. Task 285's own wf files are history
  and are not edited.
- **FR11 — Scores unchanged.** Every task's status score equals Task 285's
  post-backfill census (`census-all-after.txt`).

### Out of scope, and why
- **Unrecorded tasks**: nothing to compare; `cwf-manage validate` already counts them.
- **Auto-repairing a `differs` record**: the check surfaces; it never rewrites a record
  or writes an approval. A fix-it mode would silence exactly the signal it exists for.
- **Validate's top-level-only walk (Task 285 D8)**: unchanged for its existing count.
  FR3 covers subtasks through its own enumeration.
- **`record-phase-sets` reading history** (D-D, decided): it stays disk-based; FR3
  reports any record it writes that history does not support.
- **Harness permission rules** (D-G, decided): deny rules for the approval tool and the
  approvals file, and a CLAUDE.md file-protection entry, are made by the owner. This
  task edits no harness settings file; the install-time part is optional and only on
  the owner's say-so.

### User Stories
- **As a** maintainer **I want** a template change to leave existing tasks' phase sets
  alone **so that** removing a phase from a type does not silently re-measure old tasks.
- **As an** operator **I want** to see every task whose record does not match what its
  type was given at the time **so that** a narrowed record that unblocks a gate is
  detected, named and turns validate red.
- **As an** operator **I want** to approve a known, justified difference once **so that**
  the report shows only what still needs a decision.

## Owner decisions (decided 2026-09-26; stated in the requirements they point to)
- **D-A**: the vocabulary is the pool-linked symlinks. See Terms and FR10.
- **D-B**: split by direction, with widened shown only in verbose output. See FR8.
- **D-C**: where the check runs and where approvals live. Design decides (c-).
- **D-D**: `record-phase-sets` does not read history. See Out of scope.
- **D-E**: approvals are human-only. See FR7.
- **D-F**: no Baseline cross-check. See FR4.
- **D-G**: the owner makes the deny rules. See Out of scope.
- **D-H**: two parallel methods, with the recorded type header. See Goal, FR1, FR1a,
  FR3 and FR4.

## Non-Functional Requirements
### Performance (NFR1)
- The status path gains no git process and no more than the file reads Task 285's
  `resolve` already makes (one plan-file read, the version's template-directory reads).
- The historical check's wall time on this repository (~290 tasks) is measured and
  recorded in `g-`; target ≤ 5 s. Per-task history walks that scale as tasks × history
  are to be avoided where one pass will do.

### Usability (NFR2)
- Report lines follow the existing `validate: WORKFLOW - …` pattern: task number, class
  token, names; one count line per class.
- Each `differs` line says how to resolve it: restore the record, or record an override.

### Maintainability (NFR3)
- One well-formed predicate (FR1), one reference-commit rule (FR4). The rename mapping
  has two copies by decision (FR6). The vocabulary reuses the template-symlink
  classifier the copier and validate already share, not a third rule.
- Design consults the existing precedents in
  `.cwf/scripts/command-helpers/plan-round-resolve`. Its `capture_source_path` records
  that `--follow` combined with `--reverse` silently returns nothing, and its
  `repo_is_shallow` is the shallow-clone test. A test fails if the creating-commit
  lookup returns empty for a committed task.
- Tests for every FR1 refusal and admission, every FR5 token (per-task and repo-wide),
  FR4's rename-following, FR6, FR7's voiding, stale and store-failure cases, and
  FR8's verbose and default output.

### Security (NFR4)
- Nothing filesystem- or git-derived reaches output unclamped: names through
  `CWF::TaskLayout::clamp_name`, never echoed when they fail.
- Git is invoked only through `CWF::Common::capture_git` (its environment scrub), with
  list-form arguments, `--no-replace-objects` (a `refs/replace/*` entry must not swap
  the tree at the reference commit), `--literal-pathspecs` wherever a filesystem-derived
  path is a pathspec, `-z` where paths are read, and only revisions git produced or
  40-hex values validated before use. Precedent: `.cwf/scripts/command-helpers/task-workflow.d/delete`.
- No field in the task's own files, and not its current directory name, selects the
  history or the type a record is checked against (FR4). Approvals count only as
  committed at `HEAD` (FR7).
- An approval cannot be forged by the routine edit that changes the record: FR7 binds it
  to the names and keeps it in a tracked file, and only the owner creates one (D-E).
- The check never runs a hook, checks out, or writes to the tree.

### Reliability (NFR5)
- The check never throws out of validation: a failure on one task is recorded against
  that task (a git failure as a failed-check violation, FR8), and the run continues.
- `unverifiable` is never counted as `agrees`.
- A repo-wide failure is one line, not one per task (FR5).

## Constraints
- Core Perl only; `#!/usr/bin/env perl`; `use utf8;` (`docs/conventions/perl.md`).
- Git paths via `-z` (`docs/conventions/git-path-output.md`).
- Hash-recorded files get owner-only ceilings; new or edited ones get their
  `.cwf/security/script-hashes.json` entry added or refreshed
  (`.cwf/docs/conventions/hash-updates.md`).
- CwF is single-developer, linear git (project memory); no multi-writer handling.

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Borderline — rule, historical check,
      approvals — over one record and one predicate.
- [ ] **Risk**: isolate a high-risk part? No; the override is reviewed in-phase.
- [ ] **Independence**: FR1 could ship alone, but the owner asked for both together,
      and FR3 is what detects narrowing, which FR1 has always admitted.

No decomposition.

## Acceptance Criteria
- [ ] AC1 (FR1): a record naming a phase absent from its type's current templates, but
      in the version vocabulary, resolves as recorded with no malformed warning; each
      FR1 refusal still falls back and warns. The cheap method uses the recorded type
      even where the directory name says otherwise. A doc with no recorded type falls
      back to the directory type and is counted unrecorded. An unparseable header, a
      number that differs from the directory's, or two `**Task**:` lines each read as
      malformed, never as unrecorded. A caller-supplied type loses to a well-formed
      recorded type, and `resolve` returns the recorded one.
- [ ] AC1a (FR1a): `record-phase-sets` reports, and with `--write` writes, the type
      header on each doc lacking one. It never touches a doc that has any `**Task**:`
      line before its first `##`, and reports a malformed one instead. It refuses an
      unsupported directory type. After a write the doc reads back as recorded.
- [ ] AC2 (FR2): the status path runs no git (asserted by test).
- [ ] AC3 (FR3–FR6): fixtures with a real git history produce each of `agrees`,
      `approved`, `differs` (narrowed and widened), `unverifiable` (every FR5 token,
      and one repo-wide line). It also covers:
      - a moved task dated to its creation;
      - a moved-and-heavily-edited task dated to its move (the stated limit);
      - a renamed-type task reading `type-changed`, never `agrees`;
      - a recorded type that differs from the historical type reading `type-changed`;
      - a forged type header with the phase-set line deleted turning the run red
        (`type-changed`);
      - a changed type together with no template set at the reference reading
        `type-changed`, not `unverifiable`;
      - an edited Baseline changing no class;
      - a file-order-renamed task that agrees through FR6.
- [ ] AC3a (FR8): each outcome takes its stated disposition.
      - Widened `differs` and the counts appear only when verbose output is requested.
      - Narrowed `differs`, `type-changed` and a failed check (per-task or run) turn
        the run red either way.
      - An uncommitted new task, per-task `unverifiable` and stale approvals do not.
- [ ] AC4a (FR7): an approval present only in the working tree is not applied and is
      reported as uncommitted.
- [ ] AC4 (FR7): an override approves one task's difference; changing that task's
      names voids it, a whitespace-only edit does not; stale approvals and an
      unparseable store are reported; the check itself never creates one.
- [ ] AC5 (FR9): this repository shows 0 `differs` and exactly the 5 expected
      `unverifiable`. The one override (Task 260) and the FR6 agreements are listed in
      `g-`.
- [ ] AC6 (FR11): census unchanged against Task 285's post-backfill census, including
      after the type-header backfill. Every one of the 46 legacy docs then carries a
      type header.
- [ ] AC7 (NFR1): the check's wall time on this repository is recorded.
- [ ] AC8: `prove -r t/` and `cwf-manage validate` green.

## Plan Review — requirements

Plan revision reviewed: `d4890a56646ae2a3f3da68e4e675d9aa27630567`
Run key: `d4890a56646a-1790437163`

### Security Review

**State**: findings

Summary: a forged task-type header plus a deleted or corrupted phase-set line narrows the gate unseen, because the history type check skips tasks without a well-formed record; which line the recorded type is parsed from is unpinned

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/plan-reviews/requirements/d4890a56646a-1790437163/security.md`

### Best-Practice Review

**State**: no findings

Summary: last round's git-failure contradiction is resolved (always a violation); the new recorded-type header and two-method split stay fail-closed — a forged record is caught as type-changed and the backfill only reports unless --write is given

### Improvements Review

**State**: findings

Summary: the new recorded-type header and its backfill protect mainly a type check that is already covered, because comparing against the historical type's phase set catches narrowing; put it to the owner. The count for docs with no type header is specified two conflicting ways, and D-H restates its rule instead of pointing to it

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/plan-reviews/requirements/d4890a56646a-1790437163/improvements.md`

### Robustness Review

**State**: findings

Summary: header edge cases (unparseable, number differing from the directory, duplicated) are unspecified, so a damaged type header can pass as an unrecorded legacy doc; no precedence between type-changed and unverifiable, so a changed type with no template set can read as reported-only and validate stays green

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/plan-reviews/requirements/d4890a56646a-1790437163/robustness.md`

### Misalignment Review

**State**: findings

Summary: making the plan-doc type header authoritative clashes with TaskLayout::resolve taking the task type from its caller (always the directory type) and returning it to consumers; the glossary's layout and recorded-phase-set entries still define the record as the phase-set line alone

Report: `implementation-guide/286-bugfix-recorded-phase-sets-self-contained/plan-reviews/requirements/d4890a56646a-1790437163/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every FR and NFR has a passing test case (g-). FR8's shallow-clone rule leaves one
residual: a hand-made `.git/shallow` in a full clone makes the check reported-only.

## Lessons Learned
Rewritten twice, the second time around the two-method model (D-H). Naming the two
methods and what each may read settled most of the later design questions.
