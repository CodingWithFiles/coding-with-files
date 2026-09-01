# Own the phase-set/task-directory contract - Design
**Task**: 265 (feature)

## Task Reference
- **Task ID**: internal-265
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/265-own-the-phase-set-task-directory-contract
- **Template Version**: 2.1
- **Review Anchor**: 2cae00fcd61923789125a9011693e9fc1c19f2ad
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Define the architecture for owning the phase-set/task-directory contract: which module
answers each half, what shape the answers take, and how the undeterminable signal reaches
the completion metrics without a guard at each consumer.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### D1 — Two owners, split by subject, not one module holding three concerns

- **Decision**: the naming convention stays in `CWF::WorkflowFiles`; the
  directory-facing pair moves to one new module, `CWF::TaskLayout`.
  - `CWF::WorkflowFiles` — how a phase file is *named*. It already owns the forward
    direction (`phase_entry_name`, `.cwf/lib/CWF/WorkflowFiles.pm:119`) and the phase-set
    contract. It gains the inverse: `phase_letter_of` and `phase_stem_of`.
  - `CWF::TaskLayout` (new) — what a *task directory* should hold and what it does hold:
    resolve the expected set for a directory, compare it against the directory, and
    iterate the resolved set.
- **Rationale**: the review objected that "one module" loads a single owner with three
  concepts. Two of the three are really one — resolving the set and comparing it to the
  directory share the same subject and the same inputs, and separating them would force
  every consumer to hold two handles for one question. The third, the phase-letter
  inverse, is a property of the *naming convention* and not of any directory: putting it
  beside its own forward function is where a reader looks for it, and it is the only
  placement under which the pair can never disagree.
- **Trade-offs**: `CWF::TaskLayout` still exposes two function groups (comparison,
  iteration) over one resolved value. Accepted: they are the same subject at two
  granularities, and the iterator is three-quarters of the comparison's own machinery.
  The alternative — a third module for the iterator — would be a module whose entire
  content is index arithmetic over a value it does not own.
- **Answers the owner decision recorded in `b-`**: the Goal's "in one module with a step
  iterator" is honoured for the pair, with the letter inverse placed where it belongs
  rather than dragged along. **The owner may still prefer strictly one module**; nothing
  below depends on which of the two answers is taken, because no consumer names the
  letter inverse and the set owner in the same call.

### D2 — Every answer is a hashref, and `determined` is the first field read

- **Decision**: `resolve` and `compare` always return a hashref. `determined => 0` carries
  `files => undef` (and every list field `undef`), exactly as
  `phase_set_from_dir` does (`.cwf/lib/CWF/WorkflowFiles.pm:268-306`). **The iterator
  obeys the same rule**: no function in this module returns a bare `undef`. Review
  caught the first draft exempting the iterator, which is the in-band-signalling defect
  one layer up — `undef` for "no next phase" is the very array-index accident FR3 exists
  to remove, and `has_phase` returning a confident `0` over an undeterminable layout is
  C4's shape again. Every iterator answer carries a discriminating field.
- **Rationale**: the defect this whole cluster descends from is a list-context return
  collapsing to nothing. Reproducing that shape one layer up would be self-defeating, and
  Task 264 already argued this at length; this design does not re-argue it, it inherits
  it. `undef` rather than `[]` so a consumer that ignores `determined` and dereferences
  anyway crashes instead of quietly reading "no phases".
- **Trade-off**: two field reads instead of one at every call site. That is the cost of
  the distinction and it is the point.

### D3 — The completion metrics answer `undef` when there is nothing to measure against

This is the decision with the largest blast radius; it is stated in full because FR5 and
FR7 meet here.

- **Decision**: `state_done` returns `undef` — explicitly, `return undef`, never a bare
  `return` — for the conditions where the denominator is unknown, and a number otherwise.
  The three conditions currently collapsed into one empty `@statuses`
  (`.cwf/lib/CWF/TaskState.pm:160-167`) each get a stated answer:

  | condition | `state_done` | `state_achievable` | diagnostic |
  |---|---|---|---|
  | phase set undeterminable | `undef` | `undef` | once, keyed by type (producer already carps) |
  | set determined, no expected file on disk yet | `0` | `10` (fresh) | none — this is a measurement |
  | files present, every status unparseable | `undef` | `undef` | once, keyed by task dir |

  The middle row is the one that must **not** move: a fresh task is a real measurement
  over a known denominator, and reclassifying it as unknown would trade the old wrong
  answer for a new one.
