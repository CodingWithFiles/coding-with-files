# Stop an empty phase set reading as terminal - Implementation Execution
**Task**: 264 (bugfix)

## Task Reference
- **Task ID**: internal-264
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/264-stop-an-empty-phase-set-reading-as-terminal
- **Template Version**: 2.2
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Seven steps, executed in order. Each new test was run before its production
change landed and the resulting failure recorded, per the plan's replacement of
the "confirm these fail by passing" instruction.

## Actual Results

### Step 1: The hinge, test-first
- **Planned**: write the C1–C5 tests, then add `phase_set_from_dir` to
  `WorkflowFiles.pm` with the `eval { ...; 1 } or do {...}` form, a carp of the
  caught error keyed on the offending type, and comments at the two croak sites.
- **Actual**: done as planned. **Pre-fix observation**: `Undefined subroutine
  &CWF::WorkflowFiles::phase_set_from_dir called at t/workflowfiles-v21.t line
  353` — the tests were red for the right reason before the sub existed.
  Nine subtests added (`.cwf/lib/CWF/WorkflowFiles.pm:299`,
  `t/workflowfiles-v21.t:334`).
- **C2 ran, it did not skip.** The unreadable-directory case reached the
  `opendir` failure under the developer's own uid, so NFR5's non-vacuity
  requirement is satisfied by execution rather than by the skip branch. The
  skip-with-reason is still there for a root environment.
- **Deviations**: none of substance. One test-authoring slip, fixed in place:
  `plan tests => 2 * scalar(supported_types())` put a `sort` in scalar context
  and planned zero tests. Assigned to a list first.

### Step 2: The two backends
- **Planned**: `V21::phase_set` as a one-line binding; `V20::phase_set` reusing
  the same `@names ?` ternary; both added to `@EXPORT_OK`; the AC3 assertion in
  `t/workflowfiles-v20.t`.
- **Actual**: done. `V20::phase_set` tests `($files && @$files)` so the
  never-empty invariant is structural in both producers, as planned.
- **Deviations**: **`V20.pm` has no `Exporter` and no `@EXPORT_OK`** — the plan
  said to add the sub to a list that does not exist. Every caller of that module
  is fully qualified, so nothing was added; introducing an export list for one
  function would have been new surface for no caller.
- One POD fix: the em dash in the new `V20::phase_set` POD failed
  `podchecker` (that file has no `=encoding`), caught by
  `t/checkpoint-anchor.t` TC-D5. Reworded to ASCII rather than adding an
  `=encoding` line to a frozen legacy module.

### Step 3: The seam
- **Planned**: rename `TaskState::expected_files` → `phase_set` (sub,
  `@EXPORT_OK`, POD); run the §3 audit; add the context-identity subtest.
- **Actual**: done. The compile-time export guard fired exactly as D2 predicted
  — `"expected_files" is not exported by the CWF::TaskState module` from
  `SubtaskGate.pm:8`, then again from `cwf-checkpoint-commit:9` — which is what
  found the two import lists without a search.
- **Deviations**: the two new subtests went into `t/task-state.t`, as the plan's
  own revision directed (not `t/taskstate-phase-set.t`). The C5 subtest builds
  its own v2.1-marked directory rather than using `create_test_task`, which
  produces v2.0-shaped fixtures: through the v2.0 backend a malformed type
  cannot reach the producer, so the case would have passed vacuously.

### Step 4: The gate (the defect)
- **Planned**: stub `*CWF::SubtaskGate::phase_set` with a call counter, assert
  the block and the message, add the unstubbed C5 case, record each pre-fix
  observation, then implement.
- **Actual**: the `determined` branch, the `undeterminable` field and the
  percentage substitution are in. **Pre-fix observation for the stubbed case**:
  `Not an ARRAY reference at .cwf/lib/CWF/SubtaskGate.pm line 204` — exactly the
  failure the plan named. It died; it did not pass.
