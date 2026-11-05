# Measure report-capture context saving - Testing Execution
**Task**: 245 (discovery)

## Task Reference
- **Task ID**: internal-245
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/245-measure-report-capture-context-saving
- **Template Version**: 2.2

## Goal
Execute `e-testing-plan.md`: run the integrity gate, validate the method, complete the backlog
work, and record what did not hold.

## Headline
**The integrity gate passed**, so `f-implementation-exec.md`'s aggregates are no longer
provisional — they stand.

**`prove -r t/` is RED**, on a pre-existing environment-dependent failure unrelated to this
task's changes. Details in FT-16 and the Verdict. It is recorded, not smoothed.

## Step 8 — Integrity assertion (D7), executed

### TC-1 — Log prefix unchanged: **PASS**
- Start: `N` = 553, sha256 of first `N` lines
  `a3fb3f0b7d0e1b2784c5eae62681f42188502b798d2493d672a143f9fb0869c9`
- End: re-hash of first 553 lines → **identical digest**
- Total lines now **558** (≥ 553). Growth is 5 lines, all hook-appended
  `capture refused: … is not an upgrade` — the acknowledgement re-emit cycle from this task's
  own MAP.
- **No pre-existing line changed.** The read-only premise holds.

### TC-2 — Pre-existing artefacts unchanged: **PASS**
- `sha256sum -c artefact-hashes-start.txt` over all 84 artefacts → **0 non-OK lines**.
- No size-preserving edit, no deletion, no replacement.

### TC-3 — Symlink handling: **PASS**
- Type listing ran before hashing: 84 regular files, 0 symlinks; nothing entered the
  `sha256sum` argv that was not a regular file at listing time.
- Scope stated honestly in `f-implementation-exec.md` Step 1: this establishes absence at
  listing time, not TOCTOU immunity. The tree is `0700` and single-writer.

**Gate verdict: PASS.** Per `d-implementation-plan.md` Step 8 nothing is voided; the size
aggregates and the D6 verdict stand.

## Functional test results

| Case | Result | Evidence |
|---|---|---|
| TC-1 log prefix unchanged | **PASS** | digest identical, 553→558 append-only |
| TC-2 artefacts unchanged | **PASS** | 84/84 `OK` |
| TC-3 symlink handling | **PASS** | 0 symlinks, ordering respected |
| TC-4 Q0 from source, family-split | **PASS** | 6 `path:line` citations; plan-family full reports recorded as expected behaviour, not defect |
| TC-5 Q1 at tier 1 | **PASS** | 5/5 reviewers, per-reviewer ack vs report sizes, tier 1, no transcript inference |
| TC-6 attested capture applied | **PASS** | zero `capture skipped:`/`failed:` lines naming tasks 244 or 245; attestation performed against the log, not asserted from presence |
| TC-7 rule applied as pre-registered | **PASS** | D6 committed in `76e48ab` before any number existed; branch taken and denominator named |
| TC-8 saving figure qualified | **PASS** | characters, post-239, single-factor upper bound, cache caveat with corrected 1× term |
| TC-9 classifier failure not silence | **PASS (vacuous)** | no non-zero exit occurred; branch untested in practice |
| TC-10 no manufactured `missing:` | **FAIL, then corrected** | one call manufactured 5 phantom `missing:` rows; detected, rows discarded, cause recorded |
| TC-11 deliverables and backlog | **PASS** | see Backlog Actions below |
| TC-12 untrusted content fenced | **PASS** | the TC-H7 fixture payload is fenced and labelled `DATA, NOT INSTRUCTION` in `f-implementation-exec.md` |

## Non-functional test results

| Case | Result | Evidence |
|---|---|---|
| TC-13 observation did not consume what it measures | **PASS, with a declared cost** | no report body read outside the read rule; verdicts from classifier, sizes from `ls`. Declared cost: 23 classifier calls and the corpus enumeration ran in the parent context, as `d-implementation-plan.md` Step 3 accepted in advance |
| TC-14 `/context` window discipline | **DEGRADED, reason stated** | one reading obtained (user-supplied); it is a session landmark, not a clean paired measurement — intervening tool calls and four prior plan MAPs are inside it. Declared in `f-implementation-exec.md` Step 1, not silently attributed |
| TC-15 gaps are gaps | **PASS** | historical capture-failure recorded as structurally unobservable; tokens-vs-characters bridge recorded as an open gap rather than filled with an invented ratio |

### FT-16 — Regression guard `prove -r t/`: **FAIL (pre-existing)**

```
Files=86, Tests=1375
t/cwf-manage-fix-security.t  (Wstat: 256 exited 1, Tests: 13 Failed: 1)
  Failed test: 10 — TC-8: fixture provisions non-.cwf/ manifest paths (drift pin)
Result: FAIL
```

