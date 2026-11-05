# Hand fixes for the phase files the v2.2 pass left - Implementation Execution
**Task**: 303.4 (chore)

## Task Reference
- **Tracker ID**: internal-303.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.4-hand-fixes-for-the-phase-files-the-v22-pass-left
- **Template Version**: 2.2
- **Review Anchor**: f04977d68fe16411e520c88ec528154e08215b80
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

Steps 0–7 of d-. `<leaf>` is `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-303.4`.

## Step Results

### Step 0: Scratch scripts, proven before use
- **Reused**: `format-census.pl` and `mech-gate.pl` copied from 303.3's leaf. Their sha256
  values equal 303.3's `scripts.sha256` and its f- (lines 115, 149):
  - `format-census.pl` `86fbb6971db1977bafb4558577cd92546676a74709208a38fea8805e11e8ffaf`
  - `mech-gate.pl` `8796b509c94f35d7fe9b29ab29f7acce81db3016be7a0830374a5dc993c5e76d`
- **New**:
  - `v20-rename.pl` `d573629bf8e91ba53da8eda547a856fa01591d32b1fab51dbca53bcebf10def2`
  - `rename-gate.pl` `89b7410f5dccee98e4144a2ea803570b60b14b12a62647f8553efc0f712fc98c`
  All four are in `<leaf>/scripts.sha256` (absolute paths), checked before every run.
- **Fixtures** (`fixtures.pl`, `run-fixtures.sh`; output `fixtures-run-2.out`):
  - `v20-rename.pl` refuses:
    - table with one name changed: `table: e-tests.md is not a 2.1 name`;
    - stray phase-shaped file: `c-scratch.md: phase-shaped file not in the table`;
    - no `## Task Reference`: `header not composable`.
    Passing: a v2.0 directory with no `c-design.md` gives four `R099` renames and no
    `c-design-plan.md`. A v2.0-shaped directory the census does not report
    (`notatask`) is left untouched (empty `git status`).
  - `rename-gate.pl` refuses:
    - a rename outside the table;
    - a table rename outside HEAD's v2.0 census;
    - a second changed line (`expected one changed line, found 2`);
    - a header other than 2.1;
    - a staged path that is not a rename (`A README.md`).
    Passes on `v20-rename.pl`'s output (`4 renames ok`).
  - This repository's `git status` and `git diff --cached` were unchanged afterwards.
- **Deviations**:
  - The "directory holding a target name" fixture refuses at the census
    (`format-version-mismatch`: header 2.0, names of v2.1), before the target check. A
    census-reported v2.0 directory cannot hold a 2.1 name, so that check is a backstop.
  - `rename-gate.pl` builds its census from `git archive HEAD`, not the working tree,
    because after the renames the working tree reads v2.1.
  - `v20-rename.pl` stages its writes (`git add`), so the gate sees the composed header.

### Step 1: Measure the whole set
- Clone HEAD `e0a97faa` equals this repository's HEAD.
- Census before: top 2.0: 24, sub 2.0: 3 (27 directories); held back `1-chore-rollup`.
- `v20-rename.pl`: 160 files renamed in 27 directories. `rename-gate.pl`: 160 renames ok.
  Committed in the clone only.
- Census after: no v2.0; held back: none.
- Report mode (exit 0, `report-1.out`), tallied by `tally.pl`. 204 open items, all
  `closure`:

  | found | count |
  |---|---|
  | round-end-unusable | 138 |
  | evidence-free | 43 |
  | disposition-unverified | 15 |
  | undecidable-heading | 6 |
  | post-round-change | 2 |

  No `phase-open` item, and no open item in any renamed directory. The set matches the
  2026-10-26 analysis; the decisions stand unamended. Clone deleted.

### Step 2: Decisions
- `hand-changes.md` committed at `d1a95c81`, the only path in the commit. Validate OK
  (79 deprecated v2.1 trees, reported).

### Step 3: v2.0 renames
- Fresh clone at `d1a95c81`. `v20-rename.pl`: 160 files in 27 directories;
  `rename-gate.pl`: 160 renames ok. Commit `1cc60250` holds 160 renames and nothing
  else. Census after: no v2.0, held back none.
- Fast-forwarded the task branch to `1cc60250`.
- **Validate FAILS: 27 violations** (`<leaf>/validate-step3.out`). One per renamed
  directory, field **Phase Set**: `carrier-changed: a-task-plan.md`, expected `a-plan.md`.
  The plan file carrying each task's phase-set record has a new path, so its history no
  longer matches the record. Validate's named fix is the owner running
  `cwf-manage approve-phase-set <task>` in a terminal and committing the approvals file.
  Also reported, not violations: 10 stale phase-baseline entries for renamed directories,
  3 directories holding phase files outside their type's set (24: `h-rollout.md`,
  `i-maintenance.md`; 5: `h-rollout.md`; 7: `h-rollout.md`, `i-maintenance.md`), and a
  `recorded phase set is malformed` warning per renamed directory.
