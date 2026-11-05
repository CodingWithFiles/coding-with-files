# Own the phase-set/task-directory contract - Implementation Execution
**Task**: 265 (feature)

## Task Reference
- **Task ID**: internal-265
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/265-own-the-phase-set-task-directory-contract
- **Template Version**: 2.2
- **Review Anchor**: 4e5278ad805b85f65f2b7be654fba365b04bdfd5
- **Reviewers launched**: security

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Three tranches, one commit each, in the order `d-` specified. The tranche
sequence is what the owner's decomposition decision bought instead of subtasks:
the isolation is the same seam, held in the commit history rather than in three
task directories.

| tranche | commit | what it settles |
|---|---|---|
| 1 | `ee2e9f74` | the owner and the iterator |
| 2 | `7df0a973` | the completion answer |
| 3 | `d57ba5a2` | C4, the off-set report, the belt rules |

## Actual Results

### Step 0: Baseline (at `8bf3ce2d`, before any change)

Every figure below was taken before the first line changed, because three of
them are only meaningful as a *before*.

- **Timing (NFR1)** — whole-tree `status-aggregator-v2.1 --depth=-1
  --format=json`, warm cache, N=11, median reported. **0.2443s** (min 0.2366,
  max 0.2683). Investigation threshold, per `d-`: >10%, i.e. 0.2687s.
- **Derivation counts (NFR3, "before")** — 5 hand-written phase-letter strips,
  4 local task-type sniffs (3 named copies plus `TaskState::_get_all_statuses`'s
  inline one), 4 direct version-backend calls outside the owner, 2 hand-rolled
  completion pre-checks, 1 `CWF::TaskState::phase_set` wrapper with 4 external
  call sites.
- **D6 pre-migration type scan** — 264 task directories, every one carrying a
  parseable `[a-z]+` type token, and every type in `@SUPPORTED_TYPES`
  (bugfix 95, chore 50, discovery 22, feature 81, hotfix 16). **This repo is
  clean**, which is a fact worth recording rather than assuming: it is what makes
  C4's behaviour change a no-op here and a real one for an installed project.
- **Off-set sweep, run at the baseline** — 5 directories, 7 files, all of them
  the v2.0-era letters that v2.1 renumbered (`f-rollout.md`, `g-maintenance.md`):
  `1-bugfix-cig-command-permissions`, `1-chore-documentation-updates-project-status`,
  `24-chore-use-hierarchical-numbering-for-sub-steps-in-workf`,
  `5-chore-migrate-old-tasks-to-v2.0`, `7-bugfix-fix-task-3-workflow-docs`.
  Running this **before** the classifier existed is what makes "the report fires
  only where intended" checkable rather than circular.
- **Suite at baseline** — 95 files, 1685 tests, `Result: PASS`.
- **The three FR7 failing-at-baseline tests** — authored against a scratch
  harness and confirmed **all three failing** at `8bf3ce2d`. The evidence belongs
  in `g-testing-exec.md`; the notable one is the second, which answered a
  confident **25%** rather than 0: C4 handed back the feature set, the single
  file present parsed, and the wrong answer looked entirely healthy.

### Step 1: Tranche 1 — the owner and the iterator (`ee2e9f74`)

`CWF::TaskLayout` created (`resolve`, `compare`, `index_of`, `next_phase`,
`phases_before`, `clamp_name`, `phase_names_union`); `phase_stem_of` added to
`CWF::WorkflowFiles`; `task_type_of` added to `CWF::TaskPath`; nine consumers
migrated; `CWF::TaskState::phase_set` retired; `%PHASE_SET_EXEMPT`'s
`TemplateRefs.pm` entry removed in the same commit as its backend calls; four
stale doc passages corrected. `t/tasklayout.t` new.

**Two behaviour changes inside a tranche billed as behaviour-free**, both stated
rather than allowed to pass as refactoring:

1. **No default to `feature`.** Every copy of the type sniff ended
   `||= 'feature'`. An unparseable directory name is now undeterminable and says
   so. No directory in this repo is affected (Step 0's scan), so it is a
   diagnostic here and an availability change for an installed project.
2. **Presence is `lstat`, never `-f`.** `-f` follows symlinks, so a symlinked
   `a-task-plan.md` pointing at any readable Finished file satisfied the
   blocking-phase check in `CWF::SubtaskGate` — a fail-**open** in the one
   consumer written to fail closed.

Suite 96 files / 1705 tests PASS; `validate: OK`; interim timing 0.2509s (+2.7%).

### Step 2: Tranche 2 — the completion answer (`7df0a973`)

`_get_all_statuses` reshaped to `{ determined, files_seen, statuses }`;
`state_done` and `state_achievable` answer `undef` per D3; four consumers
guarded; both pre-checks deleted; the scalar-context prohibition written into
the contract and all five call sites verified scalar.

**`files_seen` earned its place.** D3's rows 2 and 3 both arrive with an empty
status list — absent files are skipped, `Unknown` statuses are dropped — so
without a count of expected files actually seen, the fast implementation guards
on `@statuses` alone and flips row 2, a fresh task, from a right answer to a new
wrong one. That is the commonest shape in the tree.

**`state_achievable`'s guard moved from `@statuses` to `$completion`**, which is
a wrong answer fixed rather than a refactor: the old guard fires only on an empty
list, so row 3 reached the arithmetic with an undef completion, warned twice, and
fell through to `10` (FRESH) — scoring an unreadable directory as a healthy fresh
task.

Two things the plan did not name, found while migrating:

- **`format_blocked` interpolated `percent` directly.** `percent` can now be
  undef *without* the phase set being undeterminable (row 3), so the renderer
  gained a guard; it prints `completion unknown` rather than `%` after nothing.
- **`SubtaskGate`'s POD conflated the two.** It documented `percent => undef` as
  a consequence of `undeterminable`. They are now different conditions and the
  POD says so, because a consumer following the old text would check the wrong
  field.

v2.1's JSON emit verified **with a parser**, on the real tree and on an
all-unparseable fixture, per `d-`. Both parse. Suite 96 / 1706 PASS;
`validate: OK`.

### Step 3: Tranche 3 — C4, the report, the rules (`d57ba5a2`)

C4 answers `determined => 0` in both backends, with the carp keyed on the
**original** type and a remedy naming something that works; the off-set report
lands in `CWF::Validate::Workflow`; `PerlConventions`' bespoke `if` becomes a
three-row table.

Both of `d-`'s named corrections to the carp held up in practice and are now
pinned by tests: the key had to be the pre-rewrite type (a shared key let one bad
type swallow the next one's diagnostic — `t/workflowfiles-v21.t` asserts two
distinct reports), and the remedy had to name the symlink set *and*
`@SUPPORTED_TYPES` rather than `cwf-project.json`, which cannot help.

The off-set report fires on **exactly** Step 0's five directories and nothing
else, re-verified at close-out.

Suite 96 / 1712 PASS; `validate: OK`.

### Step 4: Close-out

- **Timing (NFR1)** — `status-aggregator-v2.1`, whole tree, N=11 warm, median:
  **0.2563s vs 0.2443s baseline, +4.9%**, inside the 10% threshold. (It was
  +6.2% before the review fixes; routing `_get_all_statuses` through `compare()`
  made it *faster*, not slower, because it replaced a `resolve` plus a per-file
  `-f` loop with one comparison.) Same method, machine and warm-cache protocol.

- **A second timing fact, which NFR1 did not anticipate and which is not a
  regression in any measured helper.** The router-default change means the
  no-argument whole-tree sweep now runs `status-aggregator-v2.1` where it
  previously ran `status-aggregator-v2.0`:

  | helper, whole tree, N=11 warm | median |
  |---|---|
  | `status-aggregator-v2.0` (the old default) | 0.1593s |
  | `status-aggregator-v2.1` (the new default) | 0.2571s |

  **+61%, or +0.10s absolute on a 264-task tree.** v2.0 was faster because it
  does less: it reads a literal name table and applies it to every directory. The
  new default pays that 0.1s for per-directory format resolution — which is the
  correctness the switch was made for, and without which the sweep cannot be
  right about a mixed-format tree at all. Recorded here rather than buried
  because it is the one user-visible cost of this task, and it belongs in
  `h-rollout.md`'s notes.
- **Derivation counts (NFR3, "after")** — hand-written phase-letter strips
  **5 → 0**; local task-type sniffs **4 → 0** (one canonical implementation);
  direct version-backend calls outside the owner **4 → 0**; hand-rolled
  completion pre-checks **2 → 0**; `phase_set` wrappers **3 → 2** (the two
  backends, reached only through the owner).
- **Off-set sweep re-run** — identical to Step 0. No new hits, no undeterminable
  directories.
- **Backlog (FR8)** — three entries retired to CHANGELOG against 265, each with
  a note recording how it was implemented and where it deviated:
  *Aggregate the phase-set/task-directory cluster…*, *state_done still answers 0…*,
  and *Unrecognised task type falls back to the feature phase set silently*. The
  third was recorded as only *partly* stale and `d-` therefore planned to correct
  rather than retire it; tranche 3 resolved it in full — both backends, the
  diagnostic, and the discharge of its "Related" note, since
  `cwf-checkpoint-commit`'s could-not-determine branch (added defensively in
  Task 254 and unable to fire) is now reachable and tested. Retiring is not a
  silent deletion: the body moves to CHANGELOG with the note attached.
- **Residue recorded** — *A malformed subtask type makes the child invisible to
  the subtask gate* stays open, as scoped at kickoff, with an update noting that
  a third type-token reader now exists, that the `[a-z]+`/`(\w+)` disagreement is
  unchanged rather than widened, and that all three readers now sit in one file.
  Also open: *Remove the v2.0 workflow-file format and its aggregator*, which
  carries this task's deliberately accepted v2.0 exposure.
- **Inputs recorded for `h-`** — not drafted here; `h-rollout.md` has its own
  skill. Four things it needs:
  1. **C4's availability change.** A project with a task type outside
     `@SUPPORTED_TYPES` moves from "works, silently over the feature set" to
     "phase set undeterminable", and `CWF::SubtaskGate` fails closed on it. The
     pre-migration check is the type scan; this repo is clean.
  2. **No default to `feature`** for an unparseable directory name.
  3. **The router default moved from v2.0 to v2.1**, so every no-argument
     `/cwf-status` and `context-manager inheritance` now runs the v2.1 helper —
     with the +0.10s cost measured above.
  4. **Off-set detection is advisory only**: it fires no exit code, so it is
     found by reading `cwf-manage validate`'s output, not by a gate.

## Deviations from Plan

