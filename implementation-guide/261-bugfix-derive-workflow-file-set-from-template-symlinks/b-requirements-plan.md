# Derive workflow file set from template symlinks - Requirements
**Task**: 261 (bugfix)

## Task Reference
- **Task ID**: internal-261
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/261-derive-workflow-file-set-from-template-symlinks
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for Derive workflow file set from template symlinks.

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

### Scope note — what this task is and is not

This is a **refactor of where one fact lives**, not a change to the fact. The observable
per-type phase set for the five current task types must come out identical. Every FR below
is written to hold that line.

### Core Features

- **FR1 — One source of truth for the per-type phase set.**
  After this task the entries under `.cwf/templates/<type>/` are the only statement of
  *which phases a task type gets* that is **not machine-reconciled against them**. The
  static `%WORKFLOW_FILES` hash in `.cwf/lib/CWF/WorkflowFiles/V21.pm` is deleted, not
  merely cross-checked.
  Two other per-type step encodings exist and are treated differently, deliberately:
  - `.cwf/docs/skills/task-type-inference.md` § "Canonical Step Sets"
    (lines 107-113) — a hand-edited `(c,h,i)` / step-letter table. It is **retained**: it
    encodes the *inference semantics* that pick a type from a description, not merely the
    file set, and it is already reconciled against the symlinks by Assertion 3a in
    `t/task-type-inference-rubric.t`. Its retention is a decision recorded here, not an
    oversight — but the design must confirm 3a still holds after the change.
  - `%WORKFLOW_FILES` — deleted. It has no semantics beyond the file set and no
    reconciliation until Task 260 added one.
  *Acceptance*: `%WORKFLOW_FILES` no longer exists as a per-type literal in `V21.pm`, and
  every remaining hand-maintained per-type step set in the tree is covered by a test that
  compares it to `.cwf/templates/<type>/`.

- **FR2 — Behaviour-preserving for the five current types.**
  For `feature`, `bugfix`, `hotfix`, `chore`, `discovery`, the derived list equals today's
  literal list exactly — same members **and same order**. Two mappings are part of what
  "equal" means and must be stated, not assumed:
  - **Suffix**: directory entries are `<phase>.md.template`; `get_workflow_files` returns
    `<phase>.md`. The `.template` suffix is stripped.
  - **Order**: entry names ascending. This is fixed here, not left to design — it yields
    `a-…` through `j-…` for the current and any future phase letter, and it is what
    `CWF::TemplateCopier::Core::discover_templates` already does (`Core.pm:94`).
  *Acceptance*: a **one-shot migration check** run during `f-implementation-exec` compares
  the derived result against the pre-change literal for all five types with `is_deeply`,
  order included, and its output is recorded in the f-file. It does **not** land as a
  permanent test fixture: a frozen five-type literal in `t/` is the same hand-maintained
  copy this task deletes, moved house, and it would make the next phase addition two edits
  rather than one `ln -s`. What lands permanently is FR9's round-trip plus cheap invariants
  (every type non-empty, first entry `a-`, last `j-`, list sorted).

- **FR3 — Derivation keys on entry name, not on the entry being a symlink.**
  A `.cwf/templates/<type>/` entry names a phase whether it is a symlink into
  `.cwf/templates/pool/`
  or a regular file. `cwf-manage update` has historically produced regular files where
  symlinks were expected — that is exactly the case `CWF::Validate::Templates` exists to
  report — and a project in that state must not silently lose phases from its enumeration.
  *Acceptance*: with a per-type entry replaced by a regular file, the derived list is
  unchanged; the templates validator still reports the violation. Reporting stays with the
  validator; derivation does not become a second, quieter validator.

