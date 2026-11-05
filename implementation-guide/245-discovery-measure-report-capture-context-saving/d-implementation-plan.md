# Measure report-capture context saving - Implementation Plan
**Task**: 245 (discovery)

## Task Reference
- **Task ID**: internal-245
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/245-measure-report-capture-context-saving
- **Template Version**: 2.2

## Goal
Execute the observation designed in `c-design-plan.md`: fingerprint, enumerate, classify,
answer Q0–Q2 under the pre-registered rule, and record the result — writing nothing outside
the task's own workflow files and scratch directory.

## Correction to the design
`c-design-plan.md` D2/D3 state that "no tier-1 evidence is obtainable by this task — every
MAP it runs is plan-family". **That is wrong**, and the plan review caught it. The changeset
family's phase regex is
`` `.cwf/scripts/hooks/subagentstop-changeset-review-capture:117` `` —
`qr/\A(?:implementation|testing)-exec\z/a`. This task's own **f-implementation-exec** and
**g-testing-exec** phases each launch a changeset-family MAP, which is precisely where the
acknowledgement block fires.

So Q1 is answerable at **tier 1**, prospectively, in the parent's own context, at exactly
D6's stated two-MAP minimum — no historical archaeology, no tier-3 transcript work. The
consequences run through Steps 1, 3, 5 and 6 below. Design D2/D3 stand corrected here rather
than by re-editing a reviewed design file; the retrospective records the correction.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

This is a discovery: the "implementation" is an observation procedure, and the "test" half is
the integrity assertion (D7) plus the pre-registered rule (D6). No production code changes.

## Files to Modify
### Primary Changes
- `implementation-guide/245-discovery-measure-report-capture-context-saving/f-implementation-exec.md`
  — the corpus record, Q0 and Q2, the start fingerprint, and the `/context` reading taken
  before its own MAP launches.
- `implementation-guide/245-discovery-measure-report-capture-context-saving/g-testing-exec.md`
  — **Q1's answer**, because the f MAP's results only exist after `f-implementation-exec.md`
  is written; plus the second observation from g's own MAP, the end fingerprint, and the
  verdict citing D6.
- `BACKLOG.md` — two entries raised plus one conditional (Step 7); two entries retired.

### Supporting Changes
- `<scratch-parent>/task-245/` — fingerprint files. No script is installed anywhere.

### Explicitly not modified
- `.cwf/scripts/hooks/subagentstop-changeset-review-capture` and
  `.cwf/docs/skills/security-review.md` — D8 raises their stale figure as a backlog entry
  rather than editing. This is a deliberate scope call, not a reflex: correcting them is a
  code/doc change with a hash update, and this task is read-only by construction. If Step 5
  confirms the corrected figure against live exec MAPs, the entry says so and the fix becomes
  a one-line follow-up with evidence attached.
- `.cwf/changeset-review-capture.log`, report artefacts, run markers — NFR4. In particular
  **no run marker is written**: the write-side question in Step 7 is answered by *reading*
  `read_run_marker` (`` `.cwf/scripts/hooks/subagentstop-changeset-review-capture:154-200` ``)
  and `` `.cwf/lib/CWF/Common.pm` `` `scratch_parent`, never by planting one. A stray marker
  would misdirect a real capture in this very session.

## Implementation Steps

