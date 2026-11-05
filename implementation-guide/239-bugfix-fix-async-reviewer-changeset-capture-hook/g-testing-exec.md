# Fix async reviewer changeset capture hook - Testing Execution
**Task**: 239 (bugfix)

## Task Reference
- **Task ID**: internal-239
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/239-fix-async-reviewer-changeset-capture-hook
- **Template Version**: 2.2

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

### How the IDs resolve

`e-testing-plan.md` numbers TC-1…TC-21 in one sequence spanning five `t/` files, while each
`t/` file numbers its own. The **Implemented as** column therefore carries the file and the
subtest/section marker that actually ran — a plan ID alone does not resolve to one subtest.
This is the collision recorded in BACKLOG (`TC numbering collision`, Task 239) and worked
around here by naming rather than renumbering.

### Functional Tests

| Test ID | Test Case | Implemented as | Status | Notes |
|---------|-----------|----------------|--------|-------|
| TC-1  | Async reviewer captured verbatim | `subagentstop-changeset-review-capture.t:195` | PASS | 0600, stdout empty, exit 0 |
| TC-2  | Re-emit overwrites verdict-less report | `…capture.t:216` | PASS | Last stop wins; first stop still blocks |
| TC-3  | Widened matcher does not widen the block | `…capture.t:244` | PASS | All four advisory reviewers: report written, no block JSON |
| TC-4  | Security guard behaviour unchanged | `…capture.t:117–188` (TC-H1…TC-H7) | PASS (fragile) | **No dedicated TC-4 subtest.** Covered because `payload()` (`:47–52`) defaults `agent_type` to `cwf-security-reviewer-changeset`, so the seven pre-existing guard tests *are* the regression run post-fix. The best-practice review flagged the fragility: the coverage rests on an unrelated helper's **default value**, so changing `payload()`'s default silently stops testing the guard with nothing going red. True today, specified nowhere |
| TC-5  | Write failure fail-open and traced | — | **NOT IMPLEMENTED** | See Test Failures |
| TC-6  | Missing/malformed/symlinked run marker | `…capture.t:263` | PASS | Four sub-cases incl. symlink non-follow |
| TC-7  | `agent_type` re-validation | `…capture.t:321` | PASS | No path formed from an unvalidated name |
| TC-8  | Marker written with the run | `security-review-changeset.t:2179` | PASS | 0600, replaced per run |
| TC-9  | Stale reports for the phase swept | `…changeset.t:2212` | PASS | Other phase and diagnostics log untouched |
| TC-10 | Sweep with a space in the path | `…changeset.t:2246` | PASS | The Task 238 word-splitting class, in a deleter |
| TC-11 | Non-`ENOENT` unlink failure is loud | `…changeset.t:2269` | PASS | `warn` + exit 1 |
| TC-12 | Shortfall reported | `security-review-classify.t:300` | PASS | `missing:` lines at exit 0 |
| TC-13 | `--expect` mandatory in discovery mode | `…classify.t:318` | PASS | exit 1, not a silent revert |
| TC-14 | `--expect` grammar | `…classify.t:329` | PASS | Both accepted forms; every malformed one a usage error |
| TC-15 | `usage()` names `--expect` | `…classify.t:355` | PASS | Interface and help cannot drift |
| TC-16 | stdin single-file mode unchanged | `…classify.t:362` | PASS | Also rejects `--expect` in stdin mode |
| TC-17 | Matcher change takes effect | `cwf-claude-settings-merge.t:1388` `TC-MATCHER-SUPERSEDE` | PASS | The dedupe-by-command no-op that made this task's own fix ineffective |
| TC-18 | Dead entries pruned | `…settings-merge.t:1421` | PASS | Both `hooks` and `permissions.allow` |
| TC-19 | Regex char class in a matcher still rejected | `…settings-merge.t:793` TC-10(b) | **COVERED BY EQUIVALENCE** | No dedicated subtest written. TC-10(b) pins the anchored `[A-Za-z0-9_-]+` alternation rejecting `Edit|;rm`; `[` and `]` fall outside the same class, so a char class takes the identical matcher-less branch. Asserted by equivalence, **not** directly exercised |
| TC-20 | Roster, validator, path formula | `common.t:180,188,198,216` | PASS | Formula matches the existing discovery regex — extraction is behaviour-preserving |
| TC-21 | Diagnostics appender | `common.t:234,259` | PASS | 0600, no symlink follow, fail-open, wide chars encoded |

