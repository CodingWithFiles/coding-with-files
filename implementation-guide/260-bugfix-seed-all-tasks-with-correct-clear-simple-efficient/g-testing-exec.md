# Seed all tasks with correct/clear/simple/efficient - Testing Execution
**Task**: 260 (bugfix)

## Task Reference
- **Task ID**: internal-260
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/260-seed-all-tasks-with-correct-clear-simple-efficient
- **Template Version**: 2.2
- **Reviewers launched**: security,best-practice

## Goal
Execute the tests defined in e-testing-plan.md and verify implementation from d-implementation-plan.md.

## Execution Checklist
- [x] Read e-testing-plan.md and d-implementation-plan.md thoroughly
- [x] Verify test environment ready
- [x] Execute test cases sequentially
- [x] Record pass/fail for each test
- [x] Document failures with reproduction steps
- [x] Update status to "Testing" when in progress, "Finished" when all pass

## Test Results

Suite baseline: `prove -r t/` — **91 files, 1551 tests, all successful**, against 1513
tests at the start of the task. Net +38 assertions across five files, one of them new.
`cwf-manage validate`: **OK**.

**Run twice.** The first pass covered TC-1…TC-14 as planned and was green. The
`f-` phase changeset review then found four defects in code this task had written, so
the tests below were re-run after each fix, and **two cases were added that the plan did
not have** — TC-K and TC-L, both regressions for defects the review surfaced. A test
plan cannot anticipate the defects a review will find; recording them here rather than
retrofitting them into `e-` keeps the plan honest about what it foresaw.

### Functional Tests

