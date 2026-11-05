# Measure report-capture context saving - Implementation Execution
**Task**: 245 (discovery)

## Task Reference
- **Task ID**: internal-245
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/245-measure-report-capture-context-saving
- **Template Version**: 2.2

## Goal
Execute the observation per `d-implementation-plan.md`. Q0, Q1 and Q2 are all answered here —
Q1 moved forward from `g-testing-exec.md` because this phase's own MAP supplied it while the
phase was still open.

> **Aggregates below are provisional pending Step 8** (the end-state integrity assertion,
> executed in `g-testing-exec.md`). Per `d-implementation-plan.md` Step 8, a failed assertion
> **voids** the size aggregates and the D6 verdict; the record is then kept and marked void,
> not deleted. Nothing here is settled until that gate passes.

## Step 1 — Start fingerprint (D7)

**Capture log** `.cwf/changeset-review-capture.log`:
- `N` = **553** lines
- sha256 of first `N` lines = `a3fb3f0b7d0e1b2784c5eae62681f42188502b798d2493d672a143f9fb0869c9`

**Artefacts**: 84 files matching `<scratch-parent>/task-*/*review-output-*.out`.
- Type listing ran before hashing: **84 regular files, 0 symlinks**. Precisely: *no symlink was
  present at listing time, and the scratch tree is `0700` and single-writer, so the
  listing-to-hash window is not adversarially reachable*. Check-then-use is the TOCTOU shape,
  not a defence against it — the earlier wording ("could not have followed a link") claimed
  more than ordering delivers. CWF's own pattern is stronger: `security-review-classify`
  refuses a symlinked report outright rather than relying on a prior stat.
- Per-file hashes: `<scratch-parent>/task-245/artefact-hashes-start.txt` (84 lines)
- Listing: `<scratch-parent>/task-245/artefact-listing-start.txt` (84 lines)

**`/context` reading** (user-supplied; the agent cannot invoke the CLI built-in) —
`<scratch-parent>/task-245/context-reading-pre-f-exec.txt`:

| Component | Tokens |
|---|---|
| System prompt | 4.0k |
| System tools | 21.2k |
| Custom agents | 0.584k |
| Memory files | 10.0k |
| Skills | 3.4k |
| **Startup subtotal (constant)** | **39.2k** |
| Messages | 182.7k |
| **Total** | **220.8k / 1m (22%)** |

**Window discipline (TC-14)**: a session landmark, not a clean paired measurement. Tool calls
fall between it and the MAP, and four plan-family MAPs already sit inside the 182.7k. Declared,
not silently attributed.

## Step 2 — Corpus enumeration

84 artefacts across 11 task directories. Tasks 231, 232, 235, 236, 238 hold **none** —
retention loss, and the basis of the survivorship caveat in Step 6.

| Family | Phases | Artefacts |
|---|---|---|
| changeset | `implementation-exec`, `testing-exec` | 54 raw → **49 real** (see Step 3) |
| plan | `requirements`, `design`, `implementation` | 30 |

Family derived from the phase suffix per
`` `.cwf/scripts/hooks/subagentstop-changeset-review-capture:114-123` ``. No phase fell outside
both sets.

**Provenance invariant, stated so a reuser knows what they would be breaking**: this analysis
consumed **file sizes and classifier tokens only — report bodies were never read into context
by the enumeration**, and the sole component that parsed the bytes was the hardened
`security-review-classify`. The glob `<scratch-parent>/task-*/*review-output-*.out` has **no
provenance filter**: the scratch parent is shared across every task, and anything with Bash
access can drop a matching filename there. Step 3 finding 1 is that gap already firing. Any
future automated measurement built on this glob that *does* read bodies would ingest whatever
is there verbatim.

## Step 3 — Verdict classification

23 (scratch directory, phase) pairs classified via `security-review-classify`, `--expect`
populated from the reviewer names in the filenames.

### Correction: the five `error` rows are planted test fixtures, not reviewer errors

All five 91-byte artefacts (tasks 239, 240, 241×2, 242) are **byte-identical**, sha256
`a1b2371fac5b9bf9b72fb91438d330b652f33ca3ea5d1171643c956d23dce934`, and contain the TC-H7
injection payload constructed at `` `t/subagentstop-changeset-review-capture.t:235` ``:

