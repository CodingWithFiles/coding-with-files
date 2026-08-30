# Derive workflow file set from template symlinks - Design
**Task**: 261 (bugfix)

## Task Reference
- **Task ID**: internal-261
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/261-derive-workflow-file-set-from-template-symlinks
- **Template Version**: 2.1
- **Review Anchor**: 02f69ac2a6359a44482ffbfc0d6e04d564a9e5b7
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for Derive workflow file set from template symlinks.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## What the tree actually contains — corrected before designing

The requirements phase named `CWF::TemplateCopier::Core::discover_templates` as the reader
that "decides what lands on disk". Checking it before designing against it: that is wrong,
and the real picture is worse. There are **five** readers of the same fact today, and they
disagree with each other:

| Lister | Live? | Filters | Failure posture |
|---|---|---|---|
| `.cwf/lib/CWF/TemplateCopier/Core.pm` `discover_templates` (line 46) | **No production caller**, and no test coverage — `t/templatecopier.t` line 6 states it is excluded because it calls `exit()` | `\.template$` **and** `-l` | `exit 2`/`exit 3` |
| `.cwf/scripts/command-helpers/template-copier-v2.1` `discover_templates` (line 238) | Yes — this is what task creation runs (lines 347, 714) | `\.template$` **and** `-l` | `exit 2`/`exit 3` |
| `.cwf/scripts/command-helpers/template-copier-v2.1` `get_phase_sequence` (line 292) | Yes — feeds `compute_next_action` (line 324) | `^([a-j])-.*\.template$`, **no** `-l` | silent `return ()` |
| `.cwf/scripts/command-helpers/template-copier-v2.0` `discover_templates` (line 163) | Yes for v2.0 tasks (line 394) | `\.template$` **and** `-l` | `exit 2`/`exit 3` |
| `t/task-type-inference-rubric.t` `discover_steps` (line 89) | Test-side — the reader behind Assertion 3a | phase letters | `return undef` |

`template-copier-v2.1` does not `use CWF::TemplateCopier::Core` (its imports are at lines
32-43); it carries its own copy. So `Core.pm`'s copy has no production caller **and** no
test, and the two live listers in one file already disagree with each other about whether a
non-symlink entry counts — the same divergence class this task exists to remove, one level
down.

"No production caller" is deliberately narrower than "dead". `.cwf/docs/dead-code-audit.md`
§ "Caller categories" puts a `script-hashes.json`-recorded module in category 6 — a shipping
surface that is never dead on internal-caller evidence alone — and `CWF::TemplateCopier::Core`
is recorded there. This design therefore deletes **the sub**, which has neither caller nor
test, and leaves the module and its six-category verdict to the backlog entry (D7).

Three consequences for this design, all recorded rather than absorbed:

- The `-l` filter in both live `discover_templates` copies is exactly what FR3 forbids for
  the enumerator. Under a `cwf-manage update` that produced a regular file, the copier would
  omit that phase while the enumerator (post-FR3) lists it — a fresh instance of the
  Task 260 failure, in the opposite direction.
- `get_phase_sequence` returns `()` on a missing directory and its caller renders that as
  `"Unknown task type"` — a silent-plausible outcome of the kind FR4 bans.
- `discover_steps` in the rubric test is an independent reader **on purpose**: a verifier
  that reuses the producer's reader stops verifying. It stays as it is.

The first two are not in this task's goal. D7 states what happens to each; the backlog entry
recorded in this commit names **both** copier scripts, not just v2.1.

## Key Decisions

### D1 — One shared lister, in `CWF::WorkflowFiles`
- **Decision**: add `template_phase_entries($templates_dir, $type)` to
  `.cwf/lib/CWF/WorkflowFiles.pm`. It returns the validated, sorted entry names of
  `<templates_dir>/<type>/`. It is the only `readdir` of a type directory that this task
  adds, and `V21.pm` becomes a thin caller of it.