- Deprecation count: 103 trees (was 79; the 24 renamed top-level trees now read v2.1).
- Stopped under d- "The rule for failures": a validate failure after a fast-forward goes
  to the owner. Plan gap: d- did not foresee that the phase-set provenance check follows
  the plan file's path.
- **Cause**: every renamed plan file carried a `**Phase Set**` record naming the v2.0
  files. With a v2.1 carrier it read malformed, so `approve-phase-set` refused
  (`has no recorded phase set to approve`).
- **Owner decision** (AskUserQuestion): fix forward.
  - `09a8b941`: decision file amended: the Phase Set record is a format change, and each
    carrier change gets an owner approval.
  - New scratch scripts `phaseset-map.pl`
    (`309c91dc0af541910e6e4770a16200942dbcfe2fe666863314a9ae76188d131f`) and
    `phaseset-gate.pl` (`eae52a23f959da895b0b13f78d0950c28e13a40d24818ed53d0faccf0da65a23`),
    both in `scripts.sha256`. Fixtures (`ps-fixtures-run-1.out`):
    - pass: map, then gate (`1 records ok`);
    - the writer refuses a name outside the table, staging nothing, and refuses a
      re-run;
    - the gate refuses a second changed line, names not mapped in order, and a
      non-plan file.
  - `b881ae70`, a commit in a fresh clone that takes its plan files from `1cc60250`'s own
    diff: 27 records mapped, `phaseset-gate.pl` 27 ok, 27 `M` paths only. After the
    fast-forward the malformed warnings were gone and 27 `carrier-changed` violations
    remained.
  - The owner ran the 27 `approve-phase-set` in a terminal (the `!` prefix has no tty and
    was refused). `9e7ed472` commits `phase-set-approvals.json` (288 lines added, none
    removed).
- **Validate OK at `9e7ed472`**: 28 tasks differ from history by owner approval (the 27
  plus 260). `1cc60250` and `b881ae70` fail validate in history; b- AC1's per-commit
  check holds from `9e7ed472` on.
- Still reported, not violations: 10 stale phase-baseline entries (repair is the
  owner-only `cwf-manage update-phase-baseline`, left until Step 7, after the
  migration), and the three directories (24, 5, 7) holding `h-rollout.md` or
  `i-maintenance.md` outside their type's set.
- Deprecation count 103 (was 79), as expected at Step 3.

### Step 4: The migration change
- 303.4.1 was deleted by the owner (2026-10-30); the change is made here (d- revised).
- 4.1: `91aba667` amends `hand-changes.md` with the 2026-10-30 decisions, the only path.
- 4.2–4.5: `18c2df4f` touches only the migration script, `t/migrate-v21-to-v22.t`,
  `INSTALL.md` and `script-hashes.json`.
  - The closure item gains `by_reason` and `waiver`: its reason counts only if HEAD's
    record holds the same reason and the same `found:` (`record_state($tree, 1)` reads
    the record with `git cat-file`). `options` names the owner's reason route.
  - Both per-tree lines print `N settled by reason`; no reason text.
  - Header comment, POD and `INSTALL.md` say the closure reason is the owner's waiver,
    never the agent's.
- **Tests, red first** (`red.out`, `green.out`): the new fixture option `refuse` builds a
  `round-end-unusable` d- (its round record converted) and an `evidence-free` f- (a
  blank record composed). Before the change all 12 per-class checks failed; after it all
  pass, validate included. The three negative cases (working-tree reason, mismatched
  `found:`, `phase-open`) pass before and after: they assert the item stays open.
- **Deviations**:
  - Validate in the fixture first failed only on the fixture's v2.0 subtask, which had
    no `## Status`; the fixture now gives it one.
  - `fixture(validate => 1)` copies `.cwf/` and `cwf-project.json` into the fixture repo
    before its commit, as `t/cwf-manage-phase-baseline.t` does.
- `prove -rQ t/`: 171 files, 3547 tests, PASS. Validate OK; deprecation count 103.