| Test ID | Test Case | Expected | Actual | Status | Notes |
|---------|-----------|----------|--------|--------|-------|
| TC-1 | The four are defined in exactly one shipped file, byte-identical to the contract | One file; extraction `diff` clean | `diff` against the contract scratch file returned no output | PASS | Verified by extraction and `diff`, never by eye — a silently paraphrased R2/R3 is exactly what an eyeball check misses |
| TC-2 | The block preserves the user's wording, including US spelling | "optimize"/"optimization" survive | Present verbatim in the convention and in every generated b-file | PASS | Carried by TC-1's byte comparison rather than asserted separately |
| TC-3 | The copier splices the block into a real bugfix task | b-file section byte-identical to the convention's | Identical | PASS | Exercised through the real `task-workflow create`, not a hand-authored file |
| TC-3b | All five task types resolve to the same source | Five symlinks, one pool file, `R1`–`R4` in each generated b-file | All five resolve to `../pool/b-requirements-plan.md.template`; per-type `diff` clean for all five | PASS | Run from a script over scratch destinations: no branch, no task-stack push, nothing under `implementation-guide/` |
| TC-4 | `FR4` still means only the security threat categories | No `FR4` reused for anything else | Three hits, all the threat model (`security-review.md`, `best-practice-review.md`, the security agent) | PASS | `R` is a separate namespace and no file collides with it |
| TC-5 | The design-priority ordering is subordinated, not duplicated | Three lists retained; one full reconciliation; two one-line clauses | `design.md` carries the reconciliation incl. the Testability/Reversibility residue; the `c-` template and design SKILL carry the clause | PASS | No list deleted, no competing precedence asserted |
| TC-6 | The integrity manifest is clean, and nothing was widened | `validate` OK; every mode equals its captured pre-edit value | 13 recorded files checked: `0400`×5, `0600`×3, `0700`×2, `0500`×1, `0444`×2 — all equal to capture | PASS | `actual & ~recorded == 0` holds for every entry. See Deviations for the one place the plan would have widened |
| TC-7 | The expected-red set is exactly three, and the suite ends green | Named reds only, then green | One file red at Step 4 (six subtests), a second at Step 6, none new; green from Step 7 | PASS-with-deviation | The three-red *set* was right; the plan's implied *timing* was not. See Deviations |
| TC-8 | The new drift gate actually fires | Green before the symlinks, red on a half-landing | Observed green pre-symlink, then red (subtests 17–19) the moment the symlinks led `%WORKFLOW_FILES` | PASS | **The gate was seen gating.** An assertion never observed green proves nothing when it later goes red |
| TC-9 | No file states a per-type step set, phase count or "has no `b-`" claim that is now false | No stale claims | Two prose copies replaced by pointers; the dead `cwf-project.json` block deleted; the only surviving "no b-" string is the new pre-flight comment, which is true | PASS | Four of five `workflow-overview.md` rows were **already wrong** before this task — each recorded individually in `f-` so it is not read as a regression here |
| TC-10 | Task 260's own requirements phase (D6) | b-file produced by the real copier, `R1`–`R4` verbatim, `a-`/`c-`/`d-` untouched | Created into scratch, `diff` clean, b-file copied in alone; `git status` shows `a-`, `c-`, `d-`, `e-` unmodified | PASS | The prohibition against pointing the copier at the task directory held |
| TC-11 | `md_section` returns the right kind for every failure — none silently succeeds | Every error kind reachable and distinct, **including signal death** | 11 subtests in `t/common.t`: success+range, level bound, `--exact` bound, `multiple`, `empty`, `readfail` (absent file), `readfail` (overridden reader), **`readfail` (signal-killed reader)**, normalisation, heading-trim, path | PASS-with-correction | One planned case asserted behaviour that does not exist. **Signal death is tested, not merely decoded** — `e-` asked for this row to be named or explicitly recorded as untestable; it is producible, by pointing the overridable reader at a script that emits a partial section then kills itself |
| TC-12 | The splice aborts loudly, and leaves no task behind | Each abort non-zero, no task directory | 10 subtests in the new `t/template-copier-standing-requirements.t`: anchor absent, convention `nomatch`/`readfail`/`empty`/`multiple`, near-miss headings, `{{}}` survival, no-b-template no-op, fenced-sibling boundary | PASS | Every abort case asserts `!-d $dest` directly — the pre-flight ordering is what makes that true |
| TC-13 | The deviation check fires on a difference and never on a failure it cannot see | Seven dispositions, plus no-substring | 11 assertions in `t/plan-mechanical-check.t` (TC-R1…TC-R11), incl. the instruction-shaped fixture | PASS | All 17 new assertions passed on first run |
| TC-14 | The `SubtaskGate` carve-out lets a finished legacy subtask stay terminal | Legacy shape non-blocking; partial b- still blocks | TC-26 and TC-27 in `t/subtask-gate.t` | PASS | Constructed fixture, as the plan states — this repo has no subtasks at all, confirmed by `git ls-files` |
| **TC-K** | *(not in `e-`)* A gutted anchor body splices, and never half-creates a task | Creation succeeds, splice correct, no uninitialised warning | All three | PASS | **Added at changeset review.** Regression for the defect three lenses found: `'empty'` on the template side carried `undef` line numbers into the splice, which then aborted *inside* the copy loop with `a-task-plan.md` already written |
| **TC-L** | *(not in `e-`)* The em-dash round-trips as one character, not mojibake | `**R1 — Correct**` reads back as U+2014; no double encoding | Both | PASS | **Added at changeset review.** TC-3's byte comparison would pass on a *symmetrically* mangled pair, so this pins the codepoint after decoding — the case that fails when the copier has no encoding layer |
| **TC-M** | *(not in `e-`)* The splice survives with `PERL5OPT` unset | Exit 0, no wide-character warning, em-dash intact | All three, **after a fix** | PASS | **Added at this phase's review.** TC-L passes under the session's `-CDSLA`, which hides a missing declaration; this is the plain-shell case. It **failed first run** and found a further defect — `check_perl5opt`'s own warning carried an em-dash, so the diagnostic about missing UTF-8 support emitted "Wide character in warn" into its own middle |
| **TC-R12** | *(not in `e-`)* The findings report is written as well-formed UTF-8 | No wide-character warning; em-dash intact in the `.out` | Both | PASS | **Added at this phase's review**, and **verified to fail against the reverted fix** before being kept. Asserts on *stderr*, not file content: the mangled write still reads back correctly through a decoding layer, so a content-only check would pass against the unfixed code |

### Non-Functional Tests

- **Performance (NFR1)**: the splice adds two reader invocations per creation run, not
  per file. Full-suite wall clock moved from ~70s to ~75s across the task, and that
  includes a wholly new test file that builds a synthetic repo per subtest — the splice
  itself is not measurable against it. No budget was set and none is breached.
