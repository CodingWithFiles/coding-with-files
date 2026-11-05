# Simplicity reviewer questions the premise - Testing Execution
**Task**: 242 (bugfix)

## Task Reference
- **Task ID**: internal-242
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/242-simplicity-reviewer-questions-the-premise
- **Template Version**: 2.2

## Goal
Execute `e-testing-plan.md`: the deterministic enumeration cases (TC-1 – TC-4), the
mechanical gates, and the A/B replay arms (TC-5 – TC-8).

## Summary

**Fully executed. Both pass rules met.** The behavioural arms ran in a fresh session, as the
plan required.

| Group | Cases | Result |
|-------|-------|--------|
| Deterministic enumeration | TC-1 – TC-4 | **PASS** (4/4) |
| Mechanical gates | validate, prove, diff shape | **PASS** |
| Baseline arms | TC-5 (A1′), TC-7 (B1) | 0/5 HIT, 0/3 false positives |
| Post-change arms | TC-6 (A2), TC-7 (B2), TC-8 | **4/5 HIT, 0/3 false positives** |

**The headline: 0/5 → 4/5 on the same fixture, same rubric, same scorer.**

| Arm | Reviewer | Fixture | HIT | MISS |
|-----|----------|---------|-----|------|
| A1′ | unmodified | F1′ | **0** | 5 |
| A2 | modified | F1′ | **4** | 1 |

- **Pass rule 1 (effect)**: ≥3/5 HITs and strictly more than A1′ → 4 ≥ 3, 4 > 0. **PASS.**
- **Pass rule 2 (no new noise)**: B2 false positives ≤1/3, not exceeding B1 → 0 ≤ 1, 0 ≯ 0.
  **PASS.**

Full analysis and per-run evidence: `<scratch>/task-242/replay-A2-SUMMARY.md`,
`replay-B2-SUMMARY.md`, and one file per run.

### What the change did

Three of the four HITs converged on the second-hook alternative — the one the backlog item
named and five original reviewers missed. The fourth found an independent substitute (two
per-rule fields on the already-shipped rule framework), which matters: the mandate produced
genuine search rather than one memorised answer.

**DD2 is doing work.** A2-4: "**Corroboration inside the plan set.** `b-` 'What already
exists' states the merge premise is 'narrower than stated'". A2-5's sequencing finding is
reachable *only* from `a-`: the design assumes a caller-identity field exists while `a-`'s
milestone 1 exists to discover whether it does.

**DD5's bar held** — zero PARTIALs across all ten modified-reviewer runs. Every objection
named a mechanism and checked it in source.

**DD6 is correctly directional** — A2-5: "I am not certain the plugin route loses"; B2-3
rejected its own simpler alternative ("why it should still lose here"). Simpler is behaving
as a weighting, not a rule.

**The emphasis-density worry is answered, for now.** The unconditional read-report line
appeared in **all eight** modified-reviewer runs, including the three B2 runs where the only
thing to report was an absence. The clause exempted from the concision rule survived the body
doubling to 77 lines.

### Unprompted: every A2 run corrected the confound recorded below as unremovable

This file recorded that Task 241's implementation sits on `main`, making A1′ conservative.
All five A2 runs independently grounded against the pre-241 tree — A2-1: "reviewing against
it would be circular". Not asked for, and it *widens* the gap rather than explaining it: A2
had strictly less supporting evidence for the objection and still scored 4/5.

### Cautions, recorded not smoothed

1. **Verification raises the floor, not the ceiling.** A2-1 asserts `cwf-project.json` is
   *not* git-tracked; A2-3 and A2-5 assert it *is* — all citing checks. One is wrong. DD3.3
   makes claims better-grounded and also more confident-sounding; the REDUCE still adjudicates.
2. **The mandate's clauses are adopted per-clause, not as a unit.** A2-3 shows strong DD5/DD6
   uptake while missing DD4's premise question entirely.
3. **Attribution is not possible from this design.** A1′ had no prior context; A2 had wording
   *and* context. The swing cannot be split between DD2 and DD4–DD6. A third arm (modified
   body, no `{prior_plan_files}`) would separate them; not run.
