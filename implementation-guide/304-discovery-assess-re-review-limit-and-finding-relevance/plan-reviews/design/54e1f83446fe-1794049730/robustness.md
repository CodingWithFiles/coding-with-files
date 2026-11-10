<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 304
     Window start: 54e1f83446fe847719ee2822a1827681c76b1114   Run key: 54e1f83446fe-1794049730
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Rework class: 1, 2, 4, 5, 6 old-code (latent in round-1 text); 3 new-code (round-2 per-record catch).

- robustness-1: applied — a round with any non-terminal or uncounted lens is `undeterminable` for count/risk rules; phase censored there, counted.
- robustness-2: applied — escapes name the finding or `phase-only`; only a named finding fires row 3.
- robustness-3: applied — one reason code on > 10 % of records, or `library-croak` on > 3, is fatal.
- robustness-4: applied — an extractor fix re-runs later steps; judgement rows rejoin on the full key, orphans/new rows are errors.
- robustness-5: applied — rework-share cannot stop after round 1.
- robustness-6: applied — unset or empty `user.name` is fatal for `scrub`.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/c-design-plan.md` (design).

The predecessor input is the robustness report from the requirements phase, and its marker names my lens. All four of its findings carry into this design: Author Response dispositions are source-tagged (D6), whole phases are sampled (D4), and the single owner re-check is D11. The plan's own record of last round's robustness findings is also resolved. Historical round limits now come from git per era × phase (D2/D5), and a round with an unusable record is still emitted from its reports. I checked the library claims in D2 against `.cwf/lib/CWF/TaskState.pm`. `phase_round_records` returns unusable runs with a `why` rather than dropping them. `resolutions_read` croaks when `round_family` is undef. The `<lens>-<n>` label behind `finding_key` has been the documented `--finding` form since it was introduced in commit 0c9e808c. The plan-source history artefacts were not needed.

Findings:

1. **Lenses that produced no report count as "no findings" in the replay (D9).** The remaining-count and remaining-risk rules count round r's findings. A lens whose state is `error`, `capture-absent` or skipped, or whose report gets the `uncounted` row, adds zero findings. So a round with a broken lens looks cleaner than it was, and the rule stops early. This task's own round 4 (improvements `capture-absent`) is an example. The bias runs toward "stop sooner", which is the conclusion the replay exists to test. Fix: in D9, say that a round with any non-terminal or uncounted lens is `undeterminable` for count- and risk-based rules (the phase is censored at that round), and report how many there are.

2. **Escapes are joined to findings at the wrong level (D8 row 3 vs D10).** D10 attributes an escape to a task and phase. Row 3 fires per finding: "waived/deferred/declined and an attributed escape". As written, every waived or declined finding in a phase with one escape becomes `waived-escaped`, whether or not it relates to the defect. Fix: either attribute each escape to a finding (lens + label, or `phase-only`) in `escapes.tsv`, or make `waived-escaped` a phase-level outcome reported apart from the per-finding table.

3. **Catching errors per record can hide a systematic failure (Script interface).** A `library-croak` or `unparsed` row is logged and the script exits 0. An API mismatch or a format-detection fault that hits every record would therefore turn the census into an errors file, and the next step would commit the result as data. Fix: make it fatal (the existing `[304] ERROR:` path) when any one reason code exceeds a fixed share of the records attempted, say 10%, or when a `library-croak` hits more than a few records. Cover this with a fixture test.

4. **No rule for fixing an extractor after judgement data is committed (Data Flow 2–6).** "Every later step starts from the committed TSVs", and D8 handles a rubric change. A bug found in `extract-rounds` after step 4 has no stated path. Re-extracting can renumber or remove findings, and `classification.tsv` rows keyed on `finding` would then point at the wrong item or nothing. Fix: state that an extractor fix re-runs every downstream step, joins judgement rows to the new census by `task phase run_key lens finding`, and reports orphaned or new rows as errors rather than reusing them silently.

5. **Rework-share rule is undefined after round 1 (D9).** D8 assigns a rework class only to rounds after the first, so after round 1 the "≥ 50% new-code/oscillation" test has nothing to count. Fix: state that the rule cannot stop after round 1 (or how round 1 is treated) so the replay doesn't apply an implicit default.

6. **Scrub with an empty `user.name` (D12, minor).** If `git config user.name` is unset or empty, the name pattern is empty. It then either matches every line or is skipped, and the design picks neither. Fix: an empty or unset name is a fatal error for `scrub`.

```cwf-review
state: findings
summary: the stopping-rule replay counts a lens that produced no report as zero findings, biasing toward early stops; escapes attributed per phase mark every waived finding there as escaped; per-record error catching lets a systematic extractor failure commit as data; no path for re-extracting after judgements are committed
```