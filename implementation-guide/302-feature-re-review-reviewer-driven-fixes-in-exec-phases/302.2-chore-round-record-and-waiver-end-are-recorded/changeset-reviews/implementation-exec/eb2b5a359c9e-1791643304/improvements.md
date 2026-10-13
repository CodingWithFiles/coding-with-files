<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 302.2
     Review anchor: eb2b5a359c9e605c308b684b014b2c11096a98cd   Run key: eb2b5a359c9e-1791643304
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Improvements review: Task 302.2, implementation-exec changeset

I read the whole changeset and grepped the code it touches: `CWF::Common`, `CWF::TaskState`, `CWF::ReportPreserve`, `CWF::DirWalk`, `cwf-record-code-review-disposition`, `review-report-preserve`, `security-review-changeset`/`-classify`, and the test fixtures.

### What already reuses existing code well
- `record_identity`/`record_digest` are lifted out of `_disposition_digest` and shared with the round record.
- `_write_once` is extracted from `_preserve_here`.
- `preserved_report_path` is rebuilt on top of `preserved_run_path`, which removes the old "derive the run dir by stripping a probe path" hack.
- `_run_key_value` is shared by the plan and exec Run-key accessors.
- The waiver-window regexes are built from a single `$WINDOW_PREFIX`.

### Findings (advisory)

1. **The round-file layout is still spelled outside its one home (R2/R3).** The aim was "the layout keeps one home" in `CWF::Common::preserved_run_path`. Yet `TaskState::round_record_read` calls `round_file_path` only to check that it is defined, then rebuilds `"$family-reviews/$phase/$key"` by hand for the walk (`.cwf/lib/CWF/TaskState.pm` ~1011). `phase_round_records` spells `"$family-reviews"` and `"$family-reviews/$phase"` again (~1120, ~1125). `round_record_of_wf`'s `report-key-mismatch` regex (~1195) is another spelling of the `<family>-reviews/<phase>/<key>/<lens>.md` tail. That tail already exists as a regex in the same file, in the post-cutover report-pointer check (~3169, built from `$RUN_KEY_ATOM`/`@REVIEW_FAMILIES`). Fix: have `preserved_run_path` return the task-relative part, or add a relative variant, and use it for the walks. Lift the tail regex into one `qr` that both the pointer check and `round_record_of_wf` interpolate.

2. **The round grammar's writer and reader sit in different modules and repeat their validation (R2).** `ReportPreserve::compose_round` writes the grammar, while `TaskState::_round_parse` reads it. `compose_round` already does `require CWF::TaskState` for `round_phase`. Both respell `[0-9a-f]{40}` (start/end) and `[0-9a-f]{64}` (masked). `$REV_RE` (Common:793) is exactly the first of these. Common's new `$MASKED_RE` is a `my`, so neither caller can reuse it. The run-marker code sets the precedent: "writer's half of the grammar, in the same file as the parser, so the two cannot drift" (`run_marker_text`/`parse_run_marker`). Fix: move `compose_round` into `TaskState` beside `_round_parse`, use `$REV_RE`, and export `$MASKED_RE`.

3. **The changeset artefact now has two context-block record readers, and the window grammar has three spellings.** `Common::window_record_of` (new) and `breach_window_of` in `cwf-record-code-review-disposition` (~322) have the same shape: `read_context_block`, an anchored line grep, then duplicate → unterminated → none in that order. The new `window_record_end` repeats `breach_window_of`'s `usage_exit` ladder almost line for line. The grammar `window <40hex> phase [a-j] production N cap N files N` is spelled in `TaskState::$WINDOW_PREFIX`, in Common's `$WINDOW_RECORD_RE`, and in the breach regex. Fix: one Common reader parameterised by record tag, e.g. `context_record_of($path, 'breach'|'window-record')`, with the shared window prefix exported once. The script then keeps a single refusal ladder.

4. **The artefact path gets another spelling.** `round_fields` in `review-report-preserve` (~533) builds `"$scratch/security-review-changeset-$phase.out"`. `preserved_run_dir` already forms that same path for `_over_cap_of` (ReportPreserve:149), from the same `$run`, and the path is also spelled in `security-review-changeset` and `security-review-classify`. Fix: store it as `$run{artefact}` in `preserved_run_dir` and read it in `round_fields`. That costs nothing and means no new spelling.

5. **Locating the plan block now has three copies.** The `level == 2 && title =~ /\APlan Review\b/` grep appears in the existing `_last_plan_review_range` and again in the new `exec_run_key_get` and `review_record_masked`. The new copies also drop `_last_plan_review_range`'s handling of a level-1 heading inside the block, so the three disagree on where a block ends. Fix: one `_plan_review_spans($lines, $fence)` that returns every span, with `_last_plan_review_range` taking the last one.

6. **Small wrapper duplication in `ReportPreserve`.** `preserve_round`'s `eval { _in_run_dir(... _write_once ...) }` plus the `write-failed`/`allocation-failed` mapping repeats `preserve_lens` (lines 225–233). Both could call one `_write_in_run($run, $dest, $blob, $why)`. `_round_anchor` in TaskState also re-derives the root-relative path that `preserved_run_dir` computes (ReportPreserve:174–175).

7. **Test fixtures.**
   - Three separate changeset-artefact builders are added: `artefact` in `t/cwf-record-code-review-disposition.t`, `window_artefact` in `t/review-report-preserve.t`, and `artefact` in `t/run-marker-contract.t`. That meets the Rule of Three, so one builder in `t/lib/CWFTest/Fixtures.pm` is warranted.
   - `t/task-state.t` adds `spew_raw`, which duplicates `CWFTest::Fixtures::write_file`. That function writes raw, returns the path, and the file already imports from Fixtures.
   - The TC-2.8 subtest in `t/closure-gate.t` inlines a `$git` closure and the repo set-up even though the same file already has `git_in` and `make_repo` (~1128–1160).

8. **Docs, low priority.** The "Name the round in the same write" paragraph is copied word for word into both `.claude/skills/cwf-implementation-exec/SKILL.md` and `.claude/skills/cwf-testing-exec/SKILL.md`, and restated in `.cwf/docs/skills/security-review.md` § "The exec wf file names its round". This follows the existing pattern of the neighbouring "two lines are separate" paragraph, but it is a third copy of a format contract that the parser enforces.

```cwf-review
state: findings
summary: round-file layout and window/artefact grammars gain new hand spellings beside their shared homes; round writer and reader split across modules; three duplicate test artefact builders
```