Three, all deliberate, none silent.

1. **`phase_names_union` lives in `CWF::TaskLayout`, not `CWF::WorkflowFiles`.**
   `d-` placed it in the base module. It cannot go there: `CWF::WorkflowFiles::V21`
   *uses* `CWF::WorkflowFiles`, so the base module cannot reach the backend that
   knows where the templates directory is without either a circular `use` or a
   second copy of that path resolution — and a second copy is the defect this
   task exists to remove. `TaskLayout` already uses both backends for the version
   dispatch, and a cross-version union is a question about the pair of backends
   rather than about naming. D5b is satisfied unchanged: TemplateRefs' two direct
   backend calls become one owner call.

2. **The off-set report is advisory output, not a violation.** `c-` D4 routed it
   to `CWF::Validate::Workflow` "which already emits operator-visible violations
   through `cwf-manage validate`", and D4 also requires it be "reported, never
   blocking". Those two are in tension, because the violation structure has **no
   advisory tier** — every violation feeds the exit code. Five legitimate legacy
   directories would therefore have made `cwf-manage validate` permanently red
   over artefacts nobody should touch, which is how a gate stops being read. It
   goes through `log_msg` instead, beside the existing SECTION_REFS coverage
   notes — the same split, in the same command, for the same reason. The
   requirement that it have a reader on day one is met; the exit code is not
   touched.

   **The sink moved and the clamp moved with it.** `c-` D4 routed the report to
   the violation structure partly because that is where the operator-visible
   reporting discipline lived, so the obligation must be restated at the new
   sink rather than assumed: off-set names are **readdir-derived and untrusted**
   (FR4(c)/NFR4), and are clamped at
   `.cwf/lib/CWF/Validate/Workflow.pm` § `_collect_off_set` — a name that fails
   is **counted, never echoed**, and so is the task directory name. Anyone
   moving this sink a third time (to a JSON emit, to a new report surface) is
   moving that obligation too.

   **Stated as a property, not left to be re-derived**: because the report is
   advisory, **no gate exit code fires on an off-set entry**. NFR4's
   unexpected-file detection is therefore advisory-only, and detection depends
   on a human reading `cwf-manage validate`'s output. That follows from D4's
   "reported, never blocking" and is the intended disposition — but it is a
   property of the shipped system and belongs in `h-rollout.md`'s notes.

3. ~~**`get_workflow_files`' answer for an unsupported type differs between the
   two backends**, deliberately: `undef` in V20, an empty arrayref in V21.~~

   **STRUCK — this was already false when it was written, and Pass 2's
   robustness reviewer (4) caught it.** The Review Disposition table three
   sections above records taking best-practice 3 and making `V20::get_workflow_files`
   answer `[]` to match V21; `V20.pm:124` is `return [] unless defined $task_type
   && exists $WORKFLOW_FILES{$task_type};`. So the deviation described a
   divergence the same commit had removed. Left struck rather than deleted
   because a maintainer who reads only the deviation list would otherwise code
   defensively around a difference that does not exist, or reinstate it.

   `t/workflowfiles-v20.t:43`'s subtest title carried the same stale claim
   (`unknown type is undef, not the feature set`) while asserting
   `is_deeply($files, [])`; corrected in Pass 2.

## Blockers Encountered

None. Four things surfaced mid-implementation and were dealt with in place
rather than deferred:

- **`t/checkpoint-anchor.t` TC-D5 caught a POD break.** The em-dashes in V20's
  new POD failed `podchecker` because that file, unlike its sibling V21.pm, had
  no `=encoding utf8`. Added.
- **`JSON::PP` cannot round-trip `script-hashes.json`** (3-space indent, and
  `canonical` relocates `last_updated`), so a decode/encode refresh would have
  landed a 571-line reformat and buried the digests that actually changed. The
  refresh does targeted textual replacement of the old digest instead, asserting
  it occurs exactly once — the convention's own wording is "edit the matching
  `sha256` entry", not "rewrite the file".

  **Provenance of the new digests, which is the security-load-bearing half:**
  every one came from **`sha256sum <path>`** — deliberately not `Digest::SHA`,
  so the verifier and the producer do not share an implementation. Three
  properties make the textual edit safe *here*, and all three must hold before
  this idiom is reused: exactly one digest changed per entry; the old value was
  asserted **unique in the file** before substitution (a zero- or multi-hit
  substitution aborts rather than silently doing nothing); and
  **`cwf-manage validate` ran clean immediately after each of the three
  refreshes** — the `validate: OK` lines in Steps 1, 2 and 3 are the
  post-condition for *this* deviation, not incidental tranche narrative.

  **This must not become a helper.** A scripted manifest-refresh button is
  precisely the shape the project's "surface security signals, never smooth
  them" position forbids: it converts a tampering signal into a silent no-op.
  The friction of editing a digest by hand, once, next to the change that
  justifies it, is the feature.
- **`t/phase-set-consumers.t` TC-21's premise was inverted by this task.** It
  asserted that TemplateRefs still calls `get_workflow_files` and is exempt. The
  subtest is inverted rather than deleted, because what was ever worth pinning is
  that the file's state and the exemption list **agree**. Its fail-closed die is
  now asserted separately (TC-21a), so a reader of the inverted subtest cannot
  conclude the guarantee left with the exemption. Writing TC-21a also showed the
  die guards the **sum** of three sources, not the union alone — recorded in the
  test rather than worked around.