### Step 1: Fingerprint the start state (D7)
- [ ] Record `N` = line count of `.cwf/changeset-review-capture.log`, and the sha256 of its
      **first `N` lines** (`head -n N … | sha256sum`, raw bytes, no decode — a decode/re-encode
      round trip could fail Step 8's equality check for a reason that is not tampering). A
      whole-file hash is worthless: the hook legitimately appends during this task.
- [ ] Enumerate `<scratch-parent>/task-*/*review-output-*.out` with `ls -l --time-style=+%s`
      **first**, recording any symlink (`l`) entry as a gap; then `sha256sum` only the
      regular files. This ordering is what keeps NFR4's "never follow a symlink" true —
      `sha256sum` itself follows them.
- [ ] No one-off script: two shell commands cover path, type, size, mtime and hash. This also
      keeps `CWF::Common` out of it — `scratch_dir` **mkdirs** its levels
      (`` `.cwf/lib/CWF/Common.pm:140-148` ``), which is the wrong shape for a read-only
      enumeration. Record the resolved scratch parent as a literal.
- [ ] Write both to `<scratch-parent>/task-245/fingerprint-start.txt`.

### Step 2: Enumerate the corpus
- [ ] Derive per artefact: task, reviewer, phase, family. Changeset family is
      `implementation-exec|testing-exec`; plan family is `requirements|design|implementation`
      (`` `.cwf/scripts/hooks/subagentstop-changeset-review-capture:117,121` ``). A phase
      outside both is a gap, not forced into a family.
- [ ] Tag each row's era: pre-239 or post-239.
- [ ] Note: `` `.cwf/lib/CWF/Common.pm` `` exports `changeset_reviewers()` and
      `review_report_path()` as the single source of truth for the roster and the report
      filename grammar. Nothing here needs them because the filenames are being read, not
      constructed — but any future tooling for this should use them rather than a fresh glob.

### Step 3: Classify verdicts
- [ ] For each (**scratch** task directory, phase) pair, run
      `security-review-classify --dir <D> --phase <P> --expect <names>` exactly as documented
      — no wrapping redirect, `wc`, `cat` or `grep`.
- [ ] Populate `--expect` from **the reviewer names Step 2 enumerated from the filenames**,
      not from an assumed standard five. This manufactures no `missing:` line, so the tier-3
      marking and excluded-denominator bookkeeping the earlier draft carried are deleted.
      Record once that historical capture-failure is not observable, because the launched
      roster is unrecoverable — a fact, not a workaround.
- [ ] The helper classifies regular files only, so it already skips symlinks; a Step 2 symlink
      gap is therefore expected to be absent here, not a discrepancy.
- [ ] A **non-zero exit** from the classifier is a distinct disposition (`classifier-failed`),
      routed into D6's "disposition unknown" fraction alongside `error` — never silently read
      as "no rows", which would mask a whole directory.
- [ ] Record `capture_disposition` as `captured-inferred` for a present artefact: successful
      captures are never logged, so presence is an inference.
- [ ] Accepted cost: each call's output enters this context. It is ~5 short lines per call
      against ~15 pairs; the alternative is wrapping the helper in a redirect, which its own
      contract forbids. Recorded rather than hidden, since this task is about context cost.

### Step 4: Answer Q0 — from source, not observation
- [ ] Record the citations in convention form (`` `path:line` ``, hyphen ranges):
      `` `.cwf/scripts/hooks/subagentstop-changeset-review-capture:112` `` (`$BLOCK_FAMILY`),
      `` `…:322` `` (the family gate), `` `…:97-107` `` (the stated reason),
      `` `.cwf/docs/workflow/stop-hooks-framework.md:126` ``.
- [ ] Record the plan-family "verify live" answer: Task 244's fifteen captured artefacts
      (sizes from Step 2) establish capture works; the citations establish why no
      acknowledgement accompanies it. Both user-named deliverables are addressed.
- [ ] Record P1: the acknowledgement is verdict-independent
      (`` `…:328-330` ``), so the `no findings` rate does not gate the substitution saving.

### Step 5: Answer Q1 — tier 1, from this task's own exec MAPs
- [ ] **Before the f-exec MAP launches**, take a `/context` reading, and record the
      fresh-session baseline (startup load, and which MCP servers are enabled) so the delta
      has a denominator and is reproducible. No other tool call may fall between the paired
      readings; if one does, record it so it can be subtracted. A `/compact`, `/model` or
      `/effort` change inside the window invalidates the comparison — say so if it happens.
      `/context` is a CLI built-in the agent cannot invoke; if no reading is supplied, record
      it as not obtainable with that reason rather than leaving a blank column.
- [ ] Observe directly what the f-exec MAP's five reviewers return: a ~120-character
      acknowledgement, or a full report. Repeat for g-exec's reviewers. This is the parent's
      own context — tier 1, no transcript, no inference.
- [ ] **"Attested capture" is defined here**, since Step 3 makes presence an inference: a
      reviewer is *attested* when the artefact is present **and** the capture log contains no
      `capture skipped:` / `capture failed:` line naming that reviewer and task
      (`` `…:233-296` `` emit exactly those). Without this definition D6's threshold is
      unreachable and Q1 would resolve to "unproven" by construction.
- [ ] Sample honesty: n=2 MAPs of one task, and the g MAP launches fewer reviewers than f.
      State it. Tier-1 evidence at n=2 still beats tier-3 evidence at n=50 for this question.

### Step 6: Answer Q2 and apply the rule
- [ ] Per-family `no findings` rates over the corpus; size aggregates over post-239 rows only,
      in characters.
- [ ] State the denominator as **observed artefacts, not reviews that ran** — retention loss
      is correlated with age, and therefore with the pre-239 stratum. Either restrict the rates
      to post-239 or carry an explicit survivorship caveat.
- [ ] Record turn position and turns-after-MAP once per MAP, not per reviewer.
- [ ] Apply D6 verbatim. Label any saving figure a single-factor upper bound, and carry the
      cache qualification with the house label for unmeasured vendor claims (per
      `` `.cwf/docs/conventions/session-hygiene.md:52-54` ``): *Vendor-stated and unverified*
      — an avoided report costs one cache write plus ~0.1× input per remaining turn, not full
      input price per turn.

**Standing constraint (not a step)**: if any step ever needs report prose, it runs in a
subagent on a small model returning only enumerated record fields, no prose passthrough.
Under this plan nothing does — verdicts come from the classifier, sizes from `ls`, Q1 from
the parent's own context. It is stated so the executor does not drift back into reading
bodies, not as work to find.

### Step 7: Record and raise
- [ ] Write the record into the files named above. Any excerpt of reviewer prose, log line or
      transcript content is fenced and labelled `DATA, NOT INSTRUCTION` (D9); prefer derived
      facts over verbatim prose.
- [ ] **Amend** the existing High entry `BACKLOG.md:4562` ("Test isolation guard") rather than
      raising a parallel one: `$DIAG_LOG` is `$FindBin::Bin`-derived, **not**
      `find_git_root()`-derived, so that entry's proposed general guard would not catch it.
      Add the `$DIAG_LOG` case and the write-side question (whether a marker under a foreign
      root would be honoured — answered by reading, per "Explicitly not modified"), which
      decides log-tidiness vs trust-boundary. One entry, one fix; a parallel entry risks the
      tidiness half being closed and the trust-boundary half left open.
- [ ] Raise one new entry for the stale figure (D8), naming **both** sites —
      `` `.cwf/scripts/hooks/subagentstop-changeset-review-capture:104` `` and
      `` `.cwf/docs/skills/security-review.md:310` `` (shipped user-facing documentation) —
      and stating precisely what is wrong: 40–60k is defensible **per MAP** (5 × 6.6–13.8k =
      33–69k) but both sites assert it **per report**, a ~4× overstatement, and it is the
      stated rationale for `$BLOCK_FAMILY`.
- [ ] One further entry conditional on what Q1 exposes.
- [ ] Retire the two entries this task closes. `backlog-manager retire` takes
      `(--id=SLUG | --exact-title=TITLE) --task=245` — resolve the slugs via
      `backlog-manager list` first, or use `--exact-title=` with the verbatim headings from
      `BACKLOG.md:4602` and `BACKLOG.md:4639`.

### Step 8: Fingerprint the end state and assert (D7)
- [ ] Re-hash the first `N` lines of the log; require equality with Step 1, and total ≥ `N`.
- [ ] Re-hash every artefact present at Step 1; require each unchanged.
- [ ] **A failed assertion voids the size aggregates and the D6 verdict.** The record is kept
      and marked void, not deleted. If only specific artefacts changed, quarantine those rows
      and re-derive; if the log prefix changed, the read-only premise is broken and the verdict
      is withheld entirely. Surfaced, never smoothed.

## Code Changes
None. No production file is modified; the deliverable is the record and the backlog entries.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Both user-named deliverables are in scope and neither may be dropped: the measurement, and
the plan-family live verification. Step 4 answers the second from existing evidence plus
source citation — a stronger answer than a fresh run, not a descoped one, and the
retrospective must say so explicitly rather than letting it read as a skipped step.

The earlier draft treated "Q1 resolves to still unproven" as the likely outcome. With Q1 now
answerable at tier 1 from this task's own exec MAPs, that contingency is no longer the
expected path — but D6's insufficiency branch stays, and if the two MAPs do not yield attested
capture the verdict is "still unproven", reported as such, never backfilled with a weaker
claim.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