- **FR4 — A failed derivation warns; it does not fail silently, and it does not throw.**
  Where the derivation cannot produce a non-empty list for a **known** type — the directory is
  absent, unreadable, or holds nothing that qualifies — it emits a warning naming the directory
  and returns an empty list.
  *Acceptance*: the warning is asserted (not merely the empty return), and it names the
  directory. One branch, one message; the three underlying causes are not separately specified.

  **Why a warning and not a throw** *(owner decision; this replaces an earlier draft of FR4
  that required a throw, and FR6a, which specified per-caller recovery for it)*:
  - `get_workflow_files` cannot fail today, and making it throw obliges **every** caller to
    acquire a recovery posture. That is a larger change than this task's goal, and it is the
    work the follow-up item does properly.
  - The existing guard at `cwf-checkpoint-commit` lines 259-263 already handles an empty list
    by warning and declining to record an anchor. Its own comment calls it "Defensive, and NOT
    reachable today". A warning makes it reachable — the outcome that comment was written for.
    A throw would instead have required **deleting** it.
  - The earlier argument for the throw was overstated. It claimed a silent short list produces
    an irreversible wrong record; it does not — nothing is destroyed, and re-running after a fix
    yields the right answer. The accurate and smaller claim is that the failure would otherwise
    have *no signal at all*, and a warning supplies one.

  **What this knowingly leaves open**, recorded so it is not mistaken for an oversight: two
  consumers receive the empty list and degrade in the direction that looks clean —
  `security-review-changeset` builds a changeset covering no files, which reads as "nothing
  changed", and `CWF::SubtaskGate` finds no blocking phases and passes a child it could not
  evaluate. Both warn, neither is silent, and both belong to the follow-up item's gate half.

- **FR4a — The task-type argument is validated before it becomes a path component.**
  Today `$task_type` is only a hash key, so an arbitrary string is harmless. After FR1 it is
  interpolated into `.cwf/templates/<type>/` and read. Every in-tree caller currently
  launders it through a `[a-z]+` capture over an on-disk basename
  (`CWF::TaskPath::parse_dirname:148` and the callers that reuse it), but
  `get_workflow_files` is in `@EXPORT_OK`, so that is a caller invariant, not a guarantee.
  *Acceptance*: the function validates the type itself — membership of the canonical set,
  or failing that an anchored `\A[a-z]+\z` — and rejects rather than reading. Tests cover
  `..`, `../pool`, a leading `/`, an embedded `/`, the empty string and `undef`. In
  particular an empty or undefined type must not reach `.cwf/templates//`, whose listing is
  non-empty and would return a plausible-looking wrong answer that satisfies every other
  criterion here.

- **FR4b — The unknown-type contract is preserved explicitly.**
  `V21.pm:122` is `return $WORKFLOW_FILES{$task_type} || $WORKFLOW_FILES{feature}` — an
  unrecognised type silently yields the feature list, and three places depend on it:
  `t/workflowfiles-v21.t:62-67` asserts it, `t/lib/CWFTest/Fixtures.pm:44` comments that it
  relies on it, and `CWF::Validate::TemplateRefs:107-111` calls `V20::get_workflow_files`
  with V21's type list because of it.
  Under derivation, "unknown type" and "absent directory" would collapse into one condition,
  making FR4's loud rule and FR6's no-weakened-tests rule jointly unsatisfiable. They are
  separated here: a type **outside** the canonical set returns the feature list as today —
  now as an explicit branch rather than a hash-miss side effect — and FR4's loud cases apply
  only to a type **inside** it. This preserves behaviour rather than changing it, so AC7
  holds.
  *Acceptance*: `get_workflow_files('nonexistent')` returns the feature list;
  `t/workflowfiles-v21.t:62-67` passes unmodified.

- **FR5 — The canonical task-type list is bounded by a positive test, never a name denylist.**
  `supported_types()` currently derives from `%WORKFLOW_FILES` keys and feeds
  `CWF::Validate::Config` (the canonical list a project's `supported-task-types` is checked
  against, `Config.pm:79-94`) and `CWF::Validate::Templates` (`:31`). `.cwf/templates/`
  today contains four non-task-type entries, not two: `.cwf/templates/pool/`,
  `.cwf/templates/install/`, `.cwf/templates/.claude/` and
  `.cwf/templates/cwf-project.json.template`.

  **FR5 is withdrawn** *(owner decision)*. The design chose a **closed literal** for the type
  list (D8), which reads no directories at all — so the event FR5 guards against cannot occur,
  and its acceptance criterion ("a newly created stray directory does not widen the list")
  asserted that a literal is a literal: a test with no failure mode.

  It became vacuous because requirements were written before the design chose D8, and no later
  phase takes an earlier phase's requirements as its subject — the three plan-review MAPs each
  reviewed one artefact, so none of the fifteen reports caught it.

  What survives is a plain behaviour statement, already carried by FR2 and FR6:
  `supported_types()` returns exactly the five current task types. D8's forward test — every
  supported type has a template directory yielding a non-empty phase list — is the part that
  can actually fail, and it stays.