- **`t/validate-perl-conventions.t` TC-P1 now yields two violations, not one.**
  Its fixture takes a bare arrayref *and* reaches a backend directly, so it earns
  both rows. Asserted as two with each row's own remedy, rather than relaxed to
  "at least one".

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

Nothing deferred. The one piece of scope deliberately **not** done —
`status-aggregator-v2.0`'s guard — is an owner decision taken at plan time, not a
deferral, and its accepted consequence is recorded in `c-` D3, characterised by a
test, and carried on the v2.0-removal backlog entry.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**Pass 2** (see `## Pass 2 Results`): re-entered from `g-` at the owner's
instruction after the manual reviewer run found a live fail-open in a consumer
this task had migrated. Six sites changed, three tests added or corrected, all
revert-checked. Status remains Finished; the review sections below now carry the
**Pass 2** states, because they are the phase's current review evidence and the
checkpoint anchor must not advance on a stale one. Pass 1's states were
`findings` on all five, and the Pass 1 reports remain on disk beside the Pass 2
ones.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/changeset-reviews/implementation-exec/security-code.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/changeset-reviews/implementation-exec/best-practice-code.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/changeset-reviews/implementation-exec/improvements-code.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/changeset-reviews/implementation-exec/robustness-code.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/changeset-reviews/implementation-exec/misalignment-code.md`

## Review Disposition

All five reviewers returned findings. `changeset-context: present`.

**Acted on — code:**

| finding | change |
|---|---|
| robustness 2 — two owners of "present" disagreed | `_get_all_statuses` takes `compare()`'s `present` instead of its own `-f` loop. This was a live fail-open, not just an inconsistency: `status_get` FOLLOWS a symlink, so a planted link under an expected phase name could inject a `Finished` status into the completion metric. Pinned by a new test. Timing *improved* to **+4.9%**. |
| improvements 3 — a fresh hardcoded phase set | `t/tasklayout.t`'s `@FEATURE` literal is derived from the backend. `t/lib/CWFTest/Fixtures.pm` records having removed exactly that literal for exactly this reason; re-adding it inside the task that owns the phase set was the sharpest possible version of the defect. |
| misalignment 2 — new rule not using the new mechanism | The scalar-context prohibition becomes `@PHASE_SET_RULES` row 4 rather than one task's grep. Building the table and not using it for this change's own rule was the gap. |
| best-practice 3 — one condition, two shapes | `V20::get_workflow_files` answers `[]`, matching V21. `@{ $ref }` was an empty list from one backend and a die under `strict refs` from the other. |
| security 3 — `-f` beside a "NEVER `-f`" rule | Comment at `TaskLayout.pm`'s version discriminator stating why the membership rule does not bind there, and that copying the line into a membership check breaks it. |

**Acted on — record:**

| finding | change |
|---|---|
| **robustness 1 — the blast radius was wrong** | See below. Corrected in `c-` D3, `d-`, `e-` TC-20a, the BACKLOG entry and the abstraction. |
| best-practice 1 — TC-20a's polarity | `pass` → `fail`. The test asserts the malformed output, so it passes *now*; guarding v2.0 makes it FAIL. The old wording told a maintainer to wait for a signal that had already fired. |
| misalignment 1 — the leak was unrecorded | `central-template-pool.md` § "Where it leaks" gains the v2.0 entry; `glossary.md` no longer asserts "consumers report 'could not assess'" unconditionally. Those two are what `alignment-resolve` hands the next reviewer; BACKLOG is a work queue and is not. |
| security 1 — a clamped sink moved | Deviation 2 now names the clamp, its location, and that the FR4(c)/NFR4 obligation travelled with the sink. Also states as a property that no exit code fires on an off-set entry. |
| security 2 — digest provenance | The refresh record now names `sha256sum` as the derivation, the three preconditions that made textual editing safe, and that this must not become a helper. |
| misalignment 3 — a new test idiom | TC-20a names the prior art (`@GRANDFATHERED`/`%PHASE_SET_EXEMPT`) and why a list cannot serve here. |

**The one that changed a decision — robustness 1.** The accepted v2.0 exposure
was recorded, in `c-`, `d-`, `e-` and BACKLOG, as needing "a v2.0-format task
directory **and** an undeterminable phase set … it cannot fire on the v2.1 tree".
**Both conjuncts are false**, and the owner took the no-guard decision while it
read that way:

- `CWF::VersionRouter::detect_version` returns `v2.0` whenever no task argument
  parses as a task number, so a **no-argument `/cwf-status`** routes to the v2.0
  aggregator, whose walk has **no format gate**.
- `state_done` has **three** `undef` returns; only one needs an undeterminable
  set.

Reproduced: a v2.1 fixture typed `spike` renders `- 1 (spike): unsupported - %`
and emits `{"progress": }`. This repo is safe only because all 264 of its task
directories carry a supported type. The record is corrected everywhere.

**The owner was re-consulted with the corrected radius and chose a fourth
option: fix the router default.** `CWF::VersionRouter::detect_version`'s no-task
fallback changes from `v2.0` to `v2.1`, removing the *reachability* rather than
the symptom. `status-aggregator-v2.0` is still untouched, so the original
"v2.0 gets no feature work" decision stands exactly as stated.

It is also the right default independently of this defect, which is why it is a
fix and not a workaround: a whole-tree sweep spans both formats, so the format
question has no single answer at the routing level and has to be asked **per
directory** — and only the v2.1 helpers do that, via `CWF::TaskLayout::resolve`,
a capability this task created. `status-aggregator-v2.0` applies the v2.0 name
set to every directory it walks. Verified on a mixed-format fixture: the v2.1
aggregator resolves a v2.0 directory correctly through the owner.

**Outcome, measured on both sides:**

| path | before | after |
|---|---|---|
| no-argument `/cwf-status` over a v2.1 tree with an unsupported type | `- %`, `{"progress": }` — malformed | `phase set undeterminable`, `{"progress": null}` — valid |
| explicitly naming a **v2.0-format** task with an unsupported type | malformed | **still malformed** — the accepted, now genuinely narrow, residual |

Which leaves the record's *original* claim — "it needs a v2.0-format task
directory **and** an undeterminable phase set" — **true**, where before the
router change it was not. Both halves are pinned in `t/versionrouter.t`, through
`workflow-manager status` rather than `detect_version`, because the routing is
the fix and a unit assertion on the return value would survive a rewiring.

**Recorded, not acted on:**

- *improvements 1 and 2* — the v2.0 rationale and the decomposition decision are
  each argued in four or five plan files where one canonical statement plus
  citations would do. Correct, and worth ~25 lines; not done because those plan
  files are committed historical record and rewriting them now is churn against a
  reviewed artefact. Carried to the retrospective as a process observation about
  where the templates invite restatement.
- *improvements 4* — `e-`'s environment bullets restate `perl.md`; and the
  "`cwf-manage validate` uses `find_git_root()` and cannot be pointed at a temp
  directory" caveat is now in its sixth per-task testing plan with no durable
  home. The second half is a real gap and belongs in a conventions file; recorded
  for the retrospective rather than opened as scope here.
- *best-practice 2* — the third option: a single fail-loud at the v2.0
  aggregator's entry, so the component refuses to emit rather than emitting
  something a consumer mis-parses. One guard, not four, and it honours "v2.0 is
  not touched" in spirit. Put to the owner alongside the corrected radius.
- *security 4* — three NFR4 criteria (literal carps, the clamp, type validation)
  hold in code but are confirmed only by implication here. `g-testing-exec.md`
  closes them explicitly.

## Review: Owner Choice (Deferred)

this record could not be verified

**State**: discharged in Pass 2

Pass 2 re-ran the helper and it breached again — `cap exceeded: 2184 production
lines > 1000` — for the reason the High backlog entry names: a phase whose code
review is deferred must not let the anchor advance, so the next window
re-includes everything the deferred one held and is never smaller. Following the
contract literally would have deferred the same code a **third** time, in the
phase re-entered specifically to get it read.

The cap was therefore overridden for this pass (`--max-lines`), on the owner's
explicit instruction that the code be reviewed. That is a deliberate deviation
from the skill's exit-2 branch and is recorded as one: the five sections below
describe a review of the **full 6303-line changeset (2184 production lines)**,
not the 1544-line documentation portion the contract would have selected. The
cost the cap exists to bound was paid knowingly, once, rather than avoided
indefinitely.

**The Pass 1 record follows, unchanged**, because it is what was true then:

`cap exceeded: 1841 production lines > 1000`

The changeset totalled 4530 lines across 40 files, of which 1841 are production
code. Per the deferred-code contract the five reviewers ran on the **695-line
documentation portion**, which is always reviewed; the code portion is deferred
to a smaller changeset rather than passed silently.

What this means concretely for this task: the reviewers below assessed the
contract prose, the glossary vocabulary, the abstraction doc and this file — not
`CWF::TaskLayout`, the `state_done` reshaping, or the C4 change. Those carry the
suite (96 files, 1712 tests) and `cwf-manage validate` as their gate, plus the
per-tranche green-between-each-consumer discipline recorded in Step 1, but they
have **not** had a reviewer read them. That is a real gap and is stated as one.

## Pass 2 Results

Pass 1's code was never read by a reviewer — the cap deferred it at both exec
phases. The owner had the five lens reviewers run manually over the full
implementation-exec changeset (2093 production lines, cap raised via
`--max-lines`), all five returned findings, and this pass acts on the ones that
are defects rather than preferences. The five manual reports are preserved
alongside the Pass 1 docs-only reports, as `<lens>-code.md`.

**The finding that made this pass necessary**, raised independently by security
(1), robustness (1) and improvements (5):

`context-inheritance-v2.1` was migrated to the owner for the phase *set* in Pass
1 and left testing *presence* with its own `-f` loop. `-f` follows symlinks and
so does `status_get`, so a symlink under an expected phase name was followed —
and this consumer then calls `extract_headers`, which copies every heading line
of whatever it opened **verbatim** into the structural map handed to a model.
The two fail-opens Pass 1 closed (`_get_all_statuses`, `list_v21`) leak a
percentage; this one leaks file content chosen by whoever planted the link, and
git carries symlinks, so a clone can ship one.

Worse than the hole: Pass 1 then recorded in `CWF::Validate::PerlConventions`
that this exact route was *"closed by the set being reachable only through the
owner"* — while the loop was running. A false closure claim in a hash-recorded
file is what stops the next person checking.

### Changes

| # | site | change |
|---|---|---|
| 1 | `context-inheritance-v2.1:182,217` | `resolve` → `compare`, iterate `present`, delete the `-f`. |
| 2 | `security-review-changeset:1110` | `-f` → `lstat`/`-f _` over `phases_before`'s names. **Predates Task 265**; folded in at the owner's instruction because a presence rule that holds at four of five consumers is not a rule. |
| 3 | `SubtaskGate.pm:275` | `-e` → `lstat`. The Pass 1 comment claimed `-e` caught "a b- on disk in ANY form (including a symlink)"; `-e` stats *through* the link, so a dangling one fired the carve-out on precisely the entry `compare` had classified malformed. |
| 4 | `VersionRouter.pm:102` | POD still said the no-task default was `v2.0`, twelve lines above the `return 'v2.1'` the owner chose. |
| 5 | `PerlConventions.pm:203` | The false closure claim, rewritten to the smaller true one: the copies are gone, and what protects the next consumer is that `compare()` is the only thing returning `present`. |
| 6 | `status-aggregator-v2.1:339` | `'phase set undeterminable'` → `'not measurable'`. `$progress` is `undef` for three reasons and only one is the phase set; the other two arrive with a determined set and a supported type, so the line was sending operators to a `.cwf/templates/<type>/` with nothing wrong with it. The specific cause is already on stderr. |

Site 1 needed one thing the finding did not mention. `compare()` answers
`determined => 0` for **two** unrelated faults — an undeterminable phase set
(a property of the *type*) and an unreadable directory (a property of *this
parent*) — so a straight swap would have reported the second as the first, which
is the same misdiagnosis being fixed at site 6. The branch now tests
`$cmp->{layout}{determined}` first, and the parent record carries `reason`
rather than one hardcoded cause.

### Tests

| test | pins |
|---|---|
| `TC-20c` (`t/phase-set-consumers.t`) | a symlinked phase name is classified, not followed — target headings absent from the map, with a non-vacuity assertion that the map was produced at all |
| `TC-27b` (`t/subtask-gate.t`) | a *dangling* b- symlink still blocks. Asserts `lstat` sees it and `-e` does not, because the gate's blocked/not-blocked answer is identical either way — nothing about the outcome distinguishes the two primitives, which is how the wrong one survived Pass 1 |
| `TC-19` (updated) | the tree line says there is no number and does **not** name a cause; the stderr advisory still names the type |

**Not tested, and recorded rather than left as a gap**: site 1's
unreadable-directory branch cannot be reached through the helper's own front
door — resolving `1.1` requires reading `1-feature-parent`, so a parent this
process cannot read is a parent whose child never resolves. It stays because
`compare()` genuinely answers `determined => 0` for a directory that vanished
between resolution and comparison. Asserted by inspection, stated in the test
file at the point someone would look for it.

**Revert-checked.** Each of the three tests was confirmed to go red with its fix
backed out at source (backup taken first, restored in an `END` block). This is
the Pass 1 gap the g- reviewers named — tests that had only ever been seen
green.

### Pass 2 review round

Five reviewers launched, five `findings`, `changeset-context: present`. The
reports are preserved as `<lens>-code.md`; the manual round that prompted this
pass is preserved beside them as `<lens>-code-pass1.md`, and Pass 1's docs-only
reports remain as `<lens>.md`. Three sets, three names, none standing in for
another.

**Acted on in this pass** — both are errors this pass itself introduced, so
correcting them is not new scope:

| finding | correction |
|---|---|
| misalignment 1 | The closure sentence rewritten at site 5 above was **still false**. `security-review-changeset` tests presence itself at `:835` (a bare `-f` on a layout-derived wf-step file) and at `:1116` (the lstat loop this pass wrote deliberately). The comment has now claimed closure twice and been wrong twice, so it claims none: it states only what is true — `compare()` is the sole producer of `present` — and tells the reader to check the site rather than trust the paragraph. |
| robustness 4 | Deviation 3 asserted a V20/V21 shape divergence that the *same commit* had removed (the Review Disposition table records making V20 answer `[]`). Struck with the reason, and `t/workflowfiles-v20.t`'s subtest title, which carried the same stale claim while asserting the opposite, corrected. |

**Surfaced, not acted on — these need the owner's call**, because each is a real
defect rather than a preference and each is outside what this pass was opened to
do. They are listed in the order I would take them:

1. **`context-inheritance-v2.1` builds its model-read JSON by unescaped
   interpolation** (security 1, FR4(c)). `extract_headers` takes heading text
   verbatim and the emitter hand-builds JSON, so a wf-file heading containing
   `"` injects arbitrary keys into the structural map an agent parses. This is
   the *same sink* Pass 2's symlink fix was written to protect — that fix
   narrowed which file can be read, not what the emit does with it — and this
   pass **added a line to that emitter** (`reason`, safe only because it is one
   of two literals). ~15 lines plus a test.
