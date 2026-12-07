<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 317
     Window start: c840401c4c2a1ebc85777b73d60f3944c3296ec7   Run key: ce0c50f5da06-1796115391
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — kept FR3a but scoped it to files FR2 does not cover (code, docs, tests), with the same rule set, so there is no second mechanism (Simple)
- improvements-2: applied — one acceptance record defined in Terms and NFR3 (Simple)
- improvements-3: applied — FR5f runs validate/status/prove at main's tip; resolution and binding checks across all refs (Efficient)
- improvements-4: applied — NFR5 now: a failed run never reports success; the clone is disposable (Simple)
- improvements-5: applied — FR3d fixes private locations by rule without a scanner (Useful)

## Improvements review: 317 b-requirements-plan.md

**Inputs.** I read the plan and `a-task-plan.md` (written) in full. `{prior_round_lens_review}`: none, this is the first round. I read the changeset (`security-review-changeset-requirements-plan.out`) as far as its non-plan path, `BACKLOG.md`. That change only renames "redaction" to "privacy" in three backlog entries. It contains no code, so no FR4 rubric item applies. I did not read `plan_source_history[.cwf/docs/workflow/phases.md]`, because the plan cites that file only for the status-values link and none of my findings depend on it. I confirmed against the code that `CWF::ReportPreserve` exists and provides `private_locations` and `normalise_paths`, and that `.githooks/` currently holds only post-checkout hooks.

**Overall.** The plan is close to the smallest set that meets the owner's explicit request. FR1, FR2, FR3b/c, FR4 and FR5 each map to a named deliverable, and I make no premise finding against them. The excess is in four places: overlapping private-location mechanisms, an acceptance record that is not tied to one source, a verification scope wider than its own AC, and an atomicity requirement the clone design already makes unnecessary.

## Findings

1. **FR3a repeats FR2.** FR2 already replaces private locations by code in "every phase file committed through the workflow". FR3a then has the review "normalise" a private location as well. That makes three mechanisms for one class in phase files: FR1 refuses, FR2 rewrites and FR3a rewrites again. The a- request "the deterministic path normalisation can be folded into that" is met by FR2 alone. Fix: delete FR3a and state in FR3 that clear location findings are handled by FR2; AC3 then needs only the planted-term case. Cost: none. Any review-time path rewrite would run the same `normalise_paths` either way, so this removes a second statement of the requirement and a second test, not any coverage.
   Grade: Simple, minor

2. **"Recorded as accepted" appears three times, with no requirement that it is one record.** FR1 (hook bypass), FR3c (the owner's "generic" answer) and FR4/AC5 (accepted tree findings) each depend on an acceptance record. NFR3 requires one rule set for locations but says nothing about one acceptance store. a- left the store open: the scanner's exception file, a review record, or both. If the three drift apart, the cost is ongoing: a finding accepted in review is still refused at commit, or asked about again. Fix: add to NFR3: "One acceptance record, read by the hook, the reviewer and the tree scan; an answer given once applies to all three." Choosing the store stays with c-.
   Grade: Simple, important

3. **FR5f checks more than AC6 tests.** FR5f requires validate, status and the test suite to pass "at each branch tip that ran them before". That means re-running `prove -rQ t/` and every task's status on each tip, including every checkpoints branch, plus establishing which tips "ran them before". AC6 tests only `main`'s tip. The per-tip run is the costly part. The things that actually break across all refs are unresolved SHAs and run keys and failing seals, and FR5f's first three clauses already check those on every reachable commit. Fix: limit the validate/status/prove clause to `main`'s tip, matching AC6, and keep the resolution and seal checks across all refs. Cost: a regression that appears only at an old checkpoint tip's test suite is not caught. Those tips are archival and are never built again.
   Grade: Efficient, minor

4. **NFR5's all-or-nothing requirement is already covered by FR5a and FR5f.** The rewrite runs only on a disposable clone (FR5a), and success means the clone passed verification (FR5f). An interrupted or failed run therefore costs one re-clone. Requiring the run to leave "either the clone's original refs or a fully verified result" forces transactional ref handling to protect a scratch copy. The only real hazard is a half-rewritten clone being taken as done, and a weaker rule covers that. Fix: replace the bullet with "a failed or interrupted run never reports success; only a run that completes FR5f's checks reports success." Cost: a failed clone has to be discarded by hand instead of being rolled back.
   Grade: Simple, minor

5. **FR3d treats a private location as ambiguous when no scanner is present.** FR3d makes every finding ambiguous when no scanner is configured. But a private location is defined by Task 316's rule set in CwF itself (`CWF::ReportPreserve::private_locations`), not by the scanner, and FR2 fixes it by code regardless. As written, an install without the scanner would ask its owner about paths that CwF already fixes by rule, which goes against the Trade-offs line that "anything a deterministic rule can fix is fixed by code and never put to the owner". Fix: "with no scanner configured, private locations are still fixed by rule (FR2); every other finding is ambiguous."
   Grade: Useful, minor

```cwf-review
state: findings
findings: 5
summary: review-time path fixing repeats commit-time normalisation; acceptance record not required to be single; rewrite verification and atomicity scoped wider than a disposable clone needs
```