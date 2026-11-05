# Hand fixes for the phase files the v2.2 pass left - Testing Execution
**Task**: 303.4 (chore)

## Task Reference
- **Tracker ID**: internal-303.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.4-hand-fixes-for-the-phase-files-the-v22-pass-left
- **Template Version**: 2.2
- **Review Anchor**: 97cb8dfd34f23a472265eaf05ff0543d0ace6ddf
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [ ] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [ ] Verify test environment ready
- [ ] Execute test cases sequentially
- [ ] Record pass/fail for each test
- [ ] Document failures with reproduction steps
- [ ] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

Evidence: `<leaf>/g-checks.sh` → `g-checks.out`, plus the outputs f- names.

### Functional Tests
| Test | Result | Evidence |
|---|---|---|
| TC-1 scratch scripts refuse each cause | PASS | `fixtures-run-2.out` (Step 0); `rf-fixtures.pl` re-run: `all passed` (16 cases) |
| TC-2 reused scripts are 303.3's | PASS with deviation | `format-census.pl` matches 303.3 (`86fbb697…`). `mech-gate.pl` does not: its one regex was changed at Step 6 (f-), new `1674b4a8…` |
| TC-3 decisions precede hand changes | PASS | `d1a95c81` before `1cc60250`/`b881ae70`; `91aba667` (2026-10-30 decisions) before `18c2df4f` (code) and `8a825bff` (reasons); no abandoned task; renamed directories are covered by `hand-changes.md`, the rest by records |
| TC-4 each commit touches only its step's paths | PASS | `91aba667` 1 path (`hand-changes.md`); `18c2df4f` script, test, `INSTALL.md`, hashes; `8818622a` 103 and `8a825bff` 78, all under `.migrations/v2.2/`; `9ba29dfd` 1667, gated by `mech-gate.pl`; `f4f3a928` `open-task-dirs.md` only. `97cb8dfd` (the f- checkpoint) also changed the script, test, hashes, `INSTALL.md` and glossary: the review fixes, outside e-'s list |
| TC-5 renames read v2.1, then v2.2 | PASS | census after Step 3: no v2.0, none held back; after Step 6: top 2.2 300, sub 2.2 27 |
| TC-6 owner's reason settles every closure item, nothing else | PASS with note | 204 `reason:` lines at HEAD, all the reason text, all on `closure:` items; 0 open; f- records the owner's run and its output. "Additions only" over earlier round records: 38 `round` files modified, all in `9ba29dfd`, each listed in the records as `resealed`/`unverifiable` by the shipped migration; none deleted |
| TC-7 nothing reads further on | PASS with deviation | snapshot taken late, from clones at `191f59d2` and `f4f3a928`: byte-identical. No instruction-like text met |
| TC-8 gates and suite | PASS | validate OK at every commit from `9e7ed472` on; deprecation 103 → 0 at `9ba29dfd`; `prove -rQ t/` 171 files, 3547 tests, PASS after Step 4, Step 6 and each fix round |
| TC-9 migration change | PASS | `t/migrate-v21-to-v22.t`: per class (`round-end-unusable`, `evidence-free`) open → waived → written → validate passes; uncommitted, other-refusal (and its recommit), `phase-open`, git-failure, undecodable-HEAD, escaped-output cases. Red first: the 12 per-class checks failed before `18c2df4f` |

### Non-Functional Tests
- **NFR4**:
  - **FAIL (recorded)**: the `--write` raised no prompt of its own; it ran inside `step6.sh` under auto mode (f- Step 6). The check run's tree list preceded it in f-.
  - No allow rule names the migration: `git grep` over `.claude/` and `.cwf/` finds only notice texts.
  - Every scratch run checked `scripts.sha256` first.
  - `script-hashes.json` changed in `18c2df4f` and `97cb8dfd`, each with the script (and the glossary).
  - The docs say the reason is the owner's and that this is a convention.
  - Scripts take paths from `-z` git output or the census only.
- **NFR5**: each commit holds one kind of change; `97cb8dfd` mixes code fixes with the phase record, as every f- checkpoint does.

## Test Failures
- NFR4's own-prompt check: not met, as above. Not fixable after the fact; the owner's go-ahead and reason commit stand in for it.

## Review round 1 fix
- best-practice-1 applied: the mode-0000 git-failure case in `t/migrate-v21-to-v22.t`
  is skipped as root, as the suite's other mode-bit tests are. Security: no findings.

## Coverage Report
Every refusal cause in d- has a failing run; every AC has a check above.

## Pass 2 Results

Pass 1 was set Finished with two items open: the phase-baseline repair (d-/f- Step 7,
which f- records as left open) and NFR4's failed own-prompt check. Both are closed
here, by the owner.

- **Phase baseline**:
  - Planned: d-/f- Step 7, `cwf-manage update-phase-baseline` for the 10 stale entries.
  - Actual: f- did not finish it. The owner ran it in a terminal. `ed60150c` commits
    their output and nothing else: 5 `no-templates` entries removed, and 5 `off-set`
    entries renamed for the v2.2 file names (`f-rollout` → `h-rollout`,
    `g-maintenance` → `i-maintenance`).
  - Check: `cwf-manage validate` reads only the committed copy. Before `ed60150c` it
    reported all 10 entries stale. After it, it reports no stale entries and no
    uncommitted baseline, and ends `OK` (`g2-validate.out`). **PASS**.
- **NFR4 `--write` confirmation**:
  - The pass 1 FAIL stands as the record.
  - The owner reviewed `git show --stat 9ba29dfd` and accepted the write (2026-10-30).
    The confirmation was given after the fact, not at the prompt; it is the owner's
    acceptance, not a pass of the check.
- **Suite**: `prove -rQ t/` at `ed60150c` gives 171 files, 3547 tests, PASS
  (`g2-prove.out`).

## Review: testing-exec

Run key: `65003f62441d-1793386778`

### Security Review

**State**: no findings

Summary: the testing-exec change is documentation plus an owner-run baseline update that removes five task exemptions and renames five to v2.2 file names, so no check is loosened; the failed write-confirmation check is still recorded as failed

### Best-Practice Review

**State**: no findings

Summary: the testing record keeps the earlier failed check as failed, labels the owner's later acceptance as not a pass, and backs each claim with an output file; the baseline JSON only renames and removes entries; no Go, Postgres or Perl code changed

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-9 pass, three with recorded deviations (TC-2, TC-6, TC-7); NFR4's own-prompt
check failed. Pass 2: the owner ran `update-phase-baseline` (`ed60150c`) and validate
reports no stale entries. The owner accepted the `--write` (`9ba29dfd`) after the fact.

## Lessons Learned
- Pass 1 was set Finished over a recorded FAIL and an open owner step; it should have stayed
  Testing or Blocked.
- After pass 2, the transcript showed the NFR4 FAIL as fact: at 17:15:15Z the `--write`'s
  permission decision was `source: config, reasonType: classifier`.
