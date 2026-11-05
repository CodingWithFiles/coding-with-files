# Mechanical v2.2 pass over the phase files - Implementation Execution
**Task**: 303.3 (chore)

## Task Reference
- **Tracker ID**: internal-303.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.3-mechanical-v22-pass-over-the-phase-files
- **Template Version**: 2.2
- **Review Anchor**: da8cafedb4b1f29b0a380797648acd84293c0117
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [ ] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [ ] Verify all prerequisites met
- [ ] Execute implementation steps sequentially
- [ ] Update "Step Results" for each step
- [ ] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–5 of d-. Scratch leaf: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-303.3/`
(`<leaf>` below).

## Step Results

### Step 1: Scratch scripts, proven before use
- **Planned**: write `format-census.pl`, `open-phase-rounds.pl` and `mech-gate.pl`; prove
  each against scratch git repositories; record their hashes; commit f-.
- **Actual**: `<leaf>/fixtures.pl` builds 15 fixture repositories under `<leaf>/fx/`,
  and `<leaf>/run-fixtures.sh` runs them (output in `<leaf>/fixtures-run-1.out`):

  | Fixture | Script | Exit | Names |
  |---|---|---|---|
  | census-pass | format-census | 0 | `held-back: 1-chore-rollup` |
  | census-pass `--fr2-list` | format-census | 0 | 4 rows, all held back; one `header-less` item; no `found:`/`options:`/`reason:` text |
  | census-held-meta | format-census | 255 | `held-back name not shell-safe` |
  | census-fr2-backtick | format-census | 2 | `path component not allowed in the FR2 list` |
  | census-fr2-class | format-census | 25 | `item class outside the fixed set` |
  | rounds-roster | open-phase-rounds | 1 | `complete` |
  | rounds-states (no roster) | open-phase-rounds | 1 | `complete` |
  | rounds-undecidable | open-phase-rounds | 1 | `undecidable` |
  | rounds-pass | open-phase-rounds | 0 | nothing |
  | gate-exit | mech-gate | 1 | `the --write run exited 2` |
  | gate-writing | mech-gate | 1 | `reads writing` |
  | gate-untouched | mech-gate | 1 | `is written but has ## Untouched` |
  | gate-headerless | mech-gate | 1 | `has an open header-less item` |
  | gate-outside | mech-gate | 1 | `changed path outside the written trees: README.md` |
  | gate-pass | mech-gate | 0 | stages exactly the tree's 2 paths and its record |

  This repository's `git status` and index were unchanged afterwards. Hashes
  (`<leaf>/scripts.sha256`):
  - `format-census.pl`: `d7140bd2fc300ac95fd06a9e8823f5167fe4bb9e3a2ec214897cd489f98e4cd0`
  - `open-phase-rounds.pl`: `f09a422253ee6a0b9e9e1e94ecc1bd9f41b3f772622c5d976a441d55d535b6e1`
  - `mech-gate.pl`: `e8045acb5df99fd44d28e100ed67ae58db5f173813f1ad288e5a951a5c903c9d`
- **Deviations**:
  - Migration records carry no line numbers, so `--fr2-list` has none to check; it
    writes only the class of each open item.
  - The FR2 path check applies the task-dirname pattern to every task-directory
    component. Item ids are read as `<class>:implementation-guide/<dirs>[/<phase file>]`,
    and the phase file name is matched by `[a-j]-[a-z-]+\.md`.
  - `mech-gate.pl` reads the clone's `git status` (a fresh clone has no index flags),
    so it does not call `paths_differing_from_head`. It stages by tree, so the
    argument list stays short.