- **DEVIATION, and the significant one — FR9's premise was wrong.** The
  unstubbed C5 case cannot exist. The plan held that a child directory typed
  `Bug_Fix` reaches `_blocking_phases` and dies on the producer's croak,
  reasoning from `CWF::TaskPath::parse_dirname`'s `(\w+)` being wider than the
  producer's `[a-z]+`. That gap is real in `parse_dirname`, but `find_children`
  does not build the child from it: it calls `resolve()` → `resolve_num()`,
  which re-matches the basename with `([a-z]+)` at `TaskPath.pm:148` and returns
  `undef`. The malformed type is filtered out one layer **above** the gate and
  never reaches the phase set.
  - Verified directly, not inferred: a standalone probe against `find_children`
    with a `1.1-Bug_Fix-child` directory returns **0 children**.
  - The eval at the hinge stays. Nothing in the contract may die, and eleven
    consumers pass types this module does not control — but it is a guard on a
    condition no current consumer can deliver, not on a live crash, and the
    plan's claim that the gate "dies uncaught today" is withdrawn.
  - TC-18 was rewritten to assert where the boundary actually is, with the
    correction recorded in the test itself rather than only here.
- **A second finding, recorded not absorbed**: a subtask directory with a
  malformed type is **invisible** to the gate — it neither blocks nor is
  reported, because `find_children` drops it silently. That is a `find_children`
  question rather than a phase-set one, and deciding it means choosing between
  refusing, blocking and warning. Recorded in `BACKLOG.md` (High) rather than
  widened into this task.

### Step 5: The seven remaining consumers
- **Planned**: five `security-review-changeset` sites, `cwf-checkpoint-commit`,
  `_get_all_statuses`, `state_achievable`, and new reports in the two
  backend-direct helpers with return shape, printer and exit code specified.
- **Actual**: all done.
  - `security-review-changeset` ×5 and `cwf-checkpoint-commit`: behaviour
    unchanged, guard swapped, warning text kept.
  - `state_achievable` returns `undef`. Its one caller,
    `TaskContextInference::_calculate_task_progress` → `_score_progress`,
    already opens `return 0 unless defined $percentage`, so `undef` is handled
    at the existing guard — checked, not assumed.
  - `status-aggregator-v2.1`: `list_v21` returns `undef` (distinct from `[]`,
    which is a measurement); `calculate_progress` returns `undef` and prints one
    advisory line to **stderr**; `build_tree` renders `?` and
    `phase set undeterminable` **in place of** the percentage; JSON emits
    `"progress": null`. **Exit status unchanged** — for a machine-consumed
    helper a non-zero exit is not a degradation path.
  - `context-inheritance-v2.1`: one stderr warning, `"undeterminable": true` in
    JSON, and "Parent could not be read" in markdown instead of an empty
    structural map. Same fixed-text constraint: no path, no `$!`.
- **Deviation**: `get_workflow_status` also needed the `undef` return; the plan
  named `list_v21` and `calculate_progress` but not this third caller of
  `list_v21`.

### Step 6: The belt and the docs
- **Planned**: the rule in `PerlConventions` (call-shaped, matched against
  stripped source, four exemptions), the header sentence, the three test cases,
  the doc rewrite and the stale-text fixes.
- **Actual**: rule added at `.cwf/lib/CWF/Validate/PerlConventions.pm:145`,
  `%PHASE_SET_EXEMPT` beside `@GRANDFATHERED` in the same idiom. Four subtests
  (positive, exemptions, comment/POD negative, sub-definition-and-export
  negative). `central-template-pool.md` rewritten; stale names fixed in
  `template-copier-v2.1:536`, `t/checkpoint-anchor.t:799,804`,
  `t/security-review-changeset.t:2348`, and two comments inside
  `security-review-changeset` the plan had not listed.
- **Deviations, both about the exemption list, both verified against the tree
  rather than reasoned**:
  - **`V21.pm` and `TaskState.pm` are NOT exempt.** The plan called V21's
    exemption "not optional". It is: V21 names the function only in its SYNOPSIS
    and `=head2`, both removed by `_strip_pod_and_comments` before the match, and
    `TaskState` no longer calls it at all. Neither fires. An exemption that
    protects nothing is a claim about the code that stops being true quietly.
  - **`PerlConventions.pm` itself IS exempt**, which the plan did not foresee.
    It has to name the symbol it bans, and the name appears in its own
    remediation text — a string, which the stripper cannot remove. Without the
    exemption the rule reported a standing violation against a clean tree, which
    is precisely the "teaches the operator to read the gate as noise" failure the
    plan wanted avoided. Observed, then fixed.
  - Both surviving exemptions were confirmed live rather than assumed: `V20.pm`
    calls it at `:132` inside its own `phase_set`, and `TemplateRefs.pm` at
    `:110-111`.