- **FR6 — Every current consumer keeps working.**
  Production consumers of `get_workflow_files` / `supported_types`: `CWF::TaskState`
  (`:312`), `CWF::SubtaskGate`, `CWF::Validate::TemplateRefs` (`:107-111`),
  `CWF::Validate::Templates` (`:31`), `CWF::Validate::Config`, `status-aggregator-v2.1`
  (`:94`), `context-inheritance-v2.1` (`:183`), `cwf-checkpoint-commit`. Test-side callers,
  which AC7 forbids weakening: `t/workflowfiles-v21.t`, `t/validate-templates.t`,
  `t/checkpoint-anchor.t`, `t/subtask-gate.t`, `t/backlog-manager.t`,
  `t/task-type-inference-rubric.t`, and the fixture `t/lib/CWFTest/Fixtures.pm` (`:45`),
  which calls it from a temp directory.
  *Acceptance*: `prove -r t/` passes with no test skipped or weakened to accommodate the
  change. Any call-site edit is a mechanical adaptation, listed in the design.

- **FR6a — withdrawn with FR4's throw** *(owner decision)*. It fixed a per-caller recovery
  policy — sweeps report and continue, single-task callers abort — for a failure mode that no
  longer exists: under FR4's warning, nothing propagates and no caller needs a posture. Its
  analysis (which callers are sweeps, which fail open, where the recovery unit actually sits) is
  **carried into the backlog item** "Task status silently drops phases from both numerator and
  denominator", which is FR6a's successor and is scheduled after this task. It is not lost, and
  it is not being redone.

- **FR7 — Task 260's interim detector is resolved deliberately, not left to rot.**
  `t/task-type-inference-rubric.t` lines 164-192 ("Assertion 3b") exists only because the
  two encodings could diverge, and it compares step **letters** only. Once there is one
  encoding it asserts a tautology.
  *Acceptance*: the test is either removed, with the reason recorded in the file it lived
  in or in this task's f-file, or restated as a genuine round-trip assertion. It is not
  left in place unexamined. Assertion **3a** (rubric table vs symlinks) is separate and
  stays — see FR1.

- **FR8 — One lister, not two.**
  `CWF::TemplateCopier::Core::discover_templates($base, $type)`
  (`.cwf/lib/CWF/TemplateCopier/Core.pm:46-97`) already reads `.cwf/templates/<type>/`,
  filters `\.template$` and sorts by name — the mechanism FR1–FR3 ask for. Landing a second
  one recreates the two-readers defect this task exists to remove, and the two would
  disagree *by construction*: `Core.pm:66-68` does `next unless -l`, silently skipping a
  regular file, which is precisely what FR3 forbids.
  *Acceptance*: the design states whether the derivation reuses, extends or supersedes
  `discover_templates`, and if two listers survive, why — in one sentence, in the design.
  A shared lister must account for `discover_templates`'s `exit 2` / `exit 3` posture
  (`Core.pm:52,58,74,82`), which cannot move into a library on the `cwf-status` path and
  must become FR4's throw.

- **FR9 — A symlink change moves the enumeration, demonstrated.**
  *Acceptance*: against a **temporary** template tree, adding and removing a phase entry for
  a type changes what `get_workflow_files` returns for that type with no other file edited.
  The live `.cwf/templates/` tree is not mutated (see Constraints).

### User Stories

- **As a CwF maintainer** I want adding a phase to a task type to be one `ln -s` **so that**
  I cannot land half a change that writes a file no consumer can see — the failure Task 260
  hit.
- **As a CwF user** I want status, completeness and plan review to enumerate exactly the
  files my task actually got **so that** a phase cannot read as Finished while an unfinished
  file sits beside it.

## Non-Functional Requirements

### Performance (NFR1)
- `get_workflow_files` moves from a hash lookup to work that touches the filesystem. It is
  called inside loops over tasks (`status-aggregator-v2.1`, `cwf-status` across the whole
  `implementation-guide/` tree), so the cost would otherwise be multiplied by task count.
