# Cluster code with HDBSCAN to find refactor targets - Retrospective
**Task**: 258 (discovery)

## Task Reference
- **Task ID**: internal-258
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/258-cluster-code-with-hdbscan-to-find-refactor-targets
- **Template Version**: 2.2
- **Retrospective Date**: 2026-08-29

## Executive Summary
- **Duration**: 2 days (estimated: 1–2 days, variance: 0%)
- **Scope**: Delivered as planned — two independent corpora (Perl subs with comments
  retained, markdown units), embedded through the local all-MiniLM-L6-v2 fan-out,
  clustered by a hand-rolled HDBSCAN, ranked and reported side by side. Nothing was
  descoped; three deviations from the design were recorded rather than absorbed.
- **Outcome**: Success. The pipeline ran end to end in ~41 s over 5,664 units, produced
  a ranked report with `file:line` provenance, and yielded two new BACKLOG entries plus
  corroboration for three existing ones. The deliverable was candidates and evidence,
  not refactors — which is what the task asked for.

## Variance Analysis
### Time and Effort
- **Estimated**: 1–2 days overall (the plan did not break the estimate down by phase)
- **Actual**: 2 calendar days
  - Planning through testing plan (a–e): 2026-08-28, five checkpoint commits
  - Implementation exec (f): 2026-08-29
  - Testing exec (g): 2026-08-29
  - Retrospective (j): 2026-08-29
- **Variance**: within estimate. The estimate held for an unexpected reason: the
  clustering itself was cheap and the *extraction* was expensive. A hand-rolled Perl
  masking scanner absorbed most of the implementation phase, and four separate
  mis-reads had to be found and fixed before the corpus was trustworthy.

### Scope Changes
- **Additions**:
  - `evidence/common.py` — not in the plan. Four independent derivations of the scratch
    path, repo root and safe-write logic (three Python, one shell) had accreted across
    the pipeline; the improvements reviewer named it and it was collapsed into one
    module during the f-phase fix pass.
  - `--dump-mask` debug mode on `extract-perl.pl` — added while diagnosing the scanner
    mis-reads and deliberately kept, because the next person to touch the masking
    scanner will need exactly it.
  - Three committed test harnesses (`test-extraction.py`, `test-guards.py`,
    `test-sweep.py`) rather than hand-transcribed results. The plan called for executing
    test cases; making them re-runnable was a judgement call taken during g.
- **Removals**: none. Three **deviations** were recorded in the source that implements
  each, rather than being silently taken:
  1. Markdown sections form a flat partition, not D4's same-or-higher-level nesting —
     the nesting rule contradicts D4's own exact-identity reconciliation and would make
     every parent/child pair a containment cluster.
  2. Reconciliation gates **named** units only; anonymous subs are reported beside the
     figure. The baseline regex is structurally incapable of seeing 1,167 anonymous
     subs, so comparing totals against it was never a reconciliation.
  3. Clusters whose median member is under 3 lines are excluded from the ranking.
- **Impact**: no timeline effect. The additions were all consolidations or diagnostics
  that paid for themselves inside the same phase.

### Quality Metrics
- **Test Coverage**: TC-1 … TC-27 plus the non-functional cases, executed via three
  harnesses — 18 checks, 19 checks, and a PASS respectively, 0 failed. Eleven guards
  observed failing on deliberately broken input; the NFR4 sweep seeded with six
  distinct violations, failing on all six. Two cases recorded as **untested rather than
  passed**: the endpoint-unavailable verdict path (services were up throughout) and the
  containment-cluster exclusion (no containment cluster occurred in the live run, so it
  is asserted on a synthetic nested pair).
- **Defect Rate**: nine real defects, every one found by a guard rather than by
  inspection. Four Perl scanner mis-reads (each silently blanking a contiguous tail of a
  file), the excess-of-mass root-inclusion bug, the `git ls-files` cwd-anchoring bug, a
  fence breakout in the committed report, the stamp-check ordering in `cluster.py`, and
  the NFR4 sweep echoing its own leak needles to stderr. Zero known defects outstanding.