### Step 7: Close out
- **Actual**: `prove -r t/` green — **94 files, 1677 tests, all successful**.
  `cwf-manage validate`: **OK**.
- Twelve `sha256` entries refreshed in `.cwf/security/script-hashes.json`, one
  per edited recorded file, in this commit. The refresh was driven from an
  explicit path list, not a blanket recompute: a hash violation on a file this
  task did not touch still surfaces.
- **Permission drift fixed on sight**: the harness wrote
  `central-template-pool.md` at `0600` over its recorded `0444` ceiling.
  `cwf-manage fix-security` clamped it to `0400`. Note the ordering that was not
  obvious — `fix-security` refuses to clamp a file whose sha256 also mismatches
  ("UNFIXABLE"), so the hash refresh has to come first.

### Step 8: Changeset review, and what it changed

Five reviewers, all `findings`. Everything acted on below was verified against
the code before the edit; nothing was taken on the report's word.

**The one that was a live defect — and my first fix for it was wrong.** The
security reviewer showed that "keeping the croak texts literal makes `$err` safe
to emit verbatim" holds only while `$Carp::Verbose` is unset: in verbose mode
Carp renders `longmess`, a stack dump carrying **each frame's arguments** — the
templates directory and the offending type, the exact two strings the invariant
promises are absent. `PERL5OPT='-CDSLA -MCarp=verbose'` sets it process-wide and
satisfies `CWF::Common::check_perl5opt`, which only asserts `/-C/`. TC-6 passed
without exercising it, so the test was documenting a conditional property as an
unconditional one.
- I first wrote `local $Carp::Verbose = 0` immediately before the `carp`. **That
  is too late and the new test caught it**: the contamination happens in
  `croak`, inside `template_phase_entries`, so `$err` is already a longmess by
  the time the carp runs. Moved to scope the whole `eval`. TC-6b pins it.

**Structural corrections, all three from more than one reviewer:**
- **The gate was re-parsing a magic string.** `_blocking_phases` encoded
  undeterminability as `[ '(phase set)', 'undeterminable' ]` and two other sites
  decoded it by string equality — the in-band-signal shape this contract exists
  to abolish, reintroduced inside the function being fixed. Now returned out of
  band as `($undeterminable, @blocking)`.
- **`nonterminal_children`'s published POD** never mentioned that `percent` can
  be `undef`, that `undeterminable` exists, or that `blocking_phases` may carry
  a pair whose first element is not a filename. The diff stated the new contract
  carefully two layers down and left the exported function whose shape actually
  changed undocumented.
- **Five verbatim three-line guards** in `security-review-changeset`, all with
  the same disposition — collapsed to a file-local `phase_files` wrapper. The
  changeset had touched all five and left them five, in a file the clustering
  backlog entry already names for this.

**Two diagnostics named the wrong subject.** Both new stderr lines blamed the
*task* or *parent* directory; the damaged thing is `.cwf/templates/<type>/`. They
also interpolated an unclamped basename (the slug half of a task directory name
is `.+`) and fired once per task, so one broken type directory in a tree of N
tasks emitted N lines — the flooding the producer's own `%_warned_dirs` exists to
prevent, and which this very diff re-argued. Both now name the **type**, which is
the constrained string and the actual fault granularity, and both are keyed.

**The validator was exempting itself, for two characters.** The violation's
"found" literal was `'get_workflow_files(...)'` — the only call-shaped text in
the file, and the sole reason `PerlConventions.pm` appeared in its own exemption
list. Rewritten without parentheses; the self-exemption is gone, so the enforcing
file is no longer the one file blind to its own rule. My Step 6 note called that
exemption load-bearing; it was self-inflicted.

**Two exports with no importers**, added because the plan said to — the same
reasoning I had already applied to decline a third in Step 2, not applied here.
`phase_set_from_dir` and `V21::phase_set` are no longer exported; every caller is
fully qualified, and the house pattern for these modules is `use ... ()`.