- **No cache.** *(Owner decision, taken at the end of the plan phases; this supersedes an
  earlier draft of this requirement that mandated a per-process memo.)* The derivation reads
  five directories of ~10 entries. Against a sweep that already `stat`s and reads several files
  per task, that is not a measurable cost — and the memo's price was real: state living outside
  the function's arguments, a staleness precondition to state and honour, and a test-only
  `_reset_cache` on a shipped module's surface.
- The earlier reasoning ("cheaper than benchmarking") compared the memo against *measuring*,
  never against *doing nothing*. Recorded so the comparison is not made that way again.
- If a measurement ever shows the read matters, the memo is a four-line addition; it must then
  be keyed by templates directory and resettable, for the reasons the earlier draft gave.
- Per R4 this is the last consideration; correctness (FR2, FR4, FR4a) and clarity outrank it.

### Usability (NFR2)
- A failure under FR4 names the directory it could not read and what the caller was asking
  for, in the `[CWF]` prefixed style the existing helpers use — not a bare Perl `readdir`
  error.
- No change to any command's arguments or output in the healthy case.

### Maintainability (NFR3)
- Net line count should fall: a ~50-line literal replaced by a smaller derivation. If it
  rises, the design says why.
- The POD in `V21.pm` currently claims single-source-of-truth for a fact it shares. After
  this task exactly one file makes that claim, and it is true.
- `.cwf/docs/abstractions/central-template-pool.md` names this pairing; it must not be left
  describing a two-encoding arrangement that no longer exists.

### Security (NFR4)
- Filenames derived from a directory listing become part of paths that consumers open and,
  in the review path, part of enumerated content that reaches an LLM. Entry names are
  therefore bounded by an **anchored** pattern rather than trusted verbatim — the same
  discipline the hook path applies to marker-derived path components. The concrete shape,
  fixed here so the constraint is falsifiable: `\A[a-j]-[a-z-]+\.md\.template\z`, anchored
  `\A…\z` and not `^…$`.
- `readdir` output must not be able to introduce `.`/`..`, a dotfile, an absolute path, a
  newline, or a name escaping the task directory into any consumer's path construction. The
  anchored pattern above is the mitigation for both the path-safety case and the
  content-reaching-an-LLM case; a `basename()` call is not a substitute.
- FR4a covers the other direction: the type argument that *selects* the directory.
- No change to file permissions or to the hash manifest's coverage; edited hash-recorded
  files get a sha256 refresh in the same commit, and recorded modes remain a ceiling.

### Reliability (NFR5)
- FR4 is the reliability requirement: the failure direction must be loud, never a
  plausible-looking short list.
- Derivation is read-only. Nothing in this task writes, deletes or repairs a template entry
  — repair stays with `cwf-manage update` / `fix-security`.
- No state is carried between processes; if a cache exists it lives no longer than one
  process (NFR1).

## Constraints
- Perl core modules only; `use utf8;` in every file; POSIX-only.
- `git ... -z` for any git path handling (none expected here).
- The five current types' phase sets are frozen by FR2 — this task must not take the
  opportunity to change one.
- `.cwf/lib/CWF/WorkflowFiles/V21.pm` is hash-recorded; the manifest is refreshed in the
  same commit as the edit.
- Test fixtures create task trees in temp directories; whatever root-resolution the design
  picks must work there without a test being weakened to suit it.
- **The repo root must not reach the function as a caller-settable package variable.** A
  settable `our $ROOT` that fixtures poke would make the interface a variable and the result
  depend on hidden state. An argument, or resolution from the module's own location, or a
  documented accessor — not a global.
- The task must not alter `.cwf/templates/` content — the symlinks are the input, not the
  subject. Every test that needs a mutated template tree builds a temporary one.