- **Performance**: ~41 s end to end against a 15-minute NFR1 target. `prove -r t/`
  Files=90, Tests=1504, PASS. `cwf-manage validate: OK`.

## What Went Well
- **The reconciliation trip found every scanner defect.** Four mis-reads
  (`substr` matching `sub`, `$q = 1` read as `q` with delimiter `=`, `!/^\s*$/` read as
  `s` with delimiter `*`, `qr{...}m,` read as a fresh `m`) each silently blanked a
  contiguous tail of a file. None was visible in the output; all four surfaced as a
  non-zero residual. Final residual **0**, zero of 176 files diverging.
- **Making the trip refuse to write was the right call.** It unlinks any previous
  `units.jsonl` and exits 3, so a failed reconciliation cannot leave a stale corpus that
  the next stage silently consumes.
- **The degeneracy sweep caught what the oracles could not.** The three planted-blob /
  uniform-noise / brute-force-linkage oracles all passed while the root node was being
  included in excess-of-mass selection — the root beats every partition of itself, so
  the live run produced 0 clusters and 100% noise. The oracles pass because the root
  loses on easy inputs. Only sweeping 12 parameter pairs and noticing that exactly one
  produced clusters exposed it.
- **Seven reviewer invocations across two phases earned their keep.** The fence breakout
  was found independently by the security and best-practice reviewers; the `common.py`
  consolidation came from the improvements lens; the harnesses-held-to-a-lower-standard
  class was found independently by both g-phase reviewers.
- **Reuse assessment was honest in both directions.** The sibling project E embedding fan-out and
  summariser were reused; its pgvector repository was rejected, and the pipeline
  contains no database client of any kind — which is a stronger guarantee than
  "read-only" and is stated as such in the report.

## What Could Be Improved
- **The leak sweep was itself leaking.** `report.sweep` interpolated the offending
  string into its own stderr, so running the seeded-violation suite printed the absolute
  repo root, the euid scratch base, the dashed scratch form and the username to a
  console an operator transcribes into a committed workflow file that nothing sweeps.
  The check that exists to keep those strings out of committed text was emitting them.
  Generalisable: **a detector must never quote its needle.**
- **An identity check ran after the parse it was meant to protect.** TC-13 exited 1 with
  a `JSONDecodeError` instead of exit 5 with `STALE VECTORS`, because the stamp
  verification sat downstream of `json.loads`. An identity check that only runs on files
  intact enough to parse is not an identity check.
- **A substring check stood in for a structural property.** The NFR4 sweep used a
  non-greedy regex to find its containment marker, so it found the marker on the
  *fragment* left by a fence that had already broken. TC-24 was verified against the
  same broken parse the defect exploited, and passed while the property failed.
- **The design carried an unmeasured figure.** D6 recorded the dense distance matrix as
  "~8 MB", computed for n≈1000 before either corpus was sized. The real figure is
  ~64 MB. Harmless here; the habit is not.
- **The harnesses were initially held to a lower standard than the code they test** —
  generated Perl interpolated paths into single-quoted source, lacked
  `use strict`/`use warnings`, and scored any death as a pass. Both g-phase reviewers
  found this class independently.

## Key Learnings
### Technical Insights
- **A masking scanner for Perl needs three specific guards**, each learned from a real
  mis-read: a lookahead so `substr`/`subtract`/`subs` do not match `sub`; a
  preceding-character exclusion covering sigils and the backslash, so `$q = 1` and
  `!/^\s*$/` are not read as quote-like operators; and trailing-modifier consumption, so
  `qr{...}m,` does not read as a fresh `m` delimited by the comma.
- **Excess-of-mass selection must exclude the root**, not merely discard it afterwards.
  The root's stability is the sum of all its descendants', so it wins every comparison
  and the result is total noise.
- **Stability is a sum of `1/distance`**, which rewards count over substance: eleven
  one-line anonymous subs outranked a nine-file duplicated `_slurp` fivefold until a
  minimum-median-lines exclusion was added.
- **`git ls-files` resolves against cwd.** Both extractors returned an empty corpus and
  **exit 0** when invoked from `evidence/`. A tool that reports success on an empty
  result is a silent-failure surface; the fix is to chdir to the resolved git root.