- **Rationale**: `0` is the value a fresh task legitimately has, so returning it for "we
  could not tell" is the conflation. `undef` is the same answer `state_achievable`
  already gives for this case (Task 264), so the two functions stop disagreeing.
- **Scalar and list context are both stated**: `undef` in scalar context, a one-element
  list containing `undef` in list context. `return undef`, never `return`.
- **`return undef` is a recorded deviation, and list context is prohibited.**
  `Subroutines::ProhibitExplicitReturnUndef` fires on this, and the rule it enforces is
  timeless: `(undef)` is *true* in list context, so `if (my @r = f())` succeeds on
  failure. The scalar-context reasoning above is the "when not" case, but it must be
  written where a maintainer and a critic run will meet it — a policy-named `## no
  critic` carrying the reason at the call site. **Contract addition**: no consumer may
  call `state_done` or `state_achievable` in list context. D7's third row does not catch
  `my @x = state_done(...)`, so the prohibition is stated rather than assumed from the
  five consumers happening to be scalar today.
- **Consequence, and the FR5/FR7 collision — OWNER-DECIDED.** Five consumers read
  `state_done` as a number, and one of them —
  `.cwf/scripts/command-helpers/status-aggregator-v2.0:93` — never sees `determined` and
  is on the v2.0 path FR7 promises is unchanged. It cannot be both. The design first
  proposed giving v2.0 v2.1's undef handling; **the owner decided otherwise: v2.0 is
  deprecated and slated for removal, so it gets no guard and is not touched by this
  task.**

  **The exposure this accepts, stated rather than discovered later.** v2.0's four sites
  are unreachable today, because `state_done` currently always returns a number. Tranche
  2 makes `undef` possible and tranche 3 makes it reachable for an unsupported task type,
  so `status-aggregator-v2.0` acquires a latent path on which `:245` warns on an
  uninitialised value, `:254` renders `- %`, and **`:368` emits `"progress": ` — malformed
  JSON to a machine consumer**. This is a deliberate accepted defect in a component being
  retired, not an oversight, and it is recorded on the backlog against the v2.0 removal.

  **BLAST RADIUS — CORRECTED at implementation-exec review, and it is wider than this
  design said when the owner took the decision.** This paragraph read: "The blast radius
  is bounded: it needs a v2.0-format task directory *and* an undeterminable phase set, so
  it cannot fire on the v2.1 tree." Both conjuncts are false.
  `CWF::VersionRouter::detect_version` returns `v2.0` for *any* invocation with no task
  argument, so a plain `/cwf-status` routes to the v2.0 aggregator, which then walks every
  `^[0-9.]+-[a-z]+-` directory with no format gate; and `state_done` has three `undef`
  returns, only one of which involves an undeterminable set. A **v2.1** project holding a
  task type outside `@SUPPORTED_TYPES` reaches it on the default path — reproduced during
  exec review. The full correction, with line references, is on the BACKLOG entry
  *Remove the v2.0 workflow-file format and its aggregator*, which is where the removal
  task will look.

  **SECOND OWNER DECISION, taken on the corrected radius: fix the router default.**
  Presented with the true radius the owner chose neither of the earlier options (guard
  four sites; accept and record) but a third: change `CWF::VersionRouter::detect_version`'s
  no-task fallback from `v2.0` to `v2.1`, removing the *reachability* rather than the
  symptom. `status-aggregator-v2.0` is still not touched, so the original decision stands
  as stated — v2.0 gets no feature work.

  This is the right default on its own merits, not only as a fix: a whole-tree sweep spans
  both formats, so "which format is this?" has no single answer at the routing level and
  must be asked per directory. Only the v2.1 helpers do that, through
  `CWF::TaskLayout::resolve` — which is a capability this task created.
  `status-aggregator-v2.0` applies the v2.0 name set to everything it walks.

  **Residual, measured**: naming a v2.0-format task with an unsupported type explicitly
  still reaches the unguarded emit. Which makes this paragraph's *original* wording — "it
  needs a v2.0-format task directory **and** an undeterminable phase set" — true, where
  before the router change it was not.

  | consumer | change |
  |---|---|
  | `.cwf/lib/CWF/TaskState.pm:150` — **`state_achievable`** | `return undef unless defined $completion`, **before** the arithmetic at `:181`/`:184`. Review caught this: its current guard is `return undef unless @statuses`, which fires only when the list is empty — so D3's third row (files present, all statuses unparseable) would reach `$completion >= 100` with `undef`, warn twice, and fall through to **`10` (FRESH)**, contradicting this table's own column. |
  | `.cwf/lib/CWF/TaskContextInference.pm:397` | `next unless defined` before `>= 100` |
  | `.cwf/lib/CWF/SubtaskGate.pm` | hand-rolled pre-check deleted; reads the value directly |
  | `.cwf/scripts/command-helpers/status-aggregator-v2.1` | `list_v21` pre-check deleted (see D3a for the diagnostic that must survive it) |
  | `.cwf/scripts/command-helpers/status-aggregator-v2.0` | **Not changed — owner decision.** Its four sites (`:93`, `:245`, `:254`, `:368`) stay unguarded; see the accepted exposure above. The four-site enumeration is kept here because it is what a later v2.0-removal task will need. |

