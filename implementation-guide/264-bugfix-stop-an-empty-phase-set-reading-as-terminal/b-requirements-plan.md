# Stop an empty phase set reading as terminal - Requirements
**Task**: 264 (bugfix)

## Task Reference
- **Task ID**: internal-264
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/264-stop-an-empty-phase-set-reading-as-terminal
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define functional and non-functional specifications for stopping an empty phase set from
reading as terminal.

A phase set that **cannot be determined** must never be indistinguishable from a phase set
that is **empty**, and no consumer may arrive at a disposition for the first case by
accident of iterating zero elements. `CWF::SubtaskGate::_blocking_phases` does exactly
that today: an undeterminable set yields no blocking phases, the child reads terminal, and
the parent's closure gate opens. Seven other consumers hand-rolled the discrimination
correctly; the eighth omitted it — and plan review then found three further consumers,
reaching the same phase set through the version backend rather than through
`expected_files`, two of which degrade the same silent way. The owner chose the shared
abstraction with per-consumer
dispositions over a single-site fix (`a-task-plan.md`, Goal).

**Out of scope, decided at plan time (`a-task-plan.md`, OD-6)**: detecting files present in
a task directory that are *not* in the expected set. That belongs to the aggregation
refactor entry in `BACKLOG.md`, not here.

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
### The condition space
Plan review established that the a-plan's "three reachable conditions" is not exhaustive.
The full space, verified against the tree, is five — and the requirements below are stated
against all five rather than against the three:

| # | Condition | Today |
|---|---|---|
| C1 | Template directory missing | empty list, `carp` once per process |
| C2 | Template directory unreadable (`opendir` fails) | same branch as C1 (`WorkflowFiles.pm:216`) |
| C3 | Directory holds no entry matching `phase_entry_name` | empty list, `carp` |
| C4 | Type well-formed (`/\A[a-z]+\z/`) but not in `@SUPPORTED_TYPES` | silently rewritten to `feature` (`WorkflowFiles.pm:207`) — **determined**, over-blocks |
| C5 | Type fails `/\A[a-z]+\z/` | `croak` (`WorkflowFiles.pm:200`), **uncaught** in `SubtaskGate` |

C5 is reachable: `TaskPath::parse_dirname` captures the type as `(\w+)` (`:497`), so a child
directory named `12.1-Bugfix-thing` or `12.1-bug_fix-thing` yields a type the producer
rejects, and the gate has no `eval` on that path. It is the same defect class — the gate
cannot evaluate the child — with the opposite failure mode.

- **FR1 — The contract distinguishes the two states.** A caller obtaining the expected
  phase set for a task type can tell "the set could not be determined" from "the set was
  determined and is what it is", without inspecting the filesystem itself and without
  re-deriving the format version.
  - *Acceptance*: C1, C2 and C3 each yield the undeterminable indication; a shipped type
    yields the determined indication and the same ordered `a..j` list it gets today.
  - *Acceptance*: **C4 yields the determined indication** carrying the feature set. This is
    deliberate and is fail-closed under NFR4 — the feature set is the largest, so an
    unrecognised type over-blocks rather than under-blocks. It is recorded here because the
    a-plan's "three conditions" framing hid it, not because it changes.
  - *Acceptance*: the indication is obtained **identically in list and in scalar context**,
    and no consumer can reach a false "determined, empty" reading by calling in the other
    context. This is the bug's own shape — a list-returning helper whose failure is
    indistinguishable from a legitimate empty list — so the replacement must not reproduce
    it one layer up (`perl-best-practices` §119–120, §124).
  - *Acceptance*: no consumer contains a filesystem probe added to work out which case it
    is in.

- **FR2 — The subtask gate blocks on an undeterminable set.** This is the defect. A child
  whose phase set cannot be determined must **block** its parent's closure gate, not pass
  it.
  - *Acceptance*: for C1, C2 and C3, a parent with such a child is refused, and the refusal
    message names the child and says the phase set could not be determined — it does not
    report the child as terminal, and it does not report a percentage as though the
    denominator were known (`SubtaskGate.pm:133,160`).
  - *Acceptance*: **the refusal text is clamped.** `_gate_message` output is printed
    verbatim into model context — which is why `_clamp_status` (`SubtaskGate.pm:220-229`)
    exists — so no filesystem-derived string may enter the new branch unclamped. The reason
    is a fixed, closed set of tokens, or it passes through the same clamping discipline.
    `$!` from the failed `opendir`, the template directory path, and raw directory entry
    names are all named here as things that must not be interpolated raw. This bounds what
    the FR1 contract may *return*, not merely how one consumer prints it.
  - *Acceptance*: a child whose set **is** determined gates exactly as it does today —
    blocking on missing or non-terminal phase files, passing when all are terminal. The
    legacy `b-requirements-plan.md` carve-out (`SubtaskGate.pm:186-201`) is unchanged.

