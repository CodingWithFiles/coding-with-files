<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 302.6
     Plan revision: afc82a4e43824a891ef9075923e6f14a966eab98   Run key: afc82a4e4382-1791891772
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied (FR7, NFR3, NFR5) — one version-independent %ROUND_LETTER (plan = all of %PLAN_SHAPED) plus keeps_rounds($letter, $version) at the dispatch points; the croak is dropped: a forgotten site gets the stricter v2.2 gates, never none, and the v2.1 byte-identical tests catch a change. Also removes robustness-1/2's breakage.
- improvements-2: applied (NFR4, NFR3) — %ROUND_TREES is selected by version (v2.2 plan records take the start/end spec with $REV_RE) and gains the migration's `<field> not recorded` form; the new Common regex is dropped; $RUN_KEY_RE stays on migrated run lines.

**Improvements review: 302.6 `d-implementation-plan.md` (implementation)**

**What I read**
- **Prior plans:** `a-`, `b-` and the `c-` body (lines 1–518: decisions, interfaces, validation) were read in full. The `c-` review blocks (519–796) were not read. I did not open the parent's plans; nothing in this review needed them.
- **`prior_lens_review`** (design run `8519e7aea988-1791886426`): read whole, and its marker names improvements. All three of its findings are reflected in `b-`/`c-` as they stand: the migrated-rounds record names its runs, the migrated disposition quotes that record, and the route clause is gone from FR11.
- **Input defect:** `prior_round_lens_review` was given as "none — first round on this plan file", which is wrong. The plan already carries round `f5214fcdeb8e-1791891266`, and `plan-reviews/implementation/` holds three run directories. This is the v2.1 "untracked plan reads as first round" behaviour this task exists to fix. I took no predecessor report. From the plan's own block I confirmed that round 3's improvements findings are applied: `layout_of` is the single format-to-layout map, and `control:120` is untouched.
- **Source histories:** 8 supplied, none read. The questions below were settled against the code at HEAD.

**Findings**

1. **The version-keyed `%ROUND_LETTER` makes about 25 call sites carry a version, when only round-keeping membership differs between versions.** (Primary Changes, `TaskState.pm` first bullet; Step 2 "lookups that `croak` on a missing or unknown version"; the Code Changes table.)
   - **Problem (R3):**
     - The letter-to-phase mapping (`b→requirements`, `c→design`, `d→implementation`, `f`, `g`) is the same in v2.1 and v2.2. Only *whether* `b`/`c` keep rounds changes.
     - Because the lookups croak without a version, every caller of `round_letter`/`round_phase`/`round_family` needs one. That is 38 references at HEAD, including the internal TaskState callers `round_record_read:1088`, `compose_round:1163`, `phase_round_records:1266`, `:1337`, `:1388`, `:1576`, `:2184`, `:2635`, `:2701`, `:2848`, `:3701`, plus `status-aggregator-v2.1:367`.
     - `status-aggregator-v2.1` is not in Files to Modify.
   - **Simpler alternative:**
     - Keep a single version-independent table: the v2.2 one, with plan = all of `%PLAN_SHAPED`.
     - Add one predicate, e.g. `keeps_rounds($letter, $version)`. It is consulted only at D8's existing dispatch points: producer, `review-report-preserve`, `plan-mechanical-check`, `plan-round-resolve`, `closure_refusal`, `control`, the two record helpers and the status walk. Those points already have to read the version.
   - **Trade-off:**
     - The croak rule exists so that a forgotten caller cannot skip gates (round-3 robustness).
     - With the union table no lookup ever returns undef for `b`/`c`. A forgotten site therefore applies the stricter v2.2 behaviour rather than skipping gates, which is the fail-closed direction.
     - The cost is that the same forgotten site could change v2.1 behaviour. Step 7/11's byte-identical v2.1 `control`/stdout tests and the FR7 replay would catch it.
     - Ongoing cost falls too: one predicate at about 8 points instead of a version argument threaded through every record reader. That also leaves less to delete when v2.1 is dropped (D13).

2. **The new 40/64-hex object-id regex in `Common` duplicates an existing record grammar.** (Primary Changes: `Common.pm` bullet and TaskState "record field checks before use"; Step 4 "an `end` that is not 40/64 lowercase hex".)
   - **Problem (R3, R1):**
     - `%ROUND_TREES` (`TaskState.pm:1133`) already validates `start`/`end` with `$REV_RE` (`Common.pm:856`, 40-hex). Both `compose_round` and `_round_parse` use it, so any `{key, record}` that `previous_round` gets from `round_record_read` already passed that check.
     - Admitting 64-hex in one place is inconsistent. The marker (`Common.pm:987`, `:1188–1189`), the anchor (`TaskState.pm:719`, `:851`) and the window grammar are all 40-only, so a 64-hex `end` could never have been written there.
   - **Simpler alternative:**
     - Select `%ROUND_TREES` by version: a v2.2 plan record takes the changeset spec (`start`/`end`, `$REV_RE`).
     - Add the migration's `<field> not recorded` form as an alternative in that same table, so writer and parser keep a single grammar.
     - Drop the new `Common` regex and the separate "before use" check. Keep `$RUN_KEY_RE` on the run keys of `migrated` records, which have no existing check.
   - **Trade-off:** none for this repository. SHA-256 object ids would need a project-wide widening of `$REV_RE`, not one new site.

**Not findings**
- No premise finding. v2.2, the migration, and the validate-only history check are owner decisions (`a-` § Explicit request).
- `layout_of`, the shared `max_review_rounds` predicate (no dependency cycle: `Validate::Config` does not use `TaskState`), the move of `classify_report` with named arguments, and the notice gated on "older than the pool" are each the smaller option I could find.

```cwf-review
state: findings
summary: round-letter lookups keyed by format version force a version argument through about 25 call sites (status-aggregator among them, unlisted) when only round-keeping membership differs — keep one table plus one predicate at the existing version dispatch points; the new 40/64-hex object-id regex duplicates the round record's existing 40-hex start/end grammar — version-select that table instead
```