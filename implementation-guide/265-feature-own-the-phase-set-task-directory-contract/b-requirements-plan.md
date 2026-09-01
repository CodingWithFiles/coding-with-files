# Own the phase-set/task-directory contract - Requirements
**Task**: 265 (feature)

## Task Reference
- **Task ID**: internal-265
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/265-own-the-phase-set-task-directory-contract
- **Template Version**: 2.1
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define functional and non-functional specifications for owning the phase-set/task-directory
contract in one module with a step iterator, and for carrying the undeterminable-set signal
through to the completion answers.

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

## Cluster Re-Read (state at baseline `c7460f5b`)

The source entry required every member be re-read before use. Done; findings below are
what the requirements are written against, not what the entries say.

**Live, and confirmed by reading:**
- *Unrecognised task type falls back to the feature phase set silently* — **live in both
  backends, and the backlog entry's own correction is itself wrong.** Task 261 did not
  remove the fallback from V21; it moved it into
  `CWF::WorkflowFiles::template_phase_entries:217` (`$type = 'feature' unless grep …`),
  where it is silent. `V20::get_workflow_files:103` still has `|| $WORKFLOW_FILES{feature}`.
  The contract block records it as condition **C4**, so an unsupported type is
  `determined => 1` over the wrong set — the one condition in the space that answers
  confidently and wrongly. `cwf-checkpoint-commit:250-258` already names it as a cause it
  cannot report.
- *One phase-letter definition, N independent inverse derivations* — live, and there are
  **five**, not the four recorded: `.cwf/lib/CWF/PlanningGuard.pm:131`,
  `.cwf/scripts/command-helpers/cwf-checkpoint-commit:66`,
  `.cwf/scripts/command-helpers/template-copier-v2.1:526`,
  `.cwf/scripts/command-helpers/security-review-changeset:1095`, and
  `.cwf/scripts/command-helpers/cwf-checkpoint-commit:276`
  (`substr $files->[$idx + 1], 0, 1` — the same inverse taken positionally, which is why
  a `[a-j]-` grep misses it). Two anchorings (`^` vs `\A`), and template-copier strips
  `.md` as well. The forward definition is
  `.cwf/lib/CWF/WorkflowFiles.pm:119` (`phase_entry_name`).
- *The type sniff written three times* — live: `.cwf/lib/CWF/TaskState.pm:960`,
  `.cwf/scripts/command-helpers/status-aggregator-v2.1:96`,
  `.cwf/scripts/command-helpers/context-inheritance-v2.1:171`, all
  `/^[0-9.]+-([a-z]+)-/` with a `'feature'` default. `.cwf/lib/CWF/TaskPath.pm:148` and
  `.cwf/scripts/command-helpers/status-aggregator-v2.1:308` are a fourth and fifth
  reading of the same name with a different capture, and
  `.cwf/lib/CWF/TaskPath.pm` `parse_dirname` a sixth with `(\w+)` and no default.
- *A seventh, un-recorded copy of the membership test* —
  `.cwf/lib/CWF/Validate/Workflow.pm:63-68` (`_is_workflow_file`) classifies phase files
  by `/^[a-j]-[A-Za-z0-9-]+\.md$/` plus a hand-kept `%V1_NAMES` list, and `:30-44` scans
  every task directory to apply it. Raised at review; it was in no cluster entry.
- *`state_done` answers 0 for an undeterminable set* — live:
  `.cwf/lib/CWF/TaskState.pm:965` (`_get_all_statuses`) returns `()` on `!determined`,
  `:113` (`state_done`) turns that into `0`. Four consumers read it as a number:
  `.cwf/lib/CWF/TaskContextInference.pm:397` (unguarded),
  `.cwf/lib/CWF/SubtaskGate.pm:156`,
  `.cwf/scripts/command-helpers/status-aggregator-v2.1:162`, and
  `.cwf/scripts/command-helpers/status-aggregator-v2.0:93` — the last never sees
  `determined` at all.