- **FR3 — Every consumer states its disposition.** All **eleven** production call sites
  obtain the set through the FR1 contract and each states, in its own code, what it does
  when the set is undeterminable. None reaches its behaviour by iterating an empty list.

  The a-plan counted eight. It enumerated consumers of `CWF::TaskState::expected_files`;
  three further sites reach the same phase set by calling the version backend directly and
  so were invisible to that search:

  | File | Sites | Reaches the set via |
  |---|---|---|
  | `.cwf/lib/CWF/SubtaskGate.pm` | `:184` | `expected_files` — **the defect, no guard** |
  | `.cwf/scripts/command-helpers/security-review-changeset` | `:785, :897, :911, :1022, :1082` | `expected_files` |
  | `.cwf/scripts/command-helpers/cwf-checkpoint-commit` | `:259` | `expected_files` |
  | `.cwf/lib/CWF/TaskState.pm` | `:927` | `expected_files` |
  | `.cwf/scripts/command-helpers/status-aggregator-v2.1` | `:94` (`list_v21`) | `V21::get_workflow_files` |
  | `.cwf/scripts/command-helpers/context-inheritance-v2.1` | `:183` | `V21::get_workflow_files` |
  | `.cwf/lib/CWF/Validate/TemplateRefs.pm` | `:110-111` | `V21`/`V20::get_workflow_files` |

  Two of the three new sites degrade the same silent way the gate does:
  `status-aggregator-v2.1`'s unknown-status loop is guarded at `:119` and is simply skipped
  on an empty set; `context-inheritance-v2.1` emits a structural map with no entries, so a
  child is told its parent has no content rather than that the parent could not be read.
  `TemplateRefs` is the exception and is treated as one under FR6.

  - *Acceptance*: the sites that are already correct keep their observable behaviour —
    `security-review-changeset` still widens the changeset, `cwf-checkpoint-commit` still
    records no anchor and still warns, `CWF::TaskState::_get_all_statuses` still yields no
    statuses so `state_done` still returns 0, `TemplateRefs` still refuses to run rather
    than passing everything.
  - Each of the eleven is to be judged as a decision rather than inherited; a site whose
    current behaviour is wrong is changed deliberately and named in `c-design-plan.md`.
    (Stated as direction to design, not as an acceptance criterion: nothing in
    `prove -r t/` can be red because a decision was taken by default. AC2 carries the
    observable half.)

- **FR4 — The v2.0 path satisfies the contract explicitly.** `V20::get_workflow_files`
  falls back to the feature set and therefore can never produce the undeterminable
  indication. Its compliance must be stated and asserted, not incidental.
  - *Acceptance*: a test asserts the v2.0 branch always reports a determined set, so a
    later edit that introduces an empty return is caught rather than reaching consumers.

- **FR5 — Omission by a future caller is not silently possible.** A twelfth consumer must
  not be able to obtain the set and ignore the undeterminable case without that being
  visible. Note the hazard has already materialised three times over — this is not a
  speculative requirement.
  - *Acceptance*: obtaining the set without addressing the undeterminable case either
    produces a diagnostic, or is caught by a check that enumerates the call sites.
    (A third option — "cannot compile" — is unreachable and is deliberately not offered:
    Perl has no static return-value check, so the only run-time-fatal shape is the one FR6
    forbids.)
  - *Leading candidate, named so design does not invent a wrapper*: `CWF::Validate::
    PerlConventions` already walks `.cwf/scripts` and `.cwf/lib/CWF` per file and is
    registered in `cwf-manage validate` (`.cwf/scripts/cwf-manage:641`), so a rule "a file
    calling the phase-set accessor must also call the undeterminable predicate" is a branch
    in an existing walker inside AC6's existing gate — no new abstraction, no per-call
    unpacking at eleven sites. Its cost is stated rather than hidden: a source-pattern rule
    is approximate, defeatable by an alias or indirect call, and adds false-positive surface
    to a validator that must stay green. It is judged the better trade because the failure
    being guarded is *omission*, which a coarse presence check catches precisely.
  - Documentation alone does not satisfy FR5; if design concludes it is the only
    proportionate answer, that is a deliberate reduction recorded in `c-design-plan.md`.