### Step 5: Reasons
- 5.1: `reason-fill.pl` `2e84619d92d9f34e040753a289d827f71f3d11786c5471e65a7d084deca5f94b`
  and `record-gate.pl` `faf0e2c51ada3c1513bdc63d6f453caf4f8418d65d2f6fea7f3b96535c6674bf`,
  both in `scripts.sha256`. Fixtures (`rf-fixtures.pl`, `rf-fixtures-run-1.out`), all
  pass:
  - `reason-fill.pl` refuses a different reason beside fillable items (every record
    byte-identical), and a missing, empty, whitespace-only or multi-line reason file.
    It fills every closure item and leaves a header-less item empty; a re-run fills 0;
    `--count` writes nothing.
  - `record-gate.pl` refuses a path outside `.migrations/v2.2/`, a removed `- state:`
    line, a reason on a non-closure item, a different reason, an overwritten reason and
    an added line. It passes the fill (2 reasons in 2 records).
  - This repository's `git status` and `git diff --cached` were unchanged.
  - Deviation: `reason-fill.pl` gained `--count`, for the owner script's confirmation.
- 5.2: `8818622a`, committed in a fresh clone (`step52.sh`, `report-52.out`): 103 records,
  every staged path under `implementation-guide/.migrations/v2.2/`. Fast-forwarded;
  validate OK, deprecation count 103. A check run on `8818622a` changed no record.
- 5.3: 204 open items, all `closure`: `round-end-unusable` 138, `evidence-free` 43,
  `disposition-unverified` 15, `undecidable-heading` 6, `post-round-change` 2, as at
  Step 1.
- 5.4: the owner ran `sh <leaf>/fill-reasons.sh` in a terminal (the script asks for
  `yes`, which the `!` prefix cannot answer). It printed the reason
  `waived: this evidence intentionally blank for historical reasons` and
  `would fill 204 closure item(s) in 78 record(s)`; the owner typed `yes`; then
  `filled 204 … in 78 record(s)`, `record-gate: 204 reason(s) in 78 record(s) ok`, and
  commit `8a825bff` (author the owner, 78 files, 204 lines each way). Fast-forwarded;
  validate OK. Check run: 0 open items in every tree, 204 settled by reason.

### Step 6: Write and mechanical commit
- Validate OK immediately before. The check run above listed all 103 trees with no open
  item.
- **Deviation**: `mech-gate.pl` matched the per-tree line `written; N change(s)` exactly,
  and Step 4 appended `, N settled by reason`, so it would have found no written tree.
  Its one regex now accepts the suffix; new sha256
  `1674b4a8c3308404f6d608b7fe22baa25f9bdfbc9f7d293bd8f035dcbc056836` in
  `scripts.sha256`. 303.3's fixture proof no longer carries over; this run's own gate
  output (103 trees, every changed path in a written tree or its record) is its check.
- `step6.sh` (`write-1.out`): `--write` exit 0; `mech-gate: staged 1667 path(s)`,
  `ok, 103 tree(s) written`; commit `9ba29dfd` in the clone. Fast-forwarded.
- **NFR4 gap**: the `--write` ran inside `step6.sh`, under the session's auto mode, so it
  raised no permission prompt of its own. The owner's confirmation for this run is
  their go-ahead on the exec phases and the reason commit, not a prompt.
- Validate OK, no deprecation line (count zero). `prove -rQ t/`: 171 files, 3547 tests,
  PASS. Census: top 2.2: 300, sub 2.2: 27, held back none.

### Step 7: End state
- `f4f3a928` (clone, `step7.sh`): `open-task-dirs.md` regenerated, 326 lines removed,
  the only path. Fast-forwarded; validate OK. Census reports only v2.2. Clone deleted.
- Validate per commit: OK at `91aba667`, `18c2df4f`, `8818622a`, `8a825bff`,
  `9ba29dfd`, `f4f3a928`; deprecation 103 until `9ba29dfd`, then 0.
- Still reported, not violations: 10 stale phase-baseline entries (the renamed v2.0
  directories); the repair, `cwf-manage update-phase-baseline`, is the owner's. And
  the three directories (24, 5, 7) holding `h-rollout.md`/`i-maintenance.md` outside
  their type's set, as before.
- **TC-7 deviation**: the status snapshot was not saved before Step 5. It was taken
  afterwards from clones at `191f59d2` (before Step 5) and `f4f3a928`
  (`status-before.json`, `status-after.json`): byte-identical.

### Review round 1 fixes
All 12 findings applied (resolutions recorded in the reports):
- **Re-binding** (robustness-1): a closure reason whose recorded `found:` differs from the
  refusal reported now is dropped from the regenerated record, so recommitting it
  cannot re-bind it; tested by committing the regenerated record.
- **Waivers counted apart** (security-1): both per-tree lines print
  `N settled by reason, M closure refusal(s) waived`. `mech-gate.pl`'s pattern no longer
  matches this line; it is not run again in this task.
- **Causes printed** (robustness-2, -3, best-practice-3): each closure reason not counted
  gets a line (`not committed`, or `dropped: given for <class>`); the decode warning
  names the copy (working tree or HEAD).
