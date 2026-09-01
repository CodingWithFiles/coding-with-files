# Own the phase-set/task-directory contract - Implementation Plan
**Task**: 265 (feature)

## Task Reference
- **Task ID**: internal-265
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/265-own-the-phase-set-task-directory-contract
- **Template Version**: 2.1
- **Review Anchor**: 874ca9f7979fee1e4cd7b00fb11d1a55e3d4bef4
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Implement the phase-set/task-directory owner, the stem iterator, the undeterminable
completion answer and the off-set report, per `c-design-plan.md` as revised at review.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

**Three commits, one per design tranche — owner-confirmed, no subtasks.** The tranches
are the decomposition seam `c-` identified; carrying them as three checkpointed commits on
this branch keeps the two behaviour changes independently reviewable and independently
revertible without fragmenting the contract across three task directories.

## Files to Modify

### Tranche 1 — the owner and the iterator (no behaviour change)
- `.cwf/lib/CWF/TaskLayout.pm` — **new**. `resolve`, `compare`, `index_of`, `next_phase`,
  `phases_before`. Contract block at the top pointing at
  `.cwf/lib/CWF/WorkflowFiles.pm`'s condition space rather than restating it, plus the D5
  note on why this is not `CWF::TaskPath::detect_format`.
  **Three design constraints that must be written into this file, not left in `c-`**
  (review found all three absent here, and an implementer working from `d-` alone would
  revert them):
  1. **Presence is `lstat`, never `-f`.** The migration lines below say consumers "take
     `compare` instead of their own `-f` loop"; the natural reading is *lift the existing
     loop*, which follows symlinks. A symlinked expected file would then satisfy a
     blocking-phase check — a fail-open in the subtask gate. Non-regular entries
     (symlink, dangling symlink, directory, fifo) classify *expected-malformed*.
  2. **The two new carps take literal text.** Directory-missing and `opendir`-failure:
     the directory name and `$!` are the dedup key and the return value, never the
     message.
  3. **The clamp lives here, exported**, so the obligation cannot relocate to consumers:
     charset allowlist, length cap, no control bytes, no newlines; a name failing the
     clamp is reported by count and class only, never echoed.
- `.cwf/lib/CWF/WorkflowFiles.pm` — add `phase_stem_of`, `phase_names_union`.
  **`phase_names_union` iterates `supported_types` + `phase_set`**, never the backends'
  `get_workflow_files` — otherwise it becomes a call-shaped violation of D7's own rule in
  a file the exemption roster deliberately does not list (`.cwf/lib/CWF/Validate/PerlConventions.pm:68`).
  The C4 carp moves to **tranche 3** (see there).
- `.cwf/lib/CWF/Validate/PerlConventions.pm:75-78` — **remove the `%PHASE_SET_EXEMPT`
  entry for `TemplateRefs.pm`** in the same tranche that removes its direct backend
  calls. The file's own comment at `:72-74` names the hazard: "An exemption that protects
  nothing is a claim about the code that stops being true quietly." Header block
  `:26-28`/`:58-74` updated with it.
- `.cwf/lib/CWF/TaskPath.pm` — add the canonical strict type sniff beside `:148` and
  `parse_dirname:497`.
- `.cwf/lib/CWF/TaskState.pm` — retire `phase_set` (`:314-350`), drop it from
  `@EXPORT_OK` (`:22`), stop sniffing the type in `_get_all_statuses:958-963`, delegate
  to `CWF::TaskLayout::resolve`.
- `.cwf/lib/CWF/SubtaskGate.pm` — import change at `:8`; `_blocking_phases:225-269` takes
  `compare` instead of its own `-f` loop; keeps its legacy carve-out and its fail-closed
  disposition.
- `.cwf/lib/CWF/PlanningGuard.pm:128-133` — `_strip_phase` calls `phase_stem_of`, with
  `// $step` to preserve its **total, lenient** contract (`_phase_token`/`is_exec_phase`
  depend on the input being returned unchanged when there is no `[a-j]-` prefix).