- **FR6 — Reporting stays non-fatal at the eleven phase-set consumers.** C1–C4 cause no
  `die`, `exit` or abort at any of them.
  - *The argument, not just the conclusion.* `perl-best-practices` §171 makes the opposite
    case well: "a caller cannot forget to notice a thrown exception; it can trivially forget
    to check a return code", with §176 specifying `Carp::croak` as the library form — and
    that is exactly what FR5 wants. It is rejected here on §175's "when not" ground: the
    failure is ordinary and locally handled, every consumer already has a correct local
    disposition, and Task 263 supplied direct evidence that a throw in a widely-called
    helper has blast radius far past its own check. `SubtaskGate` has no `eval` on its path
    — a fact about today's code, and one this task chooses not to change, because adding a
    catch at eleven consumers to enable a throw is strictly more moving parts than the
    predicate they already need.
  - **Exception, named**: `CWF::Validate::TemplateRefs` (`:121-127`) already dies on an
    under-populated set, with the argued rationale that running would "pass everything".
    That is an enforcement gate whose fail-closed behaviour is *stronger* than a blocked
    return, and FR6 does not require weakening it. Weakening it would cut against NFR4.
  - *Acceptance*: C1–C4 are exercised through the gate and through each other consumer
    without an uncaught exception; the process continues and reports.

- **FR7 — Existing diagnostics do not regress.** `template_phase_entries` keeps `carp`ing
  with the same messages and the same once-per-process keying, and `cwf-checkpoint-commit`'s
  user-visible "could not determine the phase set … no anchor recorded" warning still
  appears in that situation.
  - *Acceptance*: a test covers the `cwf-checkpoint-commit` warning, which has none today.
    That is FR7's load-bearing content — the `carp` behaviour is already covered, and
    "existing subtests pass" is AC6's job, not a separate criterion. Those subtests assert a
    bare empty-list return (`t/workflowfiles-v21.t:174-181, :192, :216`); if FR1's
    discrimination lands in the producer, their **return-shape assertions change** and that
    is expected. FR7 protects the observable warning behaviour, not the return shape.