- **D3a — the deleted v2.1 pre-check carries a diagnostic that must survive it.**
  `status-aggregator-v2.1:135-158` is not only a guard: it emits the type-keyed warning
  that deliberately names the *type* and not the task directory, with the reasoning
  recorded in-line at `:142-153`. Deleting the block without re-siting that warning
  leaves only the producer's `cannot read template directory $dir`, a different string
  with a different key that does not name the type. The warning is kept, driven off
  `determined` instead of off `list_v21`.
- **Reversibility, restated accurately**: the *value* is revertible in one line (a
  wrapper returning `0` for `undef`). The rollback is not one line overall — the two
  pre-checks are deleted and the consumer guards are added; under a reverting wrapper
  those guards are inert and stay. Recorded, not built.

### D4 — Silent by default, as the codebase already is: one new class, not five

The first draft invented five classes and a "recorded sidecar list". Three reviewers
independently showed that list does not exist, that authoring one would be the per-repo
instance allowlist FR4.2 forbids, and that it inverts the rule the codebase already
follows. **The design is corrected to the existing rule, which is smaller.**

- **The existing rule** (`.cwf/lib/CWF/Validate/Workflow.pm:49-68`): a name is a phase
  file if it matches the phase-name convention or is one of the v1.0 bare names;
  **anything else is silently not a phase file**. That default is right, and it needs no
  list: sidecars, evidence directories, censuses and review reports are all simply
  not-phase-files, today and in an installing project whose artefacts CwF has never seen.
- **Decision**: `compare` classifies entries as:

  | class | rule | disposition |
  |---|---|---|
  | expected-present | in the resolved set, and `lstat` says a regular file | counted present |
  | expected-missing | in the resolved set, absent | counted missing, reason `absent` |
  | expected-malformed | in the resolved set, present but not a regular file | counted missing, reason `not-a-regular-file` |
  | off-set phase file | matches the phase-name convention, not in *this type's* set | reported, never blocking |
  | not a phase file | everything else | **silent** |

  `unrecognised` and `other-format` are **deleted**. The first fired on every real
  sidecar in the tree with no consumer to read it; the second needed the classifier to
  consult every other backend's sets for all types, machinery bought purely for a label
  no consumer's disposition distinguishes.
- **`missing` is split by reason, and the split is a diagnostic requirement, not a
  disposition one.** Both classes block identically in the subtask gate — but rendering
  "missing" for a `c-design-plan.md` the operator can see in `ls` is a tool the operator
  will disbelieve. `compare` carries the reason; `format_blocked` renders it.
- **Both known carve-outs fall out of the classes**: a bugfix/chore/hotfix directory
  predating the retroactive `b-requirements-plan.md` is *expected-missing* (reason
  `absent`), and the subtask gate keeps its existing legacy disposition on that value; a
  leftover `c-` in a chore directory would be *off-set phase file*. No code is added for
  the second — the class exists, the instance does not.
- **The report has a reader on day one, and it is not a new one.**
  `.cwf/lib/CWF/Validate/Workflow.pm:23-47` already `opendir`s every task directory,
  already classifies phase-vs-not, and already emits operator-visible violations through
  `cwf-manage validate`. The off-set report is routed there. A report field with no
  consumer would be dead structure asserted by a test and read by nothing.
- **Portability**: the classifier reads only the resolved set and the naming
  convention — both shipped, neither derived from this repo's history.

### D5 — `CWF::TaskPath::detect_format` keeps its job, and the two detectors are documented as different questions