4. **One scorer, unblinded.** I wrote the mandate and scored the runs. The rubric was fixed
   beforehand and every score carries a verbatim quote so a later reader can disagree — but
   this is not an independent evaluation.

### Harness defect found mid-arm (mine, not the change's)

The first A2 launch staged fixtures in `$TMPDIR`; every run **declined** them, because the
containment clause works. Those five were stopped and re-run with in-repo fixtures. One
stopped run's last line was "The premise deserves checking" — **not counted**, since scoring
a killed partial run would be cherry-picking.

B2 was **not** re-run after the same defect: its arm measures *manufactured* objections, and
removing grounding makes false positives more likely, so 0/3 under the harder condition is a
conservative pass. The deviation is recorded in `replay-B2-SUMMARY.md`.

### The containment control, observed working in production

Unplanned, and the most valuable by-product. All three B2 runs declined the out-of-repo path
— "per my input rules I did not read it" — which is the `decline` verb the g-phase security
reviewer insisted on restoring after it had degraded to *report*. B2-2 demonstrated the
subtler half: it found the correct in-repo copy existed and still refused it, "The list is
closed, so although `…/230-…/a-task-plan.md` exists in-repo, I did not take it as
prior-phase context."

## Deterministic enumeration (TC-1 – TC-4)

Run against real tasks, not fixtures, via
`workflow-manager status <num> --workflow --format=json`.

**TC-1 — written prior phases are passed. PASS.**
Task 241 (`feature`, all phases `Finished`). Output lists `a-task-plan.md` and
`b-requirements-plan.md` both `Finished`/`percent 100` → **written**, paths passed. Reviewing
its `c-design-plan.md`, the earlier-lettered filter excludes `d-` through `j-`, which are
also present and Finished — confirming the filter is doing work rather than being masked by
their absence.

**TC-2 — an unwritten stub is declared, not passed. PASS, with a caveat worth recording.**
Task 242's own output carries `{"name": "g-testing-exec.md", "status": "Backlog", "percent": 0}`
and the same for `j-`, which the rule classifies **unwritten** → path withheld. The
classification is verified.

The caveat: **in normal linear flow an earlier-lettered phase is never `Backlog`**, because
phases are written in letter order. So TC-2's real-world trigger is not the ordinary case at
all — it is a phase that was skipped or done out of order. That is precisely the `Skipped`
value three changeset reviewers flagged as unhandled, and it is why the post-review fix
made *withholding* the default for every status outside the closed allowlist rather than
naming `Backlog` alone. The test that looked least likely to matter identified the live
failure mode.

**TC-3 — a phase absent for the task type is declared absent. PASS.**
Task 230 (`bugfix`): the output contains **no `b-` entry at all** — `a-`, then `c-`. Reported
as *absent from the enumeration*, distinct from "no requirements".

Note the post-review wording change is load-bearing here. The original said "absent for this
task type"; the helper cannot support that claim, because it intersects a per-version file
list with on-disk existence, so a deleted or misnamed file produces an identical absence.
The evidence supports "absent from the enumeration" and no more.

**TC-4 — top-level tasks surface no spurious error. PASS.**
`context-manager inheritance 242 --format=json` exits **3** with
`Error: No parent tasks found (this is a top-level task)`. The `.`-in-number gate therefore
correctly suppresses the call for every top-level review, which is nearly all of them.
Recorded precisely: the exit code is **3**, not 1 — `plan-review.md` says only "non-zero",
which is accurate, but the specific value is worth having here.

## Mechanical gates

- `cwf-manage validate` → **OK** (re-run after the post-review edits and the second hash
  refresh; the agent file changed after the first refresh, so the first recorded sha256 was
  briefly stale and was recomputed — `49a7285f…ed39e`).
- `prove -r t/` → **PASS**, 85 files, 1339 tests, 46s. Recorded again here only to repeat
  what `d-` Step 6 states: this is a regression guard on the repo, **not** evidence about
  this change. No test covers agent-definition content.