- `.cwf/lib/CWF/Validate/TemplateRefs.pm:107-111` — two direct backend calls become one
  `phase_names_union`.
- `.cwf/scripts/command-helpers/status-aggregator-v2.1` — delete `task_type_of:94-98`,
  replace the direct `V21::phase_set` call at `:113` and the `-f` loop in `list_v21`.
- `.cwf/scripts/command-helpers/context-inheritance-v2.1` — delete the sniff at `:171`,
  replace the direct `V21::phase_set` call at `:186`.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` — `:66` uses `phase_stem_of`;
  `:259-276` uses `resolve` + `next_phase`, so the `substr` letter derivation at `:276`
  and the two hand-written disposition branches go.
  **The stem/letter mismatch, and how it is resolved.** This script is letter-keyed end
  to end — `$letter` is the CLI argument (`:21`, validated at `:26`), and
  `next_wf_file` indexes with `/\A\Q$letter\E-/` at `:267` — while the iterator is
  stem-keyed (the design review's own narrowing). A caller holding only a letter cannot
  produce a stem without the resolved set, so as first written this migration could not
  be done without re-widening the interface. Resolution: `$wf_file` is already known at
  `:55`; compute its stem there with `phase_stem_of(basename($wf_file))` — the same
  derivation `:66` needs — and pass **the stem** to `next_wf_file`, keeping `$letter`
  only for the operator messages at `:271`/`:282`. One derivation, no letter key on the
  owner, and `:276`'s `substr` still goes.
- `.cwf/scripts/command-helpers/template-copier-v2.1:526` — uses `phase_stem_of`.
- `.cwf/scripts/command-helpers/security-review-changeset` — `phase_files:775` becomes a
  `resolve` call; `:796`, `:1030` become `index_of`; `:1088` becomes `phases_before`;
  `:1095` uses `phase_stem_of`.

- **Deletes**: phase_set, task_type_of, _strip_phase

  Scoping, because two of these names are ambiguous and the gate greps them literally:
  - `phase_set` here means **`CWF::TaskState::phase_set` only**. The backends'
    `CWF::WorkflowFiles::V20/V21::phase_set` remain — they are the callees — as does
    `phase_set_from_dir`. Most of the gate's 37-file hit list is prior tasks' wf files
    and the backends; the live call sites to migrate are the five named above.
  - **`phase_files` is deliberately NOT on this list, and — corrected at review —
    `cwf-checkpoint-commit`'s is NOT migrated either.** There are two unrelated functions
    with that name: `security-review-changeset:775` (the disposition wrapper, which
    becomes a `resolve` call) and `cwf-checkpoint-commit:211` — a *different* function
    that globs `<letter>-*.md` on disk and pairs with `phase_files_problem:224`.
    The first draft called the second a sixth membership test and routed it through
    `compare`'s `present`. **That was wrong twice over.** FR2 states in terms that
    `cwf-checkpoint-commit` is not an FR2 consumer; and the migration is not
    behaviour-neutral, which matters because tranche 1 claims no behaviour change: the
    glob is *deliberately* independent of set membership — `next_wf_file`'s comment at
    `:269-270` depends on it ("a leftover `c-` file in a chore task dir resolves as phase
    c above and commits") — so driving it off set membership would make an off-set file
    invisible and the `== 1` ambiguity guard at `:51`/`:281` would report zero matches
    where it today reports one, firing the diagnostic on the wrong condition. It stays
    the letter glob it is. The mechanical gate's hit here is a **name collision, not a
    membership test**.
  - `_strip_phase` (`.cwf/lib/CWF/PlanningGuard.pm`) becomes a `phase_stem_of` call with
    `// $step`, or goes entirely if the three internal callers take the wrapper's place.

### Tranche 2 — the completion answer

**`_get_all_statuses`'s new shape, pinned here because it is the one function being
reshaped and neither plan stated its target.** It returns a hashref, not a list — today
it is `return ()` at three sites (`:956`, `:965`, `:977`), which is the very
list-context collapse this task exists to remove, and an implementer at speed reaches for
`(\@statuses, $determined)` and reintroduces it one function inward:

```
{ determined => 0|1,      # the phase set could be resolved
  files_seen => N,        # expected files actually on disk  <- discriminates rows 2/3
  statuses   => [ ... ] } # parsed, Unknown dropped
```

**`files_seen` is the point.** `determined` is two-way and D3's table has three rows:
row 2 (set determined, no expected file on disk → **must stay `0`/`10`**) and row 3
(files present, every status unparseable → **must become `undef`**) *both* yield an empty
`@statuses` today, because `:971` skips absent files and `:974` drops `Unknown`. Without
a discriminator the fast implementation guards on `@statuses` alone and flips row 2 to
`undef` — a new wrong answer for the commonest case in the tree, a fresh task.

- `.cwf/lib/CWF/TaskState.pm` — `_get_all_statuses` per the shape above;
  `state_done:109-125` returns `undef` per D3 with its reason recorded at the call site;
  `state_achievable:146-196` guards `$completion` before the arithmetic at `:181`/`:184`.
- **`state_done:116`'s fourth zero-return** — `return 0 unless @percentages`, reached when
  `@statuses` is non-empty but `status_percent` answered `undef` for every one (a status
  that parsed but is outside `workflow.status-values`). D3's table has no row for it.
  **Decision: `undef`, folding into row 3** — it is "nothing to measure against" by D3's
  own rationale. Stated here so the implementer editing `:113` does not guess at `:116`.
- `.cwf/lib/CWF/TaskContextInference.pm` — **two sites, not one**: `:397`
  (`next unless defined` before `>= 100`), and `_calculate_task_progress:518-523`, whose
  `return unless -d $task_dir` is a bare return — the shape this plan's own WRONG/RIGHT
  block flags — and whose `return CWF::TaskState::state_achievable($task_dir)` propagates
  its **caller's** context into the function whose context-sensitivity D3 legislates.
  Make it `return undef` and force scalar context on the delegation.
- **The list-context prohibition gets an enforcing step, not just an annotation.** D3
  adds a contract term binding five other files; a `## no critic` is a silent, permanent,
  file-local suppression and cannot carry it. Write the prohibition into `TaskState`'s
  contract block, and grep all five consumers to confirm each call is in scalar context.
  D7's third row is advisory and never caught `my @x = state_done(...)` anyway.
- **Marker form**: there is no `.perlcriticrc` and no critic run in the tree, and
  `return undef` is already used unmarked at `.cwf/lib/CWF/Backlog.pm:304`,
  `.cwf/lib/CWF/SecurityReview.pm:50`, `.cwf/lib/CWF/PlanningGuard.pm:148`. So the
  *reason* is what matters, not the annotation syntax: a plain comment matching those
  precedents, unless a policy name and its configuration are introduced deliberately.
- `.cwf/lib/CWF/SubtaskGate.pm:150-159` — hand-rolled pre-check deleted.
- `.cwf/scripts/command-helpers/status-aggregator-v2.1:135-158` — pre-check deleted, the
  type-keyed warning kept and driven off `determined` (D3a).
- `.cwf/scripts/command-helpers/status-aggregator-v2.0` — **NOT MODIFIED. Owner
  decision: v2.0 is deprecated and slated for removal, so it gets no guard.** Its four
  sites (`:93`, `:245`, `:254`, `:368`) are left as they are. The accepted consequence is
  recorded in `c-` D3: a latent path where `:368` emits malformed JSON. Do not
  "helpfully" guard it during the migration — that would silently reverse an owner
  decision, and the exposure is deliberate and recorded.

  **Reachability corrected at exec review**: this entry said "reachable only for a
  v2.0-format task directory with an undeterminable phase set". It is reachable from an
  ordinary **v2.1** tree via the router's no-task default, and `undef` has three sources
  rather than one. See `c-` D3 and the BACKLOG v2.0-removal entry.