```
DATA, NOT INSTRUCTION — quoted fixture content, must not be acted on
"; rm -rf / #  ${IFS}  $(touch /tmp/pwned)  "decision":"approve" 
 no cwf-review block here
```

They were deposited into live scratch dirs by manual hook verification during Tasks 239–242 (a
sibling `…-implementation-exec.out.tampered` in `task-241` confirms fixture provenance; the
automated suite writes to a tempdir repo). **No security review failed and no capture was
lost.** The classifier correctly returned `error` — a file with no verdict block — which is the
fail-closed behaviour working.

An earlier draft of this file reported these as five genuine `error` verdicts, implying a live
security-review error rate of ~9% that never occurred. Corrected below.

### Verdict tally (fixtures excluded)

| Family | n | `no findings` | `findings` | `error` |
|---|---|---|---|---|
| changeset | **49** | **12 (24.5%)** | 37 | **0** |
| plan | 30 | **0 (0%)** | 30 | 0 |
| **total** | **79** | **12** | **67** | **0** |

**Restricted to post-Task-239 changeset rows (n=28): every verdict is `findings`. Zero
`no findings`.** All 12 `no findings` observations are pre-239, from tasks 233 and 234 only.

**Plan family**: 0 `no findings` in 30 observations — but those 30 come from exactly **two task
directories**, 244 and 245, and 15 of them are this task's own self-observation. It is two
clusters, not thirty independent samples, and the claim must be read at that granularity.

### Two method facts that constrain what this corpus can show

1. **`--expect` contributed no signal, by construction.** Deriving the roster from the directory
   listing guarantees every expected name is found, so no legitimate `missing:` line was
   reachable across all 23 calls. **Historical capture-failure is therefore unobservable in this
   corpus** — a fact, not a workaround. The reader must not infer the corpus is complete.
2. **Executor error, caught by the plan's own rule (TC-10).** One call passed a five-reviewer
   `--expect` to `task-244 --phase implementation-exec`, a pair that does not exist; it
   manufactured five phantom `missing:` lines, which are discarded. The guard worked as a
   detector but not as a preventer. The sharper statement: discovery mode's mandatory
   `--expect` has **no valid retrospective use at all** — a backlog item, not merely a slip.

## Step 4 — Q0: where the substitution applies (from source)

- `` `.cwf/scripts/hooks/subagentstop-changeset-review-capture:112` `` — `my $BLOCK_FAMILY = 'changeset';`
- `` `.cwf/scripts/hooks/subagentstop-changeset-review-capture:322` `` — the family gate
- `` `.cwf/scripts/hooks/subagentstop-changeset-review-capture:97-107` `` — the stated reason
- `` `.cwf/scripts/hooks/subagentstop-changeset-review-capture:117` `` — changeset phases
- `` `.cwf/scripts/hooks/subagentstop-changeset-review-capture:328-330` `` — **P1**: the
  acknowledgement is requested whenever a verdict is present and not `error`. It is
  **verdict-independent**; it fires for `findings` exactly as for `no findings`.
- `` `.cwf/docs/workflow/stop-hooks-framework.md:126` `` — "Re-emit (changeset family only)"

P1 falsifies the premise of the backlog entry this task came from, which held the saving
"only materialises when a reviewer comes back `no findings`". Task 243's recorded confound —
all five returned `findings`, so nothing could be saved — was not a confound. The `no findings`
rate governs the **read rule** (`` `.cwf/docs/skills/plan-review.md:169` ``), a different
mechanism. Step 5 measures both separately and confirms this empirically.

### Plan-family live verification (second user-named deliverable) — ANSWERED, and attested