- **Security (NFR4)**: the reader invocation is list-form, `--`-terminated and bounded
  once in `CWF::Common`; the `--` terminator was verified to be load-bearing by
  execution, not assumed. The deviation finding was asserted to contain **no**
  substantive word of an instruction-shaped fixture body. Every hash-recorded file
  edited in the task had its `sha256` refreshed in the same commit and its mode
  restored to capture.
- **Reliability (NFR5)**: signal death is decoded with `POSIX::WIFEXITED` rather than a
  bare `>> 8`, and `t/common.t` covers both process-level failure paths. Every
  standing-requirements abort was asserted to leave no task directory behind.
- **Usability (NFR2)**: every abort message names the resolved file to fix; asserted in
  TC-12 by matching the filename in stderr rather than merely checking a non-zero exit.

## Test Failures

**No test is failing.** Every failure encountered during execution was resolved, and
the four that were genuinely informative are recorded here rather than smoothed away —
three were defects in the *plan's* assertions about the tree, and one was a real defect
in shipped behaviour.

1. **`md_section` produced no line numbers at all** (first run of `t/common.t`). The
   plan specified a tab-separated line prefix; `cwf-markdown-reader:598` emits
   `sprintf("%5d  %s")`. Reproduced by reading the reader's actual output through
   `cat -A`. Fixed by parsing the real format.
2. **The trailing-space heading case asserted behaviour that does not exist.** The plan
   said a trailing space after `## Standing Requirements` in either file is a `nomatch`
   aborting all task creation. The test failed with `got: undef, expected: 'nomatch'`.
   `parse_headings` strips trailing whitespace from every captured title
   (`cwf-markdown-reader:222-224`), so the file side is safe. The test was rewritten to
   pin the behaviour that holds; **the stale comment this author had written into
   `CWF::Common` was corrected too**, after it misled a plan reviewer into a finding.
3. **The section range was off by one** — expected 11, actual 10. The reader trims
   trailing blank lines from a section, so the blank separating it from the next
   heading stays outside the splice range. Better behaviour than assumed; the
   expectation was corrected.
4. **`Wide character in print at ArtefactHelpers.pm line 73`** — a real defect in
   shipped behaviour, found by the new check's **first live run on this task's own
   b-file**. `atomic_write_text` declares `binmode ':raw'`, so its contract is bytes and
   the caller owns the encoding; the em-dash in the new finding text was the first
   non-ASCII character to reach it from this script, and the byte stream written was
   mangled. Fixed by encoding at the callsite. The same gap is latent in **eight** other
   callers and is recorded as a Medium backlog entry rather than swept in silently.

### Found by review, not by the suite

The four above are what *testing* caught. The `f-` changeset review then found four
more that every test in the plan had passed over — recorded here because a testing
record that only lists what the tests found overstates what the tests are worth.

5. **The copier had no encoding layer on either open**, while `md_section` returns
   decoded text containing U+2014. Green under `PERL5OPT=-CDSLA`, which is why nothing
   caught it: without that env the write mangles any non-ASCII `{{description}}`, and
   `plan-mechanical-check` — which decodes both sides — then reports a deviation on that
   task forever. **TC-L** now pins the codepoint; TC-3's byte comparison could not,
   because it would pass on a symmetrically mangled pair.
6. **An empty template anchor carried `undef` line numbers into the splice**, aborting
   inside the copy loop after `a-task-plan.md` was written — the half-created task the
   pre-flight ordering exists to prevent. Reachable by trimming the anchor's placeholder
   comment. **TC-K** is the regression. Three of five lenses found this independently;
   the suite had a case for an empty *convention* and none for an empty *template*, so
   the one disposition the code went out of its way to permit was the untested one.
7. **`find_git_root()` was unguarded in the copier**, which supports non-git trees
   elsewhere in the same file. Not covered because every fixture builds a git repo.
8. **The duplicate probe redirected process-global STDERR**, with a restore path whose
   own failure would silence every later diagnostic. Untestable as written, which is
   itself the argument: it is now `run_quiet`, which redirects in the child.

