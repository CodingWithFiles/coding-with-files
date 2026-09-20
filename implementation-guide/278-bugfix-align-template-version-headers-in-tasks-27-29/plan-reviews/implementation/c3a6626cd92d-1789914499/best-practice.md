<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Plan type: implementation   Task: 278
     Plan revision: c3a6626cd92dcfb355dd779958f87c0e183ec866   Run key: c3a6626cd92d-1789914499
     Over cap: n/a
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

Both applied.

- **1. The prescribed plan count cannot match the prescribed assertions, and it is
  hard-coded.** Applied, taking your recommended resolution: S7's `plan` is deleted and
  the subtest closes with `done_testing;`. Your analysis went one step past robustness's
  independent count of the same 17 — that **no** multiplier of `@CASES` is correct,
  because the per-case count is asymmetric across the firing and silent directions — and
  that is what settled it against simply writing `3 * 3 + 2 * 4`. Step 4 now states the
  inventory per direction and says explicitly that the existing `detect_format` return
  assertion is retained, which you correctly identified as left to inference.
  - The related ambiguity is closed too: step 2 no longer calls `warnings_from`
    "existing". It says to define a local one, notes it cannot be called (file-scoped in
    `t/workflowfiles-v21.t`, not exported, not in `t/lib/CWFTest/`), and says to capture
    `detect_format`'s return separately since the wrapper discards it.
- **2. An undefined `…` in five supposedly-literal commands, expanding to a doubled
  leaf.** Applied. Every path in the steps is now written in full, including the two in
  the standing rule's trigger and rollback — which you singled out as the command most
  likely to be run under pressure, and which had been carrying the abbreviation despite
  the Literals block opening by forbidding exactly that. The Literals block now states
  that no `…` is used and why. `<3dirs>` remains the only abbreviation and is defined.
  This is a regression: the previous implementation round fixed a `<scratch>` placeholder
  that doubled the same leaf, and the `…` form reintroduced it.

**On `Test2::V0`**: noted, and your reading is the one that holds. The design-round
best-practice report cited § 230 for "`Test2::V0` for new files"; you point out § 230 also
says `Test::More` "remains correct for existing suites and where you want zero new deps
(it is core)". So the corpus and the project constraint never actually conflicted — the
conflict was manufactured by quoting half the guideline. `c-` D5 is corrected at source.

**Capture note**: this file's body was restored from this run's own agent transcript. The
capture hook stored the reviewer's trailing acknowledgement ("Report delivered.", 17
bytes) in place of the report; the header above, its run attribution and the run key are
the helper's own and were not touched. **All five** lenses in this round were affected.
See BACKLOG, "the review capture hook stores a reviewer's post-hand-back acknowledgement
instead of its report" (Very High).

## Best-practice review — implementation plan, task 278

**Sources.** All five entries in `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278/best-practice-context-plan.out` were enumerable and readable, so this assessment is complete rather than curtailed. From the `claude-code` set I read the implementation-tier documents (`prompt-engineering-implementation.md`, `workflow-patterns-implementation.md`, `context-management-implementation.md`), `coding-best-practices.md`, `prompt-engineering-requirements.md`, `security-requirements.md`, and the `explainers/session-token-economics.md`. From the `perl` set I read `testing-debugging.md` — the only language document that binds a plan whose sole code touch is a test edit. The `golang` and `postgres` sets carry no applicable guidance (no Go, no SQL, no claim made in either domain).

**Predecessor state.** The prior round's report for this lens (`.../plan-reviews/implementation/47c72bd1d33f-1789908941/best-practice.md`) carries the correct marker for best-practice/implementation/278 but holds only a hand-back acknowledgement — no findings, no verdict block. So I have no round-1 implementation findings for this lens to check against and assessed the file from scratch. The design-phase report for this lens is intact; both its findings concerned `c-design-plan.md` and neither recurs here. Its "one thing not taken" — the false `Test2::V0`-for-new-files claim — is now explicitly and correctly retired in this file's `## Test Coverage`, and that retirement is right: `/home/matt/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md` § 230 itself says `Test::More` "remains correct for existing suites and where you want zero new deps (it is core)", so there was never a conflict to resolve once the project's core-modules-only constraint is in view.

**The worktree change this round** is a single added `Review Anchor` line; the substantive revision is in the two commits since `86950af3`.

**What I verified rather than took on trust.** Every code citation in the plan resolves and says what the plan says it says: `warnings_from` at `t/workflowfiles-v21.t:23`, `plan tests => 2 * @CASES + 2` at `:74`, S7's `local $SIG{__WARN__} = sub { };` at `t/task-reference-template-version.t:95`, `@CASES` at `:33-55`, the header comment at `:3-14`, the five `warn` calls and the `!$warned_mismatch{$full_path}++` memo at `.cwf/lib/CWF/TaskPath.pm:645-651`. `detect_format` takes `$full_path` as passed and does not canonicalise it, so building the expected first line from the per-case `$dir` (step 4) is correct. The step-1 per-case warning predicate is right against the fixture bodies: S7 writes `a-plan.md`, so `$file_version` is `2.0` and cases 1, 2 and 5 mismatch while 3, 4, 6 and 7 do not. I also confirmed the counts in step 14 independently: 24 files under the three directories carry an anchored `Template Version` header, 18 at `2.0` and 6 at `2.1` (the `f-` and `g-` files of each task), exactly as the plan asserts.

