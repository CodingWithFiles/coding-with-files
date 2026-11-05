# Route the tests' IO through CWF::IO - Testing Execution
**Task**: 303.1.4 (chore)

## Task Reference
- **Tracker ID**: internal-303.1.4
- **Task URL**: N/A (internal task)
- **Parent Task**: 303.1
- **Branch**: chore/303.1.4-route-the-tests-io-through-cwfio
- **Template Version**: 2.2
- **Review Anchor**: 6b9e84bef438faeaec48be7cd8658577dd18f068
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

Run at `92e715da` plus the f- checkpoint `6b9e84be`. Mutations ran in a
`git archive HEAD` tree under the task scratch directory, never the checkout; each was
seen passing unmutated and failing mutated, then undone.

### Functional Tests

| Test ID | Expected | Actual | Status |
|---------|----------|--------|--------|
| TC-1 | `t/test-suite-io.t` passes, `t` among the roots; seeded raw `open` in `.t` and `t/lib`, non-Perl `t/lib` file, `chmod 000` file, missing or commented-out `use utf8;` each fail; a failing or empty `git ls-files` fails | the live-tree subtest asserts `t` among the roots, `git ls-files` exit 0 and a non-empty list; the seeded subtest asserts every case; passes | PASS |
| TC-2 | validate equals baseline; a `validate_repo` tree's `t/x.t` not reported; shebang-less `package` reported after the widening; no `.cwf/` diff line names `t/` | validate equals `baseline-validate.txt` (after each fix round and now); the widening's before/after is in f- Step 2 (`c597e5f9`'s module fails the "non-CWF package module" seed); the `.cwf/` diff since `69b7b67` has one line naming `t/`: a comment above `_is_perl` pointing at `t/test-suite-io.t`. No code names `t/` | PASS, with one comment line (see Test Failures) |
| TC-3 | entries carry reasons; a deleted call is `exemption_unused`; a key outside `t/` fails; product entries tally | seeded `exemption_unused` and the "every key is under `t/`" assertion pass; validate unchanged, so product entries tally | PASS |
| TC-4 | no `t/` `no_shell_spawn`; no `_shell_quote` outside Fixtures; `sh` uses listed | `t/test-suite-io.t` passes the scanner (rule widened to the runners' programs); `git grep _shell_quote -- t` finds only `t/lib/CWFTest/Fixtures.pm`; f- Step 3 lists TC-16's script and the stubs with their env-var paths | PASS |
| TC-5 | every `.t` calls `tap_utf8(`; seeded misses fail; `café` is `caf\303\251` with `PERL5OPT` unset; markdown-reader passes | 169/169 `.t` call it in code; seeds pass; scratch test printed `63 61 66 c3 a9` (`e9` without the call) | PASS |
| TC-6 | no `unparsed` in `t/` | the live-tree scan has no violation | PASS |
| TC-7 | per file passed ≥ baseline, skipped ≤ baseline | 167 baseline files: 165 equal, 2 more, 0 worse or gone; new `t/cwftest-fixtures.t` (14) and `t/test-suite-io.t` (2); all passed | PASS |
| TC-8 | one mutation per conversion pattern fails | all caught (table below); one `decode_text` probe survived | PASS, one gap (see Test Failures) |
| TC-9 | a `prove -rQ t/` pass per commit; FR1 check last | f- Step 3 "Per commit" and each fix round's After line; `t/test-suite-io.t` committed last (`d18a6cb6`) before the review rounds | PASS |
| TC-10 | 100644 installer refused; mutation fails | `t/cwf-manage-update-end-to-end.t` passes; deleting the `could not be run` return at `cwf-manage:417` fails TC-16 assertion 4. Checkout `scripts/install.bash` is `100755`, unchanged | PASS |
| TC-11 | `perl.md` states the coverage, the exemptions' home, the TAP rule, `reader-inc-probe`, the widened check | present in the test-suite section and the `no_shell_spawn` and shared bullets | PASS |
| TC-12 | helper checks fail pre-Step-1b and pass after; sweeps; invalid-input proof | scratch `pre1b.t` against the pre-Step-1b helpers: 11 of 12 subtests failed (the passing one, "one string holding ; runs no shell", was already true); all pass now. `is_utf8` in `t/`: the two flag assertions, the scanner's seed, and `t/task-state.t:1302`, which predates the task. Writing the undecodable config at `t/pretooluse-planning-write-guard.t:233,237` through `write_file` fails D14 (the plan's `:240-242` had moved) | PASS |

**TC-8 mutations**

| Pattern | Mutation | Caught by |
|---------|----------|-----------|
| spawn via `run_cmd` | `cwf-set-status` usage `exit 1` → `exit 0` | `t/cwf-set-status.t` TC-F5 |
| `stderr => 'merge'` | `cwf-set-status` usage text misspelt | TC-F5 "prints usage" |
| read text | `cwf-set-status` update made a no-op | TC-F1 |
| read bytes | `cwf-claude-settings-merge` dedupe removed | TC-U2 byte-identical rerun |
| write text | settings-merge parse-error die removed | TC-U5d |
| write bytes | settings-merge encoder `latin1` → `utf8` | TC-U1b |
| one-line append | `cwf-manage` dirty-records filter drops ` M ` | `t/cwf-manage-check-clean-tree.t` TC-2 |
| multi-line append | appended block loses its UID line | `t/cwf-record-finding-resolution.t` |
| byte append | `cwf-manage` sha check disabled | `t/cwf-manage-fix-security.t` TC-3 |
| JSON read | settings-merge hook timeout 5 → 6 | TC-U1, TC-M2 |
| JSON write | `tool-check-seed` replaces the config | `t/tool-check-seed.t` TC-S3 |
| JSON string | `tool-check-seed` drops existing rules | TC-S2 |
| encode | argv double-encoded | `t/cwf-markdown-reader.t` unicode argv |
| negative stderr | `status-aggregator-v2.1` warns the forbidden text | `t/phase-set-consumers.t` TC-19c |
| double-encode guard | wf file written double-encoded | `t/v22-rounds.t` 303.1.1 AC1 |

### Non-Functional Tests
- **NFR4 (security)**: TC-4 and TC-12's no-shell, environment and invalid-input cases
  pass.
- **NFR5 (reliability)**: TC-7 and TC-9 pass; `prove -rQ t/` 169 files, 3524 tests,
  PASS with `PERL5OPT` set and unset; validate equals the baseline.
- **Performance**: none planned.

## Test Failures

None failed. Two gaps are recorded rather than smoothed:
- **TC-2, one comment line.** The plan says no `.cwf/` diff line names `t/`. One
  comment does: above `_is_perl`, "t/test-suite-io.t asks the same question of every
  file in t/." It is a cross-reference, not behaviour; the product's code knows nothing
  of `t/`. Removing it is a one-line change to a hashed module, for the owner to call.
- **TC-8, `decode_text`.** Two extra probes survived as equivalent mutants: dropping
  `encode_text` before `parse_tree_string` in `t/backlog-uid.t`, and dropping
  `decode_text` on reader output in `t/cwf-markdown-reader.t:78`. Their inputs make
  the call change nothing the assertions see. `encode` has a caught mutation; no
  converted `decode_text` site was shown to be load-bearing. Closed in the review
  round's fix (best-practice-1): `t/cwf-markdown-reader.t` TC-18b sends valid UTF-8
  bytes on stdin and expects `Café` back; with the reader-output decode dropped in a
  scratch copy it fails ("TC-18b the heading comes back as text").

Artefacts of the scratch tree, not of the checkout: `git archive` extracts at 0600
against recorded 0400, so the tree was clamped to recorded modes; a mutated hashed
script needed its scratch hash refreshed so validate did not fail first.

## Coverage Report

Every AC (AC1–AC12) has a passing case above. Every conversion pattern in d- Step 3
has a caught mutation. Every check in `t/cwftest-fixtures.t` but one was seen failing
against the pre-Step-1b helpers.

## Review: testing-exec

Run key: `0e47848995e0-1792327392`

### Security Review

**State**: no findings

Summary: the reader test change is a comment correction with no code change, and the testing record only swaps the run key, summaries and an in-repo report path, none of it instruction-shaped

### Best-Practice Review

**State**: no findings

Summary: the test runner's stdin-bytes comment now says the input may be valid UTF-8 or not and that both output streams come back as bytes and are decoded, which matches the runner and the new valid-UTF-8 test

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
TC-1 to TC-12 pass. Recorded under Test Failures: a `t/` comment in the product module
(open, owner's call), and a `decode_text` mutation gap, closed by TC-18b.

## Lessons Learned
Scratch-tree mutation found a `decode_text` gap no reviewer saw. The TC-2 comment was
left in at the retrospective.