The pattern across 5–8: each is a **failure of the environment or the boundary**, not of
the logic — no encoding layer, a permitted-but-unexercised branch, a missing repo, a
global handle. Test fixtures normalise exactly those things, which is why the suite was
green through all four.

That same first live run also found a defect in the b-file itself: an explanatory
paragraph written between the block and `## Functional Requirements` had been absorbed
into the block's section, reported as 29 lines against the convention's 21. The
mechanism caught exactly what it was built to catch, on its first use, against its own
author. That is the strongest single piece of evidence in this phase.

## Coverage Report

**Assertions added, not branch coverage.** The table counts subtests; it cannot show
which branches the tests reach, and `Devel::Cover` is non-core so it is out of reach for
this project. The distinction is not pedantic here — the `f-` review found a branch the
code went out of its way to *permit* and that no test exercised, which no count-based
table could have surfaced.

| File | Before | After | Assertions added |
|---|---|---|---|
| `t/common.t` | 24 | 34 | +10 subtests — `md_section`'s full disposition set and `standing_requirements_path` |
| `t/template-copier-standing-requirements.t` | — | 12 | **new file** — the splice, its five aborts, the no-op path, and two review regressions |
| `t/plan-mechanical-check.t` | 45 | 56 | +11 — the deviation check's seven dispositions plus the no-substring assertion |
| `t/subtask-gate.t` | 19 | 21 | +2 — the legacy carve-out and its bound |
| `t/task-type-inference-rubric.t` | 29 | 34 | +5 — the `%WORKFLOW_FILES` ↔ symlinks drift gate, per type |
| **Suite** | **1513** | **1551** | **+38** |

The `t/template-copier-standing-requirements.t` figure includes TC-K and TC-L, added
after the `f-` changeset review; the file shipped with 10 cases and ends with 12.

Coverage of the plan's targets: every one of the three behavioural edits
(`CWF::Common`, `template-copier-v2.1`, `plan-mechanical-check`) has direct tests; both
data edits (`%WORKFLOW_FILES`, `SubtaskGate`) have assertions that fail on their
absence. The one gap the plan named remains: **the three agent-definition and
shared-rules edits are verified textually, not behaviourally**, because agent
definitions are session-cached and are not live in the session that wrote them. That is
`d-`'s stated Known Limit, not a shortfall discovered here.

## Review: testing-exec

### Security Review

**State**: findings

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/changeset-reviews/testing-exec/security.md`

Five findings. The first is the one that mattered, and it was a defect in this task's
own record rather than in its code: **the five review verdicts written into `f-` were
malformed**, as `**State**: findings — \`path\``. `CWF::TaskState`'s capture runs to
end-of-line (`TaskState.pm:882`), so the token became the whole string, matched no
terminal value, and `implementation-exec` read as **unreviewed** with five reports
sitting on disk. Two consequences followed, both visible in this phase: the checkpoint
anchor did not advance, so this changeset was measured from the task baseline — 1121
production lines against a 1000 cap — which is **why this phase's code review is
deferred**. All five are corrected to the two-line shape and `workflow-manager status`
now reads `f-` as Finished at 100%. Findings 4 and 5 are pattern-risk notes recorded for
future audit, not defects: the overridable `$MARKDOWN_READER` global, and the literal
`cwf-review` fences inside the committed preserved reports.

### Best-Practice Review