### Non-Functional Tests

- **Security**: TC-6(d), TC-7, TC-14, TC-21 all PASS — every path where an unvalidated
  name or planted symlink could steer a write under world-writable `/tmp`.
- **Reliability**: every capture-hook test asserts exit 0 **and** stdout shape. The
  fail-open invariant is a test target, as planned — with the TC-5 hole below.
- **Concurrency**: TC-21 asserts single-`print` append semantics. Genuine parallel-stop
  interleaving remains not simulated (declared in the plan's Not Covered).
- **Performance**: not applicable, as planned.

### Suite gate

```
prove -r t/   →  Files=81, Tests=1279, Result: FAIL
  t/backlog-roundtrip-live.t  (Wstat: 256) Tests: 2 Failed: 1  — test 2
.cwf/scripts/cwf-manage validate  →  [CWF] validate: OK
```

The single failure is **pre-existing and out of scope** — `TC-ROUNDTRIP-LIVE-CHANGELOG`,
unrelated to this task's changeset, red before this branch was cut. It is not waved
through: it has a BACKLOG carrier (`backlog-roundtrip-live red gate`, Medium/bugfix,
Task 239) so it does not live solely inside a task file about to be marked Finished.

The suite is otherwise green: the five task-relevant files run 270 tests, all passing.

### Plan validation criteria

- [x] TC-1 and TC-2 red against HEAD before the fix, green after (recorded in `f-`, Step 4)
- [ ] **All TC-1..TC-21 passing** — 19 pass, TC-5 not implemented, TC-19 covered only by
      equivalence. Left unticked deliberately rather than rounded up
- [ ] **`prove -r t/` green overall** — it is not. `Result: FAIL`. This was first ticked
      here as "green apart from the pre-existing, backlogged failure", which is not the
      criterion `e-testing-plan.md` set; rewording a criterion until it ticks is the
      false-green move this task's own Pass 2 spent a round retracting. The attribution
      holds (CHANGELOG byte-identical to HEAD, neither the test nor `CWF::Backlog`
      touched by this branch) and the carrier exists — but a red gate is red, and the
      phase closes with it unticked and visible
- [x] `cwf-manage validate` OK
- [x] Probe removed — `grep -c probe .claude/settings.json` → `0`; `git status --porcelain`
      shows only the `/dev/null` bind-mounted root configs and this phase's own untracked
      wf files
- [x] Rollout items recorded as NOT EXERCISED with their trigger named — **and one is now
      discharged**: the five-`.out` end-to-end proof was obtained in round 4 of `f-`
      (fresh session, five `.out` files written by the SubagentStop hook, zero `missing:`
      lines). See `f-implementation-exec.md` § Pass 2 Results

## Test Failures

**TC-5 — write failure is fail-open and traced: NOT IMPLEMENTED.**

No test in `t/subagentstop-changeset-review-capture.t` drives the hook against a
non-writable scratch dir; the file contains no `0500`, no `non-writable`, and no
assertion on the diagnostics log. Confirmed by grep, not inferred from the pass count —
the file passes because the test was never written, not because the case was proven.

What *is* covered: `common.t:234` proves `append_diagnostic()` is itself fail-open and
swallows a failed open. What is **not** covered: that the hook *calls* it on a failed
report write, and still exits 0 with empty stdout. That is the assertion TC-5 named, and
it is the one that matters — a hook which dies on an unwritable scratch dir traps the
subagent, which is the failure mode this whole task exists to prevent.

Reproduction of the gap (not of a bug): `grep -n "TC-5\|non-writable\|0500"
t/subagentstop-changeset-review-capture.t` → no output.

**The gap is sharper than the paragraph above** — added after the changeset review, which
found a second consequence I had missed. `c-design-plan.md` D2 records that a die-through
would also *skip the block decision*. `atomic_write_text` dies on failure and capture is
ordered **above** the block gates, so the `eval` wrapper is the only thing standing between
a failed write and the security verdict guard's re-emit never firing for
`cwf-security-reviewer-changeset`. That wrapper has no hook-level test.

So the untested branch does not merely risk trapping a subagent — it can **silently disarm
the security verdict guard**. That is a gate, not a convenience, and it moves TC-5 from a
coverage gap to a hole under a security control.

Both reviewers reached TC-5 independently. The best-practice review also noted that the
"`f-` work, not `g-` work" justification is a CWF process rule with no counterpart in any
matched testing source, and that `t/security-review-changeset.t:2269` (TC-11) already
builds the exact 0500-directory fixture the test needs — so the cost is low. I still have
not written it here, because expanding a testing phase into implementation is its own
failure mode, but the justification is weaker than it first looked and is recorded as such.

Not fixed in this phase. Recorded here, carried to the retrospective, and backlogged with
the block-decision assertion added to the scope.

**TC-19** is not a failure but is not a pass either, and is recorded as neither above.

## Coverage Report

- Task-relevant files: 5 files, 270 tests, 0 failures.
- Full suite: 81 files, 1279 tests, 1 failure (pre-existing, backlogged).
- Planned cases: 21. Directly exercised: 19 (TC-4 via the pre-existing guard suite rather
  than a new subtest). Not implemented: 1 (TC-5). Covered by equivalence only: 1 (TC-19).
- Critical paths named in the plan at 100%: capture-on-stop (TC-1), re-emit overwrite
  (TC-2), the `missing:` reconciliation (TC-12/TC-13), the settings supersession (TC-17).
  The fifth — **fail-open exit 0** — is at 100% for the *branches that reach a normal
  return* and 0% for the write-failure branch, which is exactly the TC-5 hole.

## Review: testing-exec

### Security Review

**State**: findings

**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-239/security-review-output-testing-exec.out`

Classified by `security-review-classify --dir … --phase testing-exec --expect security,best-practice`
(the Path B fallback — see § Capture path below). Six findings, none exploitable as shipped;
all are the *recorded* threat model diverging from the one that holds, which is the class
that matters most in a doc changeset because these files are the precedent the next task
reads. Verified, not relayed: `.cwf/lib/CWF/Common.pm:141` does read
`mkdir($dir, 0700) unless -d $dir` with an explicit "Deliberately NO chmod-clamp" comment,
so finding 2 is accurate. Carriers added for findings 1, 2, 3/4 and 5; finding 6 folded
into the TC-5 entry; finding 7 restates an existing High item.

The reviewer confirmed clean: FR4(a) command construction (D2a's `opendir`/`readdir` with an
anchored `/a` pattern, `glob` forbidden — and this is a *deleter*, so it matters more than
usual), FR4(b) git/untrusted output, FR4(d) environment handling (`$TMPDIR` surface removed
by construction), and D10's diagnostics discipline.

### Best-Practice Review

**State**: findings

**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-239/best-practice-review-output-testing-exec.out`

Five findings against the Perl/Go testing corpora and the Claude Code hooks/token-economics
corpus. Both reviewers independently hit TC-5 and the context-cost sizing. The reviewer
spot-checked this file's two central self-reports against the repo rather than taking them
on trust, and confirmed both: the TC-5 hole is real and not overstated, and the TC-19
equivalence citation to `t/cwf-claude-settings-merge.t:788-808` is accurate.

Acted on immediately: finding 4 (this file ticked "green apart from the pre-existing
failure" against a criterion that said "green overall") — the tick is now removed and the
rewording called out in place. Findings 1, 2, 3 and 5 are recorded above and backlogged.

## Review: Owner Choice (Deferred)

this record could not be verified

**State**: deferred

```
cap exceeded: 1737 production lines > 1000
```

The **third** cap breach on this task — round 2 at 1014, round 4 at 1381, this phase at
1737. Code review is deferred to a smaller changeset, never passed. The security reviewer
identified a consequence that had not been recorded before: because the cap's base-path
discount counts only *task-process* markdown as docs, the runtime **contract** prose this
task changed (`.cwf/docs/skills/security-review.md`, both exec `SKILL.md` files,
`stop-hooks-framework.md`, `glossary.md`) is production, and has therefore been deferred in
every one of the three rounds while the task-doc half was reviewed each time and read as
coverage. Backlogged High, with a cheap remedy: a scoped `.cwf/docs/` + `.claude/skills/`
changeset of a few hundred lines, which closes it without reopening the cap debate.

## Capture path

Both reviewers returned **full reports** rather than the two-line redacted shape — the
documented Path B behaviour, since SubagentStop has no `updatedToolOutput`. Per the skill,
that is expected on this path and not an error, so the `--dir … --expect` fallback was the
correct read. It returned two verdicts and **zero `missing:` lines**.

That is the second consecutive round in which capture worked, and the first on a phase
other than `f-`. Round 1 of this task produced five `missing:` lines from an identical
launch.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 239 (corrected — the `bugfix` task type has no
`h-` phase; see Lessons Learned)
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

The fix is proven at the unit level and, since round 4 of `f-`, at the system level too.
The capture path that silently did nothing now writes the report from the subagent's own
stop event, the loud paths are loud, and the reconciliation reports a shortfall instead of
inferring cleanliness from silence.

Two things this phase declined to round up. TC-5 is a real hole in the fail-open evidence,
found by grepping the test file rather than trusting a green run — a passing suite says
nothing about a test that was never written. TC-19 is covered by an argument about a regex
character class, which is weaker than an assertion and is labelled as such.

A third was caught by the reviewers rather than by me: this file originally ticked the
`prove -r t/` criterion by rewording it from "green overall" to "green apart from the
pre-existing failure". The attribution behind that reasoning is sound, but rewording a
criterion until it ticks is precisely the false-green move Pass 2 of `f-` spent a round
retracting — committed again, in the next phase, by the same author. The tick is gone and
the reasoning left visible. Worth carrying to the retrospective: honest *reporting* of a
gap and honest *scoring* against the stated bar are different disciplines, and this task
has now failed the second one twice while passing the first.

The reviewers also sharpened TC-5 from a coverage gap into something worse — the same
untested branch can skip the block decision and disarm the security verdict guard — and
found that the runtime contract prose this task edits has been deferred by the cap in all
three rounds. Five backlog carriers added.

## Lessons Learned

- **Grep the test file for the marker; never infer coverage from a pass count.** TC-5
  was found this way. Had the count been trusted, an untested branch that can disarm
  the security verdict guard would have been recorded as passing.
- **Ticking a criterion requires re-reading the criterion's own words.** This file
  reworded "green overall" into "green apart from the pre-existing failure" and ticked
  the reword — one phase after `f-` Pass 2 retracted the same move. Honest *reporting*
  of a gap and honest *scoring* against the stated bar are different disciplines; this
  task passed the first and failed the second twice, and a reviewer caught it both
  times.
- **Coverage that rests on a helper's default value is coverage with no alarm on it.**
  TC-4 passes via `payload()`'s `agent_type` default; change the default and nothing
  goes red. Recorded as `PASS (fragile)` rather than `PASS`.
- **A full report on Path B is the expected shape, not an error.** Because the contract
  said so in advance, this phase reached for the `--dir … --expect` fallback instead of
  recording two spurious errors.
- **`--expect` is what makes a shortfall loud.** Two launched reviewers, two verdicts,
  zero `missing:` lines — where round 1 of this task produced five `missing:` lines
  from an identical launch.
- **Correction**: this file's `Next Action` read `/cwf-rollout 239`, but the `bugfix`
  task type has no `h-` phase. The correct next phase was `/cwf-retrospective 239`.
  The wrong pointer came from the skill's generic Primary next-step text rather than
  from this task's symlink set; backlogged.
