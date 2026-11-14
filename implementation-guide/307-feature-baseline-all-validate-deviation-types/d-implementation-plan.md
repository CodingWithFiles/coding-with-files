# Baseline all validate deviation types - Implementation Plan
**Task**: 307 (feature)

## Task Reference
- **Tracker ID**: internal-307
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/307-baseline-all-validate-deviation-types
- **Template Version**: 2.2
- **Review Anchor**: c3e7b9072e1e7a7f8a37d5674b1bef1fb3201ad1
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Implement Baseline all validate deviation types following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Inputs
`c-design-plan.md` D1–D10 (the decisions), `b-requirements-plan.md` FR1–FR13 /
AC1–AC13. The design assumes the owner confirms P1–P6 at plan review; a rejected
proposal changes the steps named against it below.

Restated prohibitions (b- OD2, P5, P6; c- D3): no SECURITY, approvals-store or
baseline-store integrity, "history not checked", `not-committed`, internal-error,
"baseline not applied", or outside-repository / symlink / not-regular unscanned or
citation line may be hidden by any store content. No baseline changes a violation or
the exit status. Store text is never printed. Agents never write either store.

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/WarningBaseline.pm` — subject-aware declaration, records, `key`,
  `parse`, `compute`, `apply`, `diff` (D2); caller-contract comment (D10).
- `.cwf/lib/CWF/PhaseBaseline.pm` — the D3 kind table with `retired`; `record_for`;
  `records(sources)`; `report($git_root, sources => …)`; per-kind completeness and
  known-subject rules (D5, D7); `update` over every source with the D8 refusals; the
  NEVER-add comment and the remove-a-kind migration rule (D10).
- `.cwf/lib/CWF/Validate/Workflow.pm` — `unrecorded_tasks`,
  `malformed_type_header_tasks`, `unmigrated_tasks`, `pool_read`,
  `undetected_format_tasks`; counts become list sizes (D4).
- `.cwf/lib/CWF/Validate/SectionRefs.pm` — `_resolve` returns why (`outside` if any
  candidate failed containment, else `absent`); `unresolved_citations`,
  `unscanned_detail`, `scanned_files`; skill-link containment check (D4).
- `.cwf/scripts/cwf-manage` — `--verbose-baseline`; hoist Config and SectionRefs
  above the baseline eval; the source map; `$is_covered` trapped and building keys via
  `record_for`; per-line filtering of the approved, off-set, CONFIG, Workflow-count
  and SECTION_REFS lines; the count-only naming helper (trapped); the BASELINE
  summary; `_baseline_listing` replacing `_phase_baseline_lines`' verbose branch;
  baseline lines under `validate: BASELINE - `; `_reader_gate`; the update command's
  integrity gate; help text; the approvals-control comment (D5, D6, D8, D10).
- `.cwf/scripts/command-helpers/security-review-changeset` — the name-based floor
  test from `CWF::PhaseBaseline::store_file()` and
  `$CWF::PhaseSetHistory::APPROVALS_FILE`, and its comment (D9).

### Supporting Changes
- `.cwf/docs/glossary.md` — "phase baseline" and "phase-set approval" (D10).
- `.cwf/docs/conventions/hash-updates.md` — § "What NOT to build": the compliance
  record extended and the approvals sentence changed to OD1's form (D10).
- `.cwf/docs/skills/security-review.md` — § "The floor the review list cannot cross":
  the two stores join the floor (D9).
- `.cwf/security/script-hashes.json` — refreshed `sha256` for every hashed file above
  (all nine are recorded), in the same commit as each edit (`hash-updates.md`
  § "How").
- `CHANGELOG.md` — entry at the retrospective, per the usual flow.
- Tests: `t/warning-baseline.t` (two declarations to the hash form, new subject
  cases), `t/phase-baseline.t` (`baselinable_kinds` shape, new kinds, completeness,
  retired, update refusals), `t/cwf-manage-phase-baseline.t` (summary, listing,
  flags, stale wording, per-line filtering, fail-open), `t/validate-workflow.t`
  (task lists, `pool_read`, `undetected_format_tasks`), `t/validate-section-refs.t`
  (resolve reasons, unscanned detail, skill-link containment),
  `t/security-review-changeset.t` (name floor). Detailed cases are `e-`'s.

- **Deletes**: _cov_key

## Implementation Steps
Each step: write or adjust its tests first, make them pass, run `prove -rQ t/`, refresh
the hashes of the files it touched, commit with a why-message. A step is not done
while any test is red.

### Step 1: Generic record layer (D2)
- [ ] `t/warning-baseline.t`: move the two declarations to `{ subject => 'task', item
  => … }`; add file-subject cases: parse accepts `file` for a file kind and refuses
  `task` there (and vice versa) as `unknown key`; `key` distinguishes a task and a
  file with the same text; `compute` sorts by subject.
- [ ] `WarningBaseline.pm`: declaration is a hashref; `_subject($kinds, $kind)` gives
  the subject key; `key`, `parse`, `compute`, `apply`, `diff` use it. Contract comment
  rewritten (D10).
- [ ] `PhaseBaseline.pm`: convert the three existing `%KINDS` entries to the hashref
  form, and `t/phase-baseline.t`'s `baselinable_kinds` assertion with them, so the
  suite is green at the end of this step. Step 3 only adds kinds.

### Step 2: Validator item lists (D4)
- [ ] `t/validate-workflow.t`: the three task lists match their counts on a fixture
  with an unrecorded, a malformed-header and an unmigrated task; `pool_read` false and
  `undetected_format_tasks` populated when the pool or a format read fails.
- [ ] `Workflow.pm`: push task-paths where the counters are incremented; counts return
  list sizes; expose `pool_read` and `undetected_format_tasks` (filled at the
  `detect_format` failure branch).
- [ ] `t/validate-section-refs.t`: a citation whose repo-relative candidate is a link
  out of the repository and whose sibling candidate is missing is `outside`; one with
  no candidate is `absent`; a missing target still increments `skipped_count`; each
  unscanned reason is recorded; a skill link pointing outside, and a dangling skill
  link whose target would be outside, are both `outside` and build no record; a
  dangling citation symlink (or one to a directory) pointing out of the repository is
  `outside`, not `absent`, and builds no record;
  `skipped_count` and `unscanned_files` unchanged on a fixture with a skipped
  citation and an unscanned file.
- [ ] `SectionRefs.pm`: `_resolve` always returns a pair — `($real, undef)` or
  `(undef, $why)` — and dies unless `wantarray`; both callers become
  `my ($target, $why) = _resolve(...)`; a test pins the pair and the scalar-context die;
  `@UNRESOLVED` of `{ file, target, why }` replaces `$SKIPPED`, and `skipped_count`
  returns its size; `@UNSCANNED` holds `{ file, why }` (the `read_bytes` `$why`,
  `outside`, `undecodable`, `unclosed-fence`, `skill-link`) and `unscanned_files`
  maps it to files; skill links resolved with `abs_path` + `path_contained`, an
  undefined `abs_path` counting as `outside` as the citing-file branch already does;
  in `_resolve`, a candidate that is a symlink (`-l`) is containment-checked before
  the `-f` test, and one whose target (resolved, or as it would point if dangling) is
  not contained is `outside` — the same rule as skill links.

### Step 3: Kinds, records, report, completeness (D3, D5, D7)
- [ ] `t/phase-baseline.t`: `baselinable_kinds` returns the hash shape; one case per
  kind that a record is built from its source row and covered by a matching entry;
  approved item `a,b;from=chore` and a re-approval producing a new key; never-declared
  rows (P6 reasons, `outside` citations, skill links outside) build no record; a store
  naming a never-declared kind is refused whole; completeness predicates (each source
  partial → no stale entries); TC-10's per-task assertions kept (one unreadable task
  withholds only its own entries), plus one for `unmigrated` with a single task in
  `undetected_format_tasks`; a retired kind's entries are stale; stale naming by
  computed subject only, item never.
- [ ] `PhaseBaseline.pm`: `%KINDS` per D3; `record_for($kind, \%row)` (the one record
  builder); `records(\%sources)`; `report($git_root, base_rel => …, sources => …)`;
  the per-entry completeness predicate (per kind, per task where D5 says so) is the
  primitive `report` uses for staleness; `source_gaps(\%sources)` is derived from it —
  the sources or tasks where it fails, each with a printable reason (named unchecked
  or undetected tasks, as today's refusals do) — and is what `update` refuses on;
  `_sources` keeps the known-subject rule per source; NEVER-add comment rewritten;
  `sources(workflow_ok => …, history => $h, config_ok => …, section_refs_ok => …)` is
  the one builder of the source map from the validators' accessors, so a kind's
  source is attached in one place.
- [ ] Callers adapted minimally in this step so the suite stays green: cwf-manage's
  `report` call and `update`'s `records` call both take the map from `sources(...)`;
  `_phase_baseline_lines` (stale line) and `update`'s `dropping:` line read `subject`
  in place of `task`, wording unchanged; Steps 4 and 5 extend these, not create them.

### Step 4: Validate wiring and output (D5, D6)
- [ ] `t/cwf-manage-phase-baseline.t`: update existing wording assertions (summary,
  stale, withheld); add: plain run prints one BASELINE summary across two kinds and
  no Task 287 count line; covered approved tasks drop from the approval line and an
  uncovered one remains; count-only line byte-identical with no store, names
  uncovered items (≤10, "and N more") when one is covered; four flag combinations;
  `--verbose-baseline` listing per item; trap tests that reach the new trap only —
  `report` stubbed to return a valid `covered_list`, `record_for` faulted only when
  `$is_covered` calls it, asserting the trap's own stderr reason, every line printed,
  the "not applied" line and the violations (and the same for the naming helper);
  SECURITY report intact. Wiring cases: reader unverified (no SectionRefs stale
  lines; config and task kinds still covered); Workflow validator failed (config and
  SectionRefs kinds still covered, no Workflow kind stale); SectionRefs returned
  `(checker unavailable)` (no stale entries for its kinds).
- [ ] `cwf-manage`: parse `--verbose-baseline`; hoist Config and (if verified)
  SectionRefs; get the source map from `PhaseBaseline::sources(...)` with the
  `%validator_ok` flags; `$is_covered->($kind, \%row)` trapped; filter each line; summary line;
  `_baseline_listing`; move baseline lines under `BASELINE`; delete `_cov_key`.

### Step 5: Update command (D8)
- [ ] `t/cwf-manage-phase-baseline.t` / `t/phase-baseline.t`: update adds an approved
  task and a config key; refuses and writes nothing when Config reported a parse
  violation, SectionRefs was not allowed, the pool was unread, or a task's format was
  undetected; drops render kind and subject only for a hostile item.
- [ ] `cwf-manage`: `_reader_gate(\@security, $ok)` returning
  `{ verified, flagged, why }`; validate uses it in place of the inline gate; the
  update command runs Security and the gate, then passes `section_refs_allowed`.
- [ ] `PhaseBaseline::update`: run Workflow, history, Config and (if allowed)
  SectionRefs, take the map from the same `sources(...)`, and die with the first `source_gaps`
  reason (its hand-written refusal list goes); adds render per D6's clamps.

### Step 6: Review floor (D9)
- [ ] `t/security-review-changeset.t`: a review rule matching
  `implementation-guide/phase-baseline.json`, or an approvals store under a
  non-default base, is dropped as `floor` and disclosed; a same-named file elsewhere is
  floored too; with the cap exceeded the store diff is still in the `.out`.
- [ ] `security-review-changeset`: `use CWF::PhaseBaseline ()` and
  `CWF::PhaseSetHistory ()`; floor test on the last path component; comment.

### Step 7: Documents (D10)
- [ ] Glossary entries, `hash-updates.md` § "What NOT to build", `security-review.md`
  floor section, `cwf-manage` help and approvals-control comment.
- [ ] Refresh their hashes; `cwf-manage validate` clean of sha256 violations.

### Step 8: Whole-suite and repository check
- [ ] `prove -rQ t/` green.
- [ ] `cwf-manage validate` on this repository: the off-set entries still apply
  (AC10); the approved-difference line still prints in full (nothing baselined it
  yet); the summary line reads per FR4.
- [ ] Owner step for `g-` (AC11): the owner runs `cwf-manage update-phase-baseline` in
  a terminal on this branch and commits the store; then a plain validate prints no
  static report line.

## Code Changes
### Before (`cwf-manage`, today's plain-run count line)
```perl
push @lines, sprintf '%s%d warning(s) baselined (reported, not a violation); --verbose lists them',
                     $pfx, scalar @c;