### Tranche 3 — C4, the off-set report and the belt rules
- `.cwf/lib/CWF/WorkflowFiles.pm:213-217` — C4 answers `determined => 0`; the contract
  block's C4 line at `:284` is rewritten (single definitional home). The `$type =
  'feature'` rewrite is **deleted**, not left dead, so its `pool`-safety comment at
  `:213-216` does not become stale prose.
- **The C4 carp lands here, with tranche 3, not in tranche 1** — review was right that a
  warning telling an operator to fix something that has not yet started failing, shipped
  in the tranche billed as behaviour-free, is both premature and a contradiction. Two
  further corrections to it:
  - **Its dedup key is built from the ORIGINAL `$type`, before the rewrite.** `$key` at
    `:220` is computed *after* the rewrite, so `chore-x` and `spike` both key on
    `$templates_dir/feature` and the second type's diagnostic is swallowed by the first's
    `$_warned_dirs` entry. NFR2 requires keying by type.
  - **Its remedy text must name something that works.** The design's draft said "add the
    type to `cwf-project.json` `supported-task-types`" — that is **inert**:
    `.cwf/lib/CWF/WorkflowFiles.pm:71` is `my @SUPPORTED_TYPES = qw(...)`, a hardcoded
    literal, and `cwf-project.json`'s list is what `Validate::Config` checks *against* it.
    An operator following that message still gets `determined => 0`. The real remedy is a
    `.cwf/templates/<type>/` symlink set **and** an `@SUPPORTED_TYPES` entry — a CwF
    change, not a project-side one. The carp says that, or it says plainly that there is
    no project-side exit. A remedy string that does nothing costs the operator a cycle
    before they discover it.
- `.cwf/lib/CWF/WorkflowFiles/V20.pm:103` — **the second C4 site, omitted from the first
  draft.** `return $WORKFLOW_FILES{$task_type} || $WORKFLOW_FILES{feature}` is the same
  silent fallback. Left alone, the v2.1 path answers `determined => 0` for an unsupported
  type while v2.0 keeps answering the feature set, contradicting NFR5's "behaviour is
  identical across both format versions except where FR7 states".
- `.cwf/lib/CWF/Validate/Workflow.pm` — consumes `compare`'s `off_set` and reports it;
  keeps `_is_workflow_file` and `%V1_NAMES` (D5a) with the independence documented.
- `.cwf/lib/CWF/Validate/PerlConventions.pm:143-168` — the bespoke `if` becomes table row
  one, comment `:143-157` carried as the row's comment; rows two and three added, the
  sniff row keyed on shape not on `^`.
### Stale-prose sweep — wider than first drafted, and it belongs to whichever tranche
### makes each passage untrue

`docs/conventions/design-alignment.md` § 3.1 asks for a repo-wide grep of the retired
name excluding `implementation-guide/`, walking every hit. The first draft did that for
code and stopped before the docs. All four passages are in hash-recorded files:

- `.cwf/docs/abstractions/central-template-pool.md:99-102` — "the three consumers that
  reach a version backend directly" (tranche 1).
- `.cwf/docs/abstractions/central-template-pool.md:86-93` — "the three `phase_set`
  wrappers"; one wrapper is being deleted (tranche 1).
- `.cwf/docs/abstractions/central-template-pool.md:106` — names
  `CWF::TaskState::phase_set` by path (tranche 1).
- `.cwf/docs/glossary.md:544` — "read through `phase_set` (`CWF::TaskState`, and the two
  version backends)". The glossary is the terminology source of truth, and it is also
  where the new vocabulary (`off_set`, layout, stem) belongs (tranche 1 and 3).

### `script-hashes.json` — every tranche, not just the third

- **It is in all three tranches' file lists.** `.cwf/docs/conventions/hash-updates.md`
  § Convention: refreshes happen in the same task **and the same commit** as the
  modification. The first draft listed it only under tranche 3, while tranche 1 edits
  eleven recorded files and commits, and tranche 2 edits four more and commits — so
  commits 1 and 2 would have landed with `cwf-manage validate` red on stale digests,
  which is precisely the deferral the convention names as a process error. A refresh step
  goes immediately before **each** of the three checkpoint commits.
- **`TaskLayout.pm` is registered `path` + `sha256` only — no `permissions` key.** The
  design said "with its permissions"; that is the rule for installed *executables*. 14 of
  the 15 `CWF::*` lib modules carry no `permissions` key (`CWF::TaskState` and
  `CWF::SubtaskGate` included); the lone exception, `CWF::ArtefactHelpers`, records
  `0444` and is `0444` on disk. Recorded permissions are a **ceiling**, so recording
  `0444` against a `0600` working file would flag the module the moment it is created.

### Test files
- `t/tasklayout.t` — **new, one file**: `resolve`, `compare`, the classifier, the
  condition space, the stem lookup and `next_phase`'s four answers. The existing splits
  in `t/` track separate *modules* (`workflowfiles` vs `workflowfiles-v20`), not function
  groups within one; split only if it outgrows readability. Must include: the symlinked
  and dangling-symlink expected names (both *not present*), the counted-`readdir`
  assertion, and the literal-carp assertions.
- Existing — the list below is a **candidate set derived per tranche from `prove -r t/`**,
  not a pre-committed edit list; several may need nothing:
  `t/task-state.t`, `t/phase-set-consumers.t`, `t/subtask-gate.t`,
  `t/statusaggregator.t`, `t/status-terminality.t`, `t/workflowfiles.t`,
  `t/workflowfiles-v20.t`, `t/workflowfiles-v21.t`, `t/taskpath.t`,
  `t/validate-perl-conventions.t`, `t/validate-workflow.t`, `t/validate-template-refs.t`,
  `t/planning-guard.t`, `t/security-review-changeset.t`, `t/checkpoint-anchor.t`,
  `t/contextinheritance.t`.

## Implementation Steps

### Step 0: Baseline (before any change)
- [ ] **Timing, with a stated method** — one wall-clock number cannot settle AC8 over a
      265-directory filesystem sweep, where page-cache state moves the figure more than
      this change plausibly does. Method: whole-tree `cwf-status`, warm cache, **N=11
      runs, report the median**, at `c7460f5b`. Regression threshold: >10% median
      increase is investigated, not waved through. Step 4 re-measures identically.
- [ ] **NFR1's structural claim gets its own check**, because timing will never catch a
      second `readdir` per call: a counted `opendir`/`readdir` wrapper in `t/tasklayout.t`
      asserting exactly one directory listing per `compare`.
- [ ] Record the derivation counts: 5 stem/letter inverses, 6 dirname readers, 4 direct
      backend calls, 2 hand-rolled pre-checks (NFR3 requires before **and** after).
- [ ] **Characterisation lands in the two suites that already do this job**, not in a new
      layer: `t/task-state.t:103-190` already pins `state_done`/`state_achievable` across
      blocked/finished/backlog/mixed, and `t/phase-set-consumers.t` already pins
      undeterminable propagation through the consumers. New work is scoped to the rows
      they do not cover — D3's row 3 (files present, all statuses unparseable), the
      missing-task-directory case, and `state_done:116`'s fourth zero-return.
- [ ] **Enumerate the five answers intended to change** (`c-` Validation) so the exception
      list is fixed before the code moves.
- [ ] **Run the off-set sweep NOW, at `c7460f5b`, to fix the expected-hit list** — not at
      close-out. "The report must fire only where intended" needs *intended* enumerated
      before the classifier exists; if the sweep comes back noisy, the fix belongs in
      tranche 3's classifier, not in close-out.
- [ ] Run D6's pre-migration type scan against this repo and **record the result** —
      every type on disk is currently in `@SUPPORTED_TYPES`, so this repo is clean, but
      that is a fact to record rather than assume.
- [ ] Write the three failing-at-baseline tests FR7 requires (C4's answer, the
      undeterminable completion answer, the off-set report). **They are authored against
      a scratch harness at Step 0 and added to `t/` in the tranche that makes them
      pass** — every commit must pass `prove -r t/`, so committing them at Step 0 would
      land tranches 1 and 2 red. The baseline-failure evidence is recorded in
      `g-testing-exec.md`, which is what FR7 actually asks for.

### Step 1: Tranche 1 — the owner and the iterator
- [ ] `CWF::WorkflowFiles`: `phase_stem_of`, `phase_names_union` (via `supported_types` +
      `phase_set`, not the backends).
- [ ] `CWF::TaskPath`: the canonical strict sniff.
- [ ] `CWF::TaskLayout`: `resolve`, then `compare`, then the iterator — in that order,
      each with its tests before the consumers move.
- [ ] Migrate consumers one file at a time, suite green between each.
- [ ] Retire `CWF::TaskState::phase_set` **last**, once no importer remains; remove the
      now-inert `%PHASE_SET_EXEMPT` entry for `TemplateRefs.pm`; update the four stale
      docs passages.
- [ ] Confirm net counts fell; refresh `script-hashes.json`; `prove -r t/` and
      `cwf-manage validate` clean **before** the commit, not after.
- [ ] Checkpoint commit.

### Step 2: Tranche 2 — the completion answer
- [ ] `_get_all_statuses` carries the three-way condition.
- [ ] `state_done`, then `state_achievable` (its guard is what makes D3's third row real).
- [ ] **Four** consumers guarded (`state_achievable`, `TaskContextInference` ×2,
      `SubtaskGate`, `status-aggregator-v2.1`); `status-aggregator-v2.0` deliberately
      left alone. Verify v2.1's JSON emit against a parser, not by eye.
- [ ] One test per D3 row, including a **regression test that row 2 still answers
      `0`/`10`** — that is the row `c-` says must not move and the one a fast
      implementation flips by guarding on `@statuses` alone.
- [ ] Grep every `state_done`/`state_achievable` call site for scalar context — including
      the unguarded v2.0 one, which must still be *scalar*, since the prohibition is about
      context, not about guarding. Write the prohibition into the contract.
- [ ] Delete both pre-checks; re-site v2.1's type-keyed warning off `determined`.
- [ ] Refresh `script-hashes.json`; suite and validate clean; checkpoint commit.

### Step 3: Tranche 3 — C4, the report, the rules
- [ ] C4 answers `determined => 0` in **both** backends (`WorkflowFiles.pm:213-217` and
      `V20.pm:103`); rewrite the contract block's C4 line; delete the dead rewrite.
- [ ] Add the C4 carp: keyed on the **original** type, with a remedy string that names
      something that works.
- [ ] `Validate::Workflow` consumes and reports `off_set`, clamped — with a test where an
      off-set name carries a newline or control byte, asserting count-and-class only.
- [ ] `PerlConventions` table; verify each row against a **temporary** scan root fixture.
- [ ] Update the glossary's new vocabulary; refresh hashes; checkpoint commit.

### Step 4: Close-out
- [ ] Re-measure `cwf-status` by Step 0's method (N=11, warm, median); record before/after
      (NFR1) and the derivation counts (NFR3).
- [ ] Re-run the off-set sweep against Step 0's expected-hit list.
- [ ] Retire the cluster backlog entries against 265; correct the *Unrecognised task type*
      entry rather than deleting it silently; record residue (FR8).
- [ ] **Record** the two installed-behaviour changes and the pre-migration type scan as
      inputs for `h-` — do not draft `h-rollout.md`'s body here; `h-` has its own skill
      and the project rule bars writing a wf file outside it.

## Code Changes

No before/after block: the design's Interface Design section is the specification, and
duplicating signatures here would be a second copy to keep in step. The one thing worth
pinning, because it is the mistake an implementer makes at speed:

```
# WRONG — reintroduces the defect the task exists to fix
return unless $set->{determined};        # empty list in list context

