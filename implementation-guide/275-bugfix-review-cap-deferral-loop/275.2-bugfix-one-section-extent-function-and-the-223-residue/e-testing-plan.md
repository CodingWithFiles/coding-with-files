# The 223 residue and the two live defects - Testing Plan
**Task**: 275.2 (bugfix)

## Task Reference
- **Task ID**: internal-275.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.2-one-section-extent-function-and-the-223-residue
- **Template Version**: 2.2

## Goal
Correct the two defects the withdrawn Task 223 doc review left behind — a preserved report
that misreports whether its changeset was reviewed, and a diagnostics path that fails
silently — and sweep every recorded argument that still rests on that withdrawn review.

## Test Strategy

### What this task is, for testing purposes
**Two defect fixes on fail-open paths, plus a documentation sweep.** Three properties follow.

1. **The failure direction that matters is a confident wrong positive.** Both defects produce
   an assertion that is false rather than an error that is visible: `Over cap: no` on an
   unreviewed changeset, and a diagnostic that simply is not there. Every case below is written
   so that the *old* behaviour fails it — a test that only checks the new happy path would pass
   over both defects.
2. **Regression-first, and for the right reason.** Each fix gets a case demonstrated failing at
   `be711925`. That is not ceremony here: the `Over cap` defect's whole shape is "the value is
   plausible", so a case that cannot fail before the fix is not evidence the fix did anything.
3. **Fixtures come from the real producer, never from hand-written bytes** — except where the
   test's subject *is* a malformed or forged artefact, in which case the forgery is the point
   and is written deliberately. Keeping those two apart is what makes TC-5 and TC-6 meaningful.

### Three cases, not two, for the `Over cap` before/after
The obvious shape — one fixture, `no` before and `yes` after — **is unattainable**, and
assuming it is how the oracle collapses. At `be711925` the producer emits no cap record at all,
so the same artefact run through the *fixed* consumer reads `unknown (no-record)`, not `yes`.
TC-1/TC-2/TC-3 are the three cases that shape actually needs.

### Test Levels
- **Unit** — the record's grammar and the value table (`t/review-report-preserve.t`), and the
  producer's derivation (`t/security-review-changeset.t`).
- **Integration** — the producer→consumer pair end to end; the capture hook against real
  throwaway git repos.
- **Negative / adversarial** — a forged duplicate record, the legend line, a diff-body copy, a
  non-ASCII digit, a dangling symlink, a symlinked log file.
- **Regression-first** — TC-1, TC-9, TC-14 and TC-20, each demonstrated failing at `be711925`.
  (This list and § Validation Criteria are the same four; they are stated twice because the
  levels section is what a reader skims, and they must not drift apart.)

### Coverage Targets
- Every row of `c-` D2's value table has a case, including `no-record`, which is the row
  **every artefact already on disk** takes when the producer lands.
- Every destination in `d-` S3 has an availability case and a failed-write case — the two are
  different predicates and the second is the one round 1 of `d-` missed.
- Every member of the sweep denominator is dispositioned, and the two inverted passages are
  checked for conclusion-survival rather than for wording.

### What is deliberately not tested, and why
- **Whether a hook's stderr reaches the session transcript.** **OD-D is settled**: the owner
  took `c-` D5's "does not surface" branch, so nothing depends on it and there is no signal to
  test. It could not have been a test in any case — nothing in `t/` can pin it, the only
  method reads the session transcript, which `glossary.md:490-493` already records as a
  **rejected** dependency ("depends on an undocumented file format"), and a recorded result
  would be true of one Claude Code build. What TC-16 asserts instead is the *absence* of a
  write and of output, which is a testable property of the accepted loss.
- **`append_diagnostic`'s own contract.** Unchanged by this task and asserted by
  `t/subagentstart-changeset-review-ledger.t:186`; re-asserting it here would be a second home.

## Test Cases

### Functional Test Cases

#### § A — `Over cap`: the three-case demonstration

- **TC-1 — The defect, at `be711925`.** *Given* a genuinely over-cap changeset run through the
  real helper and preserved, *when* the header is read, *then* it says `Over cap: no`.
  **Must fail after the fix.** This is the defect stated as a test.
- **TC-2 — The fix.** *Given* the same run through the new producer, *then* the header says
  `yes`. **The fixture is produced by the helper in-test**, never committed bytes.