2. **A directory whose expected phase files are all symlinks measures as a
   fresh 0%** (robustness 1). `_get_all_statuses` sets `files_seen` from
   `present` alone and never reads `missing`, so an all-malformed directory has
   `files_seen == 0` and takes the D3 row-2 branch — the row this task's own
   design says "must not move" — answering a confident `0` and `state_achievable
   => 10`. The discriminator is one call away: `missing` already carries
   `reason => 'not-a-regular-file'`. ~3 lines plus a test.
3. **`status-aggregator-v2.1`'s stderr advisory still names one cause for two**
   (robustness 2) — the third site of the fix this pass applied at the other
   two.
4. **`PlanningGuard::_strip_phase` widened a security predicate's domain**
   (robustness 3): delegating to `phase_stem_of`, whose `.md` suffix is
   optional, makes `X-implementation-exec.md` stem to `implementation-exec`
   where the old `s/^[a-j]-//` left it unmatched. Latent, not live, and billed
   as behaviour-preserving.

### Findings NOT acted on

Recorded, not silently dropped. None is a defect; each is a preference or a
larger change than this pass:

- **`compare()` lists the directory for an `off_set` three of its four callers
  discard** (improvements 1), and **every consumer computes the comparison
  twice** (improvements 2). Both are real and both are performance, not
  correctness. Acting on them means changing the owner's interface after nine
  consumers migrated to it — a task, not a pass.