- **Decision**: uphold the decision recorded at `.cwf/lib/CWF/TaskState.pm:335-336`.
  `detect_format` answers "which format is this directory, per its header, for migration
  and reporting"; `CWF::TaskLayout` answers "which phase set does this directory expect,
  for aggregation". They differ deliberately — `detect_format`'s file-based rule also
  accepts `e-testing-plan.md` and would disagree with the aggregation.
- **Rationale**: this reverses nothing. The requirement was that the collision be named
  rather than silently resolved by a consolidation.
- **Deliverable**: the difference is stated once, in `CWF::TaskLayout`'s contract block,
  pointing at the existing note rather than restating it.

### D5a — `CWF::Validate::Workflow` stays an independent classifier, by decision

FR2 offered two answers; this is the second, taken explicitly. Folding it into the owner
would **lose coverage**: its `%V1_NAMES` table (`:58-61`) covers the v1.0 bare names, and
`validate()` scans *every* task directory including ones whose name does not parse or
whose type is unsupported — exactly the directories that under D6 now resolve
`determined => 0`. A delegating validator would check no files at all in the most
malformed directories, which is a validator regression wearing a consolidation's clothes.
It keeps its own classifier, gains the D4 off-set report as a consumer, and its
independence is documented rather than left as an unexplained survivor.

### D5b — `CWF::Validate::TemplateRefs` needs the union, not a per-directory answer

`.cwf/lib/CWF/Validate/TemplateRefs.pm:107-111` calls **both** backends'
`get_workflow_files` directly, and `.cwf/docs/abstractions/central-template-pool.md:99-102`
names it as one of three such consumers. The first draft's consumer list omitted it, so
D7's rule would have shipped with a standing violation on day one. It asks a different
question — the union of every type's set, not one directory's — so the owner provides
`phase_names_union()` and TemplateRefs' two direct backend calls become one owner call.
This is the one new function that has a caller before it exists.

### D6 — The type sniff has one implementation, and it lives where dirname parsing lives

- **Decision**: the canonical strict sniff goes in **`CWF::TaskPath`**, beside the two
  dirname readers it already owns (`:148` and `parse_dirname:497`) — not in
  `CWF::TaskLayout`, which would make the new module a *third* reader of the same name
  while D6 claims there is one. Keeping all three in one file also makes the recorded
  `[a-z]+`-vs-`(\w+)` disagreement visible in a single place instead of spread across
  modules.
- **`resolve($task_dir, $task_type)` takes an optional type**, matching the existing
  `phase_set` shape, and sniffs only when the caller has none. Most callers
  (`SubtaskGate`, `cwf-checkpoint-commit`, `security-review-changeset`) already hold a
  type from the enumerator; making them re-derive it would invent a disagreement — a
  directory the enumerator typed `Feature` via `(\w+)` would become `determined => 0`
  inside `resolve` — that this design would be introducing rather than inheriting.
- The sniff keeps the `[a-z]+` charset — widening to `(\w+)` is not available — and does
  **not** default to `feature`. A name that does not parse yields `determined => 0`.
- **This is FR1a's answer**: condition **C4** (well-formed but unsupported type →
  `determined => 1` over the feature set, `.cwf/lib/CWF/WorkflowFiles.pm:217`,
  `.cwf/lib/CWF/WorkflowFiles/V20.pm:103`) is **changed to `determined => 0`**, folding
  into C3. It is the one condition that answers confidently and wrongly, and the whole
  cluster exists because a wrong confident answer is worse than a stated unknown.
- **C4 must gain a carp, because it has none.** D3's table said the undeterminable
  diagnostic comes free because "the producer already carps" — true of C1/C2/C3, which
  carp at `.cwf/lib/CWF/WorkflowFiles.pm:227` and `:260`, and **false of C4**, which
  rewrites the type silently at `:217` and then succeeds. Folding C4 into C3 without
  adding a carp there would give installed projects a *silent* `determined => 0`: the
  loudest new failure mode in the design arriving with no message. The carp is added at
  `:217` and its text names the remedy — add the type to `cwf-project.json`
  `supported-task-types` — because that is the operator's only exit.
- **Trade-offs, stated because this is a behaviour change for installed projects, and it
  is an availability change rather than a verbosity one.** A project with a task type
  outside `supported-task-types` moves from "works, silently over the feature set" to
  "phase set undeterminable" — and for `CWF::SubtaskGate`, which fails closed
  (`:146-159`, `format_blocked:186-188`), that means the parent **cannot enter a gated
  phase** while any child carries that type. Fail-closed is the right direction and the
  wrong thing to discover after upgrading. The phase-`h` rollout note states it in those
  words and gives the pre-migration check: scan `implementation-guide/` for types not in
  `supported-task-types` **before** upgrading.
  **The unparseable-name case is not a regression risk**: it cannot reach the set today
  either, it just arrived as `feature` instead of as an error.