- **TC-3 — The pre-upgrade artefact.** *Given* TC-1's artefact (no cap record) run through the
  fixed consumer, *then* `unknown (no-record)`. This is what a real artefact already on disk
  produces in the field, and the only end-to-end exercise of that row.

#### § B — The producer's derivation

- **TC-4 — Breach with no resolvable phase letter.** *Given* an over-cap run whose wf step does
  not resolve, *then* the cap record reads `breach yes` **and no `# breach …` record is
  present**. Extends `t/security-review-changeset.t:2229-2236`, which already pins that path.
  This is the case that catches a `$breach ? 'yes' : 'no'` derivation — the defect re-shipped
  inside its own fix.
- **TC-5 — The record is unconditional.** *Given* a within-cap run, *then* the cap record is
  present and reads `breach no`. Absence of the record must never be how `no` is reached.

#### § C — The consumer's grammar and value table

- **TC-6 — A forged duplicate.** *Given* a second `# cap … breach no` line inside the block on
  a run where no `# breach` is emitted, *then* `unknown (malformed)` — **not** the first or last
  match. Duplication is the forgery route a correct grammar does not close.
- **TC-7 — The legend and the diff body.** *Given* the producer's own legend line (which sits
  *inside* the block) and *given* a diff-body line containing the literal record, *then* neither
  changes the value. The diff-body protection is incidental (`+`/`-`/space prefixes), so it is
  asserted rather than assumed.
- **TC-8 — Grammar boundaries.** A non-ASCII digit (`# cap production ١ …`) does not satisfy the
  record; an unchomped match finds nothing (asserted via a record at the block's end, which is
  where the `\z` failure would show); a block with no `# changeset-context: end` terminator
  inside the bound reads `unknown (malformed)`.
- **TC-9 — Staleness, demonstrated failing at `be711925`.** *Given* a preserve in a round where
  the changeset helper did not re-run, *then* `unknown (stale)` — by comparing `# anchor`'s
  12-char prefix against `substr($marker->{rev},0,12)`. Before the fix the previous round's cap
  fact is reported as current.
- **TC-10 — A marker with no `rev`.** *Given* a pre-Task-274 marker, *then* `unknown (no-rev)`
  — not an uninitialised warning and not `(stale)`.
- **TC-11 — The cross-check.** *Given* a cap record saying `no` beside a `# breach …` record,
  *then* `yes`. *Given* `yes` with no `# breach` (the legitimate no-phase-letter case), *then*
  `yes` stands — the asymmetry is deliberate and must not be inverted.
- **TC-12 — Open failures never read as a measurement.** *Given* an absent artefact, a dangling
  symlink, a symlink to a real file, and an unreadable file, *then* each reads
  `unknown (unreadable)` and **never** `no` or `n/a`. The dangling case is why the `-e`
  pre-test had to go: `-e` follows symlinks, so it fails and falls through to the no-file branch.
- **TC-13 — The plan family.** *Given* a plan-family preserve, *then* `n/a`.

#### § D — Diagnostics

- **TC-14 — The defect, demonstrated failing at `be711925`.** *Given* the real hook firing in a
  git repository with **no `.cwf/`**, *then* a diagnostic is written. Before the fix it vanishes.
- **TC-15 — The failed-write fall-through.** *Given* destination 1's parent is a good directory
  **but its log file is a pre-planted symlink**, *then* the line lands in destination 2.
  This is the case an availability pre-test cannot see, and it is the one `d-` round 1 missed:
  `append_diagnostic` returns 0 on a failed `sysopen`, `binmode`, `print` or `close`, and the
  walk must advance on that return, not on a `-w` guess.
- **TC-16 — Exhaustion is an asserted silence.** *Given* both destinations unavailable, *then*
  **no file is written anywhere and the hook emits nothing**, and it still exits 0 (`:74`).
  That is `c-` D5's accepted loss stated as an assertion. Asserting the silence matters
  because the alternative — leaving exhaustion untested — is indistinguishable from a walk
  that wrote somewhere unexpected.
- **TC-17 — Throwaway-repo isolation.** *Given* the real hook fired in a throwaway repo, *then*
  **nothing** is written into this checkout. Run against a genuine temp repo, never a mock: the
  defect is about which root resolves.
- **TC-18 — Base-guard availability.** *Given* the scratch base absent, a symlink, or not a
  directory, *then* that destination is unavailable and the walk continues — never a silent
  zero-return.