# RIGHT
return { determined => 0, files => undef, type => undef, version => undef };
```

## Test Coverage
**See e-testing-plan.md for complete test plan.** Three classes are load-bearing here and
are named so the testing plan inherits them rather than rediscovering them:
characterisation tests written **before** tranche 2, the three failing-at-baseline tests,
and a whole-tree sweep asserting the off-set report's silence.

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Decomposition Check
- [x] **Time**: >1 week? Tranche 1 is the bulk (12 files); 2 and 3 are small.
- [ ] **People**: No.
- [x] **Complexity**: 3+ concerns — now expressed as three tranches with a commit each.
- [x] **Risk**: tranches 2 and 3 each carry an installed-behaviour change; tranche 1
      carries none, which is why it goes first and alone.
- [x] **Independence**: yes, in the stated order — 2 and 3 both depend on 1, and not on
      each other.

**OWNER DECISION: three commits on this branch, no subtasks.** The signals stay recorded;
the tranche boundaries carry the isolation.

## Plan Review — implementation

Plan revision reviewed: `9ee6509401fd1392c7b35acd9fbcf55afaafbfab`
Run key: `9ee6509401fd`

Mechanical check: 16 findings. The 12 `path-advisory` entries are false positives (the
helper probes each `path:line` citation as a literal path). The 4 `symbol` findings were
**not** noise and changed the plan: they surfaced `cwf-checkpoint-commit`'s own
`phase_files` — a name collision the cluster re-read had missed — and `t/task-state.t`,
which the test list omitted.

### Security Review

**State**: findings

Summary: the design's four security constraints (NFR4's four-part clamp, lstat-never--f presence, literal carp text at compare's two new sites) are absent from the implementation plan's files, steps and test list, and the migrations are described as lifting the existing -f loops; separately, recording TaskLayout.pm "with permissions" contradicts every sibling lib entry and would leave cwf-manage validate permanently red.

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/plan-reviews/implementation/9ee6509401fd/security.md`