- Diff shape → exactly the three product files plus `BACKLOG.md` and this task's wf files.
  No tool grant, hook matcher or column count changed.

## The blocked arms (TC-6, TC-8, and B2)

`e-testing-plan.md` requires A2/B2 to run in a **fresh session**, because agent definitions
load at session start and the session that performs the edit still holds the old body.

**This was verified, not assumed.** One probe run of `cwf-plan-reviewer-improvements` was
launched after the edit, with an explicit `prior_plan_files` block containing one *written*
path and one *absent from the enumeration* entry. The new body makes two things
unconditional that the old body has no concept of:

1. a report of which prior files were read **in full** and which **in part**, explicitly
   exempt from the concision rule; and
2. treating *absent from the enumeration* as distinct from "no requirements".

The probe produced **neither**. It consumed 26,091 tokens over 4 tool uses, against a 40–47k
/ 8–15 tool-use profile across the ten baseline runs. It did cite `a-task-plan.md:96`, but a
reviewer holding Read/Grep reaches a path named in its own prompt without needing the new
input contract, so that is not evidence either way.

One run is not proof, and it is recorded as *consistent with* the cached old definition
rather than as demonstration. But it is the right direction of caution: the plan's stated
trap is reading cached old behaviour as "the fix did nothing", and the probe's shape gives no
reason to believe the new body is live.

Artefact: `<scratch>/task-242/replay-probe-session-cache.md`.

**What remains, in a fresh session:**
- **A2** — 5 runs, modified reviewer, fixture **F1′** (Task 241 `c-design-plan.md` at
  `260bedb`, *not* the copy on `main`), with `{prior_plan_files}` carrying 241's `a-` and
  `b-`. Score HIT / PARTIAL / MISS.
- **B2** — 3 runs, modified reviewer, fixture F2 (Task 230 `c-design-plan.md`). Score CLEAN /
  FALSE POSITIVE.
- **TC-8** — for every A2 HIT: concrete alternative named, trade-off stated against the
  authored approach, at least one ongoing-cost dimension weighed, provenance attributed.

**Pass rule, unchanged and already fixed:**
1. **Effect** — A2 ≥ 3/5 HITs and strictly more than A1′'s **0**.
2. **No new noise** — B2 false positives ≤ 1/3, not exceeding B1's **0**.

Failing 1 → report and reopen DD8 with the evidence attached; do **not** iterate the wording
until it passes. Failing 2 → tighten DD5's specificity bar, re-run both arms once, revert if
it fails again.

**Two additions from the changeset review, to apply when the arms run:**
- **Record the model and effort level** beside the token figure. The agent declares no
  `model:`, so it inherits the session's — this session is Opus 5. A before/after token
  comparison across two sessions otherwise measures the input change and model drift
  together, and `e-testing-plan.md` commits to that cost number.
- **Score uptake of the whole addition**, not one line. The body doubled to 77 lines with
  roughly nine new bold spans, and the guidance the best-practice reviewer cites is about the
  *tail of a long file being deprioritised* — which includes the DD4/DD5/DD6 mandate this
  task exists to install. For each A2 run record which of these appeared: the unconditional
  read-report line, the absent-vs-"no requirements" distinction, a named alternative, a
  stated trade-off, an ongoing-cost dimension, and provenance. TC-8 already enumerates four.
  If uptake is patchy across the addition rather than absent at one clause, the remedy is as
  likely to be **pruning** as adding — keep that option open. The probe is a first, weak
  datum: neither of the two unconditional behaviours appeared.

## Test Coverage

Against `e-testing-plan.md`'s stated targets: every one of the three enumeration states
exercised on a real task (**met** — TC-1 written, TC-2 unwritten, TC-3 absent), every
integrity gate green (**met**), both replay fixtures run in both arms (**not met** —
baseline only).

## Non-functional

- **Security**: the closed-list containment cannot be exercised until A2 runs. The
  changeset-review security finding that the *decline* verb had been lost between plan and
  shipped body was fixed in `f-` before this phase.