- **The parameter is the templates directory, not the repo root.** All five existing readers
  take the templates directory (`discover_templates($base, $type)`,
  `get_phase_sequence($templates_dir, $task_type)`, `discover_steps`'s `$TEMPLATES`), and
  `template-copier-v2.1` holds exactly that value from `find_templates_directory` (line 162).
  A root parameter would force any such caller to `dirname` twice back to a root the lister
  then re-appends `.cwf/templates` to — a round trip existing only to satisfy a new
  signature. It also keeps the `.cwf/lib` → `.cwf/templates` relationship in exactly one
  place (D2's default) instead of one place plus a caller-side inversion.
- **All validation lives here, not in the wrapper.** The anchored type check and the
  canonical-set classification are inside `template_phase_entries` itself, so any caller —
  present or future, through `get_workflow_files` or not — inherits the bound. Putting them
  in the wrapper would leave the single lister reachable unvalidated, which is the FR4(e)
  shape one level down.
- **Rationale**: `CWF::WorkflowFiles` is already the cross-version home of this family
  (`workflow_file_mappings`, `list`, `load_config`, `status_to_percent`) and is the parent
  namespace of `V20`/`V21`. Putting the lister in `V21.pm` would tie a filesystem read to a
  *file-format* version; putting it in `CWF::Common` would put a templates-specific concern
  in the general utility module. No new module is created — R3.
- **Trade-offs**: `CWF::WorkflowFiles` gains a filesystem dependency it did not have. Accepted:
  `load_config` already reads the filesystem, so this is not a new *class* of dependency.

### D2 — Default templates directory resolved from the module's own location
- **Decision**: `V21.pm` supplies a default of
  `File::Basename::dirname(__FILE__) . '/../../templates'`, **resolved to an absolute path
  once at module load** (`Cwd::abs_path`), dying if it cannot be made absolute.
  `template_phase_entries` takes the directory as its first argument, so tests pass a temp
  tree; `get_workflow_files` keeps its one-argument signature and uses the default.
- **Rationale**: it needs no caller change (FR6 — zero call-site edits), no `git` call and no
  config read, and it is correct in an installed project and under a temp-dir fixture alike,
  where `find_git_root` would find the *wrong* root or none. The precedent is
  `.cwf/lib/CWF/Common.pm` lines 505-512 (`$MARKDOWN_READER`) and
  `.cwf/lib/CWF/SecurityReview.pm` lines 37-40 (`$CLASSIFIER`) — both
  `dirname(__FILE__)`-relative, both to keep the target inside the hash-recorded tree, which
  `$FindBin::Bin` would not.
- **Why absolute, at load, once**: `__FILE__` carries whatever form `@INC` supplied. Every
  test uses `use lib "$FindBin::Bin/../.cwf/lib"`, which yields a path containing `..`, and a
  relative `-I` yields one relative to the cwd *at load time*; over twenty test files
  `chdir`. A relative path would resolve against whatever cwd is current at the moment of the
  read, not the one it was formed in — so the same tree could be read, or missed, depending on
  where the caller happened to be standing.
- **Coexistence with `load_config`**: `CWF::WorkflowFiles.pm` line 160 already resolves a root
  via `find_git_root()` inside `load_config`. The two are deliberately different and cannot be
  merged: `load_config` reads the *project's* config, which belongs to the checkout being
  worked on, while the templates tree belongs to the *installed CwF*. In this repo they
  coincide; in an installed project with a nested checkout they need not, and the templates
  must follow the module.
- **Trade-offs**: hard-codes the `.cwf/lib` → `.cwf/templates` relationship in one more place.
  Against: a package variable is ruled out by the requirements (Constraints), and a mandatory
  directory parameter on `get_workflow_files` would edit every call site for no gain.

### D3 — Three branches, in this order
- **Decision**, with steps 1 and 2 inside `template_phase_entries` (D1) and step 3 the
  wrapper's remaining job:
  1. **Validate the type** (FR4a). `undef`, empty, or anything failing `\A[a-z]+\z` →
     **`croak`**. This happens *before* any path is formed, so `<templates_dir>//` is
     unreachable and cannot return the plausible non-empty listing of the templates directory
     itself.
  2. **Classify**: well-formed but not in the canonical set → the caller is told to use the
     `feature` set (FR4b) — an explicit branch with the reason in a comment, not a hash-miss
     side effect. This is today's behaviour at `V21.pm` line 122, preserved deliberately.
  3. **Derive**: list `<templates_dir>/<type>/`, bound each name (D5), sort, and in
     `get_workflow_files` strip the `.template` suffix. A failure here **warns** and yields an
     empty list (D4).
- **Unknown type is unconditional.** A well-formed unknown type returns the `feature` list;
  it does not fall through to a derivation that could itself fail. Otherwise a broken
  `.cwf/templates/feature/` would make FR4b's acceptance
  (`get_workflow_files('nonexistent')` returns the feature list) conditional on a directory
  the caller never named — and the POD contract and the data flow would say different things.
  The `feature` set is still *derived*; it is derived for the type `feature`, and a failure
  there is reported as a failure for `feature`.
- **Rationale**: ordering is the whole of the correctness argument. Validate-then-classify
  keeps the untrusted string out of every path, and separating "unknown type" from "absent
  directory" is what makes FR4's loud rule and FR6's no-weakened-tests rule both hold.
- **Trade-offs**: the feature fallback is a wart preserved rather than fixed. It is
  load-bearing in three places (`t/workflowfiles-v21.t` lines 62-67,
  `t/lib/CWFTest/Fixtures.pm` line 44, `.cwf/lib/CWF/Validate/TemplateRefs.pm` lines 107-111)
  and removing it is a behaviour change this task's scope note forbids.

### D4 — `croak` for the caller's mistake, `warn` for the environment
- **Decision**: two failure classes, reported differently on purpose.
  - **Caller misuse** — a malformed or missing `$type` — **`croak`**s, so the error names the
    *call site* rather than a line inside `WorkflowFiles.pm`. `Carp` is core, so the core-only
    constraint is unaffected, and the precedent is in the direct consumer:
    `.cwf/lib/CWF/TaskState.pm` line 7 imports `croak` and line 598 croaks on exactly this
    shape of check. Unchanged, and deliberately **not** downgraded to a warning: it cannot fire
    in normal operation, and a caller passing `../pool` has a bug, not an environment problem.
  - **Environment** — a missing or unreadable directory, or one yielding no accepted entries —
    **warns**, naming the directory, and returns an empty list.
- **The `warn` reverses an earlier draft of this decision, on an owner decision.** That draft
  died, and D6 specified the per-caller recovery a throw obliges every consumer to acquire.
  Three reasons the warning is the right size for *this* task:
  1. **It touches no caller.** A throw makes recovery posture a question for all five
     consumers; a warning makes it a question for none. That work is real, and it is scheduled
     rather than dropped — see D6.
  2. **It makes existing code live rather than dead.** `cwf-checkpoint-commit` lines 259-263
     already handle an empty list by warning and declining to record an anchor, and its own
     comment calls that guard "Defensive, and NOT reachable today". A warning makes it
     reachable — the outcome the comment was written hoping for. The throw would instead have
     required **deleting** it.
  3. **The argument for the throw was overstated.** It rested on a silent short list producing
     an irreversible wrong record. It is not irreversible: nothing is destroyed, and a re-run
     after a fix gives the right answer. The accurate and smaller claim is that the failure
     would otherwise carry *no signal at all* — and a warning is exactly enough to supply one.
- **The message is a human diagnostic, not a parsing surface.** No machine-readable
  discriminator; no caller may regex it to tell the classes apart.
- **Warning volume**: with no cache (D10), one broken shared directory warns on every call —
  several times per task across a 260-task sweep, which is how a real signal gets learned as
  noise. Mitigated by a warned-set keyed `"$dir\0$type"`, firing once per process. That is not
  a result cache; it stores nothing that is returned.
- **Trade-offs, stated rather than smoothed**: two consumers now receive `[]` and fail **open**
  — `security-review-changeset` builds a changeset covering no files, which a reviewer reads as
  "nothing changed", and `CWF::SubtaskGate` finds no blocking phases and passes a child it
  could not evaluate. Both warn, so neither is silent; but nobody reads a warning as a review
  result. Both are named in D6's successor.

### D5 — Entry-name bound: an anchored allowlist, dropping the rest silently
- **Decision**: an entry counts only if it matches `\A([a-j]-[a-z-]+)\.md\.template\z`;
  capture group 1 plus `.md` is the returned name. Everything else — `.`, `..`, dotfiles,
  `README`, an editor swap file, a name with `/` or a newline — is dropped.
- **Rationale**: NFR4. The bound is on the *shape*, so it holds for names nobody anticipated;
  `basename()` would not. Dropping is silent **here** because reporting a foreign entry is
  the validator's job, not the enumerator's — derivation must not become a second, quieter
  validator (FR3).
- **Trade-offs**: a *phase* file misnamed in a way that fails the pattern vanishes from the
  enumeration — the same silent-loss shape as Task 260. D5a is what makes that survivable;
  without D5a this trade-off would not be acceptable, and an earlier draft of this design
  claimed a defence that does not exist (see D5a).

### D5a — Make `cwf-manage validate` actually check what D5 leans on
- **Decision**: extend `.cwf/lib/CWF/Validate/Templates.pm` with **one** violation category —
  an entry name that fails D5's anchored pattern.
- **The missing-type-directory category is dropped from this task** (an earlier draft had
  both). Today line 33 is `next unless -d $dir`, so a missing directory produces zero
  violations — that is real, but it is the same condition the successor backlog item covers
  from the status side, and two modules growing two different answers to "what counts as a
  missing phase" is the defect this task exists to remove. One owner, later.
- **Rationale, and a correction**: an earlier draft of D5 justified silent dropping on the
  grounds that a misnamed phase file "cannot pass `cwf-manage validate`". Two reviewers
  checked that independently and it is **false**. `validate` (lines 28-70) checks only that
  each entry is a symlink whose target is exactly `../pool/<same name>`; it places no
  constraint on the *shape* of the name. A self-consistent pair —
  `a-task_plan.md.template` → `../pool/a-task_plan.md.template`, pool file present — passes
  cleanly and is silently dropped by D5's pattern.
  This matters more than a documentation fix, because D8's reconciling test lives in `t/`,
  which **does not ship**: `cwf-manage validate` is the only consistency check an installed
  project has. Making the claim true is a few lines in a module this change already reasons
  about; leaving it false would put the Task 260 failure back with its stated defence absent.
- **Trade-offs**: widens the change by one more hash-recorded module. Accepted because it is
  the compensating control for D5's silent drop, and because a design that cites a gate is
  obliged to make the gate exist. The shape check is also the only detector anywhere for a
  misnamed template, which is what makes it worth keeping when its sibling category was cut.

### D6 — No caller changes; the recovery policy is a scheduled successor
- **Decision**: **no consumer of `get_workflow_files` is modified by this task.** With D4
  warning rather than throwing, nothing propagates, so no caller needs a recovery posture.
  `status-aggregator-v2.1` and `cwf-checkpoint-commit` both come out of the change entirely.
- **This reverses an earlier draft of D6**, on an owner decision, and the reversal is a
  *reduction*: that draft **added** an `eval` in two places in `status-aggregator-v2.1` (which
  has none today) and **deleted** the existing guard in `cwf-checkpoint-commit`. Neither
  happens now. Both scripts stay as they are, apart from one comment correction in
  `cwf-checkpoint-commit` — see D3.
- **The work is scheduled, not dropped.** Its successor is the backlog entry *"Task status
  silently drops phases from both numerator and denominator"*, which is to be done **after**
  this task and which carries D6's whole analysis verbatim: the five-caller classification and
  each one's intended posture; that the recovery unit is the sweep's per-task loop body rather
  than the `get_workflow_files` call (because `state_done` at `status-aggregator-v2.1` line 115
  precedes `list_v21` at 118); the second, separate path at lines 326-330 that
  `workflow-manager status --workflow` uses and a plain `cwf-status` never exercises; the
  `if (my $err = $@)` lexical-capture requirement and why raw `eval` is the mechanism; that the
  failed task must stay in the *data* and not only on `STDERR`; that its subtree must still be
  walked; and the two fail-open consumers D4 names.
- **Why that split is the right one.** Every fact above was established by reading the tree
  during this task's reviews, and re-deriving it later is the expensive part — so it is
  recorded where the successor will read it. What is *not* justified is landing a recovery
  policy for five consumers inside a task whose goal is "delete the second copy of the phase
  set". The successor also has a better subject than this task could: it reconciles the
  symlinks against what status actually counts, which addresses the numerator *and* the
  denominator, where D6 only ever addressed the exception.

### D7 — The other listers
- **`Core.pm::discover_templates` (line 46)**: **deleted in this change.** It has no
  production caller *and* no test — `t/templatecopier.t` line 6 states it is excluded. That is
  ~52 lines out, zero call-site edits, zero test edits, one sha256 refresh: cheaper than
  writing the deferral. The module itself stays; its category-6 verdict is the backlog
  entry's job, not this task's.
- **`discover_templates` in `template-copier-v2.1` (line 238) and `template-copier-v2.0`
  (line 163)**: **left alone**, in one sentence — they do symlink-target resolution the
  enumerator has no use for, and rewriting the live task-creation path is a different risk
  class from the one this task argues for. The backlog entry names **both**.
- **`get_phase_sequence` (`template-copier-v2.1` line 292)**: **left alone too** — reversing
  an earlier draft of this decision, which had it reimplemented over the shared lister. Three
  reasons, any one sufficient. (a) It holds a templates directory from
  `find_templates_directory` (line 162), which falls back to cwd-relative paths when there is
  no git root; passing that as `$templates_dir` makes a cwd-searched path a production input
  to the shared lister, while passing the module-derived default instead makes the copier read
  two *different* template trees in one run. (b) Its `$task_type` is bounded only by
  `validate_task_type` (lines 218-232), which greps a project-editable config list — not the
  `[a-z]+` dirname capture every other consumer launders through. (c) Its silent `return ()`
  would become an uncaught exception (exit 255, raw message) from a helper whose documented
  convention is `exit 2`/`exit 3`. Each is fixable; together they are the copier rewrite this
  task declined. Recorded in the same backlog entry.
- **`discover_steps` (`t/task-type-inference-rubric.t` line 89)**: **left alone, on purpose** —
  a verifier that reuses the producer's reader stops verifying.
- **Consequence, stated plainly**: FR8 is titled "One lister, not two" and this design ends
  with four (one new, two copier copies, one test-side). It removes the one that costs
  nothing to remove and argues the rest. That is honest scope, not satisfaction of the title.

### D8 — `supported_types()`: closed lexical literal, reconciled forward by test
- **Decision**: `V21.pm` keeps an explicit `my @SUPPORTED_TYPES` literal — **lexical**,
  reachable only through `supported_types()`. It is not derived from directory names. A test
  asserts the **forward** direction only: every entry of `@SUPPORTED_TYPES` has a template
  directory yielding a non-empty phase list.
- **`my`, not `our`.** The literal it replaces is `our %WORKFLOW_FILES` (`V21.pm` line 51),
  and it is read from outside the module at `t/task-type-inference-rubric.t` line 182 — the
  very assertion FR7 retires. Naming the replacement in the same shape would invite the same
  coupling to be rebuilt. `our %WORKFLOW_FILES` is deleted outright; that external reader goes
  with FR7.
- **Only forward.** The reverse direction ("every directory holding phase entries is a
  supported type") **fails on today's tree**: `.cwf/templates/pool/` holds a complete
  `a-…`–`j-…` set. Making it pass needs an exclusion list of `pool`, `install`, `.claude`,
  `cwf-project.json.template` — the denylist FR5 rejects, relocated to `t/`. The
  literal-plus-reconciliation shape would then cost *two* hand-maintained lists where the
  deleted hash was one.
- **What the omission costs, weighed**: under a closed set an orphan directory is **inert** —
  nothing reads it, `supported_types()` is unchanged, `CWF::Validate::Config` is unaffected.
  The reverse assertion would guard a condition whose only symptom is that a new type does not
  work, which the person adding it discovers immediately, and which
  `.cwf/docs/skills/task-type-inference.md` § "Adding A New Task Type" plus Assertion 3a
  already cover.
- **Rationale**: FR5 demands fail-closed. Deriving from directory names makes `mkdir` widen
  the canonical type list that `CWF::Validate::Config` (lines 79-94) checks a project's config
  against, and today's tree already contains four non-type entries — a denylist would be wrong
  on arrival.
- **The fourth type-list literal stays exempt, with a reason.** `template-copier-v2.1` line
  227's `[qw(feature bugfix hotfix chore discovery)]` fallback could be asserted against
  `supported_types()` by this same test. It is not, because the requirements phase recorded
  the *type list* as out of scope pending an owner decision, and quietly reconciling one of
  its encodings here would decide that question by the back door. It remains open (Open
  Decisions).
- **Trade-offs**: adding a *task type* stays two edits (`mkdir` + literal), while adding a
  *phase* becomes one `ln -s`. Deliberate: a new type is rarer and more consequential.

### D9 — `V20.pm` is frozen
- **Decision**: unchanged, with a POD line saying why.
- **Rationale**: not merely "historical, so leave it". `.cwf/templates/` holds **v2.1**
  templates only — there is no v2.0 template tree to derive from — so deriving `V20` from
  those directories would return the v2.1 file set under v2.0 names and be actively wrong.
  It is live (`.cwf/lib/CWF/TaskState.pm` lines 312-313,
  `.cwf/lib/CWF/Validate/TemplateRefs.pm` lines 107-111, `t/workflowfiles-v20.t`), so it must
  keep working, and its literal is the only remaining
  statement of a set nothing on disk records.
- **Trade-offs**: one static per-type literal survives in the tree. It describes a different,
  frozen fact, and FR1's acceptance is about the *current* format's set.

### D10 — No memoisation
- **Decision**: `template_phase_entries` reads the directory on every call. No cache, no
  `_reset_cache`.
- **This reverses an earlier draft of D10, on an owner decision** taken at the end of the plan
  phases. That draft memoised on `"$templates_dir\0$type"` and was carried by NFR1. The
  argument for it was that it was *cheaper than benchmarking* — a fair comparison against
  measuring, and never a comparison against doing nothing.
- **Rationale**: five directories of 8-10 entries, against a sweep that already `stat`s and
  reads several files per task. Nothing measurable is being saved, and the price was concrete:
  state outside the function's arguments, a staleness precondition to state and honour, a
  test-only sub on a shipped module's surface, one acceptance criterion and one test case.
  R3 outranks R4.
- **Consequences, all simplifications**: NFR5's "no state between calls" is now true by
  construction rather than by precondition; the FR9 round-trip test needs no reset between
  mutations of the same tree; and there is no cached-failure question to answer.
- **Reversible**: if a measurement ever shows the read matters, the memo is a four-line
  addition. It should then be keyed by templates directory (so a fresh temp tree is a fresh
  key), resettable, and successes-only. `Memoize` would still be the wrong tool — it memoises
  on arguments and assumes purity, and this sub reads a mutable directory.

## System Design

### Component Overview
- **`CWF::WorkflowFiles::template_phase_entries($templates_dir, $type)`** — the single
  directory read. Validates the type (croak), lists, bounds each name by the D5 pattern,
  sorts, warns on an environment failure. Returns entry names
  (`a-task-plan.md.template`, …), or an empty list after warning.
- **`CWF::WorkflowFiles::V21::get_workflow_files($type)`** — D3's branches; supplies D2's
  default directory and strips `.template`. Signature unchanged.
- **`CWF::WorkflowFiles::V21::supported_types()`** — returns the D8 lexical literal.
  Signature and result unchanged.
- **`CWF::Validate::Templates`** — gains the two violation categories in D5a.
- **`status-aggregator-v2.1`** — **not modified** (D6).
- **`cwf-checkpoint-commit`** — **not modified except for one comment**: its empty-list guard
  at lines 259-263 stays and becomes reachable; lines 250-253 of the comment justify it by a
  `%WORKFLOW_FILES` fallback that is going away, so that sentence is corrected (D3, D6).
- **`CWF::TemplateCopier::Core`** — loses `discover_templates` (D7). Module retained.

### Data Flow
1. A consumer asks `get_workflow_files($type)` (or `CWF::TaskState::expected_files`, which
   asks it).
2. `template_phase_entries` validates the type — croak on malformed/missing — then classifies
   it against the canonical set.
3. Unknown but well-formed → the entries for `feature`, unconditionally (D3).
4. Known → reads `<templates_dir>/<type>/`, drops names failing the D5 pattern, sorts — or
   warns naming the directory and yields nothing.
5. `.template` stripped; list returned, possibly empty.
6. No caller catches anything: nothing is thrown (D6). A consumer receiving an empty list
   behaves as it does today for a task whose files are absent — `cwf-checkpoint-commit`'s
   existing guard warns and records no anchor.

## Interface Design

### `CWF::WorkflowFiles`

```
template_phase_entries($templates_dir, $type) -> @names   # croak on bad type; warn + () on
                                                          # an environment failure
```

`$templates_dir` is the directory *containing* the per-type directories — the same value all
five existing readers take — defaulting (via the V21 caller) to D2's module-derived path.
`@names` are directory entry names, sorted ascending, each matching
`\A[a-j]-[a-z-]+\.md\.template\z`.

**Context contract**: list context returns the names; **scalar context returns the count**.
Stated because the sub is list-returning in an interface block whose other two members return
an arrayref and a list respectively, and leaving it undefined is how a caller ends up with a
`@names` count where it wanted a list.

### `CWF::WorkflowFiles::V21` — unchanged signatures

```
get_workflow_files($task_type) -> \@filenames         # '.md' names, sorted ascending
supported_types()              -> @types              # the five, sorted
```

Contract changes, all stated in POD:
- `get_workflow_files` **croaks** on a malformed or missing type (caller misuse) and **warns,
  returning an empty arrayref**, on a broken template directory for a *known* type
  (environment). It returns the `feature` list for a well-formed *unknown* type,
  unconditionally.
- `our %WORKFLOW_FILES` is gone. It was readable from outside the module and one test did so;
  FR7 retires that reader.
- The POD's single-source-of-truth claim becomes true and names `.cwf/templates/<type>/`.

## Constraints
- Perl core only (`Carp`, `Cwd`, `File::Basename` are core); `use utf8;`; POSIX-only. No new
  module file, no new dependency.
- Hash-recorded files edited by this change: `.cwf/lib/CWF/WorkflowFiles.pm`,
  `.cwf/lib/CWF/WorkflowFiles/V21.pm`, `.cwf/lib/CWF/Validate/Templates.pm` (D5a),
  `.cwf/lib/CWF/TemplateCopier/Core.pm` (D7 deletion), and
  `.cwf/scripts/command-helpers/cwf-checkpoint-commit` (one comment sentence only).
  `status-aggregator-v2.1` is **not** edited (D6). Each edited file gets a sha256
  refresh in the same commit; the script is chmod-ed back to its **recorded** mode,
  not 0700.
- No test may mutate `.cwf/templates/`; every derivation test builds a temp tree and passes it
  as `$templates_dir`. **The temp-tree builder lives in `t/lib/CWFTest/Fixtures.pm`**, beside
  `create_task_dir` / `create_git_repo` / `create_config` — five tests each rolling their own
  is the duplication that module exists to prevent.
- `.cwf/docs/abstractions/central-template-pool.md` is updated in the same change (NFR3).

## Requirements Coverage

| Req | Where satisfied |
|---|---|
| FR1 | D1, D8 (lexical literal + forward reconciling test), D9 (V20 exempt with reason) |
| FR2 | D3 step 3 (suffix strip), D1 (sort ascending) |
| FR3 | D5 — the D1 lister has no `-l` filter |
| FR4 | D4 |
| FR4a | D3 step 1, inside the lister per D1 |
| FR4b | D3 step 2, unconditional |
| FR5 | withdrawn — D8's closed literal makes the question moot |
| FR6 | D2 (no call-site edits); D6 (no caller edits at all) |
| FR6a | withdrawn with FR4's throw — D6 records the analysis and names its successor |
| FR7 | D8's forward test replaces Assertion 3b; 3a untouched — it compares the rubric table to the directories via its own independent reader (D7), and neither side changes |
| FR8 | D7 — one lister deleted, three argued, count stated honestly |
| FR9 | D2's `$templates_dir` argument makes a temp-tree round-trip possible |
| NFR1 | D10 — no cache; the read is small enough that none is warranted |
| NFR3 | Constraints (abstraction doc), D3/Interface (POD claim made true) — see the line-count note below |
| NFR4 | D3 step 1 (input), D5 (output), D5a (the gate that reports what D5 drops) |
| NFR5 | D1 is read-only; with D10 carrying no cache, "no state between calls" holds by construction |

**NFR3's net-line-count clause, discharged honestly: roughly a wash, and closer to a wash than
an earlier draft.** Deleted: `%WORKFLOW_FILES` (`V21.pm` lines 51-103, 53 lines), its
`=head1 WORKFLOW FILES` POD block (~15), `Core::discover_templates` (~52). Added:
`template_phase_entries` with validation, bounded filter, sort and its two failure paths; D3's
branches; D5a's one violation category; POD for the contract changes. The owner decisions
(no memo, no throw) removed the cache, `_reset_cache`, two `eval`s, an error record and a
guard deletion — most of the earlier draft's growth. The requirement being served is that the
*hand-maintained copy* falls to zero, not that lines do; stated rather than left for a reader
to notice.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: >1 week? No — one new sub, one wrapper rewritten, one sub deleted, one
      validator category.
- [ ] **People**: >2 people? No.
- [ ] **Complexity**: 3+ distinct concerns? No. The five readers found above look like extra
      concerns, but D7 disposes of each in writing and keeps three out of scope.
- [ ] **Risk**: Components needing isolation? No — D4 warns rather than throwing, so no caller
      acquires a new failure path, and the two fail-open consumers are named in D6's successor.
- [ ] **Independence**: Separable? No — deleting the hash and landing the derivation must be
      one change.

**Result**: 0 of 5 signals triggered. No decomposition.

## Validation
- [x] Design grounded in the tree as it is, not as the requirements described it — the
      five-reader correction at the top of this file is the result.
- [x] Every consumer of the file list classified for failure posture, by reading each call
      site rather than by inheriting the requirements' list — which was missing one
      (`security-review-changeset`) and misclassified two.
- [x] Design review completed — see § "Plan Review — design"; the reduce is applied above.
- [x] Integration points verified: the edits outside `WorkflowFiles.pm`/`V21.pm` are
      `Validate::Templates` (D5a), `TemplateCopier/Core.pm` (D7 deletion) and one comment
      sentence in `cwf-checkpoint-commit`. No consumer acquires a recovery posture (D6).

## Plan Review — design

Plan revision reviewed: `16df196b49e747b74a5286b32827a21f58b8a0e3`
Run key: `16df196b49e7`

### Improvements Review

**State**: findings

Summary: one of the two named sweep callers is a single-task caller, so an eval and a hash-recorded script edit can be dropped along with a now-dead guard; the type-list reconciling test as written fails on the shared template pool directory and needs an exclusion list that reinstates the hand-maintained copy being deleted; a dead directory-reader with no caller and no test can be deleted now instead of deferred; the per-process cache saves nothing measurable

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/plan-reviews/design/16df196b49e7/improvements.md`

### Misalignment Review

**State**: findings

Summary: shared-lister signature takes a repo root where all three existing listers take a templates dir, forcing a round trip in the one reuse D7 promises; D2 cites the wrong __FILE__ precedent and ignores WorkflowFiles' existing find_git_root; the three-lister census misses template-copier-v2.0 and the rubric test's reader; "Core.pm is dead" contradicts dead-code-audit category 6; D8's reconciling-test idiom is not extended to the fourth type-list literal; SubtaskGate is misclassified as single-task

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/plan-reviews/design/16df196b49e7/misalignment.md`

Capture note: the harness injection detector fired on this report (pattern: settings-json). The
trigger was a `.claude/settings.json` path citation used as evidence in the lister census, with
no directive attached; assessed benign. The preserved file records the same note in its header,
because step 0f delivers the lens file and not this one.

### Robustness Review

**State**: findings

Summary: the sweep's error-recovery wrapper is placed after the point where the new exception is actually thrown, one whole consumer of the file list was never given a failure policy, and the validator relied on to catch a misnamed template never inspects entry names at all

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/plan-reviews/design/16df196b49e7/robustness.md`

### Security Review

**State**: findings

Summary: reusing the new shared directory lister inside the template copier leaves its root unspecified — either the copier reads two different template trees in one run, or a cwd-searched path becomes a production input — and routes a project-config-supplied task type straight into a path with the type check sitting in a wrapper that caller bypasses; the silent-drop trade-off also cites a validator that never checks entry-name shape

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/plan-reviews/design/16df196b49e7/security.md`

### Best-Practice Review

**State**: findings

Summary: the new library throws with plain die where the failing input is the caller's own bad task-type string, so the error points inside the module instead of at the call site, and the two distinct failure causes arrive as one undifferentiated message

Report: `implementation-guide/261-bugfix-derive-workflow-file-set-from-template-symlinks/plan-reviews/design/16df196b49e7/best-practice.md`

### Mechanical check

8 `path-advisory`/`path-high` findings, all from `path:line` and `path:line-range` citation
forms the checker cannot strip, plus one genuinely wrong path (`CWF/WorkflowFiles.pm` for
`.cwf/lib/CWF/WorkflowFiles.pm`). Citations rewritten to `path` plus `line N` prose.

### What changed as a result

Two decisions were **reversed**: D7 no longer routes `get_phase_sequence` through the shared
lister, and D6 no longer adds an `eval` to `cwf-checkpoint-commit`. One was **added**: D5a,
because D5's stated defence — that `cwf-manage validate` would catch a misnamed template — was
checked by two reviewers independently and is false.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The design was implemented as decided, including D5a (added because D5's stated defence was
checked by two reviewers and found false). Two design positions determined the task's final
shape:

- **D7 put the live task-creation path out of scope.** The consequence surfaced at f-phase:
  the copier's filter (`\.template$` plus `-l`) is looser than the derivation's
  `\A([a-j]-[a-z-]+)\.md\.template\z`, so the Task 260 defect shape — a file on disk that
  nothing enumerates — survives by a second route. Defensible as a scope decision; the effect
  is that this task only half-closes the class it was opened for.
- **D4 carries the same false claim as FR4** — `security-review-changeset` over-supplies on an
  empty phase set, it does not fail open. Correcting it requires `/cwf-design-plan`; deferred
  to the owner.

## Lessons Learned
D5's defence — "`cwf-manage validate` would catch a misnamed template" — was stated as fact
and was wrong; two reviewers caught it independently, and D5a exists because of that. A design
decision that leans on another component's behaviour needs that behaviour checked, not
assumed. The same shape produced the D4/FR4 error, which was not caught until g-phase.

Separating the type-set question from the file-set question was the right call and made
`supported_types()` a non-event; deriving both from directory names would have swept in
`pool/` and `install/`.