- **The task-type *list* is out of scope** *(owner decision, reaffirmed after FR5's
  withdrawal)*. Two further encodings of it exist — the literal fallback at
  `.cwf/scripts/command-helpers/template-copier-v2.1:227`
  (`[qw(feature bugfix hotfix chore discovery)]`) and `CWF::Backlog::_load_supported_types`
  (`Backlog.pm:737-746`), which reads the project config instead. Three reviewers raised
  them. They are a different fact from the per-type *phase set* this task owns, and folding
  them in widens the goal. Put to the owner and confirmed out of scope; recorded here for a
  future task.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: >1 week? No — ~1 day.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No — one concern (where the per-type phase set
      lives). The type-list question is adjacent and is out of scope.
- [ ] **Risk**: High-risk components needing isolation? No — risk is concentrated in one
      function; isolating it buys nothing.
- [ ] **Independence**: Separable parts? No — FR1 (delete the hash) and the derivation must
      land together or the tree is inconsistent between them.

**Result**: 0 of 5 signals triggered. No decomposition.

## Open Decisions Carried Into Design

Closed by this phase (they were mechanism questions with an answer the requirements needed):
- **Failure outcome** — a warning plus an empty return (FR4). *Owner decision; an earlier draft
  said throw, and FR6a specified the per-caller recovery that a throw would have needed.*
- **Cache** — none (NFR1). *Owner decision; an earlier draft memoised per process.*
- **Order** — entry names ascending (FR2).
- **Type-list bound** — no longer a requirement (FR5 withdrawn); the design's closed literal
  makes the question moot.
- **Unknown type** — feature fallback preserved as an explicit branch (FR4b).

Still open, and genuinely design's to answer:
1. How the module learns the repo root. Constrained, not chosen: not a caller-settable
   package variable (Constraints); must work in temp-dir fixtures. The leading candidate is
   resolution from the module's own location — `.cwf/lib/CWF/WorkflowFiles/V21.pm` is a
   fixed depth below `.cwf/`, so `templates/` follows without a caller, a config read or a
   `git` call, and `get_workflow_files($task_type)` keeps its signature. An optional override
   argument would serve the tests.
2. FR8: reuse, extend or supersede `CWF::TemplateCopier::Core::discover_templates`, and what
   becomes of its `exit`-on-error posture.
3. `V20.pm`: changed or explicitly frozen as a historical format, with the reason stated.
   ("Not mentioned" is a defect, not a default.) It is live —
   `CWF::TaskState:312-313`, `CWF::Validate::TemplateRefs:107-111`, `t/workflowfiles-v20.t`.
4. FR7: Assertion 3b retired or restated as a round-trip.

All owner decisions are now taken: no memo, no throw (warning only), type list out of scope,
FR5 withdrawn.

## Acceptance Criteria
- [ ] AC1: `%WORKFLOW_FILES` is gone from `V21.pm`; every per-type step set still stated by
      hand in the tree is covered by a test comparing it to `.cwf/templates/<type>/` (FR1).
- [ ] AC2: The one-shot migration check run in `f-implementation-exec` shows the derived list
      `is_deeply`-identical, order included, to the pre-change literal for all five types,
      and its output is recorded there. No frozen five-type literal lands in `t/` (FR2).
- [ ] AC3: Against a temporary template tree, adding and removing a phase entry changes what
      `get_workflow_files` returns for that type with no other file edited; the live
      `.cwf/templates/` tree is not mutated by any test (FR9).
- [ ] AC4: A per-type directory that yields no phase list produces a **warning naming the
      directory**, and the warning itself is asserted — not merely the empty return (FR4).
- [ ] AC4a: `..`, `../pool`, a leading `/`, an embedded `/`, the empty string and `undef` are
      each rejected as a task type before any path is formed — in particular the empty type
      does not list `.cwf/templates/` itself and return a plausible non-empty set (FR4a).
- [ ] AC4b: `get_workflow_files('nonexistent')` returns the feature list, and
      `t/workflowfiles-v21.t:62-67` passes unmodified (FR4b).
- [ ] AC5: A regular file in place of a symlink does not shrink the derived set, and
      `cwf-manage validate` still reports it (FR3).
- [ ] AC6: `supported_types()` is exactly the five current task types (FR2/FR6). *The
      stray-directory clause is withdrawn with FR5 — the closed literal reads no directories,
      so it tested nothing that could fail.*
- [ ] AC6a: A type directory seeded with a dotfile, a non-phase-shaped name and a
      traversal-shaped name yields the unchanged phase list, and none of those names reaches
      any consumer's path construction — asserted as rejections, not inferred from the list
      looking right (NFR4).