### Step 2: Clone, census and pre-checks
- **Actual** (`<leaf>/step2.sh`, `<leaf>/report-1.out`):
  - Outside 303's own directory, `git status` showed nothing under `.cwf/` or
    `implementation-guide/`. Inside it, there were 303.3's untracked g- and j- and
    parent 303's uncommitted f-, which no 303.3 commit touches. The clone's HEAD was
    `8a6ad547`, the same as this repository's.
  - Census: top-level 275 v2.1, 24 v2.0, 1 v2.2; subtasks 16 v2.1, 3 v2.0, 7 v2.2.
    Held-back set: `1-chore-rollup`, as expected.
  - Report mode without `--exclude` exited 0. Only `1-chore-rollup`'s record has
    `## Untouched`, and it was moved to `<leaf>/held-back-records/`.
  - `open-phase-rounds.pl` printed nothing and exited 0 (b- FR3).
  - The 274 records held 204 open items, all `closure`, across 78 trees: 138
    `round-end-unusable`, 43 `evidence-free`, 15 `disposition-unverified`, 6
    `undecidable-heading` and 2 `post-round-change`. No `header-less` item was open.
    Those 78 trees stay unwritten and go to the FR2 list (b- FR2).
- **Deviations**: the clean-status check allows 303's own directory, not just this
  subtask's, because parent 303's uncommitted f- sits there and must not be staged.

### Step 3: Judgement commit
- **Actual** (`<leaf>/step3.sh`, `<leaf>/report-2.out`):
  - With no `header-less` item, Step 3.1 had nothing to do.
  - Report mode with `--exclude=1-chore-rollup` exited 0, and no `header-less` item was
    open.
  - 274 records were staged, all under `implementation-guide/.migrations/v2.2/`. The
    commit `e012890a` was fast-forwarded, and validate passed.

### Step 4: Write, gate, mechanical commit
- **Attempt 1, failed** (`<leaf>/write-1.out`, `<leaf>/clone-status-write-1.out`):
  - Validate passed immediately before the run, and the hashes matched.
  - `--write` wrote 196 trees and left the other 78 unwritten for their open items. The
    clone showed 1792 status records.
  - `mech-gate.pl` refused: `changed path outside the written trees:
    implementation-guide/.migrations/v2.2/30-bugfix-fix-format-detector-for-v2.1-format.md`.
  - Cause: a defect in the scratch scripts. Two written trees have a dot in their slug
    (`…-for-v2.1-…`), which the name patterns in `mech-gate.pl` and `format-census.pl`
    did not admit. No fixture had a dotted name.
  - Remedy, by d-'s rule for failures: the clone was deleted, and both patterns now
    admit `.` in the slug (a dot is shell-safe). `gate-dotted` and `census-dotted`
    fixtures were added, Step 1's runs were repeated (all 17 as expected,
    `<leaf>/fixtures-run-2.out`), and f- was committed with no clone present. The work
    resumes at Step 4 from a fresh clone, because the judgement commit was already
    fast-forwarded.
  - New hashes, replacing Step 1's:
    - `format-census.pl`: `f9b9243b527e10a6b2fc465517dc167e8c946cf58aae4d3af4f3fc21556fb4d9`
    - `open-phase-rounds.pl`: `f09a422253ee6a0b9e9e1e94ecc1bd9f41b3f772622c5d976a441d55d535b6e1`
      (unchanged)
    - `mech-gate.pl`: `8796b509c94f35d7fe9b29ab29f7acce81db3016be7a0830374a5dc993c5e76d`
  - The Bash hook refuses `$?`, so the `--write` exit reaches the gate as `0` or `1`
    through an `if`. The gate only tests for non-zero.

- **Attempt 2** (`<leaf>/write-2.out`):
  - The fresh clone was at `c77baa30`. Validate passed immediately before the run, and
    the hashes matched the new set.
  - `--write` wrote 196 trees. `mech-gate.pl` passed and staged 1866 paths.
  - The mechanical commit `63d363f8` was fast-forwarded. Validate passed, now reporting
    79 v2.1 trees, down from 275.
  - `prove -rQ t/`: Files=171, Tests=3546, Result: PASS (`<leaf>/prove-1.out`).
  - Status snapshot before the write: `<leaf>/status-before.json`.

### Step 5: FR2 list
- **Actual**:
  - `format-census.pl --fr2-list` on the clone found 197 top-level trees at v2.2, 79 at
    v2.1 and 24 at v2.0, and subtasks at 7 v2.2, 16 v2.1 and 3 v2.0.
  - It wrote `open-task-dirs.md` with 122 rows: one per task directory below v2.2. None
    of the 196 written trees has a row.
  - Only that file was staged. Commit `71e9886d` was fast-forwarded, validate passed,
    and the clone was deleted.