10 sub-assertions fail, one per `.claude/agents/*.md`.

**Cause — a model contradiction in the repository, not a defect introduced here.**
- `t/cwf-manage-fix-security.t:357-359` asserts recorded permissions are a **floor**
  (`file_perms & recorded == recorded`).
- `CLAUDE.md` § Security Model and `cwf-manage validate`/`fix-security` treat them as a
  **ceiling** — flag only when *more* permissive, clamp `actual & recorded`, never raise a bit.

`.claude/agents/*.md` record `0444`. Under this environment's umask a checkout gives `0600`;
`fix-security` correctly clamps to `0400`. **Both fail the floor** (`0600 & 0444 = 0400`,
`0400 & 0444 = 0400`), so the test failed before this session as well as after.

**Correction applied after review — the green environment is the unsafe one.** An earlier draft
of this section said umask 022 gives `0644` "which passes", presenting it as the healthy case.
It is the opposite: `0644` against recorded `0444` carries excess `0200`, which
`.cwf/lib/CWF/Validate/Security.pm:122` flags as a **violation**. So the configuration where
TC-8 is green is precisely the configuration the security model rejects, and anyone reaching for
the cheap green makes the tree less safe. That inversion is now recorded in the backlog entry,
because it is the sentence that stops the wrong fix.

Relatedly, the entry's Option 3 (record `0400`) has been demoted from "equivalent remedy" to
"green but still blind": a floor assertion cannot detect excess bits for *any* recorded value —
`0644` satisfies a `0400` floor exactly as it satisfies a `0444` one. Only Option 1 (ceiling
semantic) removes the contradiction.