- **Interaction with the out-of-scope bugfix** (`resolve_num`'s `[a-z]+` vs
  `parse_dirname`'s `(\w+)`): unchanged by this design. `CWF::TaskLayout` is a third
  reader with the strict charset, and the two existing readers keep their disagreement
  until that entry is worked. Surfaced, not resolved.

### D7 — The validator rule becomes table-driven

- **Decision**: `CWF::Validate::PerlConventions` replaces its single bespoke
  `phase_set_contract` `if` block (`:158-168`) with a table of rows —
  `{ name, pattern, exempt, message }` — with the existing rule migrated in as row one and
  its load-bearing comment (`:143-157`) carried as that row's comment, not compressed into
  a message string.
- **Rows added**: a direct `V20::`/`V21::phase_set` or `get_workflow_files` call outside
  the owner (with `Validate::TemplateRefs` no longer needing an exemption once D5b lands);
  the type sniff outside the owner.
- **The sniff row is keyed on shape, not on `^`.** Keying it to the literal
  `/^[0-9.]+-([a-z]+)-/` would miss the next copy, because this project's own convention
  is `\A`/`\z` anchors — and the design's own Constraints specify `/\A[a-z]+\z/`. The row
  matches either anchor, the `[0-9.]+-` prefix and the type capture. A one-character gap
  in a rule written to catch a recurrence is not a net, it is a hole.
- **The `state_done` numeric-use row is dropped to advisory, or dropped.** A textual rule
  cannot see how a returned value is used, and a rule that fires on a shape gets trusted
  as coverage it does not have. The real protection for that route is that there are five
  consumers and D3 guards each explicitly. If the row ships, its message says it is a
  hint.
- **Stated limit**: the comparison-scan route (a consumer re-implementing the `-f` loop)
  is **not** regex-detectable at all and is not attempted. It is closed by the set being
  reachable only through the owner, not by the validator.

## System Design

### Component Overview
- **`CWF::WorkflowFiles`** (existing, extended): the naming convention and the phase-set
  contract. Gains `phase_stem_of($name)` — the stated inverse of `phase_entry_name` —
  replacing the four hand-written stem derivations, and `phase_names_union()` for D5b.
  **`phase_letter_of` is not built**: review showed it would ship with zero callers once
  `next_phase` returns the letter, and the only other letter derivation
  (`.cwf/lib/CWF/WorkflowFiles.pm:173`) is inside the owner over a name it built itself.
  The other four sites the re-read counted are *stem* extractions.
- **`CWF::WorkflowFiles::V20` / `::V21`** (existing, unchanged in shape): per-format
  backends. No consumer outside the owner may name one.
- **`CWF::TaskPath`** (existing, extended): gains the canonical strict type sniff (D6),
  beside the two dirname readers it already owns.
- **`CWF::TaskLayout`** (new): the directory-facing owner. Resolves the expected set for a
  task directory, compares it to the directory in one listing, and iterates the resolved
  set.
- **`CWF::TaskState`** (existing, narrowed): keeps the status vocabulary and the
  completion metrics; delegates to `CWF::TaskLayout` and stops sniffing the type.
  **`phase_set` is retired, not forwarded** — review was right that "forwarder or retire"
  is not a neutral choice under a requirement that net moving parts must fall: a
  forwarder is one more module and one more indirection with zero call sites deleted. Its
  four importers migrate.
- **`CWF::Validate::PerlConventions`** (existing, extended): the belt rules of D7.
- **`CWF::Validate::Workflow`** (existing, extended, **not** delegating — D5a): keeps its
  own classifier and its `%V1_NAMES`; becomes the reader of D4's off-set report.
- **`CWF::Validate::TemplateRefs`** (existing): its two direct backend calls become one
  `phase_names_union()` call (D5b).
- **Consumers** (`SubtaskGate`, both `status-aggregator`s, `context-inheritance-v2.1`,
  `cwf-checkpoint-commit`, `security-review-changeset`, `TaskContextInference`,
  `PlanningGuard`, `template-copier-v2.1`): each loses its local derivation and keeps its
  own disposition.

### Data Flow

1. A consumer holds a task directory path — and usually a type from the enumerator — and
   calls `CWF::TaskLayout::resolve($dir, $type?)`.
2. `resolve` sniffs the type only if it was not given (D6, fail-closed), detects the
   format version, and asks the matching backend's `phase_set` — returning the Task 264
   shape plus `type` and `version`.
3. A consumer wanting presence calls `compare($dir)`, which does **one** `readdir`,
   `lstat`s each entry, and classifies it (D4).
4. A consumer wanting order calls the iterator over the resolved set — never over a
   letter or stem it derived itself.
5. ~~`CWF::TaskState`'s completion metrics use **`resolve` plus their existing per-file
   status read — not `compare`.**~~ Review caught the first draft routing the hottest path
   in the system through the classifier: `_get_all_statuses` needs only present-or-absent,
   while `compare` additionally `lstat`s and classifies every sidecar in a directory, over
   265 task directories on every whole-tree `cwf-status`, and discards the result. The
   two hand-rolled pre-checks are deleted, not bypassed.

   **OVERTURNED at implementation-exec review — the shipped code calls `compare`, and
   this paragraph is kept struck through rather than deleted because it is the argument a
   future maintainer would otherwise re-derive.** Both of its premises failed:

   - **Correctness.** "Needs only present-or-absent" was the error. Two owners of the
     word *present* then disagreed for the same file, and `status_get` **follows a
     symlink** — so a link planted under an expected phase name was *malformed* to the
     subtask gate but *seen* by the completion metric, and could inject a `Finished`
     status into it. That is a live fail-open under this task's own load-bearing claim
     (`files_seen` discriminating D3 rows 2 and 3), not a stylistic difference.
   - **Performance, which was the whole basis of the objection.** Routing through
     `compare` made the whole-tree median **faster**: +4.9% against baseline where the
     `resolve`-plus-`-f`-loop version measured +6.2%. One comparison replaced a resolve
     and a per-file stat loop.

   Shipped at `.cwf/lib/CWF/TaskState.pm:995`, reasoning in-file at `:1001-1007`; see
   `f-implementation-exec.md` § Review Disposition, robustness 2.

### Interface Design

```
CWF::WorkflowFiles
  phase_stem_of($entry_name)  -> 'task-plan' | undef   # letter and .md stripped
  phase_names_union()         -> [ every type's names, deduped ]   # D5b, one caller

CWF::TaskLayout
  resolve($task_dir, $task_type?)
    -> { determined => 1, files => [ordered a..j names], type => $t, version => '2.1' }
     | { determined => 0, files => undef, type => undef, version => undef }

  compare($task_dir, $task_type?)
    -> { determined => 1,
         present => [ names ],                     # in the set, lstat says regular file
         missing => [ { name, reason } ],          # reason: absent | not-a-regular-file
         off_set => [ names ],                     # phase-named, not in THIS type's set
         layout  => <the resolve hashref> }
     | { determined => 0, every list field undef }

  index_of($layout, $stem)     -> { index => N } | { unknown => 1 } | { undeterminable => 1 }
  next_phase($layout, $stem)   -> { name, letter, stem } | { last => 1 }
                                | { unknown => 1 } | { undeterminable => 1 }
  phases_before($layout, $stem)-> { names => [...] } | { unknown => 1 } | { undeterminable => 1 }

CWF::TaskState
  state_done($task_dir)       -> 0..100 | undef   # undef per D3; `return undef`, never bare
  state_achievable($task_dir) -> 0..100 | undef   # scalar context only — see D3
```

Three corrections from review, all load-bearing:

- **The lookup is keyed on the *stem*, not the letter or the full name.** All three
  `security-review-changeset` sites match `/\A[a-j]-\Q$step\E\.md\z/` — a stem match —
  so a letter-keyed `index_of` would leave their regexes in place and FR3 unmet. Keying
  on the stem also gives `phase_stem_of` a caller *inside* the owner, where the forward
  and inverse cannot disagree.
- **`prev_phase` and `has_phase` are not built.** `prev_phase` had no caller;
  `security-review-changeset:1088` wants *every* phase before this one, which is
  `phases_before`. `has_phase` had none either — `SubtaskGate:250-253` tests for a file
  **on disk**, not for set membership.
- **No function returns a bare `undef`** (D2). `{ last => 1 }` (there is no next phase),
  `{ unknown => 1 }` (that stem is not in this set) and `{ undeterminable => 1 }` (the
  layout could not be resolved) are three different answers that
  `cwf-checkpoint-commit:260-276` already prints three different messages for, and which
  the first draft collapsed into one `undef`.

### Condition space, with throw-or-return stated

NFR5 requires this per condition rather than as a blanket. **Every condition returns the
sentinel; none throws** — and that is a deliberate trade against the
failure-is-an-exception default, not an omission. The reason: `cwf-status` sweeps the
whole tree, and one damaged template pool must not kill a report over 265 tasks. NFR5's
own "reporting stays non-fatal at every consumer that is non-fatal today" is the binding
constraint, and it points the same way.

| condition | answer | throws? |
|---|---|---|
| `resolve` C1 — template directory missing | `determined => 0` | no — carp (already at `.cwf/lib/CWF/WorkflowFiles.pm:227`) |
| `resolve` C2 — template directory unreadable | `determined => 0` | no — carp |
| `resolve` C3 — no entry matching the convention | `determined => 0` | no — carp (`:260`) |
| `resolve` C4 — unsupported type | `determined => 0` (D6, changed) | no — **new** carp at `:217` naming the remedy |
| `resolve` C5 — type failing `/\A[a-z]+\z/` | `determined => 0` | croak inside, caught and carped — unchanged from Task 264 |
| `resolve` — dirname does not parse and no type given | `determined => 0` | no — carp |
| `compare` — task directory missing | `determined => 0` | no — carp once, keyed by directory |
| `compare` — `opendir` fails | `determined => 0` | no — carp once, keyed by directory |
| expected name present as a directory | *expected-malformed* | no |
| expected name is a symlink (live or dangling) | *expected-malformed* — `lstat`, never `-f` | no |
| symlink pointing outside the task directory | never followed; classified on the link itself | no |
| any entry not matching the phase-name convention | silent (D4) | no |

## Constraints
- Perl core modules only; `use utf8;`; `#!/usr/bin/env perl`; `PERL5OPT=-CDSLA`.
- `CWF::TaskLayout` is a new file under `.cwf/` and is registered in
  `.cwf/security/script-hashes.json` **with its permissions** (FR9/AC7) — `cwf-manage
  validate` is allowlist-driven and will not otherwise see it. There is no separate FR4
  policy document: D4's rule is the existing one, stated where it already lives.
- **Two hash-recorded documents are edited, and the edits are deliverables**, with the
  `script-hashes.json` refresh in the same commit per
  `.cwf/docs/conventions/hash-updates.md`:
  the C4 line in the contract block (`.cwf/lib/CWF/WorkflowFiles.pm:284`, the single
  definitional home three wrappers point at), and
  `.cwf/docs/abstractions/central-template-pool.md:99-102`, whose "three consumers that
  reach a version backend directly" becomes stale prose once FR1 and D5b land.
- The type is validated `/\A[a-z]+\z/` before it becomes a path component; `pool` stays
  unreachable as a type.
- **The clamp, restated in full rather than by the word "clamped"** (NFR4): a character
  allowlist, a length cap, no control bytes, no newlines; a name failing the clamp is
  reported **by count and class only and never echoed**. Where it binds is now much
  narrower than the first draft, because D4 deleted the two fields that carried arbitrary
  names: the only names `compare` returns to a consumer are `present`, `missing` and
  `off_set`, and every one of them has matched the phase-name convention
  (`/\A[a-j]-[a-z-]+\.md\z/`), so it is charset-bounded by construction. The clamp
  therefore binds one place — any future field carrying an unmatched name — and the rule
  is written down so that a future field cannot quietly acquire the obligation.
- **The two new carp sites take literal text.** `compare`'s directory-missing and
  `opendir`-failure carps interpolate neither the directory nor `$!`: both are the dedup
  key and the return value, never the message. This is the same property Task 264
  secured for the croak texts, and the two new sites are exactly where reflex would
  interpolate.
- One `readdir` per `compare` call (NFR1); no new process spawns. ~~and the completion
  metrics do not call `compare` at all~~ — **overturned at exec review; they do.** See
  Data Flow item 5 above: the separate presence path was a fail-open, and routing through
  `compare` measured *faster* than the alternative this clause was protecting.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [x] **Time**: >1 week? Borderline, and now sharper: D1/D6/D7 plus the consumer
      migration is the bulk; D3 and D4 are small in code and large in consequence.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ distinct concerns? Yes, but the seam is now visible — see below.
- [x] **Risk**: high-risk components needing isolation? Yes: D3 changes an exported
      metric, D6 changes an installed behaviour. Both want their own reviewable change.
- [x] **Independence**: separable? Yes, in this order.

**Design now draws the seam the plan phase could not.** Three natural subtasks, in
dependency order — each independently shippable, each leaving the tree green:

1. **The owner and the iterator** (D1, D2, D5, plus `phase_letter_of`/`phase_stem_of`):
   pure consolidation, no behaviour change, deletes five inverse derivations, six type
   sniffs and two direct backend calls.
2. **The completion answer** (D3): the exported-metric change and its four consumers.
3. **The unexpected-entry classifier and the belt rules** (D4, D6, D7): the only part
   that adds rather than removes, and the only part needing a rollout note.

**OWNER DECISION: all three tranches in 265, as three checkpointed commits.** The "one
owned contract" framing wins over the risk-isolation argument — and the isolation is not
lost, because the tranche boundaries are the commit boundaries either way.

## Validation
- [ ] Design review completed
- [ ] Integration points verified: every consumer named in the Component Overview has a
      stated post-change call, and none retains a local derivation
- [ ] **Five** behaviour changes, not three, each traceable to a requirement and covered
      by the rollout note — review found the enumeration short, and FR7 makes it
      load-bearing:
      1. `state_done` answers `undef` where it answered `0` (D3) — and note that under
         the owner's v2.0 decision this change is **not** absorbed by
         `status-aggregator-v2.0`, so it also creates the accepted latent exposure
         recorded in D3.
      2. C4 answers `determined => 0` where it answered the feature set (D6), with a new
         carp — and for the subtask gate this is an availability change.
      3. Off-set phase files are reported where nothing reported them (D4).
      4. `state_achievable` for a **fresh** task changes from `undef` to `10`: today
         `_get_all_statuses` returns `()` at `:965`/`:974` so `:174` short-circuits, and
         under D3 the fresh case becomes a measurement.
      5. A **missing task directory** moves from `state_done` `0` to `undef`
         (`.cwf/lib/CWF/TaskState.pm:956`).

## Plan Review — design

Plan revision reviewed: `bf45f41529bdd9748fb77eb71e90e2553c930bb0`
Run key: `bf45f41529bd`

Mechanical check: 8 `path-advisory` findings, **all adjudicated as false positives** — the
helper probes each `path:line` citation as a literal path, and every base file exists.
The `path:line` form is required by `docs/conventions/cross-doc-references.md`.

### Security Review

**State**: findings

Summary: compare() returns raw filesystem-controlled entry names to nine agent-read consumers while the clamp constraint binds only the owner's own diagnostics, relocating the FR4(c) obligation to every consumer; NFR4's four-part clamp spec is compressed to the undefined word "unclamped"; the two new carp sites omit NFR4's directory-name/$! half; and the "recorded sidecar list" — the lever that makes an entry classify silent — has no stated provenance or immutability.

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/plan-reviews/design/bf45f41529bd/security.md`

### Best-Practice Review

**State**: findings

Summary: the design leaves every failure condition returning a sentinel without ever saying so — the damaged-template-pool case that was meant to throw has no row at all — and it inverts the bare-return rule and the every-answer-is-a-hashref rule without recording either deviation

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/plan-reviews/design/bf45f41529bd/best-practice.md`

### Improvements Review

**State**: findings

Summary: the iterator ships four functions where two have callers and its lookup is keyed on the letter when all three call sites match on the stem; the unexpected-entry classifier fills three report-only fields no consumer reads when the whole-tree validator already scans and reports; and the new module becomes a third dirname reader while claiming one

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/plan-reviews/design/bf45f41529bd/improvements.md`

### Robustness Review

**State**: findings

Summary: D3 sizes the v2.0 consumer change as one guard when undef reaches three more sites including a JSON emit that would become malformed, omits state_achievable as a consumer so its own third-row answer is unreachable, gives the four iterator functions no undeterminable answer (has_phase returns a confident 0), and inherits a "producer already carps" claim that is false for the C4 condition D6 newly creates

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/plan-reviews/design/bf45f41529bd/robustness.md`

### Misalignment Review

**State**: findings

Summary: the unexpected-entry classifier relies on a sidecar name list that does not exist and inverts the codebase's existing silent-by-default rule, one direct backend caller is missing from the consumer list, and folding the workflow validator into the new owner would stop it checking older-format and unparseable task directories

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/plan-reviews/design/bf45f41529bd/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 265
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