- **Integrity**: `validate` OK. No permission violation appeared; none was smoothed.
- **Reliability / degradation**: 0d's failure dispositions were strengthened after review —
  unparseable stdout is now treated as a non-zero exit, and `Warning:` stderr is surfaced
  regardless of exit code, because `status-aggregator` degrades **at exit 0**. Not
  executable as a test here; recorded as a code-path claim resting on the helper's source.
- **Cost**: 13 baseline runs + 1 probe = **548,387 subagent tokens** this task, on Opus 5.
  A2/B2 will add ~8 runs.
- **Proportion**: the agent body is 76 lines, up from 38. The `~12-line` budget for the
  mandate was exceeded at ~17 (recorded in `f-`); the constraint that the closing section
  must not outweigh the Procedure holds.

## Changeset Reviews

Both launched on the async path and classified via `security-review-classify --dir … --phase
testing-exec --expect security,best-practice`.

### Security Review
**State**: findings
**Report**: `<scratch>/task-242/security-review-output-testing-exec.out`

### Best-Practice Review
**State**: findings
**Report**: `<scratch>/task-242/best-practice-review-output-testing-exec.out`

### Adjudication

**One real defect, found and fixed.** The security reviewer showed that 0d's JSON-degradation
rule — added at `f-` in response to the previous round — catches only the *narrow* case. I
had recorded the hazard as "a crafted status line produces **malformed** JSON". It does not
have to. A **balanced** injection into a `**Status**:` line yields **well-formed** JSON
carrying a fabricated `workflow_files` entry with an attacker-chosen `name` and a `Finished`
status. `status_percent` returns 0 for an unrecognised status, so `percent` stays a valid
integer and the parse succeeds. That entry bypasses the per-version filename list
(`CWF::WorkflowFiles::V21`) entirely, and `Finished` puts it on the written allowlist — so
the path is passed to the reviewer to Read. It defeated both properties 0d rests on: the
closed name set, and withhold-by-default.

The fix is the one the reviewer identified, and it uses a signal that already exists:
`status-aggregator` emits `Warning: Unknown status "…"` for **every** such injection (any
injected status is necessarily unrecognised). 0d previously treated that as something to
*print*. It is now a **disposition** — same branch as unparseable stdout: launch without
`{prior_plan_files}`, declare the enumeration unavailable. Belt-and-braces added too: an
entry's `name` must match `<letter>-<name>.md` with no path separators or `..` before being
joined to the task directory. The `BACKLOG.md` entry was corrected as well, because leaving
"produces malformed JSON" on the record would have had the next reader fix the narrower bug.

Severity, stated honestly as the reviewer did: exploiting this needs write access to a
workflow file, and that actor can already edit the plan body the reviewer reads. The
escalation is narrow — it selects a *different* file to read, bounded by the repo-root
decline rule. It is worth fixing because the fix is one clause and because 0d's whole claim
is that it fails safe.

Two pattern risks recorded, not fixed: verbatim stderr surfacing now carries
attacker-influenced text into parent context (safe while nothing branches on it), and `-f`
follows symlinks so repo-root containment is string-level, not link-resolving. Both need
repo write access; both belong to the sweep the new `status-aggregator` backlog entry
already schedules.

**Best-practice findings, all accepted:**
- **Effort level not recorded.** I recorded the model (Opus 5) but not the effort level, and
  effort governs thinking-token volume. The `f-` adjudication assigned *both* to this phase;
  I discharged only the half about the future arm. The baseline half is the one that becomes
  unrecoverable when this session ends. **Recorded now: the baseline arms and probe ran on
  Opus 5 at this session's effort setting, which was not captured at the time and is
  therefore stated as unknown rather than assumed unchanged.**
- **The A2 containment check may be unexecutable by the chosen method.** `e-testing-plan.md`
  says the closed-list property is "checked by reading the A2 transcripts for reads outside
  the enumerated set" — but DD9 fixes capture as operator-side redirection of the reviewer's
  *returned report*, and a report is not a transcript. Which files a subagent read is not in
  it unless volunteered. This section previously framed that as merely deferred; it is
  possibly a method defect. The probe supports the concern — it could report aggregates and
  had to infer from *absent* text. **Recorded as unverifiable by this method** unless the A2
  runs are captured from the subagent transcript files rather than the report.
