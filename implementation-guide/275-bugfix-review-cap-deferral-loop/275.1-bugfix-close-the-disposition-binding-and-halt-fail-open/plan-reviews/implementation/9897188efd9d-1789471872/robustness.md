<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: implementation   Task: 275.1
     Plan revision: 9897188efd9d268280d17f4c88533e71dcc05474   Run key: 9897188efd9d-1789471872
     Over cap: no
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 fixture builders in bare tempdirs: applied — new S0 moves `disposition_file` and `scratch_wf` under a parseable task directory before any production change; one bare case kept for `<no identity>`.
- 2 incomplete fixture list; window tests: applied — list built by `git grep` in S0, known sites enumerated; window tests always re-sealed, never inverted.
- 3 failure-class precedence: applied — order stated in S1, two combined-case tests.
- 4 cap measured too late: applied — measured on the working tree before the S1–S3 commit; over cap without S4/S5 goes to the halt route and the owner.
- 5 Goal vs order: applied — S2 folded into the S1–S3 commit; Goal reworded.
- 6a window test ordering: applied. 6b validate/chmod in S4: applied.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/d-implementation-plan.md` (implementation). This is the first round on this file. The predecessor report's marker names robustness (design phase). All five of its findings are carried into this plan's steps: state computed after `:1869`, chomp-join, writers refuse on `undef` identity with `rel2abs`, exactly one block and one digest line, idempotent tagging, and the duplicated-section route. I checked the plan against `TaskState.pm` (`closure_refusal` `:1029-1108`, `_judge_round` `:1861-1992`), the callers of the deleted predicates and the fixtures in `t/`. The source histories were not needed.

1. **S1 turns every existing writer test into a refusal, and the plan does not name this (S1, Tests).** `t/task-state.t` `disposition_file` (`:665-669`) writes `f-implementation-exec.md` straight into a bare `tempdir`, and `t/closure-gate.t` `scratch_wf` (`:102-106`) does the same. `_task_num_of_path` cannot parse that directory, so the identity is `undef`. Once "writers refuse on `undef` identity" lands, every `code_review_disposition_set`/`clear` subtest in `t/task-state.t` (`:713-1065`) refuses, and every closure-gate fixture reads `<no identity>`. The plan's "Patterns first" only mentions a dotted-number directory for the task↔subtask case.
   - Fix: add a step that moves both fixture builders under a parseable task directory (as `t/cwf-record-code-review-disposition.t` already does with `create_task_dir`) before the identity refusal lands. Keep one bare-tempdir case as the `<no identity>` test.

2. **The list of unsealed fixtures is incomplete, and each missed one gets triaged under pressure to make `prove` pass (Supporting Changes, S1 triage).** Unsealed disposition fixtures the list leaves out:
   - `t/closure-gate.t` TC-46 (`:676/682`), TC-46b (`:703/721`), and the no-false-refusal matrix (`:1004`). The matrix asserts that every legitimate round closes, and after S1 its `(Deferred)` refuses `disposition-unverified`.
   - `t/task-state.t` `:872-873`, `:940`, `:947`, `:968`.

   `:940` and `:968` assert `why eq '<no window>'`. They are tests about windows, so inverting them to `<no digest>` would silently lose the window coverage.
   - Fix: build the triage list with `git grep` for the heading inside S1 rather than from a fixed list, and add the rule that a window test is re-sealed, never inverted.

3. **D3 has no precedence among failure classes, and tests will assert them (S1).** A record can be both `<no identity>` and `<no digest>` (the bare-tempdir unsealed fixtures), or both `<duplicated>` and `<malformed>`. D3 does not say which `why` wins, but S1's tests and S2's `disposition-unverified` detail both assert a single class.
   - Fix: state the evaluation order in `_disposition_state` (for example: unreadable → duplicated → no identity → no digest → malformed → mismatch) and test one combined case.

4. **The cap check comes too late to act on (S6).** The production count is measured *after* the S1+S3 commit, and the only release valve offered is S4/S5. S1+S3 is the bulk of the change and cannot be split, so if S1+S3 alone exceeds the cap, the valve does not help and the plan has no outcome for it. For a task about the over-cap loop, that is the case most worth stating.
   - Fix: measure against the working tree before committing S1+S3. State that an over-cap result even without S4/S5 goes through the halt route and back to the owner, not through the valve.

5. **The Goal's claim is not met by the chosen order (Goal vs Ordering).** The Goal says "no step leaves a fail-open the next one closes". But the S1+S3 commit still lets `ROUND_PARTIAL` + `(Halted)` close, and only S2 closes that. The fail-open already exists and no closure runs between these commits, so the practical risk is low.
   - Fix: either fold S2 into the S1+S3 commit (it depends only on `_disposition_state`), or reword the Goal to say that S1+S3 leaves the existing halt fail-open for S2.

6. **Some gate and test steps are uneven.**
   - (a) `$WINDOW_RE` `/a` lands in S1, but its test is in S4. That puts an untested change in the S1+S3 commit, against the plan's own test-first rule. Move the Devanagari/fullwidth window test into S1.
   - (b) S2 and S4 re-record hashes but do not run `cwf-manage validate`. S4 also does not restore `status-aggregator-v2.1` to its recorded mode after editing. Add both, as S3 does for the helper.

```cwf-review
state: findings
summary: record identity now requires a parseable task directory, but the test fixture builders write into bare temp dirs, so every existing disposition writer test will refuse; the unsealed-fixture list misses the no-false-refusal matrix and window tests; failure-class precedence is unstated; the cap is measured only after the unsplittable bulk commit
```