```

### After
```perl
my $pfx = 'validate: BASELINE - ';   # every baseline line in this helper uses it
push @lines, sprintf '%s%d item(s) baselined (reported, not a violation); view with --verbose-baseline',
                     $pfx, scalar @c;
```

## Decomposition Check
Eight steps over one data path; no signal beyond c-'s two borderline ones (complexity,
risk), both contained by the step order and the never-declared tests. No subtasks.

## Test Coverage
**See e-testing-plan.md for complete test plan**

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

## Review: implementation

Run key: `9b56009c5036-1794657893`

### Best-Practice Review

**State**: no findings

Summary: the citation resolver now always returns a target-and-reason pair and refuses a single-value call, with a test pinning both; the plan otherwise follows the Perl testing, error-handling and subroutine practices

### Improvements Review

**State**: findings

Summary: validate and the baseline update each build the per-source input map from the same validator accessors, so adding a kind means two edits that can drift; one shared builder in the baseline module would serve both

Report: `implementation-guide/307-feature-baseline-all-validate-deviation-types/plan-reviews/implementation/9b56009c5036-1794657893/improvements.md`

### Misalignment Review

**State**: no findings

Summary: the resolver's new pair return and list-context guard follow the library's value-first and refuse-scalar idioms, and the shared completeness rule extends the existing per-task stale check; the remaining references to the removed coverage-key helper are deleted in a later step or are old review records

### Robustness Review

**State**: findings

Summary: renaming the stale-entry field from task to subject in the baseline report step breaks validate's stale line and the update's dropping line until two steps later, so the suite is red mid-plan; adapt both readers in the same step

Report: `implementation-guide/307-feature-baseline-all-validate-deviation-types/plan-reviews/implementation/9b56009c5036-1794657893/robustness.md`

### Security Review

**State**: findings

Summary: a tracked citation symlink pointing out of the repository at a missing file is classed absent rather than outside, so the baseline store could hide it, unlike the equivalent skill-link case which is already refused

Report: `implementation-guide/307-feature-baseline-all-validate-deviation-types/plan-reviews/implementation/9b56009c5036-1794657893/security.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
None beyond j-.