- **TC-19 — The interpolated repo root is scrubbed.** *Given* a firing repo whose path contains
  a newline or a control byte, *then* the diagnostic line carries neither and no extra line is
  forged in the shared log.

#### § E — The classify defect and the sweep

- **TC-20 — The wrong artefact decides, demonstrated failing at `be711925`.** *Given* both a
  stale `-docs.out` and a current primary present, carrying **different** context states,
  *then* the resolved state comes from the primary. Editing the existing expectation to the new
  order would assert the implementation, not this.
- **TC-21 — TC28 re-cased.** The existing `t/security-review-classify.t:520-531` writes a
  `-docs.out` the producer no longer emits and its comment restates the withdrawn premise. It is
  re-cased or retired — not silently "changed with" the order.
- **TC-22 — The denominator is closed**, and each member is dispositioned. Both inverted
  passages state a reason that survives the doc review's removal **with their conclusions
  intact**; `doc_pathspec`, `extra_sweep` and the window-optional rule are still present, and
  `extra_sweep` carries its reason at the line.
- **TC-23 — Generated output, not source.** *Given* a representative skill re-run, *then* its
  **generated** output carries no text asserting a doc review, and the preserved header carries
  a value from the new table. Source grep cannot catch a runtime value — the Task 59/90 class.
- **TC-24 — The counts are gone, not updated.** *Given* `security-review-changeset:1282`,
  `security-review.md:292` and `glossary.md:347`, *then* none carries a record-type **count**,
  and the `security-review.md` example block **does** carry the new record. Correcting "three"
  to a new figure would re-arm the defect for the next record.

### Non-Functional Test Cases
- **NFR-1 — No cost class change.** Both changed paths run once per preserved report and once
  per captured diagnostic. **No timing threshold is asserted**: `b-` NFR1 states that R4 carries
  no gate here, and an unfailable criterion is worse than an absent one.
- **NFR-2 — The manifest is refreshed in the commit that changed the file.** Asserted by
  `cwf-manage validate` clean at every checkpoint, not batched at the end.
- **NFR-3 — `CWF::Common` is unmodified.** `append_diagnostic` and `_scratch_levels` are
  untouched; the tier guard is hook-local, with its reason recorded at the line citing
  `Common.pm:149-151`.
- **NFR-4 — Nothing is disabled, skipped or marked TODO to reach green.**

## Test Environment

### Setup Requirements
- **Throwaway git repos are real repos in a temp dir**, created and torn down per test. TC-14,
  TC-15, TC-17 and TC-18 are meaningless against a mock: the defect is which root resolves and
  which open fails.
- **Forged artefacts are written deliberately and only where the forgery is the subject**
  (TC-6, TC-7, TC-8). Everywhere else the artefact comes from the real helper.
- **Unwritable and symlinked destinations** are constructed, not simulated — TC-15's subject is
  `O_NOFOLLOW` returning 0 on a real symlink.
- **No database is involved**, so the project's test-database rule does not apply — stated so
  its absence is not read as an oversight.
- Perl core only; POSIX only; `use utf8;`.

### Automation
`prove -r t/` bare — `PERL5OPT=-CDSLA` is already in the session env and an inline assignment
trips a permission check. Every commit green on its own.

Files: `t/security-review-changeset.t` (§ B), `t/review-report-preserve.t` (§§ A, C),
`t/subagentstop-changeset-review-capture.t` (§ D), `t/security-review-classify.t` (TC-20, TC-21).
§ E's remainder is verified by inspection and by TC-23's generated-output check.

## Validation Criteria
- All 24 functional cases pass; NFR-1 to NFR-4 hold.
- **TC-1, TC-9, TC-14 and TC-20 are each demonstrated failing at `be711925`** before their fixes
  land. A fix whose test cannot fail beforehand is not evidenced.
- `cwf-manage validate` clean at every checkpoint, no sha256 violation.
- The review window is re-measured after S3 and after S5, **and acted on**: an over-cap result
  obliges splitting the changeset and re-anchoring per the parent's recorded route.
- OD-D is settled (`c-` D5's branch taken); TC-16 asserts the resulting silence.

## Decomposition Check
No signals fire after the split.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec 275.2
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All planned cases pass. Each defect was shown failing first in a tree extracted at
`be711925`.

## Lessons Learned
Extracting the baseline tree with `git archive` gives regression-first proof without touching
the working tree.