- **`wantarray` instead of the scalar-context regex row** (best-practice 1).
  The stronger mechanism, and it conflicts with NFR5 ("nothing new throws")
  unless it `carp`s. Worth doing; not under this pass's remit.
- **Seven `@EXPORT_OK` names with no importer** (best-practice 5, improvements
  6, misalignment 5), and two dead `use File::Basename` imports. Trivially
  correct findings; deliberately left because deleting the export list is an
  interface change and this pass is a security fix.
- **The glossary's `phase set` entry lost its `**See**:` line** to a newly
  inserted term, and **the abstraction's "Where it is realised" still names the
  layer below the owner** (misalignment 1, 2). Both are documentation defects
  introduced by this task and both should be fixed — they are the sort of thing
  `h-` is for, and are carried there rather than into a code pass.
- **`detect_version`'s second caller** (robustness 5): `context-manager.d/inheritance`
  also routes on the flipped default and nobody derived the argument for it.
  Believed safe for the same per-directory reason as the status path, but it is
  an inference. Carried to `h-` as an input.

### Gates

- `prove -r t/`: **96 files, 1722 tests, PASS** (Pass 1 ended at 1720).
- `cwf-manage validate`: **OK**, with the same five advisory off-set lines.
- Six hash-recorded files edited, six digests refreshed in this pass.

