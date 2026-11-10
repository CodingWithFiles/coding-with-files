# Scope and sample (Task 304)

Committed before any extracted data (AC2). The rules are not copied here; they are
`c-design-plan.md` at commit `8ed5012f`:

- **Scope**: § D3 — every task with a preserved per-lens run directory under
  `implementation-guide/**/{changeset,plan}-reviews/`, up to and including Task 303;
  Task 304 itself excluded; flat per-lens reports and wf-prose-only rounds reported as
  gaps.
- **Unit and strata**: § D4 — the round is counted, the phase is sampled; rates
  `min(1, 20 / N_cell)` for single-round phases (floor 2 per non-empty cell), three times
  that for multi-round phases (capped at 1), every phase with an owner record in full;
  the 400-finding cap halves the rate-driven part only.
- **Seed**: `8ed5012f875c` (the `c-` checkpoint). Phases within a cell are ordered by
  sha256 of `<seed>:<task>:<phase>`.

## Applied rates
From `scripts/draw-sample` (Step 3); the per-cell rates and counts are
`data/sample-rates.tsv`, the phases `data/sample.tsv`.

- The rate-driven part held more than 400 findings at the full rates, so the rates were
  halved three times (multiplier 0.125). At that point every stratum was at or near its
  floor of 2, and the rate-driven part held 139 findings.
- **Overrun, accepted and recorded as D4 says**: the classification set is 74 phases and
  2559 findings. 46 phases (1795 findings) are owner-record phases, which D4 draws in full
  and the cap never cuts; 17 multi-round phases hold 603 and 11 single-round phases 161.
  D4's bound of "69 records in 19 tasks" assumed far fewer findings per owner-record phase
  than the census found: these are the long phases (302.5 `d-` alone has 21 rounds).

## Revision (2026-11-07): two-pass sample
The rule above is superseded, and its 2559-finding set graded nothing. When judgement
was due to start, the owner judged that grading 2559 findings would spend the effort on
minor findings, and asked for a light, unbiased first pass followed by a focused second
pass. The new rules are `c-design-plan.md` at the `c-` checkpoint `5f201d8d`:

- **Unit and strata**: § D4. The round is counted and the finding is sampled. Pass 1 takes
  5 findings per era × band × lens cell (300), with `uncounted` rows excluded. The
  decision set takes the next round in full for every Re-review where the model
  recommended waive.
- **Pass 2**: § D13, with its thresholds in `pass2-rule.md`.
- **Seed**: `5f201d8d85eb` (the `c-` checkpoint). Findings within a cell are ordered by
  sha256 of `<seed>:<task>:<phase>:<run_key>:<lens>:<finding>`.

This revision is committed before the new draw.
