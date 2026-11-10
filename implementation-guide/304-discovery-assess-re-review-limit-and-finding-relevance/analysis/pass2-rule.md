# Pass 2 rule (Task 304)

Committed with rubric v2, before any Pass 1 grade (AC2). The rule is `c-design-plan.md`
§ D13 at `5f201d8d`. These thresholds are what `select-pass2` reads. Each one is the
same number as in D13:

| id | measure | threshold |
|----|---------|-----------|
| C1 | major rate | 0.20 |
| C2 | invalid rate | 0.25 |
| C3 | major + security-lens share | 0.10 |
| V1 | measurement-gap share | 0.20 |
| F1 | invalid + minor rate | 0.50 |

- **Scope of each measure**:
  - C1, C2, V1 and F1 are per lens × band, pooled over eras;
  - C3 covers band 3+ only, pooled over lenses;
  - V1's measurement gaps are `ungradeable`, `undeterminable` and `underivable`.
- **Selection**: a stratum is selected when the Wilson 95 % interval of a measure in
  `data/rates.tsv` contains that measure's threshold.
- **Draw**: 10 more findings per selected stratum, from findings not yet graded,
  ordered with the `scope.md` seed. The 10 are spread across eras in proportion to their
  census counts.
- **Frozen**: the selection is made once, on Pass 1 rates, and written to
  `data/pass2.tsv`. It is not re-run.