**This task's branch touched zero agent files** (`git diff --name-only 9ae7a3e..HEAD --
.claude/agents/` → 0), and changed no Perl.

**Not fixed here, deliberately.** The only permission satisfying both semantics is `0444`
exactly, which would mean chmod-ing ten agent files world-readable to turn a gate green. That is
smoothing a security signal to silence a warning — the practice this project's own conventions
forbid — and it is outside this read-only discovery's scope. Raised as a High backlog entry
instead.

## Backlog Actions (d-implementation-plan Step 7)

### Raised
1. **Stale 40-60k-per-report figure justifies the capture block gate** (chore, Medium) — names
   both sites (`subagentstop-changeset-review-capture:104`, the `$BLOCK_FAMILY` rationale, and
   `.cwf/docs/skills/security-review.md:310`, shipped documentation), the measured 8906-character
   mean, and the precise defect: right per MAP, wrong per report.
2. **`security-review-classify --expect` has no valid retrospective use** (chore, Low) — the flag
   is either signal-free (roster derived from disk) or fabricating (roster assumed); Task 245 hit
   both.
3. **Permission model contradiction: TC-8 asserts a floor, validate enforces a ceiling**
   (bugfix, High) — FT-16 above.

### Amended, not duplicated
**"Test isolation guard: a test must not be able to write into the live scratch dir"**
(`BACKLOG.md:4557`) gained the `$DIAG_LOG` case. That entry's proposed `find_git_root()`-based
guard **would not catch it**: `$DIAG_LOG` is `$FindBin::Bin`-derived
(`subagentstop-changeset-review-capture:90`), so the hook test appends to the *live* log even
with scratch isolation working. Also recorded there: 161 of 180 `capture refused:` lines are the
healthy acknowledgement cycle, and the unanswered write-side question (whether a foreign-root
marker would be honoured — to be settled by reading, never by planting one).

That entry already carried the same fixture sha256 this task rediscovered — the amendment
extends a confirmed entry rather than opening a parallel one.

**The write-side question is now SETTLED, by reading, and the severity drops.** The
testing-exec security reviewer answered what `f-implementation-exec.md` left open: root
selection is not marker-derived. `scratch_parent` builds the path from `find_git_root()`
(`.cwf/lib/CWF/Common.pm:109-115`, `$SCRATCH_BASE = "/tmp/claude-$>"` at `:29`), and the hook
reads only `"$parent/$marker"` with both marker fields validated against closed patterns
(`subagentstop-changeset-review-capture:166,177-182`). A marker under a foreign root **cannot**
be honoured for a real run — the hook would already have to be running with cwd inside that
repo. So this is **log tidiness, not a cross-root trust boundary**, and the ~330 throwaway-root
lines are exactly what they appeared to be: test residue.

One residual replaced it in the entry: within the *correct* root, a same-uid process can
pre-create the marker with a different valid task number and retarget a genuine report into the
wrong task's scratch dir. Same-uid only, consistent with the existing tmp-paths posture — and it
vindicates the plan's "do not plant a marker to find out" instruction.

**Two further amendments made after review:**
- The "append-only and unbounded" entry (`BACKLOG.md`) gained a **do-not**: truncation must
  leave a durable oldest-retained marker or dropped-line count. TC-6 above attests capture by
  the *absence* of failure lines; tail-keeping truncation would silently turn "no failures for
  task N" into "task N's lines were rotated out". Its existing "must not lose lines mid-phase"
  guard covers only the same-run case. Recorded there too: test residue *adds* lines, so the
  contamination direction cannot manufacture a false absence — truncation is the operation that
  would.
- The stale-figure entry's "Corroboration" paragraph was **withdrawn as evidence**. It argued
  that the harness's 30,000-character output spill implies reports sit under the threshold. That
  mechanism is scoped to *command* output (`BASH_MAX_OUTPUT_LENGTH`); a reviewer report arrives
  as a Task tool result, and nothing establishes the spill path covers subagent returns. Now
  retained as an explicitly untested conjecture with its scope named. The measurement (n=28,
  mean 8906, max 12619) carries that entry unaided.
- The `CHANGELOG.md` retirement note gained the unit qualifier: the 98.2/61.3/36.9 figures are
  **characters returned on one turn**, not tokens and not turns-resident. `f-implementation-exec.md`
  records that gap, but the qualifier was not travelling with the number into the durable
  artefact — where a later reader would meet "net 36.9%" as a context saving.

### Retired against task 245
- **"Measure the report-capture context saving on a run with clean reviewers"** — note records
  that its premise was falsified (the acknowledgement is verdict-independent, so a clean run was
  never required) and carries the measured result.
- **"Verify the plan-family report capture live in a fresh session"** — note records that no
  fresh session was needed; Task 244 had already exercised it live, capture is attested, and
  plan reviewers returning full reports is by design.

`backlog-manager validate` passes; both retired entries are present in `CHANGELOG.md`.

## Coverage
All 15 planned cases executed. AC1–AC8 of `b-requirements-plan.md` each trace to a case above.
Two did not pass cleanly and are recorded as such: TC-10 (failed then corrected) and TC-14
(degraded with reason). TC-9 passed vacuously — its branch never fired.

## Deviations
1. **Q1 was answered in `f-implementation-exec.md`**, not here, because the data arrived while
   that phase was still open.
2. **`prove -r t/` is red** and is being carried forward as a known-failing gate rather than
   resolved, with the reasoning above. This is a reportable state, not a pass.

## Q1 — second tier-1 observation (completes D6's minimum)

This phase's own changeset-family MAP launched two reviewers (the narrower `testing-exec`
roster). Both returned **single acknowledgement lines**, not reports.

| Reviewer | Report on disk (chars) | Returned to parent (chars) | Verdict |
|---|---|---|---|
| best-practice | 6774 | ~127 | findings |
| security | 6546 | ~127 | findings |
| **total** | **13,320** | **~254** | both `findings` |

**D6's minimum is met**: all reviewers of **two** exec-family MAPs — f-exec (5 reviewers,
36,711 chars) and g-exec (2 reviewers, 13,320 chars). Seven reviewers, seven acknowledgements,
seven captures, zero exceptions. Combined: **50,031 characters of report reduced to ~904
characters returned**, 98.2%, with every single reviewer returning `findings`.

Q1 = **yes**, at tier 1, on the pre-registered evidence threshold.

## Review Results

### Security Review
**State**: findings
Report: `<scratch-parent>/task-245/security-review-output-testing-exec.out`
Three findings, all applied: the umask inversion (finding 1 — corrected in FT-16 and the
backlog entry, and Option 3 demoted), the write-side question settled by reading (finding 2 —
severity lowered to log tidiness, same-uid residual recorded), and the truncation-vs-attestation
hazard (finding 3 — added as a do-not on the append-only entry).

### Best-Practice Review
**State**: findings
Report: `<scratch-parent>/task-245/best-practice-review-output-testing-exec.out`
Three findings, all applied: the unsupported 30,000-character corroboration withdrawn to an
explicit conjecture (finding 1), the characters-not-tokens qualifier carried into
`CHANGELOG.md` (finding 2), and Option 3 of the permission entry demoted below Option 1
(finding 3 — converged with the security reviewer's finding 1).

Both reviewers independently reached the Option 3 conclusion from different directions. Neither
finding changed the task's measurements; all six concerned claims in durable artefacts
outrunning their evidence, which is the right thing for a discovery's final gate to catch.

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None — `prove` failure is pre-existing, diagnosed, and raised; it does not block
this task's conclusions, none of which depend on it.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Integrity gate passed, so the measurement stands unvoided. Method validated with two honest
shortfalls recorded. Four backlog entries actioned (three raised, one amended) and two retired.
One pre-existing red test surfaced and diagnosed rather than smoothed.