## Pass 3 Results

Pass 2 surfaced four findings for the owner rather than acting on them. The
owner took the first two — the two that are defects of the same class as the one
that opened Pass 2 — and re-entered this phase for them. Scope was set
explicitly: fix those two, and review only the diff back to `d871a14a`.

Both are fail-opens in the **structural-map sink**, which is what makes them one
pass rather than two. Pass 2 narrowed *which file* that sink may open; neither
of these is about which file.

### Changes

| # | site | change |
|---|---|---|
| 1 | `context-inheritance-v2.1:279` | The hand-built JSON emitter replaced by a `JSON::PP` encode of a data structure. |
| 2 | `context-inheritance-v2.0:212` | The same emitter, same replacement. |
| 3 | `context-inheritance-v2.0:177` | `-f` → `lstat`/`-f _`, via one `_is_phase_file` used by both branches of the format check. |
| 4 | `TaskState.pm:1018` | `files_seen` counts `present` **plus** every `missing` entry whose reason is not `absent`. |
| 5 | `status-aggregator-v2.1:457` | The same emitter, same replacement. Added after the Pass 3 review; see below. |
| 6 | `status-aggregator-v2.0:360` | The same emitter, same replacement. |

**Why an encode rather than an escape helper.** The escape helper is the smaller
diff and the worse fix. The recurrence is the point: Pass 2 *added a print line
to this emitter* and did not escape it, having just written the paragraph
explaining that this sink is the dangerous one. A print line that no longer
exists cannot be forgotten. `->canonical` keeps key order stable across runs;
`->utf8` is deliberately not set, because `PERL5OPT=-CDSLA` already puts a UTF-8
layer on STDOUT and encoding twice would mangle every non-ASCII heading.

**Why v2.0 as well (sites 2 and 3), when the owner named one file.** v2.0 is not
dead: `VersionRouter` still routes a v2.0 project to it, it feeds the *same*
`extract_headers` sink, and it reaches that sink through a bare `-f` loop of its
own. v2.1's loop is gone because Pass 2 delegated it to `compare()`; v2.0
resolves its set from `workflow_file_mappings` rather than from the owner, so it
keeps a loop — and kept the fail-open with it. Leaving it would repeat, in the
same session, the finding that opened Pass 2: a presence rule that holds at some
consumers is not a rule. Site 3 is two lines and needs no interface change.

**Site 4 is the row-2 discrimination, not a count.** `present` answers "which
expected files are readable phase files"; `files_seen` answers "is there
anything here yet". They are different questions, and using the first for the
second gave a directory whose expected names are *all* symlinks `files_seen ==
0` with `0` statuses — which is row 2, "a fresh task, measure it as 0%". That is
the row `c-design-plan.md` D3 says must not move, moved by exactly the planted
symlink the presence rule was tightened to catch. It is row 3: the files are
there, none is measurable, the answer is `undef`.

The existing symlink subtest in `t/task-state.t` asserted `files_seen == 1` and
called it *"the symlink is not counted as an expected file present"* — one
assertion doing duty for two questions, which is what let the conflation stand.
It is now three assertions: `present` excludes the link, the injected `Finished`
never reaches the metric, and `files_seen` **does** count it as on disk.

