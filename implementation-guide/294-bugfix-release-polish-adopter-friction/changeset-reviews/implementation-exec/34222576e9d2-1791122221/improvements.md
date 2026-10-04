<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 294
     Review anchor: 34222576e9d240a6cd367dad4152da35368b4c82   Run key: 34222576e9d2-1791122221
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 `octets_of` duplicates `read_file_raw`: applied.
- 2 attribution test copies helpers: `write_file` import applied. Merging into
  `checkpoint-commit-staging.t` rejected: the e-plan asks for a dedicated file.
- 3 TC-17 closure duplicates `create_test_task`: applied.

I checked the production code against the existing helpers, and it is in good shape. The three findings are all small test-helper copies that already exist under another name. All of them are advisory.

**Production code (no findings)**
- **Option parsing:** `cwf-checkpoint-commit` uses Getopt::Long with `no_ignore_case`/`no_auto_abbrev`. That matches what `.cwf/scripts/migrations/record-phase-sets:51` and `.cwf/scripts/command-helpers/cwf-record-code-review-disposition:58` already do.
- **Hand-rolled wrap:** writing `wrap_why` instead of using Text::Wrap was considered and rejected in `c-design-plan.md` D1. I am not raising it again.
- **Status lookup (D5):** this is a net removal. `status_to_percent`, its map, cache, export and tests are gone, leaving `CWF::TaskState::status_percent` as the only lookup.
- **Status aggregators:** `calculate_progress`/`get_workflow_status` in `status-aggregator-v2.0`/`v2.1` still duplicate the two functions in `CWF::StatusAggregator/Core.pm`. That duplication was already there, and the design round left it as an owner decision.
- **Encoding:** the `Encode::encode('UTF-8', …)` calls and the `utf8::downgrade` check add no helper that exists elsewhere.

**Findings (tests)**

1. **`octets_of` repeats `read_file_raw`.** In `/home/matt/repo/coding-with-files/t/artefacthelpers.t` (diff around the TC-E1 block), the new one-line `octets_of` does the same raw read as `CWF::ArtefactHelpers::read_file_raw` (`.cwf/lib/CWF/ArtefactHelpers.pm:253`). That function is already imported at line 23 of the same test file. Delete `octets_of` and call `read_file_raw` at its four call sites. (R2, R3)

2. **The new test file copies helpers that already exist.** `/home/matt/repo/coding-with-files/t/checkpoint-commit-attribution.t`:
   - Its `write_file` (line 27) is the same as `CWFTest::Fixtures::write_file` (`t/lib/CWFTest/Fixtures.pm:55`). The file already imports `run_cmd` and `read_file` from that module, so add `write_file` to that import and drop the local copy.
   - `git_out` and `fixture()` copy `t/checkpoint-commit-staging.t:134` and `:51-71` almost line for line. Only the task slug differs, plus the task-stack write.
   - `checkpoint-commit-staging.t` already has `$ATTR`, `git_out`, a `state_of` and `run_cmd`. Putting TC-A1–A7 there as subtests would remove about 30 lines of copied setup and one file.
   - `e-testing-plan.md` asked for a new file that reuses the staging fixture's shape, so whether to merge the two files is your call. Importing `write_file` is not: it costs nothing. (R3)

3. **The TC-17 rewrite repeats `create_test_task`.** In `/home/matt/repo/coding-with-files/t/task-state.t`, the `$write` closure in the rewritten TC-17 ("no recognised status answers undef") writes a task directory with a given status. That is what `create_test_task` already does in the same file (line 44), and the new TC-S4 already uses `create_test_task` with `state_done`. `state_done(create_test_task('bugfix', 'In Progress'))` for the non-vacuity check and `state_done(create_test_task('bugfix', 'Gibberish', 'Gibberish'))` for the undef case would replace the 11-line closure. (R3)

I did not flag the `'--co-developed-by=Test Model test-model'` value being repeated as a literal in six existing test files. Repeating a call argument in tests reads fine and is not worth a shared constant.

```cwf-review
state: findings
summary: production code reuses existing helpers; three test-only copies — a raw-read helper already imported in the same file, a write_file plus a near-verbatim checkpoint-commit fixture already in shared fixtures, and a task-dir writer already in the same test file
```