- **FR8 — The condition-space documentation is part of the deliverable.** The five
  conditions and the eleven per-site dispositions are written down where a reader finds
  them — POD on the contract, or `c-design-plan.md` — so FR3 is verifiable without reading
  eleven call sites (`perl-best-practices` §178; `api-design-requirements`, "what can go
  wrong").
  - *Acceptance*: `.cwf/docs/abstractions/central-template-pool.md` § "Where it leaks"
    (`:66-70`) is updated in the same change. It currently records as a live constraint that
    the enumerator "must still return the full set, because an empty phase set reads as
    'terminal' to `CWF::SubtaskGate` and would open the gate it is meant to hold" — FR2
    removes that reason, so the entry becomes false the moment this lands. It is
    hash-recorded, so the same-commit refresh applies to it too.

- **FR9 — C5 is not left fatal. OWNER-CONFIRMED, in scope.** A child directory whose type
  fails `/\A[a-z]+\z/` makes the gate die uncaught. Two dispositions were coherent: fold it
  in (treat a rejected type as undeterminable at the contract, so the gate blocks that child
  like any other) or record it as a separate task. It is folded in because it is one branch
  at the same seam, it is the same defect class, and leaving it means shipping a gate that
  still has an unhandled abort.
  - Raised to the owner at plan review as the one scope this task widened, with the narrower
    alternative offered. Owner's answer: *"this widening is fine."* In scope; not a
    deferral, not an assumption.
  - *Acceptance*: AC10.

### User Stories
- **As a maintainer closing a parent task** I want a subtask whose phase set cannot be
  worked out to block the gate, so that I am told the tree cannot be assessed instead of
  being told it is complete.
- **As a maintainer of a project whose `.cwf/templates/{type}/` directory is damaged or
  unreadable** I want every CwF consumer to say so plainly, so that one broken directory
  surfaces as a diagnosable condition rather than as a set of unrelated quiet behaviours.
- **As the author of the ninth consumer of the phase set** I want the contract to make the
  undeterminable case impossible to miss, so that I cannot repeat this bug by omission.

## Non-Functional Requirements
### Performance (NFR1)
**None.** No prior phase raises a performance concern, R4 ranks efficiency last, and the
only actionable content this section had ("no second stat/probe on the determined path") is
already FR1's last acceptance criterion. Recorded as deliberately empty rather than deleted,
so a later reader can see it was considered.

### Usability (NFR2)
- A refusal tells the maintainer **which** child and that the set could not be determined —
  distinct from "a file is missing". "Cannot assess" and "assessed and failed" must read
  differently.
- **The refusal says *that*, not *which* of C1–C3.** The three causes already `carp`
  distinctly (`WorkflowFiles.pm:217, :244, :250`), so the operator gets the cause on stderr
  today; a reason code in the return value would be a second copy of a fact already emitted
  and a taxonomy eleven sites must then ignore. This closes the a-plan's OD-2 at
  requirements time, and it is what keeps NFR2 and FR1 satisfiable together — a contract
  reporting only *that* cannot also be required to name *why* in the message.
- Consistency: the discrimination reuses the "one predicate, several deliberately different
  dispositions" shape Task 263 established with `duplicate_phase_letters`, rather than
  inventing a second shape for the same problem.

### Maintainability (NFR3)
- One place answers "what is this type's phase set, and is that answer usable"; eleven sites
  consume it. The count of hand-rolled emptiness guards in the tree goes to zero.
- The **contract** is unit-testable without constructing a full task tree: C1–C4 are
  producible from a temporary template directory, which is how `t/workflowfiles-v21.t`
  already reaches them.
- **The gate is not, and that is a requirement on this task, not an assumption.**
  `V21::get_workflow_files` reads a file-scope `$TEMPLATES_DIR` derived from
  `dirname(__FILE__)`, and `V21.pm:60-62` records that non-settability as deliberate and
  security-motivated. Nothing in the tree can currently make `expected_files` → `SubtaskGate`
  see an undeterminable set without mutating the repo's real `.cwf/templates/`. Design must
  choose and **record** one of: (a) a test-only injection seam, with its security posture
  argued against the `V21.pm:60` rationale, or (b) gate-level coverage against a stubbed
  contract, with the producer tested separately. Left unstated, design hits this wall and
  quietly downgrades AC1 to a producer-level test that never proves the gate blocks.

### Security (NFR4)
- **Fail closed.** The subtask gate is a control, and the defect is a control that passes
  when it cannot evaluate. The corrected behaviour must be refusal on every undeterminable
  input, including inputs an operator did not intend (a partially-installed `.cwf/`, a
  permissions error mid-run).
- Input handling: the task type reaching the contract is already constrained by
  `template_phase_entries`' rejection of malformed types (`t/workflowfiles-v21.t:224`);
  this task must not widen what is accepted, and must not interpolate a type into a path
  before that rejection. FR9 changes the *disposition* of a rejected type, never the set of
  types accepted.
- **Injection, not just leakage.** FR2's clamping acceptance is the requirement; stated here
  too because the two are different properties. A directory path containing newlines or
  instruction-shaped text satisfies "no path leaked to an unentitled caller" and still
  defeats `_clamp_status` on the way into model context.
- No condition may be reported in a way that leaks a filesystem path a caller would not
  otherwise be entitled to construct; existing `carp` text is the ceiling.

### Reliability (NFR5)
- Graceful degradation: FR6. A damaged template directory degrades every consumer to a
  stated, non-fatal disposition — never to an abort, and never to a silent pass.
- C1–C3 are environment conditions, not user input; they must be survivable in a
  long-running process, so the once-per-process warning suppression must not become
  once-per-process *detection*. Every call must still report the state (a suppressed warning
  is not a suppressed verdict).
- **C2 must not be tested vacuously.** Missing and unreadable share one `opendir` branch
  (`WorkflowFiles.pm:216`), and a mode-0000 directory does not fail for `root` — a classic
  silently-passing test. C2 is covered either by injecting the failure, or by a permissions
  test carrying an explicit skip-with-reason when the environment cannot produce it. AC5
  must not be satisfiable with one of its conditions never run.

## Constraints
- **Non-fatal is fixed, not open** (FR6), with `TemplateRefs` named as the one exception.
  FR6 now carries the argument for it, not just the conclusion, so a design reviewer can
  disagree with the reasoning rather than only with the rule.
- **The contract reports *that*, not *why*** (NFR2). OD-2 closed at requirements time.
- **Both format versions stay served.** `expected_files` dispatches v2.0 and v2.1 and must
  keep doing so. This is not a migration; no task directory changes shape.
- **Hash-recorded files.** `SubtaskGate.pm`, `TaskState.pm`, `WorkflowFiles.pm`,
  `.cwf/lib/CWF/WorkflowFiles/V20.pm`, `.cwf/lib/CWF/WorkflowFiles/V21.pm`,
  `security-review-changeset`, `cwf-checkpoint-commit`,
  `.cwf/lib/CWF/Validate/TemplateRefs.pm`, `status-aggregator-v2.1`,
  `context-inheritance-v2.1` and `.cwf/docs/abstractions/central-template-pool.md`
  are in `.cwf/security/script-hashes.json`; per
  `.cwf/docs/conventions/hash-updates.md` the sha256 refresh lands in the same commit as
  the edit.
- **Perl core modules only**, `use utf8;` in every touched `.cwf` Perl file.
- **The duplicate-letter case is not a trigger.** It surfaced this defect during Task 263's
  plan review but 263 shipped without adding the exposure; it must not become the shape of
  the test.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: >1 week? No — under a day.
- [ ] **People**: >2 people on different parts? No.
- [ ] **Complexity**: 3+ distinct concerns? No. One concern — what an undeterminable phase
      set means — expressed at eleven sites. Breadth is not complexity. Re-checked after
      review moved the count from eight to eleven: three more instances of the same concern
      is not a second concern.
- [ ] **Risk**: High-risk components needing isolation? The gate is security-relevant, but
      isolating it is what the rejected option 2 would have done.
- [ ] **Independence**: Can parts be worked separately? No — the conversions are only
      correct against the contract, and shipping a half-converted contract is worse than
      either end state.

**Zero signals triggered.** No decomposition.

## Acceptance Criteria
- [ ] **AC1** (FR2, the defect): C1, C2 and C3, exercised **through the subtask gate**,
      block the parent. Before the fix these tests fail by passing. The gate-reachability
      approach chosen under NFR3 is recorded; a producer-level test alone does not satisfy
      AC1.
- [ ] **AC2** (FR1, FR3): all eleven sites obtain the set through one contract, and the
      pre-existing dispositions are observably unchanged **unless deliberately changed under
      FR3**, with each such change named in `c-design-plan.md`.
- [ ] **AC3** (FR4): the v2.0 branch is asserted to always report a determined set. Kept as
      its own criterion rather than folded into FR1's acceptance list: with eleven sites to
      convert, the obligation most likely to be skipped is the one with no failing test
      pointing at it.
- [ ] **AC4** (FR5): whatever makes omission non-silent exists and is demonstrated, or its
      reduction is recorded in `c-design-plan.md`.
- [ ] **AC7** (FR1): the undeterminable indication behaves identically in list and scalar
      context.
- [ ] **AC8** (FR2, NFR4): no filesystem-derived string reaches the gate's refusal message
      unclamped.
- [ ] **AC9** (FR8): the condition space and per-site dispositions are documented, and
      `central-template-pool.md`'s leak entry no longer states the superseded rationale.
- [ ] **AC10** (FR9, owner-confirmed in scope): a child whose type fails `/\A[a-z]+\z/`
      blocks the parent instead of aborting the gate.
- [ ] **AC11** (owner-confirmed): `state_achievable` no longer scores an undeterminable task
      identically to a finished one. Found at implementation review as a twelfth consumer;
      raised as scope drift by one function and confirmed in scope, on the owner's note that
      the aggregation refactor will revisit this area regardless.
- [ ] **AC5** (FR6, FR7, NFR5): no uncaught exception on C1–C4 at any site, and C2 is
      covered non-vacuously (injected, or skipped with a stated reason — never silently
      passing as `root`).
- [ ] **AC6**: `prove -r t/` green and `cwf-manage validate` reports no violations against
      the real repository tree.

*(AC1–AC10 are listed in the order they were added; AC5 and AC6 predate AC7–AC10 and are
kept at their original numbers so the review record and the criteria stay in step.)*

## Plan Review — requirements

Plan revision reviewed: `46c6c4c8b7cec5b904a2c5906e1d3237b00370eb`
Run key: `46c6c4c8b7ce`

### Security Review

**State**: findings

Summary: the new "phase set could not be determined" refusal is printed into model context but no requirement bounds what filesystem-derived text may be interpolated into it, and the plan's "three conditions" enumeration omits the unsupported-type-to-feature fallback

Report: `implementation-guide/264-bugfix-stop-an-empty-phase-set-reading-as-terminal/plan-reviews/requirements/46c6c4c8b7ce/security.md`

### Best-Practice Review

**State**: findings

Summary: failure signal's list/scalar-context behaviour unspecified though that is the bug's own shape; three distinct causes collapsed into one indication while the message must state which; the no-throw constraint is asserted rather than argued, leaving the anti-omission requirement with only its weakest option

Report: `implementation-guide/264-bugfix-stop-an-empty-phase-set-reading-as-terminal/plan-reviews/requirements/46c6c4c8b7ce/best-practice.md`

### Improvements Review

**State**: findings

Summary: contract should report only that the phase set is undeterminable rather than which of three causes, an existing repo-wide Perl convention validator already provides the omission guard without a new wrapper, and a performance section plus two acceptance lines restate criteria stated elsewhere

Report: `implementation-guide/264-bugfix-stop-an-empty-phase-set-reading-as-terminal/plan-reviews/requirements/46c6c4c8b7ce/improvements.md`

### Robustness Review

**State**: findings

Summary: AC1 is untestable through the gate (no TEMPLATES_DIR seam, deliberately); a fourth undeterminable condition (malformed type croak via parse_dirname's \w+) is fatal and excluded from FR1/FR6; FR7 conflicts with FR1 on return shape.

Report: `implementation-guide/264-bugfix-stop-an-empty-phase-set-reading-as-terminal/plan-reviews/requirements/46c6c4c8b7ce/robustness.md`

### Misalignment Review

**State**: findings

Summary: the plan's "eight consumers" count misses three live phase-set consumers that bypass the expected_files seam, so the requirement forbidding a future silent omission does not cover omissions that already exist; one of them holds a deliberate fail-closed die that the non-fatality requirement would contradict

Report: `implementation-guide/264-bugfix-stop-an-empty-phase-set-reading-as-terminal/plan-reviews/requirements/46c6c4c8b7ce/misalignment.md`

Mechanical check: 4 findings. Two `path-high` applied (bare `WorkflowFiles/V*.pm` paths
corrected). Two `path-advisory` rejected as false positives — `.cwf/templates/{type}/` is a
placeholder, and `t/workflowfiles-v21.t:224` is a line reference, not a path.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan 264
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All functional and non-functional requirements satisfied, with one correction.

**FR9 is withdrawn as stated.** Its premise — that a child directory typed `Bug_Fix`
reaches `_blocking_phases` and dies on the producer's `[a-z]+` croak — is false. The path
runs through `resolve_num` (`TaskPath.pm:148`), which re-matches with `([a-z]+)` and
returns `undef`, so `find_children` never builds such a child. Verified by probe: "0
children". The `eval` around the producer stays, because nothing in the contract may die,
but it guards a condition no current consumer can deliver. The real defect the premise was
groping toward — that such a directory is **invisible** to the gate, neither blocking nor
reported — is recorded in `BACKLOG.md` rather than absorbed here.

FR7's regression requirement held: `t/workflowfiles-v21.t`'s pre-existing warning subtests
pass unchanged. The requirement pinning `state_done` at `0` for an undeterminable set was
honoured, at the cost of `SubtaskGate` and the status aggregator each hand-rolling a
pre-check — three reviewers raised this and it is now a BACKLOG entry.

## Lessons Learned
**A gap between two patterns is not automatically a live defect.** FR9 correctly
established that `parse_dirname`'s `(\w+)` and the producer's `[a-z]+` disagree. It did
not establish that a value travels between them, because the third pattern on the path was
never read. The requirement was carried forward through design, implementation planning and
testing planning, and past five reviewers in each plan-review round, before execution
disproved it in five lines.

**Requirements that pin an existing behaviour need somewhere to put the tension they
create.** Pinning `state_done` at `0` was right for this task's scope and wrong for the
system; without the BACKLOG entry the pre-checks would read as the design rather than as
the cost of a deliberate boundary.
