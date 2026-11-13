# Settle phase vs workflow step terminology - Implementation Execution
**Task**: 306 (chore)

## Task Reference
- **Tracker ID**: internal-306
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: chore/306-settle-phase-vs-workflow-step-terminology
- **Template Version**: 2.2
- **Review Anchor**: 39850beed21f0c15750954d7f401aa13881c994a

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.
Binding restatements (d- Goal): task history, `BACKLOG.md` and `CHANGELOG.md` history are
not rewritten; old names keep working and warn, aliases go next minor, the doc-path links
are permanent; no public name beyond b- FR4's table; each recorded edited file's hash is
refreshed in the commit that edits it.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)
Steps 1–7 of [d-implementation-plan.md](d-implementation-plan.md), one commit per step
(Steps 1 and 2 in one), each green under `prove -rQ -j16 t/` and `cwf-manage validate`:

| Step | Commit |
|---|---|
| 1–2 Shared definitions, flags | `be705a4e` |
| 3 Config | `f3d0f22b` |
| 4 Output fields and hook | `ce0d1280` |
| 5 Doc rename and links | `b103fc9f` |
| 6 Prose, identifiers, glossary | `4b3dc543` |
| 7 Backlog entry | this phase's checkpoint |

## Step Results

### Step 1: Shared definitions (FR13, FR6, D2, D3)
- **Planned**: pairing tables into `CWF::WorkflowFiles` behind copying accessors; derived
  stems and the phase-group subs in `CWF::TaskLayout`; round helpers onto them;
  `resolve_renamed_flag` in `CWF::Common`.
- **Actual**: as planned. `WorkflowFiles` holds `%PLAN_SHAPED`/`%ROUND_LETTER` privately
  and exports `plan_type_of_letter` and `round_table` (deep copy). `TaskLayout` gains
  `known_phase_stems` (arrayref, or `(undef, $reason)`), `review_token_of`,
  `stem_of_review_token`, `phase_group_of`, `phase_groups`, `resolve_phase_selector`.
  `TaskState`: `stem_round`, `_round_limit_stems` (from the round table, no pool read),
  `round_stem_of`. Tests: `t/phase-stems.t` TC-1 to TC-4.
- **Deviations**:
  - `stem_of_review_token` added: the pure inverse D2 names for `round_stem_of`,
    placed beside `review_token_of` so the `<type>-plan` rule is stated once.
  - `TaskState` keeps file-private copies of the two tables, taken from
    `round_table()` at load, rather than calling the accessor at each of its ~10 use
    sites. They are derived, not restated.
  - `resolve_renamed_flag` warns with `warn` (not `print STDERR`), so a unit test can
    capture it without a raw STDERR redirect (`t/test-suite-io.t` forbids one).

### Step 2: Flags (FR4, FR5, FR6)
- **Planned**: each renamed helper through D3, then its allowlist; help and messages name
  the new flag; callers in skills, docs and `TaskState` converted.
- **Actual**: as planned for `security-review-changeset` (`--phase-stem`), both resolvers
  (`--phase-stem` / `--phase-glob`, old `--phase` read as `--phase-glob`), classify
  (`--phase-stem`, the old `--phase` taking a review token; both forms with a space or
  `=`) and `control` (`--current-phase`, allowlist from `phase_names_union`, exit 1 with no
  echo, exit 3 kept). The resolvers share `CWF::TaskLayout::phase_group_from_flags`. Skills
  were edited with the Edit tool (the sandbox denies `.claude/skills` and `.claude/agents`
  to shell writes). Tests: `t/phase-stems.t` TC-4 to TC-8.
- **Deviations**:
  - `phase_group_from_flags` is new: the two resolvers would otherwise carry the same
    15 lines.
  - `CWF::Validate::PerlConventions`' `glob_enumeration` pattern now also excludes a
    preceding `-`: the flag name `'--phase-glob'` read as a `glob '…'` call. A
    hyphenated name is never a call.
  - The changeset helper's refusal no longer echoes the value (it did before); its
    `--help` no longer lists the stems, which an invalid value prints instead (FR13).
  - `review-report-preserve`'s re-run advice names `--phase-glob=<group>`.
  - `t/security-review-classify.t` TC-25 (`--phase rollout`): now refused at the flag
    allowlist, before the run marker is read. Still exit 1 with nothing printed; the
    pin names the new refusal.

### Step 3: Config (FR7, D4)
- **Planned**: `phase_config` resolver; `phase_setting`, `round_limit`, `Validate::Config` on
  it; this repo's config and the versioning docs.
- **Actual**: as planned. `CWF::Versioning::phase_config` returns
  `($merged, \%source, \@problems)`. `round_limit` checks every block of both keys first,
  then looks up per-phase → `review` → default on the merged value, `source` naming the
  key. `Validate::Config::_validate_phase_config_blocks` reports shape problems and leaves
  under either key. A new `deprecated_keys` list is reported by `cwf-manage validate`
  only. `implementation-guide/cwf-project.json` moved to `phase_config`. Tests:
  `t/round-limit.t` TC-9. The existing config tests now use the new key.