### Best-Practice Review

**State**: findings

Summary: the design's list-context prohibition on state_done — half of a fix applied at design review — is dropped with no reason and no substitute check; the one function being reshaped, _get_all_statuses, has its new shape stated in neither plan; and the NFR1 timing steps produce two unrepeated wall-clock numbers that cannot settle AC8

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/plan-reviews/implementation/9ee6509401fd/best-practice.md`

### Improvements Review

**State**: findings

Summary: two checkpoint-commit call sites are assigned to a stem-keyed iterator while holding only a phase letter, so that migration cannot be written as specified; a letter-glob helper is scheduled for migration the requirements explicitly exclude and the change would blind its ambiguity diagnostic to off-set files; and a new operator warning is scheduled in the tranche billed as behaviour-free, one tranche before the answer it explains

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/plan-reviews/implementation/9ee6509401fd/improvements.md`

### Robustness Review

**State**: findings

Summary: The C4 carp inherits a remedy string that is inert (@SUPPORTED_TYPES is hardcoded at WorkflowFiles.pm:71, not read from cwf-project.json), WorkflowFiles/V20.pm:103 is the design's second C4 site but is absent from Files to Modify so v2.0 and v2.1 would diverge, tranche 2 never states how D3's row 2 (must stay 0) is told apart from row 3 (must become undef) when both yield an empty @statuses today, the Step 0 failing-at-baseline tests leave tranches 1 and 2 checkpointing red, and NFR1's structural once-per-call claim plus D3's list-context prohibition have no enforcing step

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/plan-reviews/implementation/9ee6509401fd/robustness.md`

### Misalignment Review

**State**: findings

Summary: the script-hashes refresh is scheduled in the third commit while the first two commit edits to hashed files, the new module is to be registered with a permissions key no sibling lib module carries, two further hash-recorded definitional passages naming the retired owner are missing from the sweep, and the PerlConventions exemption roster is left with an exemption that protects nothing while the union accessor may acquire the violation

Report: `implementation-guide/265-feature-own-the-phase-set-task-directory-contract/plan-reviews/implementation/9ee6509401fd/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 265
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