### Fix round 1 (findings of round `cfd9cb164442-1793019255`)
- `format-census.pl`:
  - each open item now gives its class and phase file (improvements-1);
  - held-back rows now carry the `implementation-guide/` prefix that every other row
    has (improvements-2, misalignment-3, robustness-1).
- New failing fixtures for the census's other two refusal causes (best-practice-1):
  - `census-undetectable` (a task directory with no phase file): exit 2,
    `format undetectable`;
  - `census-unreadable` (a mode-0000 subtask): exit 13, `unreadable`.
- All 19 runs behaved as expected (`<leaf>/fixtures-run-3.out`). The non-zero exit
  codes are `die`'s errno values; only non-zero matters.
- New `format-census.pl` hash:
  `86fbb6971db1977bafb4558577cd92546676a74709208a38fea8805e11e8ffaf`. The other two
  scripts are unchanged.
- The FR2 list is regenerated from a fresh clone with that script (next commit).

### Instruction-like text (b- FR4)
None met. No step read phase-file prose. The scripts read only status lines, round
records, migration-record headings and their `- state:` lines.

## Blockers Encountered

None open. The Step 4 gate refusal is recorded above, with its fix.

## Deferral Check
Before marking status=Finished, verify:
- [ ] All steps from d-implementation-plan.md executed
- [ ] All success criteria from a-task-plan.md met
- [ ] All requirements from b-requirements-plan.md addressed (if applicable)
- [ ] All design guidance in c-design-plan.md followed (if applicable)
- [ ] No planned work deferred without user approval
- [ ] If work deferred: Follow-up task created and linked

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Review: implementation-exec

Run key: `cfd9cb164442-1793019255`

### Security Review

**State**: no findings

Summary: mechanical v2.2 pass adds no code, fences, verdict lines or hand-typed text; state values are only moved, every reseal is in an unwritten tree, and the open-task list uses fixed wording

### Best-Practice Review

**State**: findings

Summary: the format census's refusal on an unreadable directory or undetectable format has no failing fixture, so that error path is unproven despite the testing plan requiring a failing run for every refusal cause

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.3-chore-mechanical-v22-pass-over-the-phase-files/changeset-reviews/implementation-exec/cfd9cb164442-1793019255/best-practice.md`

### Improvements Review

**State**: findings

Summary: the generated open-task list writes a bare "closure" line for each of 204 items with no id, so the lines add only a count; give each item its id or collapse to class and count; held-back rows also use a different path form

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.3-chore-mechanical-v22-pass-over-the-phase-files/changeset-reviews/implementation-exec/cfd9cb164442-1793019255/improvements.md`

### Robustness Review

**State**: findings

Summary: the generated list of task directories below v2.2 writes the held-back rollup's four rows without the implementation-guide/ prefix every other row has, so a consumer resolving rows uniformly mis-resolves them; gate and census error handling are otherwise fail-closed

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.3-chore-mechanical-v22-pass-over-the-phase-files/changeset-reviews/implementation-exec/cfd9cb164442-1793019255/robustness.md`

### Misalignment Review

**State**: findings

Summary: three new line citations in the plan lack the repo path the citation convention requires, one cites a Perl module name instead of its file path, and the generated open-task list writes held-back rows without the implementation-guide prefix every other row carries

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.3-chore-mechanical-v22-pass-over-the-phase-files/changeset-reviews/implementation-exec/cfd9cb164442-1793019255/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- 196 of the 274 v2.1 trees outside the held-back set are at v2.2 (`63d363f8`).
- 78 trees are blocked by open closure refusals, and `1-chore-rollup` is held back.
  Together with the 24 v2.0 trees, they are listed in `open-task-dirs.md` (`71e9886d`)
  for 303.4.
- One gate refusal was caused by a defect in the scratch scripts, not in the
  migration. It was fixed and re-proven.

## Lessons Learned
See `j-retrospective.md`.

## Review: Owner Choice (Waived)

**State**: waived

Owner waived f- round 1: five findings applied (output-only); the two raised citation-form findings are left as is.

```text
round cfd9cb164442-1793019255 digest-of-round c90afae420e5
digest c42cf87fb751
```