- [ ] AC6b: *(withdrawn with FR6a — no caller acquires a recovery posture in this task. The
      successor backlog item owns it.)*
- [ ] AC7: `prove -r t/` passes with no test skipped, weakened or deleted to accommodate the
      change; `cwf-manage validate` reports OK (FR6).
- [ ] AC8: *(withdrawn with the memo — owner decision. A test mutating a temp tree and
      re-reading sees the new set trivially, because nothing caches.)*
- [ ] AC9: Assertion 3b resolved with its reasoning recorded, and Assertion 3a still passing
      (FR7, FR1); the design states whether the derivation reuses or supersedes
      `discover_templates` (FR8); `central-template-pool.md` no longer describes a
      two-encoding arrangement (NFR3).

## Plan Review — requirements

Plan revision reviewed: `711d035fc6eff9d260efe076c2dbf2fbe163f3b4`
Run key: `711d035fc6ef`

### Improvements Review

**State**: findings

Summary: an existing directory-lister already does the derivation and would be duplicated; a frozen five-type literal test fixture reinstates the hand-maintained copy being deleted; a whole-tree performance baseline is mandated where a per-process memo removes the question; module-relative path resolution avoids a new parameter and all call-site edits

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/plan-reviews/requirements/711d035fc6ef/improvements.md`

### Misalignment Review

**State**: findings

Summary: plan claims one source of truth for the per-type phase set but leaves a second hand-maintained copy (the task-type inference rubric table) and an existing symlink-reading derivation in the template copier unaddressed, plus an unpreserved unknown-type fallback

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/plan-reviews/requirements/711d035fc6ef/misalignment.md`

### Robustness Review

**State**: findings

Summary: a missing template directory and an unrecognised task type become the same condition once the hash is derived, so the loud-failure rule and the keep-the-feature-fallback rule cannot both hold; also the non-task-type exclusion list misses two entries that exist today, and the filename-bounding rule has no test

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/plan-reviews/requirements/711d035fc6ef/robustness.md`

### Security Review

**State**: findings

Summary: refactor makes a task-type string into a filesystem path component but only the directory listing's output is constrained, not that input; the loud-failure set misses the bogus-type case that returns a plausible non-empty list; the canonical-type bound is not required to be fail-closed; and the security NFR has no acceptance criterion

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/plan-reviews/requirements/711d035fc6ef/security.md`

### Best-Practice Review

**State**: findings

Summary: making phase enumeration able to fail loudly changes the contract for whole-tree loop callers that previously could not fail, and nothing says whether one unreadable directory aborts a 260-task sweep or is skipped

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/plan-reviews/requirements/711d035fc6ef/best-practice.md`

### Mechanical check

4 `path-advisory` findings, all resolved by rewriting the referenced paths in full
(`.cwf/templates/pool/`, `.cwf/templates/install/`) and by dropping a line-range suffix that
made a real file path unresolvable.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Requirements met as written, with two withdrawn in place by owner decision: FR5, and the
consumer recovery policy FR6a (handed to the successor backlog entry *"Task status silently
drops phases from both numerator and denominator"*). The environment-failure contract landed
as warn-and-return-empty rather than throw.

**FR4 carries a claim now known to be false.** It states `security-review-changeset` fails
open on an empty phase set. TC-17's inspection at g-phase refuted this: the helper
*over-supplies* — the anchor falls back and widens the window, and the derived exclusion class
empties so more files are supplied. `CWF::SubtaskGate` is the one genuine fail-open site and
now carries the whole case. The BACKLOG entry was corrected; **this file was not**, because
amending it requires re-entering `/cwf-requirements-plan` — an owner decision, not a
unilateral exec-phase edit.

## Lessons Learned
Disclosing the `SubtaskGate` fail-open path here, before exec, worked exactly as intended:
both exec-phase reviewers recognised it as owned and deferred rather than re-raising it.
Pre-disclosure of a known, accepted weakness is cheaper than defending it twice.

The counter-lesson is FR4 itself: a requirement may assert a fact about another component,
and that assertion is not verified by anything until an exec phase happens to check it. Three
artefacts repeated this one unchecked claim.