- **Sandbox netns isolation forces a three-invocation shape**: a sandboxed process
  cannot spawn an unsandboxed child, so extract (sandboxed) → embed (unsandboxed) →
  cluster-and-report (sandboxed) is not a convenience, it is the only available shape.

### Process Learnings
- **Oracles and sweeps find different bug classes.** Oracles verify the algorithm on
  inputs where the answer is known; parameter sweeps verify it does not degenerate.
  A suite with only the former passes a pipeline that returns nothing.
- **Recording a case as "untested" is more useful than stretching it to a pass.** Two
  cases here could not be exercised live; saying so leaves an accurate record of what
  the run actually demonstrates.
- **Deviations belong in the source that implements them**, not only in the workflow
  file. All three are written where the next reader will hit them.
- **"Not new, but wider than recorded" is a real finding shape.** Two existing backlog
  entries already named the test-helper duplication; both scoped it to one file. The
  extent — `run` in 7 files, `_slurp` in 9, `_violation` in 8 — is the contribution.
- **A boundary is not a defect.** The markdown run's top clusters are shared
  `Context` / `Workflow` / `Scope & Boundaries` sections across 11–19 skill files. Those
  files are template-generated and are *meant* to share that structure; recording them
  would have been noise.

### Risk Mitigation Strategies
- The plan's "clusters may be dominated by surface form" risk was real but landed
  differently than predicted: on markdown it dominated exactly as feared, and the
  mitigation that worked was recognising the template origin rather than tuning the
  clustering. On Perl the top clusters were genuine duplication.
- The "analysis-shaped output with no consequence" risk was mitigated as planned — the
  run is not done until backlog entries exist, and two were added.
- The "no clustering library available" risk was retired by the dense implementation, at
  a memory cost eight times the design's estimate and still trivial in absolute terms.
- **Unanticipated**: the extraction, not the clustering, was where the correctness risk
  actually lived. The plan's high-priority risks were all downstream of a corpus it
  assumed would be straightforward to build.

## Recommendations
### Process Improvements
- When a phase adds a detector, test it with a **seeded violation** and check what the
  detector writes as well as what it returns. Both g-phase findings were in the
  detector's own output path.
- Order integrity checks **before** the parse they protect, as a rule, not case by case.
- When a design records a size or a cost, record the `n` it was computed for. D6's
  ~8 MB was not wrong so much as unlabelled.

### Tool and Technique Recommendations
- The reconciliation-trip pattern — an independent count that refuses to write on
  disagreement — is worth reaching for whenever a stage transforms a corpus and the
  output is too large to eyeball. It found four defects nothing else would have.
- Parameter sweeps for degeneracy belong alongside oracles in any clustering or
  threshold-bearing component.

### Future Work
- Two BACKLOG entries added this task: *Versioned command-helpers duplicate their Core
  module* (from the clustering) and *Convention `Applies-to` globs fail the superset
  test* (from the f-phase review). Three existing entries were corroborated and their
  scope shown to be narrower than the problem.
- The two open decisions offered during the task and never answered remain open: the
  **PPI waiver** (keep the hand-rolled scanner, or waive core-modules-only for this
  task-local evidence script), and tightening **NFR4/D9** from "read-only against any
  existing vector store" to "this task opens no database connection of any kind" — which
  is what the implementation actually does.

## Status
**Status**: Finished
**Next Action**: Task complete — merge suggested to the maintainer
**Blockers**: None identified
**Completion Date**: 2026-08-29
**Sign-off**: The maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md`, `b-requirements-plan.md`, `c-design-plan.md`,
  `d-implementation-plan.md`, `e-testing-plan.md`; plan reviews under `plan-reviews/`
- Execution: `f-implementation-exec.md` (commit `2015535c`),
  `g-testing-exec.md` (commit `fa1b97db`)
- Pipeline and deliverable: `evidence/` — `report.md` is the ranked candidate list;
  `README.md` documents the three-invocation run procedure
- Test harnesses: `evidence/test-extraction.py`, `evidence/test-guards.py`,
  `evidence/test-sweep.py`, plus `cluster.py --self-test`