- **Deviations**: none.

### Step 4: Output fields and hook (FR3, FR8, D6)
- **Planned**: TCI keys `phase`/`phases`, both fields printed, the verbose label `Phase:`;
  the hook and `PlanningGuard` in the same commit; POD.
- **Actual**: as planned; `_infer_workflow_step` → `_infer_phase`. The POD now states 6
  conclusive lines and 8 inconclusive. `state-tracking.md` shows both fields. The
  existing end-to-end hook test (`t/pretooluse-planning-write-guard.t`, "repaired: allowed
  again in the exec phase") covers the allow path.
- **Deviations**: none.

### Step 5: Doc rename and links (FR9, D5)
- **Planned**: `git mv`, two links, `CWF::Validate::Templates` check, callers to `phases`,
  hashes.
- **Actual**: as planned. `%COMPAT_LINKS` and `_compat_links` check for: absent, a regular
  file, a directory, an absolute or retargeted link, and a dangling link. The eleven phase
  docs are now recorded in `script-hashes.json` (`data`, 0400), and `fix-security` clamped
  their working mode. Tests: `t/validate-compat-links.t`, and `t/install-bash-reinstall.t`
  TC-11 (a forced install over an old layout, by both methods).
- **Deviations**: none.

### Step 6: Prose, identifiers, glossary, conventions (FR1, FR2, FR3, FR10)
- **Planned**: convert by sense over the census; the named headings and their pin; the
  glossary; design-alignment §2/§4.
- **Actual**: as planned. The prompt placeholder `{wf_step}` became `{phase_stem}` (5
  agents, both exec skills, 2 docs). The note token `no-wf-step-file` became
  `no-phase-file`. The headings `## Phase Semantics`, `## Always-Required Phases`,
  `## Ten Phases (v2.1)` and the rollout `### Stage N` were renamed. The glossary gained
  `## phase group` and the value domains under `## phase stem`. design-alignment §4 now
  has the FR4 table. The install preamble's prose changed, so its sha in
  `.cwf/install-manifest.json` was refreshed.
- **Deviations**:
  - Kept: `control`'s printed line `Next workflow step: /cwf-<stem>`. It is an output
    contract the ten phase skills quote and `t/workflow-manager-control.t` pins, and it
    is not in FR4's table, so b- Constraints ("no public name beyond FR4") leaves it to
    the owner. It is raised for the owner below.
  - Its free-text follow-up line ("If workflow step complete…") is prose, not a field,
    and was converted.

### Step 7: Completion (FR11, FR12, NFR4, NFR5)
- **Planned**: FR12 backlog entry; completion checks.
- **Actual**: `BACKLOG.md` "Remove the Task 306 old-name aliases at the next minor
  release" (UID `eDIblssUkJndpF7fG0MNFA`, chore, Medium) lists each FR4 row and states the
  links stay. `cwf-manage validate` OK; `prove -rQ -j16 t/` PASS. The FR11 census and
  greps are classified in g- (e- TC-13).
- **Deviations**: none.

## Blockers Encountered
- The sandbox denies shell writes under `.claude/skills` and `.claude/agents`. Those files
  were edited with the Edit tool instead.
- While the docs were being converted, a rule file built with `printf` turned a bare `--`
  argument into a substitution rule and corrupted two docs. Both were restored from HEAD
  and the conversion re-applied. The restore left their mode at 0600 against a recorded
  0400 (no sha change), and `fix-security` clamped it.

## Owner decisions (this phase)
- **Over cap** (window `aa7a2dcf6634` production 2571, cap 2000, 161 files): the owner
  chose **Review, split**. Halt recorded first (section below).
- **`review-report-preserve --phase`**: renamed `--phase-stem`, taking a stem; the old
  name takes the review token, warns, and is listed for removal.
- **`workflow-manager control`'s `Next workflow step:` line**: renamed outright to
  `Next phase:` (control, nine skills, three pins). The line is read by the model,
  never parsed, so it has no alias. Both rows added to the design-alignment §4 table,
  the removal backlog entry and the glossary.

## Split review (over-cap Review route)
The changeset was split into part A (production code, `split-A-code.diff`) and part
B+C (tests, skills, agents, docs, templates, config), and each part was reviewed by
the five changeset lenses. Reports:
`changeset-reviews/implementation-exec/split-review-over-cap/{A,BC}-<lens>.md`. The
capture hooks also auto-preserved four of the B+C reports as
`changeset-reviews/implementation-exec/aa7a2dcf6634-1794505423/`; that directory is
not a round of its own and duplicates the B+C reports.

| Lens | A | B+C |
|---|---|---|
| security | no findings | no findings (out-of-lens notes, applied) |
| robustness | findings | findings |
| improvements | findings | findings |
| misalignment | findings | findings |
| best-practice | findings | findings |

Resolutions (all applied unless noted):
- `CWF::Common`: `resolve_renamed_flag` moved above `format_error`'s comment.
- `security-review-classify`: maps the value directly with `review_token_of` /
  `stem_of_review_token`, and the refusal lists the round table's phases (no
  template read); the dead charset check is removed; the header names `--phase-stem`
  and `<TOKEN>`.