**Documentation reachability.** Three POD blocks cross-referenced a contract that
`perldoc` cannot render, because `WorkflowFiles.pm` has no POD at all. Each
`=head2` now states the two shapes itself and points at the source block for the
condition space. Also: `central-template-pool.md`'s `Applies-to` still read
`.cwf/templates/**` after gaining a rule whose consumers live under `.cwf/lib/`
and `.cwf/scripts/` — demonstrated by this run's own `filtered:
central-template-pool` line, so the change that wrote the rule into that file was
not shown that file. The field is now **omitted** rather than narrowed, per
`alignment-review.md`. "Phase set" and "undeterminable" got a glossary entry;
they had become terms of art with no definitional home.

**The fix stopped one hop short of the display.** `cwf-status`'s SKILL.md still
instructed a three-indicator rendering (100 / 1-99 / 0), so the helper's new
fourth state had only the 0% bucket to land in — this task's own conflation,
reintroduced at the presentation layer it feeds. The fourth state is now
documented there.

**Also fixed:** `V20::phase_set` returned the package table's own arrayref while
V21 documents "a fresh arrayref per call" — now a copy; and
`state_achievable`'s POD claimed a narrower rule than its guard implements (the
guard covers three "nothing to assess" conditions, not just the undeterminable
one), so the POD, the comment and the test caption now say what is actually
pinned, and the two assertions were made scalar-context so they no longer depend
on `return undef` yielding a one-element list.

**Recorded, not fixed** — `BACKLOG.md`, raised by three reviewers: `state_done`
still answers a confident `0` for an undeterminable set, so `SubtaskGate` and
`status-aggregator-v2.1` both hand-roll a pre-check around it, and the belt rule
cannot see a consumer that calls only `state_done`. The requirements pinned
`state_done` at `0` deliberately and changing an exported completion metric
belongs to the aggregation refactor. The three-times-written type sniff is
recorded in the same entry.

**Noted, no action:** the warned-set key is unbounded on caller-supplied types
(same class as the pre-existing directory key); the shared causal story is
restated at several sites (R2 outranks R3, and the repo's register is
deliberately explanatory). **Left to `/cwf-testing-exec`:** robustness is right
that `status-aggregator-v2.1` and `context-inheritance-v2.1` have no tests at
all — that is what TC-19/TC-20 in `e-testing-plan.md` are for.

## Blockers Encountered

None. One planned case (Step 4's unstubbed C5 test) turned out to be
unreachable; that is recorded as a deviation above, not a blocker, because the
condition it was written for cannot occur and the plan's premise was corrected
rather than worked around.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

Nothing was deferred. One planned test was **replaced** rather than dropped —
TC-18 now asserts the real boundary — and one newly found defect outside this
task's subject was recorded in `BACKLOG.md` rather than absorbed.

## Changeset Review

Changeset context: **present** — the artefact carried its own anchor and
exclusion disclosure (`anchor=4cb9254`, step 2, 44 files, 3719 lines, 611
production, 15 excluded).

## Review: implementation-exec

### Security Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-264/security-review-output-implementation-exec.out`

### Best-Practice Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-264/best-practice-review-output-implementation-exec.out`

### Improvements Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-264/improvements-review-output-implementation-exec.out`

### Robustness Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-264/robustness-review-output-implementation-exec.out`

### Misalignment Review

**State**: findings

Report: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-264/misalignment-review-output-implementation-exec.out`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec 264
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned

**A gap between two patterns is not automatically a live defect.** FR9 was
argued from `parse_dirname`'s `(\w+)` against the producer's `[a-z]+` and was
correct that the two disagree — but not about the consequence, because the path
between them runs through a third pattern (`resolve_num`'s) that nobody read.
Three plan phases and five reviewers each round carried the claim forward. What
would have caught it is the thing that did catch it: running the case.

**The exemption list is where a source-matching rule tells the truth or does
not.** Two of the plan's four exemptions were dead and one it never anticipated
seemed load-bearing — until review showed that third one was self-inflicted by
two characters in a message string. Reasoning about which files "define and
export" the symbol produced the wrong list in both directions; running the
validator against the real tree, then being asked *why* an exemption was needed,
produced the right one.

**"Keeping the text literal makes it safe" secured half of what it claimed.**
The croak texts are literal and that was checked; what nobody checked is that
`carp`/`croak` emit Carp's *rendering* of a message, and `$Carp::Verbose` turns
every one of them into an argument-bearing stack dump. The invariant was a
property of Carp's mode as much as of the text. And the first fix — clamping at
the `carp` — was still wrong, because the contamination happens at the `croak`
one frame down. Both the finding and the correction came from running it, not
from reading it.