**State**: findings

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/changeset-reviews/testing-exec/best-practice.md`

Three findings, all about the testing record understating what was verified — and all
three were fixed by **adding the missing tests** rather than by amending the prose:

1. **Signal death was unmentioned**, which `e-` had named in advance as the case to
   record explicitly if it could not be produced. It can: `t/common.t` now points the
   overridable reader at a script that emits a partial section and then kills itself,
   and asserts `readfail` — plus a second assertion that the fixture really dies by
   signal and `$? >> 8` really is 0 for it, so the case cannot pass for the wrong reason.
2. **The `PERL5OPT`-unset half of the encoding fix was unanswered.** TC-M now runs the
   copier with `PERL5OPT` deleted from the child's environment. It **failed on first
   run** and found a further defect: `check_perl5opt`'s own warning contained an
   em-dash, so the diagnostic about missing UTF-8 support emitted "Wide character in
   warn" into the middle of itself. Now ASCII — a warning about missing Unicode support
   must not require Unicode support.
3. **The wide-character defect was fixed with no regression test.** TC-R12 added, and
   **verified to fail against the reverted fix** before being kept. It asserts on
   stderr rather than on file content, deliberately: the mangled write still reads back
   correctly through a decoding layer, so a content-only check would have passed against
   the unfixed code and proved nothing.

Its minor point is also taken: the coverage table counts assertions, not branches, and
is labelled accordingly.

## Review: Owner Choice (Deferred)

this record could not be verified

**State**: deferred

`cap exceeded: 1121 production lines > 1000`

The **docs portion only** was reviewed by both reviewers above; the production-code
portion was **not** reviewed in this phase and is recorded as deferred rather than
passed. Two things bound the exposure, and neither is a substitute for the review:

- The cause is understood and now fixed — the malformed `f-` verdicts left the anchor
  unadvanced, so this window spanned the whole task instead of `g-`'s own work. With the
  anchor correct the window would have been a fraction of this.
- That same code was reviewed in full one phase earlier, by **five** reviewers at
  `implementation-exec`, and every change since is either a fix applied from those
  findings or a test.

## Validation Criteria (from e-testing-plan.md)
- [x] `prove -r t/` fully green — 91 files, 1549 tests
- [x] `cwf-manage validate` clean, and every recorded file's mode equals its capture
- [x] All five `.cwf/templates/*/b-requirements-plan.md.template` resolve to one pool file
- [x] `workflow-manager status 260 --workflow` **lists** the b-file — the criterion that
      fails if `%WORKFLOW_FILES` were not updated alongside the symlinks
- [x] A throwaway task of every type carries `R1`–`R4` verbatim and in order
- [x] The R1 sentence appears in the convention and in b-files, and in no template,
      skill, agent body or shared-rules file
- [x] `cwf-plan-reviewer-misalignment.md`, `alignment-resolve`, `install-manifest.json`
      and `INSTALL.md` unmodified, `sha256` unchanged
- [x] No `**Template Version**` value changed anywhere

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned

- **The most valuable test run was not in the suite.** Every planned test passed;
  the two findings that changed shipped code came from pointing the new check at this
  task's own requirements file. A mechanism used in anger against real content on its
  first day found a defect in that content *and* a latent encoding defect in the
  helper it writes through. Worth doing deliberately on any task that ships a checker:
  run it on yourself before you run it on a fixture.
- **Three of four in-flight failures were the plan being wrong about the tree, not the
  code being wrong about the plan.** Line-prefix format, which side of `--exact` is
  trimmed, and where a section's range ends were all reasoned to at plan time and all
  three were wrong. Each cost one test run to find. The pattern is now recorded twice
  in this task — `d-`'s Known Limits withdrew a false claim of the same shape — which
  suggests the fix is procedural: when a plan asserts a tool's behaviour, the assertion
  belongs in a three-line probe at plan time, not in prose.
- **A wrong comment is a defect with a blast radius.** The stale `--exact` comment in
  `CWF::Common` did not affect behaviour at all, and it still produced a review finding
  from a competent reviewer reasoning correctly. In a hash-recorded module read by
  agents, a comment is closer to an interface than to commentary.
- **A green suite and a reviewed changeset catch disjoint classes of defect.** The
  planned tests found four problems, all in the *logic* — a wrong format, a wrong
  assumption, an off-by-one, an encoding contract. The review found four more, all at
  the *boundary* — a missing encoding layer, a permitted-but-unexercised branch, a
  missing repo, a mutated global handle. Fixtures normalise environments, which is
  exactly why a test suite is blind to that second class. Neither control is a
  substitute for the other, and this phase would have shipped four defects on the
  strength of "all tests pass".
- **The one disposition the code goes out of its way to permit is the one to test.** The
  splice deliberately tolerated `'empty'` on the template side, and that was the branch
  with no case. A carve-out is a claim about behaviour; an untested carve-out is a claim
  nobody checked.
- **Test fixtures are a place duplication hides.** Two of the four encodings of the
  per-type step set lived in `t/`, both legacy-shaped, and one would have made every
  case in its file pass for the wrong reason once the carve-out landed — a control
  quietly validating itself. The suite's greenness would not have told anyone.