- `CWF::TaskState`: `plan_type_of_letter` replaces the private `%PLAN_SHAPED`;
  `round_stem_of` returns empty through `// return`.
- `phase_group_from_flags`: the possible usage exit documented.
- `security-review-changeset`: the header derives `<stem>` instead of listing ten.
- Glossary: `## review token` added; the `WorkflowFiles` comment no longer says
  "phase tokens".
- Variables named for steps renamed (`$current_phase`, `$round_token`,
  `$round_letter`, `$stem`/`@stems`, `$phase_block`, `$phase`).
- `workflow-manager control`: an empty phase union refuses with "cannot list the
  phases"; the `phase_names_union` caller comment names both callers.
- `phase_setting`: dies when a block on the path read is not an object, so a malformed
  config no longer reads as `bump_version` on; tests added in `t/round-limit.t` TC-9.
- Tests: the TC-DOCS `unlike` can fail again (`[^\n]*…\b`); TC-9 comment names
  `wf_step_config`; `=>` spacing in `t/taskcontextinference.t`; `TC-STEM-ACCEPT`
  renamed and a column realigned; `t/phase-stems.t` uses `create_task_chain` and a
  glob, gains a positive `--wf-step` vs `--phase-stem` comparison (rc, stdout, warning
  only on the old name), and TC-7 compares rc/stdout/stderr and asserts the refusal
  class; `t/validate-compat-links.t` drops `our`/`local`; TC-11 asserts the old
  layout is a real directory first.
- Docs: "step" wording in `phases.md`, `task-type-inference.md` and
  `security-review.md`; `alignment-review.md` describes `--phase-glob` and the
  group-named file; the CWF-PROJECT-SPEC checklist parenthetical dropped; the doc
  mentions added to backlog entry `eDIblssUkJndpF7fG0MNFA`.
- Not adopted (advisory): refusing `*-plan` as a selector; classify's raw-string
  conflict comparison.

### Review of the fixes (owner-requested)
The five lenses reviewed fix commit 14e517dd alone
(`split-review-over-cap/FIX-14e517dd.md`): 11 findings, all low or advisory; the
two security ones fail closed. All applied:
- `phase_setting` matches the config key exactly (`phase_config_keys` and
  `<key>.<phase>`), so an off-path block such as `x.retrospective` no longer dies
  and the message carries no key read from the file; TC-9 asserts the die text.
- `review-report-preserve`'s old `--phase` is allowlisted like `--phase-stem`, so
  the marker-mismatch refusal no longer echoes a raw value; its re-run hint
  derives flag and value from one test.
- `CWF::TaskLayout` gains `review_tokens` and `review_token_of_flag`, used by
  classify, preserve and `_round_limit_stems`; classify sorts once and says why its
  value is allowlisted (it becomes a path segment).
- `workflow-manager control` refuses an unreadable v2.1 set through
  `known_phase_stems`' reason (the v2.0 names kept the union non-empty, so the
  old guard never fired); `t/phase-set-consumers.t` tests it with the shim.
  Its no-successor lines say "phase".
- "step" leftovers: a `security-review-changeset` comment and the TC-15 name.
- Glossary: review token names `plan-reviews/<token>/` and
  `changeset-reviews/<token>/`; the old-`--phase` sentence says what each takes.
- `WorkflowFiles.pm` comment rewrapped; TC-7 asserts the run-dating refusal text.

The five lenses then reviewed that fix commit, 23d7ec34, alone
(`split-review-over-cap/FIX-23d7ec34.md`): security and improvements no findings;
5 minor. Applied, unreviewed by owner decision: a test that the old `--phase` is
refused unechoed (`../x`, `design-plan`); preserve's refusal names the flag's
domain (review token or phase stem); a glossary line rewrapped. Not applied:
`review_tokens` returning a bare `sort` (list-context callers only, as its sibling
`phase_groups`), and control refusing every task when any v2.1 set is unreadable
(fail-closed, per `known_phase_stems`).

Deviation: `review-report-preserve` and the control line were not in d-; both
were owner decisions taken during this phase.

## Deferral Check
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met (verified at g-)
- [x] All requirements from b-requirements-plan.md addressed
- [x] All design guidance in c-design-plan.md followed (no c- for a chore; d- D1–D6 followed)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked (the alias removal: the backlog entry above, per Owner Decision 3)

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All seven steps landed, each green. The changeset review is recorded below.

## Lessons Learned
Fix rounds grew the changeset past the cap; split wide renames by kind. See j-retrospective.md.

## Review: Owner Choice (Waived)

**State**: waived

Rename across 130 files; split review by all five lenses, two fix commits reviewed separately, last 20-line fix unreviewed

```text
window 39850beed21f0c15750954d7f401aa13881c994a phase f production 2789 cap 2000 files 133 end 8e33b71abc950526581ca654b6f9b80435ac31bf kind waived reason record-absent
digest 57786570cc97
```