- **Convention, not control** (best-practice-2): the header comment, POD and
  `INSTALL.md` say nothing checks who wrote the reason.
- **Glossary** (misalignment-2, -3): new entry "closure waiver (migration)"; the
  `closure gate` and `off-record evidence marker` entries name it as the migration's
  second owner route. Glossary hash refreshed with the script's.
- **Test reuse** (improvements-1, -2, misalignment-1, best-practice-1): the fixture calls
  `install_cwf`; the header-less subtest uses `fill_reason`.
- `prove -rQ t/`: 171 files, 3547 tests, PASS. Validate OK.
- The 103 trees were written before these fixes. The re-binding fix changes what
  `--write` accepts, but it could not have applied here: every reason was added in one
  commit (`8a825bff`), after the refresh, against the `found:` the gate reported, and
  nothing changed the gate before the write. So the trees are not re-migrated.

### Review round 2 fixes
All 7 findings applied:
- `plan_tree` declared `$disk` twice (improvements-1, best-practice-1, robustness-1): the
  record is now `$working`. A test asserts a report run writes only notices to stderr.
- The cause lines are printed through `display()` (security-1); a test puts an escape
  sequence in `found:` and checks it is shown escaped.
- A git failure reading the committed record is reported as such, not as "not
  committed" (best-practice-2).
- A missing `found:` reads "no recorded refusal", and the dropped-reason line says to
  give a reason for the new refusal (robustness-2).
- The re-migration bullet above is corrected (robustness-3).

### Review round 3 fixes
Security and robustness: no findings. All 4 findings applied:
- A committed record that does not decode is named as such, not "not committed"
  (best-practice-2); the git-failure and undecodable causes are both tested, the first
  by making the committed record's blob unreadable (best-practice-1).
- `ls-tree -z` (misalignment-1); the `// ''` default back on the assignment
  (improvements-1).

## Blockers Encountered
- Step 3's 27 `carrier-changed` violations: fixed forward with the owner's approvals.
- 303.4.1's design left 150 closure items with no route; the owner deleted it and the
  change was made here (Step 4).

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

Run key: `a25217dd697a-1793382566`

### Security Review

**State**: no findings

Summary: the migration script's lines explaining a dropped or uncounted closure reason now escape the record's own text before printing, as the test checks; the new git-failure and missing-refusal paths still never count a waiver

### Best-Practice Review

**State**: findings

Summary: the new message for a git failure reading the committed migration record has no test, and a committed record that is not valid UTF-8 is still reported to the owner as "not committed" though stderr says it is unreadable

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.4-chore-hand-fixes-for-the-phase-files-the-v22-pass-left/changeset-reviews/implementation-exec/a25217dd697a-1793382566/best-practice.md`

### Improvements Review

**State**: findings

Summary: round-1 duplicate-variable fix and display() escaping reuse existing code correctly; one nit — the dropped-reason check moved the empty-string default off the assignment and now repeats it at both uses, when keeping it on the assignment gives identical output

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.4-chore-hand-fixes-for-the-phase-files-the-v22-pass-left/changeset-reviews/implementation-exec/a25217dd697a-1793382566/improvements.md`

### Robustness Review

**State**: no findings

Summary: the round-2 changes handle their edge cases safely: a missing or changed refusal and a git read failure each leave the closure waiver uncounted, and record text reaches the terminal escaped; the git-failure branch is untested

### Misalignment Review

**State**: findings

Summary: the migration script's new committed-record existence check runs git ls-tree without -z, unlike its own head_paths helper and the git path-output convention; harmless for the emptiness test, but -z or cat-file -e would conform

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.4-chore-hand-fixes-for-the-phase-files-the-v22-pass-left/changeset-reviews/implementation-exec/a25217dd697a-1793382566/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every task directory in this repository reads v2.2 (300 top-level, 27 subtasks);
validate OK with no deprecation count; the suite passes. The 204 closure items are
settled by the owner's committed reason, through a migration change any install can
use the same way.

## Lessons Learned
- f- was set Finished with Step 7 (the owner's baseline repair) open. g- pass 2 recorded the
  owner's completion; this file still says it was open, by design.
- Under auto mode a Bash call the plan gives the owner is approved by the classifier.
  Hand such steps over (`! sh …`), never run them in a script.

## Review: Owner Choice (Waived)

**State**: waived

Round 3: security and robustness clean; all four minor findings applied (undecodable-record cause, git-failure test, ls-tree -z, default on assignment)

```text
round a25217dd697a-1793382566 digest-of-round afaf3ea842c8
digest f888f0c6abdf
```