**What is consistent with the applicable best practices.** The verification story is the strongest part of the file and discharges `prompt-engineering-requirements.md` § "Verification is the Highest-Leverage Practice" and its Trust-then-Verify Gap properly: every acceptance criterion maps to a named step, the criteria are satisfiable as written, and step 6's inverted-expectation run is the right substitute for `testing-debugging.md` § 234's "fail before you fix" where the fixtures are independent of the subject. Step 4's refusal to pin the wording of the three advisory warns while still asserting the full list length is a good reading of § 232 — it articulates what correct failure looks like without converting a reword into a test failure. Step 13's use of a baseline-anchored diff rather than a bare one, and step 16's distinction between the bare and two-dot forms either side of the commit, both close checks that could not fail. The command discipline is well aligned with `session-token-economics.md` § "The Command Output Threshold": redirecting `prove` output rather than letting a passing suite's lines ride every remaining turn is exactly the sub-threshold case that document names, and step 9's refusal to dump a whole historical file into the transcript in favour of one byte-rendered line is the same instinct applied to diagnosis. Step 15's "do not fix the two `2.0`-pinned helpers" holds the line `security-requirements.md` cares about — the failure signal stays visible rather than being quieted.

Two findings.

**1. The prescribed subtest plan count cannot match the assertions the same steps prescribe, and the count is hard-coded.**

What the plan does: step 3 changes S7's `plan tests => scalar @CASES` to `plan tests => 2 * @CASES`. Steps 1–4 then prescribe the assertion set. But count them against the existing subtest body: S7 today carries one assertion per case, `is(CWF::TaskPath::detect_format($dir), $want // '2.0', ...)`, and nothing in steps 1–4 retires it — `## Files to Modify` says S7 is "amended", and dropping that assertion would discard the thing S7 exists to prove. Step 4 then adds two more for a firing case (the list length is `5`, and `$warnings[0]` matches the identifying line) and one for a silent case (the list length is `0`; there is no `$warnings[0]` to match). That is three assertions for cases 1, 2 and 5 and two for cases 3, 4, 6 and 7 — seventeen, not fourteen. No single multiplier of `@CASES` is correct, because the per-case count is asymmetric across the firing and silent directions. An executor following the steps literally gets a plan/actual mismatch and a failing subtest; an executor reconciling it silently will most likely drop the `$warnings[0]` match or the retained return-value assertion, and either loss is invisible afterwards.

This conflicts with `/home/matt/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md` § 230–231, whose note on both guidelines is "End with `done_testing;` rather than hard-coding a plan count unless the count is a meaningful assertion". The count here is not meaningful — it is asserting a uniformity the assertion set does not have — and it is precisely the cost that note warns about. It also sits badly with § 232's requirement to articulate what correct failure looks like: the plan articulates it for the warning, then pins a count that makes the articulation unimplementable.

Fix: state the assertion inventory explicitly and per direction — for each case, the `detect_format` return value plus the warning-list length, and additionally the first-line match for the three firing cases — and make the plan match it (`3 * 3 + 2 * 4`, or a running counter, or drop the subtest's `plan` and close it with `done_testing`, which is what § 230 recommends when the count is not itself an assertion). Whichever is chosen, say in the step whether the existing `is(detect_format(...))` is retained, because the count depends on it and the plan currently leaves it to inference.

A related ambiguity in the same steps, cheap to close while you are there: step 2 says to use "the **existing** `warnings_from` helper", but that helper is a file-scoped `sub` in `t/workflowfiles-v21.t` and is neither exported nor in `t/lib/CWFTest/`, so it cannot be used — only copied, which the step's next sentence does say. It also returns the warning list and discards the code's return value, so a verbatim copy does not by itself let step 4 assert `detect_format`'s return. Saying "define a local `warnings_from` in `t/task-reference-template-version.t`, and capture the return value separately" removes both readings.

**2. An undefined `…` abbreviation appears inside five commands the plan declares are to be executed literally, and it expands to a path that doubles the task-278 leaf.**

What the plan does: `## Literals used throughout` opens with "No placeholders: a step is read and executed literally, and a rollback command whose operand must be re-derived is the worst place for that", then defines the **Scratch leaf** as `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-278` — a path already ending in `task-278`. Its own two sub-bullets, and then steps 7, 11, 17 and 19, write the artefact locations as `…/task-278/baseline/` and `…/task-278/after/`. Taking `…` to stand for the thing the bullet just defined yields `.../task-278/task-278/after/`; taking it to stand for the parent directory yields the intended path. The notation is never defined, unlike `<3dirs>`, which is. The inconsistency is visible within the file: steps 6 and 10 write the full literal path, steps 7, 11, 17 and 19 do not, and step 10 creates `.../task-278/after` while step 11 writes into `…/task-278/after/`.

This conflicts with `/home/matt/analysis/claude-code-best-practice/explainers/session-token-economics.md` § "Audience and Purpose Are Separate Axes", whose instructive row optimises for "Unambiguity, actionability" with "Ambiguity" named as the failure mode, and with `prompt-engineering-implementation.md` § "Specificity Removes Search Turns", whose whole point is that an under-specified operand is paid for in re-derivation at execution time. A `d-` plan is instructive text read by the exec phase, and a literal `…` character in a shell command is not executable, so every one of these steps requires the executor to reconstruct a path — the exact re-derivation the file's own opening sentence forbids, and the same class of defect as the `<3dirs>` inside the rollback command the plan itself names as the worst place for it.

Fix: either write the full literal path in all nine command sites, or define `…` in the Literals block the way `<3dirs>` is defined and correct the leaf so the expansion does not double `task-278` — for instance define the scratch **parent** as `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files` and keep `task-278/...` in the steps. The rollback in `## Standing rule` is the command most likely to be run under pressure, so it is the one that should carry no abbreviation at all.

```cwf-review
state: findings
summary: the prescribed 2-per-case test plan count disagrees with the 2-or-3 assertions the same steps prescribe, and an undefined ellipsis abbreviation in five supposedly-literal commands doubles the scratch leaf
```