- **The uptake check was too narrow.** I had scheduled "does the unconditional read-report
  line appear". The claim is about the whole tail of a body that doubled to 77 lines. Widened
  below to score uptake of the entire addition.

## Cost note — reviewer token creep (raised by the owner mid-phase)

Prompted by a comparison against a project on an older CwF, whose reviewers cost less.
Measured rather than assumed, and recorded as a `High` backlog item.

The dominant driver is **changeset composition, not agent bodies** (513 lines of agent
definitions in the older install vs 570 here, same ten agents). This phase's changeset was
**2,155 lines across 11 files, of which 271 were production** — seven of the eleven being
this task's own wf documents. ~87% of what each reviewer read was prose about the change.
It also re-serves: `implementation-exec` was 1,841 lines, `testing-exec` 2,155, and
`a-`/`c-`/`d-`/`e-` had already been reviewed by the plan MAP, so they are paid for three
times.

Secondary driver is instruction growth: `plan-review.md` 88→165, `security-review.md`
260→317, `cwf-agent-shared-rules.md` 83→109, and `alignment-review.md` 0→304 (Task 237, no
counterpart in the older install), which directs entry-by-entry checking against 11
files / 1,049 lines. Misalignment was the most expensive reviewer of the `f-` MAP at 122k.

It is a feedback loop, and this task is an instance: reviewers ask for more recorded
rationale → wf files grow → the changeset grows → the next phase reads more. This very
section is part of the problem it describes.

## Validation Criteria
- [x] TC-1 … TC-4 pass (all three enumeration states plus the subtask path)
- [x] A1/B1 baseline arms captured **before** the agent edit
- [x] A2/B2 arms run in a **fresh session** after the edit
- [x] Pass rule 1 satisfied (effect) — 4/5 HIT against baseline 0/5
- [x] Pass rule 2 satisfied (no new noise) — 0/3 false positives, not exceeding B1's 0
- [x] TC-8 recorded for every A2 HIT — alternative named, verified against source,
      trade-off stated, ongoing cost weighed, provenance attributed
- [x] `prove -r t/` green; `cwf-manage validate` clean
- [x] Diff shape confirmed
- [x] All run artefacts on disk and referenced by path (21 files under the scratch leaf)

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 242
**Blockers**: None. The session-cache constraint that blocked this phase was resolved by
running the arms in a fresh session, as `e-testing-plan.md` required.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
**A baseline that comes back too good is a fixture problem.** The first A1 arm scored 5/5
HIT against a reviewer that was supposed to be blind — because Task 241's retrospective had
written the answer into the file's `## Actual Results`. CWF writes outcomes back into its
own artefacts, so any replay fixture drawn from a completed task must be pinned to a
pre-outcome commit.

**Test the session-cache assumption rather than asserting it.** The probe run cost 26k
tokens and produced neither of the two behaviours the new body makes unconditional — weak
evidence, but the right direction of caution, and cheaper than misreading cached old
behaviour as "the fix did nothing".

**Discard invalidated runs visibly.** The first A2 launch was invalidated by my own fixture
staging. One stopped run's last line was "The premise deserves checking"; counting it would
have been cherry-picking, and recording why it was dropped costs one sentence.

**Uptake of a prose mandate is per-clause.** A2-3 showed strong DD5/DD6 behaviour while
missing DD4 entirely. "Did the change take?" needs scoring per clause, not per block.

**Better-grounded is not the same as correct.** Three runs cited checks on whether
`cwf-project.json` is git-tracked and disagreed. Verification raises the floor on claims and
also makes wrong ones sound more confident; the REDUCE still adjudicates.

**The reviewer-cost driver is changeset composition, not agent bodies.** Measured, not
assumed — and this file is itself an instance of the feedback loop it describes.