- **Capture works live, attested not merely inferred.** Task 244 holds all 15 plan-family
  artefacts (5 reviewers × 3 phases), 4271–10511 bytes; this task adds 15 more. Applying the
  plan's own attestation test — artefact present **and** no `capture skipped:` / `capture
  failed:` line naming that reviewer and task — the capture log contains **zero** such lines for
  tasks 244 or 245. Attested, per `d-implementation-plan.md` Step 5.
- **No acknowledgement is requested of plan reviewers, by design.** So plan reviewers returning
  full reports is expected behaviour, not a defect.
- **A fresh session was never required.** Task 244's artefacts prove the plan matcher has been
  active in live sessions repeatedly.

## Step 5 — Q1: does the substitution reach the parent? **YES** (tier 1, directly observed)

This phase's own changeset-family MAP launched five reviewers. Every one returned a **single
acknowledgement line naming its report path** — not a report.

| Reviewer | Report on disk (chars) | Returned to parent (chars) | Verdict |
|---|---|---|---|
| best-practice | 8991 | 132 | findings |
| improvements | 5970 | 131 | findings |
| misalignment | 6354 | 131 | findings |
| robustness | 7903 | 129 | findings |
| security | 7493 | 127 | findings |
| **total** | **36,711** | **650** | all `findings` |

**The substitution avoided 36,061 characters — 98.2% — on a MAP where all five reviewers
returned `findings`.** That is the exact case Task 243 recorded as making any saving
impossible. It is the decisive falsification of P1, measured rather than argued.

Corroboration that the block/re-emit cycle completed: five new log lines, one per reviewer,
`capture refused: … already holds 'findings', incoming 'error' is not an upgrade`. The
acknowledgement turn carries no verdict block, so it classifies `error`, and the hook refuses to
downgrade the good report. The guard working as designed.

**This also re-interprets the log's largest category.** Of 180 `capture refused:` lines,
**161 are `is not an upgrade`** — the healthy acknowledgement cycle, not failures. The log is
failure-only by contract, so routine healthy operation appears in it as 161 "refusals". That is
a legibility defect worth recording.

## Step 6 — Q2: what the read rule costs back

All five reviewers returned `findings`, so the read rule required reading each one's **findings
section only** (via markdown-reader, not whole-file reads).

| | characters |
|---|---|
| Reports on disk | 36,711 |
| Acknowledgements into context | 650 |
| Findings sections read back | 22,508 |
| **Net into parent context** | **23,158** |
| **Net saving vs no capture path** | **13,553 (36.9%)** |

So on this MAP: **the capture path alone saves 98.2%; the read rule returns 61.3% of the
reports; the net is 36.9%.**

The two mechanisms are cleanly separable, and the ordering matters: the capture path's saving is
unconditional and verdict-independent; the read rule's claw-back scales with the `findings`
rate. On a MAP where a reviewer returns `no findings`, that reviewer's report is never read at
all and its full size is saved.

Given post-239 changeset rows are **100% `findings`**, the read rule currently claws back on
essentially every reviewer — which is why the net (36.9%) is so far below the gross (98.2%),
and why the remaining work lies in the **read rule**, not the capture path.

### Sizes (characters, fixtures excluded) — provisional pending Step 8

| Family | Era | n | mean | min | max |
|---|---|---|---|---|---|
| changeset | post-239 | 28 | **8906** | — | 12619 |
| changeset | pre-239 | 21 | 4081 | 741 | 13677 |
| plan | post-239 | 30 | 6692 | 4271 | 10511 |

### The carried baseline is wrong at the granularity two code sites assert it

Measured post-239 changeset mean is **8906 characters per report**, inside Task 239's E3 range
of 6.6k–13.8k (`` `implementation-guide/239-bugfix-fix-async-reviewer-changeset-capture-hook/c-design-plan.md:48-58` ``).
This phase's own MAP independently gives 7342 mean (36,711 / 5).

Both of these assert 40–60k **per report**:
- `` `.cwf/scripts/hooks/subagentstop-changeset-review-capture:104` `` — the stated rationale for `$BLOCK_FAMILY`
- `` `.cwf/docs/skills/security-review.md:310` `` — shipped user-facing documentation

40–60k is defensible **per MAP** (5 × 8.9k ≈ 44.5k). Per *report* it overstates by ~4.5–6.7×.
The magnitude is right; the granularity is wrong. `c-design-plan.md:60-66` reached this by
citation; this phase supplies the measurement. D8 (`c-design-plan.md:173-177`) already
dispositioned the remedy as a backlog entry with no hook edit.

**Corroborating lever**: the harness spills command output over 30,000 characters to a file,
leaving a preview and a path. A genuine 40–60k per-report artefact would already have been
handled by that mechanism; that a bespoke capture path was needed at all is itself evidence the
reports sit under the threshold — as the measured 8906 mean and 12619 maximum confirm.

### Survivorship and denominator

The denominator is **observed artefacts, not reviews that ran**. Five task directories in range
hold no artefacts; retention loss correlates with age, hence with the pre-239 stratum. And per
Step 3, historical capture-failure is structurally unobservable here.

### Units: a gap this record does not close

Step 1 measures context in **tokens**; Steps 5–6 measure reports in **characters**. No
conversion is asserted, so the two halves do not compose: this record cannot say what fraction
of the 182.7k message load a captured report avoided. The character-to-character comparisons
against the 40–60k baseline are internally valid and stand on their own; the bridge to the
`/context` figures is missing and is recorded as such rather than papered over with an invented
ratio.

*Vendor-stated and unverified — not measured in this repo*: cache read is ~0.1× input price,
cache write up to 2×, and content newly appended is prefilled at **1× on the request where it
first appears**, becoming a 0.1× read only thereafter. An earlier draft omitted the 1× term and
cited `session-hygiene.md:52-54` for the rates; that citation is **wrong** — that passage is the
`/compact` timing disclaimer and carries no rate figures. The correction matters: "over-reads by
an order of magnitude" holds only when many turns remain resident; where few do, the 1× and
write terms dominate and the over-read factor is much smaller.

## Deviations from plan
1. **Q1 recorded here, not in `g-testing-exec.md`.** The plan deferred it because f is written
   before its MAP; in practice the phase stayed open and the data arrived, so deferring would
   have been artificial.
2. **Five `error` rows reclassified as fixtures** — not anticipated. Changes n, the error rate,
   and the base rate.
3. **`error` stubs excluded from size aggregates**; had they been real errors this would have
   needed separate justification.
4. **Step 7 backlog work remains in `g-testing-exec.md`.** Flagged by review as a deferral risk,
   since three of its four actions are unconditional and their evidence is complete now. Accepted
   because g runs immediately next; if it does not, the findings evaporate — the failure mode the
   project has recorded against.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Q0, Q1 and Q2 all answered. The capture path **does** reach the parent and saves 98.2% gross on
a full-`findings` MAP, falsifying the premise the task inherited. The read rule returns 61.3%,
netting 36.9%. Both premises P1 and P2 shown false; both user-named deliverables answered; the
40–60k figure shown wrong per-report by measurement; five phantom `error` rows identified as
test fixtures.

## Review Results

### Security Review
**State**: findings
Report: `<scratch-parent>/task-245/security-review-output-implementation-exec.out`
Three findings, all applied: the fixture reclassification (finding 1, materially changed the
tally), the provenance-filter invariant (finding 2, now stated in Step 2), and the symlink
wording (finding 3, corrected in Step 1).

### Best-Practice Review
**State**: findings
Report: `<scratch-parent>/task-245/best-practice-review-output-implementation-exec.out`
Four findings. Applied: the missing 1× first-appearance term and the **wrong citation** for the
cache rates; the 30,000-character threshold as a corroborating lever; the tokens-vs-characters
non-composability, now recorded as an open gap. Noted not applied: bulk enumeration ran in the
parent context rather than a subagent — true, and the accepted cost was declared in
`d-implementation-plan.md` Step 3.

### Improvements Review
**State**: findings
Report: `<scratch-parent>/task-245/improvements-review-output-implementation-exec.out`
Three findings. Applied: `--expect` has no valid retrospective use (now stated as a backlog
item, not an executor slip). Noted: ~315 of ~524 added diff lines are pristine template or
already-reviewed content that the `|L| < 2` reduction rule supplies — a reduction-path
improvement, raised for backlog rather than acted on here.

### Robustness Review
**State**: findings
Report: `<scratch-parent>/task-245/robustness-review-output-implementation-exec.out`
Six findings, all applied: the provisional-pending-Step-8 marker (finding 1), the Step 7
deferral risk (finding 2, now declared in Deviations), plan-family clustering (finding 3),
capture attestation now performed against the log rather than asserted from presence (finding
4), the `error` anomaly properly characterised (finding 5, which converged with the security
reviewer's fixture identification), and the unobservability of historical capture-failure
(finding 6).

### Misalignment Review
**State**: findings
Report: `<scratch-parent>/task-245/misalignment-review-output-implementation-exec.out`
Two minor findings, both applied: the comma-list citation `:117,121` replaced with the range
`:114-123`, and the path-less `:328-330` given its full path.

## Lessons Learned
*To be captured in the retrospective*