### Tests

| test | pins |
|---|---|
| `TC-20d` (`t/phase-set-consumers.t`) | a heading of `", "injected": "yes", "x": "back\slash` in a real parent file cannot inject a key. Asserts the document parses, the title **round-trips byte for byte**, and no `injected` key appears — the round-trip because an escaper that mangles the title also passes the absence assertion |
| `TC-20e` (`t/phase-set-consumers.t`) | both holes in the **v2.0** backend at once, over a v2.0 tree built from the mapping table the backend itself reads, so the fixture cannot drift from the code |
| `t/task-state.t` (new subtest) | a directory of symlinked phase files is row 3 — `files_seen > 0`, `state_done` `undef`, and specifically *not* `0` |
| `TC-19d` (`t/phase-set-consumers.t`) | a task-directory name of `a", "injected": "yes` cannot forge a key in **either** aggregator backend, and the name is still reported as a value |
| `t/task-state.t` (updated) | the three-way split described above |
| `t/versionrouter.t` (inverted) | the v2.0 residual, re-pinned where it moved to |

**Revert-checked.** All five fixes confirmed red with the source restored from
`d871a14a` — a stronger revert than a hand-written approximation, since Pass 3
touched exactly one concern in each file, so the previous commit *is* the
un-fixed source and cannot drift from what was actually changed.

### Pass 3 review round

One reviewer, `findings`, `changeset-context: present`. It found the fix stopped
one helper short and **proved it by execution** rather than by pattern-matching.

**Acted on:**

| finding | correction |
|---|---|
| security 1 | `status-aggregator-v2.1:457` is the same hand-built emitter fed the same class of string — `task => $dir_name`, a task-directory basename with no filter. The reviewer created `1-feature-a", "injected": "yes` and got a forged top-level key in the agent-read status map. Both aggregator backends now encode. The finding used this pass's own argument correctly: *"a rule that holds in one backend and not its sibling is not a rule"* stopped one helper short of a sibling that demonstrably broke it. |
| security 3 | TC-20e's fixture comment said *"the OLD phase names"* over code reading `{new}`. The code is right — `{new}` is the v2.0 column, `{old}` is v1.0 — and a maintainer reconciling the comment by switching to `{old}` would have moved the fixture with no assertion going red. Comment corrected. |

**A test changed polarity, which is the outcome it was written for.**
`t/versionrouter.t`'s residual subtest passed *while* a defect was present and
carried a note: *"if it starts FAILING, someone has guarded
status-aggregator-v2.0 rather than removing it — check which, do not simply
delete this test."* It failed. The check: replacing the emitter guarded the
malformed-JSON half incidentally (`progress => undef` now encodes as `null`
instead of emitting `"progress": }`). That half is inverted and asserted the
other way; the unguarded arithmetic is untouched and is still the residual —
three uninitialised warnings and a bare `%` in the rendered line — now pinned on
the text output, where it moved to. `status-aggregator-v2.0` remains slated for
removal and was not otherwise guarded.

**Recorded, not acted on:**

- **Security 2 — the markdown branch still interpolates, and it is the branch
  the workflow actually calls.** Both backends default to `--format=markdown`,
  and the one skill-side caller (`cwf-new-subtask`) passes no `--format=json`.
  The reviewer verified *both* halves of why this is currently safe rather than
  asserting it: `extract_headers` matches `(.+)$` and `.` excludes `\n`, so a
  title is single-line by construction; and a parent directory named with an
  embedded newline fails the dirname parse, so the parent never resolves. There
  is no quoting in markdown to break. **Audit if** `extract_headers` ever gains
  multi-line titles, or a parent-name source appears that is not glob-plus-parse
  screened. Worth the owner reading twice: the property this pass added holds in
  the format nobody calls, and the format everyone calls is safe for a reason
  outside this pass's control.
- **Four further hand-built emitters, audited here rather than left as the
  reviewer's unverified list.** `status-aggregator-v2.0` was one of them and is
  fixed above. `context-manager.d/location` emits `key: "value"` plain text, not
  a JSON document — no map to forge. `template-copier-v2.0:361` and
  `template-copier-v2.1:762` **do** interpolate `$params->{destination}` into a
  JSON document; the string is a caller-supplied path rather than anything a
  repository can carry on disk, which is a materially different reachability
  argument from the two fixed here. Left for the owner's decision rather than
  folded in silently.

### Deviation: one lens, by instruction

The owner scoped this pass's review to security over the diff back to
`d871a14a`. Recorded here because the phase's normal MAP is five reviewers and
the difference is a deliberate instruction, not an omission: the four advisory
lenses were **not** run on the Pass 3 diff. The Pass 2 round's findings on the
rest of the changeset stand unchanged above.

### Gates

- `prove -r t/`: **96 files, 1726 tests, PASS**.
- `cwf-manage validate`: **OK**, same five advisory off-set lines.
- Five hash-recorded files edited, five digests refreshed.

### Pass 3 Security Review

**State**: findings

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/changeset-reviews/implementation-exec/security-code-pass3.md`

### Still open after this pass

Pass 2 findings 3 and 4 (`status-aggregator-v2.1`'s third advisory site;
`PlanningGuard::_strip_phase`'s widened domain) are untouched, as are every item
under *Findings NOT acted on*. Nothing above closes them.

## Lessons Learned
*To be captured during retrospective*