- *Two hand-rolled pre-checks* — live: `.cwf/lib/CWF/SubtaskGate.pm:229-234` (re-asks
  `phase_set` and avoids `state_done`; `:152-156` concedes the answer would be "0 by
  default rather than by measurement") and
  `.cwf/scripts/command-helpers/status-aggregator-v2.1:135-158` (`calculate_progress`
  calls `list_v21` first purely to learn whether `state_done` is meaningful).

**Live, but not the shape the entry describes:**
- *The "over" direction is detected nowhere* — the *detection gap* is live; the
  **premise of a two-item exception list is wrong**, and a sweep at review said so. Task
  directories legitimately hold non-phase entries in quantity: 14 `plan-reviews/`
  directories, 3 `evidence/`, 3 `changeset-reviews/`, and the files
  `requirements-review-reports.md`, `implementation-review-reports.md`, `validation.md`,
  `recommendations.md`, `audit-appendix.md`, `inventory-summary.md`,
  `acceptance-census.tsv`, `verdict-census.tsv`, `verdict-census.sh`,
  `verdict-census.err`. This class is **already recorded policy**, not a discovery:
  `.cwf/lib/CWF/Validate/Workflow.pm:49-57` states it, and
  `.cwf/docs/abstractions/wf-phase.md` § "Where it leaks" records that "one phase, one
  file" fails for `b`, `c`, `d`, `f` and `g`. Of the two named carve-outs, the legacy
  missing-`b-` one is live (`.cwf/lib/CWF/SubtaskGate.pm:238-253`); the leftover-`c-`
  one (`.cwf/scripts/command-helpers/cwf-checkpoint-commit:267-273`) has **zero
  instances on disk** — no `chore` or `hotfix` directory holds a `c-` file, and
  `c-design-plan.md` is in bugfix's template set, so the 94 bugfix `c-` files are
  expected.

**Partly done, so smaller than recorded:**
- *Consolidate the five wf-layout derivations in `security-review-changeset`* — the
  *disposition* is already centralised in
  `.cwf/scripts/command-helpers/security-review-changeset:775` (`phase_files`). What
  remains is three copies of the step→index match (`:796`, `:1030`, `:1088`) and one
  letter strip (`:1095`), which FR3 covers.

**Not re-verified here**, and deferred to design because each is a scope question rather
than a fact: *Task status silently drops phases*, *Status sweep picks one aggregator
version*, *Exec skills suggest a Next Action the task type has no phase for*, *Document
Workflow Phase Sequences by Task Type*, *interface-based version dispatch*, *Versioned
command-helpers duplicate their Core module*, *Unify implementation-guide directory-scan
helpers*, *`workflow-manager status` aggregate percentage weighting*.

## Functional Requirements
### Core Features
- **FR1 — One owned answer to "which phase set does this task directory expect".**
  Resolving the format version, the task type and the set is one operation with one
  owner. A consumer holding a task directory obtains the set (in the Task 264
  determinability-carrying shape) without performing any of the three steps itself.
  *Acceptance*: the three `/^[0-9.]+-([a-z]+)-/` + `'feature'` copies are gone, and no
  consumer names a version backend directly —
  `.cwf/scripts/command-helpers/status-aggregator-v2.1:113` and
  `.cwf/scripts/command-helpers/context-inheritance-v2.1:186` call
  `CWF::WorkflowFiles::V21::phase_set` today, pinning a backend rather than going through
  the dispatcher. (The earlier "no consumer detects the format version" clause is
  dropped: `.cwf/lib/CWF/TaskState.pm:344-349` is already the sole detect, so it was
  inert.)

- **FR1a — The unsupported-type answer is decided, not inherited.** Condition **C4** of
  the contract (`.cwf/lib/CWF/WorkflowFiles.pm:284`) answers `determined => 1` over the
  *feature* set for a well-formed but unsupported type — the one condition in the space
  that answers confidently and wrongly, silently, in both backends
  (`.cwf/lib/CWF/WorkflowFiles.pm:217`, `.cwf/lib/CWF/WorkflowFiles/V20.pm:103`). This
  task must state the required answer rather than preserve it by omission, and the same
  applies to a directory name that does not parse as `<num>-<type>-<slug>` at all, which
  today also becomes `feature`.
  *Constraint on the answer*: widening the accepted type charset is **not** an available
  resolution. An out-of-charset type keeps failing closed to `determined => 0` (C5),
  never to a set. Changing C4 is a behaviour change for installed projects and needs a
  rollout answer in phase `h`.

- **FR1b — `CWF::TaskPath::detect_format` gets a stated disposition.**
  `.cwf/lib/CWF/TaskState.pm:335-336` records that `phase_set` deliberately does *not*
  use it, because its file-based rule is broader and would disagree with the aggregation.
  That decision is either upheld (and the two detectors are documented as answering
  different questions) or reversed with a reason. It must not be reversed silently by a
  consolidation that never names it.

- **FR2 — One owned comparison of the set against the directory.** The comparison
  answers, in one call, which expected files are present, which are missing, and which
  entries in the directory are not in the set. Each consumer takes its own *disposition*
  on that result — dispositions differ legitimately and are not being unified — but no
  consumer performs its own scan or its own membership test.
  *Acceptance*: the two consumers that actually iterate the set against the filesystem —
  `.cwf/lib/CWF/SubtaskGate.pm:256-258` and
  `.cwf/scripts/command-helpers/status-aggregator-v2.1:117-125` (`list_v21`) — obtain the
  comparison instead. `.cwf/lib/CWF/Validate/Workflow.pm:63-68` either joins them or is
  documented as a legitimately independent classifier with the reason stated.
  `security-review-changeset` and `cwf-checkpoint-commit` are **not** FR2 consumers: they
  look one name or letter up in the ordered set, which is FR3's question, and forcing a
  present/missing/unexpected triple on them would be a wider interface than any caller
  wants.
  *Condition space*: the comparison's failure conditions are closed and stated, as
  `phase_set_from_dir`'s are — at minimum: task directory missing, `opendir` failure, an
  expected phase name present as a directory, a dangling symlink, a symlink resolving
  outside the task directory. Each has a stated classification, because *present*,
  *missing* and *unexpected* are three different downstream answers and the subtask gate
  fails closed on one of them.
  *Classification is `lstat`-based.* Both current sites test with `-f`, which follows
  symlinks, so a task-directory entry symlinked to a file outside the tree reads as
  "expected file present" and is then read by status, `cwf-checkpoint-commit` and
  `security-review-changeset`. A non-regular entry is never counted as an expected file
  present.

- **FR3 — A step iterator over the resolved set.** "Which phase is this?", "what comes
  next / previous?" and "is this phase in this type's set at all?" are answered from the
  resolved set by one shared iterator. The phase-letter inverse derivation exists once,
  as the stated inverse of `phase_entry_name`.
  *Acceptance*: the **five** inverse derivations (see the re-read above, including the
  positional `substr` at
  `.cwf/scripts/command-helpers/cwf-checkpoint-commit:276`) become one call; the three
  step→index matches in `security-review-changeset` (`:796`, `:1030`, `:1088`) become
  one; `cwf-checkpoint-commit`'s next-phase resolution uses the iterator. A consumer
  asking for the phase after the last one gets a stated answer, not `undef` by
  array-index accident.

- **FR4 — A directory entry outside the expected set has a stated class and an
  observable disposition.** Such an entry is currently invisible to status, the subtask
  gate and the changeset builder. Three corrections to how this was first written, all
  from review:
  1. **Reuse the recorded policy, do not derive a new one.**
     `.cwf/lib/CWF/Validate/Workflow.pm:49-57` already states that a task directory holds
     phase files *and* sidecar artefacts; `.cwf/docs/abstractions/wf-phase.md` § "Where
     it leaks" already records that one-phase-one-file fails for `b`, `c`, `d`, `f`, `g`.
     The deliverable is one centralised statement of that policy, not a second one.
  2. **Classes, not instances.** The policy is a *rule* — CwF-produced sidecars, older
     format layouts, legacy retroactive-phase gaps — expressible against a project whose
     task-directory history this repo has never seen. An allowlist fitted to this repo's
     161 directories would mark an installing project's legitimate history as unexpected
     on first run. The requirement states the first-run disposition for such a project.
     The leftover-`c-`-in-chore branch is written **only if** the sweep finds a member;
     it has none here.
  3. **Format-version scope is stated.** v2.0 and v1.0 directories share few or no names
     with the v2.1 set; the requirement says whether they are compared at all and against
     what.
  *Disposition*: report-only for pre-existing directories. Blocking on 161 directories
  this task does not control — including the three recorded header-drift dirs 27–29 — is
  an open-ended scope hazard on the one requirement here that is not consolidation.
  Whether it later becomes blocking is a separate decision.
  *Acceptance*: the no-false-alarm property is a **test** over the task enumeration
  (`.cwf/lib/CWF/TaskPath.pm:227`) folded with FR2's comparison, re-asserted on every
  `prove -r t/` — not a prose snapshot that is wrong the day a directory is added. A
  short written rule states *why* each class is history; the test enumerates the
  instances.

- **FR5 — The undeterminable signal survives into the completion answers.** A consumer
  asking a completion-shaped question about a task whose phase set could not be
  determined receives an answer distinguishable from "0% — fresh" and from "100% —
  finished", without pre-checking anything.
  *The answer's shape is stated, and its context behaviour with it.* The defect being
  fixed is a list-context return collapsing to nothing
  (`.cwf/lib/CWF/TaskState.pm:965` → `:113`); an answer that is distinguishable in scalar
  context but collapses to an empty list one call up reproduces it at a new site. The
  requirement names the scalar- **and** list-context result, and no consumer may convert
  it by falling through an empty list.
  *All three conditions get an answer.* `.cwf/lib/CWF/TaskState.pm:160-167` records that
  the empty-`@statuses` guard covers three: the set could not be determined; the set is
  fine but no expected file is on disk (a genuinely fresh task); every status parsed as
  `Unknown`. Each gets a stated answer — reclassifying a fresh task as undeterminable is
  a new wrong answer traded for the old one.
  *Every consumer is named, v2.0 included.* The four readers listed in the re-read each
  get a required behaviour, including
  `.cwf/scripts/command-helpers/status-aggregator-v2.0:93`, which calls `state_done`
  directly and never sees `determined`. This is where FR5 and FR7 meet: if the shape
  changes, FR7's "v2.0 unchanged" cannot also hold, and the owner decides which gives.
  *Acceptance*: both hand-rolled pre-checks are deleted, not merely bypassed;
  `.cwf/lib/CWF/TaskContextInference.pm:397` is correct by construction rather than by
  `0 >= 100` being false.

- **FR6 — A future consumer cannot silently reproduce the defect.** Task 264's belt rule
  (`CWF::Validate::PerlConventions`, `phase_set_contract`) keys on `get_workflow_files`,
  so a consumer that calls only `state_done` — or that hand-rolls the type sniff, the
  version detect or the directory scan FR1–FR3 now own — is invisible to it. The rule
  must cover the surfaces a thirteenth consumer can actually reach after this task.
  *Acceptance*: a deliberately-defective consumer in a **temporary** scan root is
  reported for each route FR1–FR3 close.
  `CWF::Validate::PerlConventions::validate($root)` takes the root as an argument
  (`.cwf/lib/CWF/Validate/PerlConventions.pm:83-84`) and `t/phase-set-consumers.t`
  already builds a temp task-tree fixture, so this needs no defective file in the live
  tree — which would leave `cwf-manage validate` permanently red and contradict FR7.

- **FR7 — Behaviour outside the contract is preserved.** Every currently-correct answer
  stays correct: the full suite passes, `cwf-manage validate` is clean, and the v2.0
  format path keeps its present behaviour unless design surfaces a reason and the owner
  agrees to it.
  *Acceptance*: characterisation tests over the current `state_done` /
  `state_achievable` / phase-set answers exist **before** the semantics change, and pass
  after — **except for the intentionally-changed answers, which are enumerated**. Without
  that clause the criterion contradicts FR5 and cannot be satisfied.
  *And each defect fix has a test that fails today*: for FR1a, FR4 and FR5, a test that
  fails at baseline `c7460f5b` and passes after. A change with only both-ends-green tests
  has not demonstrated it changed anything.

- **FR9 — Every new installed artefact is registered.** `cwf-manage validate` is
  allowlist-driven over `.cwf/security/script-hashes.json` and never scans for
  unrecorded files, so a new module or a new behaviour-binding document under `.cwf/`
  that nobody registers is invisible to the integrity gate permanently. FR1–FR3's owner
  and FR4's written policy are both such files.
  *Acceptance*: every file this task adds under `.cwf/` is recorded in
  `script-hashes.json` with its permissions, FR4's policy document included — it binds
  consumer behaviour, which is the test that makes a document a script.

- **FR8 — The backlog is reconciled.** Every cluster member this task closes is retired
  against 265; every member it does not close stays open with its re-read status
  corrected (the *Unrecognised task type* entry is wrong today and must not be left
  wrong). Residue is recorded as its own entry.
  *Acceptance*: no cluster entry survives this task still describing the tree
  inaccurately.

### Out of scope
- *A malformed subtask type makes the child invisible to the subtask gate* — the owner
  excluded it. FR1 touches its subject (`resolve_num`'s `[a-z]+` against
  `parse_dirname`'s `(\w+)`): where they collide, surface the collision as a decision,
  do not resolve it here.

### User Stories
- **As a maintainer adding the thirteenth phase-set consumer** **I want** the phase set,
  its comparison against a task directory, and the phase order to come from one place
  **so that** I cannot omit a check that the other twelve happen to make.
- **As an operator** **I want** a task whose phase set cannot be determined to say so
  **so that** I do not read a confident 0% as a fresh task or an empty set as a finished
  one.

## Non-Functional Requirements
### Performance (NFR1)
- The comparison reads each task directory at most once per call: one listing replacing
  N stats is acceptable, N listings is not. This is the structural claim and it is
  checkable by inspection.
- The timing claim needs a baseline or it is not a requirement: `cwf-status` over the
  whole tree is measured at `c7460f5b` **before** the change and re-measured after, both
  figures recorded. An unmeasured "not measurably slower" is unfalsifiable.
- No new process spawns on any path that has none today.

### Usability (NFR2)
- A diagnostic names the damaged thing (the template directory, by type), never the
  innocent task directory — the rule `status-aggregator-v2.1:143-148` already follows.
- Repeated diagnostics are keyed so one broken type in a tree of N tasks emits one line,
  not N.
- An unexpected-file report tells the operator which of the two classes it is and what,
  if anything, to do; "unexpected" alone is not actionable.

### Maintainability (NFR3)
- **Net moving parts must fall.** This task is a consolidation: adding an owner without
  deleting the copies it replaces is failure, not partial success. Count the derivations
  before and after and state both.
- The contract is stated once, in one place, with the other sites pointing at it — the
  pattern Task 264 established for `phase_set_from_dir` and which this extends.
- Every new surface is unit-testable without a git repository or a real task tree.

### Security (NFR4)
- The task type becomes a path component; it stays validated before any path is formed
  (`/\A[a-z]+\z/`), and `pool` must remain unreachable as a type.
- No filesystem-derived text — directory names, entry names, `$!` — reaches a `croak`
  text that is passed through verbatim to operator- and model-visible stderr. Task 264's
  literal-text guarantee is a property of that text and must not be weakened by a caller
  moving.
- **The clamp is specified, not named.** FR4 routes filesystem-controlled entry names
  into operator- **and agent**-visible output for the first time — an FR4(c) surface.
  "Clamped" alone is not testable and design can reinterpret it. The rule: a character
  allowlist, a length cap, no control bytes and no newlines; a name failing the clamp is
  reported **by count and class only and never echoed**, which is the position
  `.cwf/docs/skills/security-review.md` already takes for the `**Reviewers launched**`
  diagnostic. `phase_entry_name`'s existing safety argument
  (`.cwf/lib/CWF/WorkflowFiles.pm:245-247` — built only from `duplicate_phase_letters`,
  never from `@entries`) does **not** transfer, because FR4's diagnostics are by
  definition about names that did not match.
- Classification is `lstat`-based (see FR2) and must not follow a symlink out of the task
  directory.

### Reliability (NFR5)
- **Throw-versus-return is stated per condition, not blanket.** "The owner never dies"
  contradicted NFR4's own reference to a `croak` text, and it over-reaches: an
  undeterminable *type* is an ordinary expected outcome and belongs in the Task 264
  sentinel; a damaged or unreadable *template pool* is a failure, and `croak` is the
  library idiom for it. Each member of the closed condition space says which it is.
- The condition space stays closed and stated — a new condition means a new documented
  member, not a new return shape.
- Reporting stays non-fatal at every consumer that is non-fatal today; the subtask gate
  keeps failing closed.
- Behaviour is identical across both workflow-file format versions except where FR7
  permits otherwise.

## Constraints
- Perl core modules only; `use utf8;` in every file under `.cwf/`; shebang
  `#!/usr/bin/env perl` with `PERL5OPT=-CDSLA` supplying the I/O layers.
- Both workflow-file format versions (v2.0 and v2.1) remain supported.
- Recorded permissions are a ceiling; edited hashed scripts return to their recorded
  mode and `script-hashes.json` is updated through the documented route.
- Artefacts under `.cwf/` are installed into every CwF project, so a change here binds
  users, not just this repo; a change that alters an installed contract needs a rollout
  answer (phase `h`).
- Git paths are read with `-z`.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: Will this take >1 week? Borderline — FR1–FR3 and FR8 are mechanical;
      FR4 and FR5 are not.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes — set resolution,
      directory comparison, phase ordering, unexpected-file policy, completion semantics.
- [x] **Risk**: Are there high-risk components that need isolation? Yes — FR4 and FR5
      each carry a silent-failure mode; FR1–FR3 do not.
- [x] **Independence**: Can parts be worked on separately? Yes, along the FR1-3 /
      FR4 / FR5 seam.

4 of 5 triggered, boundaries sharper than at plan time (FR1–FR3 mechanical, FR4 and FR5
semantic). **OWNER DECISION: no decomposition — all of it in 265**, with the seam carried
as three commits rather than three task directories. See `a-task-plan.md`.

## Owner Decision Raised at Review

The best-practice lens argues the Goal pre-commits the mechanism: "in one module" loads
one owner with three concerns (set resolution, directory comparison, phase ordering),
where the guidance is to compose small surfaces and the plan's own decomposition check
triggers on the same count.

**Not applied, because the goal is owner-owned and "in one module with a step iterator"
is the owner's wording.** Recorded here as a decision: keep "one module" as stated, or
relax the Goal to "exactly one owner per question, consumers reach it without
re-deriving" and let phase `c` choose one module or three collaborating surfaces. FR1–FR3
are already written as counts of removed derivations rather than as a module count, so
either answer costs nothing here.

## Acceptance Criteria
- [ ] AC1: The phase set, its comparison against a task directory, and the phase order
      each have exactly one implementation — including
      `.cwf/lib/CWF/Validate/Workflow.pm:63-68`, which either joins them or carries a
      stated reason — and the before/after derivation counts are recorded, starting from
      **five** inverse derivations, not four (FR1–FR3, NFR3).
- [ ] AC2: A completion-shaped answer for an undeterminable phase set is distinguishable
      from both 0% and 100% in **scalar and list context**, all three empty-`@statuses`
      conditions have stated answers, and neither hand-rolled pre-check remains (FR5).
- [ ] AC3: An entry outside the expected set has a written class-based policy and a
      report-only disposition, re-asserted by a test over the task enumeration rather
      than a prose snapshot, and the policy is expressible for a project whose history
      this repo has never seen (FR4).
- [ ] AC4: A deliberately-defective consumer in a temporary scan root is reported for
      each route this task closes (FR6).
- [ ] AC5: `prove -r t/` passes, `cwf-manage validate` is clean, characterisation tests
      pass except for the enumerated intentional changes, and each of FR1a/FR4/FR5 has a
      test that fails at `c7460f5b` (FR7).
- [ ] AC6: No cluster backlog entry is left describing the tree inaccurately, and the
      seventh derivation and the sidecar reality are recorded (FR8).
- [ ] AC7: Every file added under `.cwf/` is registered in `script-hashes.json` (FR9).
- [ ] AC8: The NFRs are checkable, not aspirational — the whole-tree `cwf-status` timing
      is recorded before and after (NFR1); a broken type in a tree of N tasks of that
      type emits one diagnostic, not N (NFR2); a symlinked or non-regular entry is never
      counted present and no unclamped entry name is echoed (NFR4); every condition in
      the closed space states throw-or-return (NFR5).

## Plan Review — requirements

Plan revision reviewed: `e980f44bb8feaa095348d930db750a704c056085`
Run key: `e980f44bb8fe`

### Security Review

**State**: findings

Summary: NFR4's symlink rule covers only the unexpected-file scan, not FR2's -f presence test (SubtaskGate.pm:260, status-aggregator-v2.1:119); "clamped" is unspecified for an agent-read FR4(c) sink; and new installed artefacts are not required to be registered in the allowlist-based script-hashes.json.

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/plan-reviews/requirements/e980f44bb8fe/security.md`

### Best-Practice Review

**State**: findings

Summary: requirements pre-commit the implementation shape and leave the new failure signal's throw-vs-return, its list-context result, and the perf baseline unstated; no test is required to fail before the fix

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/plan-reviews/requirements/e980f44bb8fe/best-practice.md`

### Improvements Review

**State**: findings

Summary: the consolidation core is sound, but the unexpected-file requirement is sized against a carve-out class with no instances on disk and gates on 161 legacy directories; two acceptance criteria are already satisfied at baseline or miscount the duplications they promise to remove

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/plan-reviews/requirements/e980f44bb8fe/improvements.md`

### Robustness Review

**State**: findings

Summary: plan requires preserving a phase-set condition it identifies as answering confidently and wrongly, bases its unexpected-file policy on two carve-outs when thirteen distinct non-phase entries exist on disk, and leaves the completion-signal return shape unstated while promising one consumer is unchanged

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/plan-reviews/requirements/e980f44bb8fe/robustness.md`

### Misalignment Review

**State**: findings

Summary: the plan's inventory of duplicated phase-file logic omits a seventh copy in the validator, and its unexpected-file policy is premised on two exceptions where the tree actually holds review sidecars, evidence dirs and two older format layouts

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/plan-reviews/requirements/e980f44bb8fe/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 265
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
