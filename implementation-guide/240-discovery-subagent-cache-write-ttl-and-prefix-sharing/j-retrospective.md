# Subagent cache-write TTL and prefix sharing - Retrospective
**Task**: 240 (discovery)

## Task Reference
- **Task ID**: internal-240
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: discovery/240-subagent-cache-write-ttl-and-prefix-sharing
- **Template Version**: 2.2
- **Retrospective Date**: 2026-08-15

## Executive Summary
- **Duration**: ~1 hour wall-clock (22:22–23:21 across seven checkpoints), against an
  estimate of 1 day — but wall-clock is the wrong unit here, see Variance Analysis.
- **Scope**: Delivered as commissioned, with one deliberate widening. The backlog item asked
  two questions; the investigation answered both and added two further verdicts (V2, V3) that
  the evidence made available at no extra cost. Nothing was descoped.
- **Outcome**: Both commissioned questions carry recorded verdicts with evidence. The TTL
  half confirms the owner's stated prior for the mechanism that matters, but leaves one
  clause explicitly `unverified` rather than pretending to close it. The prefix half found a
  real, currently-forfeited saving that nobody had asked about.

## Variance Analysis

### Time and Effort
- **Estimated**: 1 day, complexity Medium, no per-phase breakdown recorded in `a`.
- **Actual** (checkpoint to checkpoint):
  - Planning (a): 4 min · Requirements (b): 4 min · Design (c): 6 min
  - Implementation plan (d): 7 min · Testing plan (e): 1 min
  - Implementation exec (f): 32 min · Testing exec (g): 9 min
- **Variance**: −95% against wall-clock, which flatters the estimate rather than beating it.
  The estimate was in human-days; the work was done by an agent at machine pace, so the two
  numbers are not commensurable and the variance figure carries no signal about estimation
  quality. The unit that *does* have signal is token cost: roughly 1.5–2M tokens, dominated
  by the seven-reviewer fan-out across the two exec phases. Against the saving the task
  identified (~4,074 tokens per plan MAP), this task will not repay its own cost — a point
  raised with the owner mid-task, who elected to continue for the verdicts rather than the
  arithmetic. **The estimation lesson is to size discovery tasks in tokens, not days.**

### Scope Changes
- **Additions**:
  - V2 (is the cache-key identity CwF-controlled?) and V3 (do the reviewer prefixes compose
    identically?). Neither was commissioned. Both fell out of the same capture the two
    commissioned questions needed, so the marginal cost was near zero and V3 is what made
    V4's natural experiment legible.
  - Three regression tests (TC-15/16/17) added during `g`, above the fourteen `e` planned —
    a best-practice-reviewer finding against PBP 234. Three defects had been found and fixed
    in `f` with the case set frozen, which is precisely the gap `g` should not leave open.
  - Two backlog entries beyond the reconciliation the plan anticipated: the `rel2abs`
    guidance bugfix and the stale TTL-label chore, both surfaced by the work rather than
    sought.
- **Removals**: None. Notably the induced probe (S3, up to 3 budgeted invocations) was
  *planned and not needed* — 0 of 3 spent, because two same-second MAPs in the existing
  corpus already constituted the experiment. That is under-spend against plan, not descoping.
- **Impact**: The additions cost little and carried most of the task's durable value. The
  unspent probe budget is the clearest evidence that the "observe before you perturb"
  ordering in `c` was the right call.

### Quality Metrics
- **Test Coverage**: 17 of 17 cases pass. Three gaps are named-but-open in `g` rather than
  quietly closed: field *vocabulary* as distinct from field *presence*, whether a backlog
  entry preserves the balance its source verdict recorded, and the instruments' own
  out-of-tree source. Naming them is the honest outcome; TC-16 in particular asserts presence
  only and says so.
- **Defect Rate**: Six defects found, all fixed. Four were found by mechanisms this task
  built or ran (positive control 1, changeset reviewers 3); two were found by execution
  discipline (the `d` fact I-B error, the AC7 gate error). **Zero were found by the fourteen
  originally-planned test cases** — the strongest single result in the phase.
- **Performance**: Not applicable — read-only investigation, no CwF behaviour changed.

## What Went Well

- **The paired-control design earned its keep on first contact.** TC-1 (positive control)
  failed on first execution and TC-2 (negative) passed throughout, which is exactly the
  discriminating pattern the pair exists to produce. Both initial failures turned out to be
  defects in the *control itself* — a loose grep matching the instrument's own source quoted
  inside a live transcript, and a session growing mid-comparison. Re-specified as an anchored
  predicate over a closed session, it matched 1088 to 1088, and then immediately caught the
  real bug: the confound filter reading present-to-absent as a cache-key change, charging 228
  of 386 records to a confound the corpus does not contain.
- **The source-tiering rule (T1/T2/T3, silence yields no tier) did the job it was written
  for.** It is what stopped V1 from being closed on "I looked and found no knob".
- **Observation before perturbation.** `c` ordered the work so the existing corpus was
  exhausted before any probe was launched. The natural experiment that resulted — two
  same-second MAPs where tool-identical siblings read 4074/2407 tokens and the tool-divergent
  sibling read exactly zero, in both families — is stronger evidence than a probe would have
  been, because it is CwF's real traffic rather than a contrived one.
- **Cross-implementation reproduction.** The fresh figures reproduce Task 236's `08-ttl.out`
  through a different implementation over a different corpus. That is the check that
  distinguishes a finding from a shared bug in one instrument.
- **The review MAP caught what the tests could not.** Two of the six defects — V1 closing
  over an unvaried lever, and V4's sizing being wrong by ~6× — were record-level errors that
  no test covered and no amount of test-writing would have covered.

## What Could Be Improved

- **I walked into the trap the design named in advance.** Design prior P1 warned specifically
  against closing a verdict over a lever that was never varied, and `b` FR1 required an
  explicit `applicable` / `inapplicable` / `unverified` label. `ENABLE_PROMPT_CACHING_1H` was
  unset on 100% of the corpus, so invariance under it proves nothing — and I wrote
  `n/a (resolved)` anyway. Writing a prior down is not the same as being protected by it. The
  reviewer caught it; the design should have.
- **A sizing figure reached the backlog before it was checked.** V4's "≈1.2%" was wrong by
  ~6× and had already been copied into a backlog entry by the time the robustness reviewer
  found it. Backlog entries are the artefact that outlives the task, so an unchecked number
  there is the worst place for one. The fix (state both denominators explicitly) is now
  regression-tested by TC-15.
- **Six defects found in `f`, zero tests written for them until a reviewer said so.** PBP 234
  says write the failing test first. Under the pressure of a moving investigation I fixed and
  moved on, six times, and only wrote regressions when told to. This is the most repeatable
  failure of the task.
- **A backlog entry duplicated Task 225's, and carried a false claim.** The `d`-phase
  `plan-mechanical-check` entry duplicated `BACKLOG.md:1814` and additionally asserted that
  `path:line-range` was unsanctioned, which the convention file plainly permits. Both errors
  came from not reading the existing entry and the existing convention before writing.
- **A fact in `d` was simply wrong.** I-B claimed the transcript corpus was perishable tmp;
  the tmp entries are symlinks to durable project-dir files, and the corpus was 232 runs over
  9 sessions, not 15. It was caught only because the plan required verifying the glob resolved
  and recording the count — a good requirement, carrying a bad fact past three review phases.

## Key Learnings

### Technical Insights
- The cache-write TTL is a per-request `cache_control` parameter. CwF composes no request, so
  for that mechanism it is not settable by CwF — T1 reasoning plus T2 observation (4,737
  subagent records at 0.0% one-hour without exception, against the main loop's 100.0% in the
  same process, billing account and environment).
- Cross-subagent prefix sharing **already happens**, and CwF is breaking it. The shared
  segment is the tool-definition block and nothing more, which matches the documented prefix
  order `tools` → `system` → `messages`: a tool-grant difference invalidates everything
  downstream of it. The 4:1 `Bash`-grant split inside each MAP is a self-inflicted 1667-token
  divergence.
- `File::Spec->rel2abs` is purely lexical and resolves no symlinks. CwF's own security-review
  guidance names it where `CWF::Common::path_contained` (which resolves both sides and
  fails closed) already exists two directories away. Guidance being weaker than the shipped
  helper is a live class of defect, not a wording nit.
- Subagent transcripts are durable and joinable: `agent-<id>.meta.json` carries `agentType`,
  giving an attribution surface independent of in-record `attributionAgent`.

### Process Learnings
- **Absence is not a change.** A field recorded on only part of a corpus (here `speed` at
  ~59%, `effort` at ~75%) will read as a state transition to any naive differ. Carry the last
  observed value forward. This bit hard enough to earn its own regression test.
- **A control that fails first is doing its job.** Two rounds of debugging the control before
  it could test the instrument felt like waste and was the opposite.
- **Fan-out review is not redundant with testing.** They failed on disjoint sets here: tests
  caught instrument defects, reviewers caught record defects. Neither would have found the
  other's.
- **Estimate discovery work in tokens.** Days are meaningless at agent pace; tokens are the
  binding constraint and the thing the owner actually spends.

### Risk Mitigation Strategies
- The `a`-phase confirmation-bias risk was the correct call and the mitigation held: "no knob
  found" was never allowed to become *not settable*. The result is a verdict that confirms the
  owner's prior for one mechanism while explicitly recording one clause `unverified` with a
  costed next step — which is a more useful artefact than an unqualified "confirmed".
- The fabricated-citation risk was mitigated by preferring reproduced observation to citation,
  and by an explicit admissibility rule for fetched sources. That rule itself needed
  correcting mid-task: my first formulation ("the redirect came from an allowlisted origin")
  was open-redirect-shaped, and was restated as *the final URL's host must itself be
  allowlisted*.
- The scope-creep risk (building a measurement harness) was contained as intended — all three
  instruments are throwaway and live outside the tree.

## Recommendations

### Process Improvements
- When a plan records a design prior of the form "do not close X without varying Y", the
  testing plan should carry a matching case. P1 existed and was violated because nothing
  mechanical enforced it.
- Any figure that will be copied into `BACKLOG.md` should be recomputed from raw measurements
  before the copy, not after. Backlog entries outlive the task that wrote them.
- Discovery tasks should state a token budget in `a` alongside the effort estimate, and the
  exec phases should report against it.

### Tool and Technique Recommendations
- The store-guard pattern (verify the output directory is a real directory, uid-owned, mode
  exactly `0700`, or abort) carried over from Task 236 unchanged and cost nothing. Keep
  reusing it for any task that writes captured data outside the tree.
- Paired positive/negative controls are worth the setup cost on any task whose instrument is
  written the same day as the finding.

### Future Work
Four entries recorded in `BACKLOG.md`; `BACKLOG.md:2109` (the Task 236 F11/F12 item) retired
to `CHANGELOG.md`:
- Align reviewer tool grants within each MAP family so the tools prefix caches (chore,
  Medium) — carries the `security-review.md:14` counterweight, so the add-`Bash` direction
  cannot be settled without weighing command-execution blast radius on four agents that
  consume untrusted diffs.
- Drop the stale vendor-stated-and-unverified cache-TTL label in `session-hygiene.md` and
  `GLOSSARY.md:49` (chore, Medium).
- `security-review.md`'s path-canonicalisation guidance names `rel2abs`, which is lexical only
  (bugfix, Medium).
- Evidence folded into existing entries: `BACKLOG.md:1814` (plan-mechanical-check, Low→Medium)
  and the Task 238 AR12 model-pinning entry.

Not yet filed, and the honest residue of this task: settling the `ENABLE_PROMPT_CACHING_1H`
clause costs one MAP run with the variable actually varied. Until someone spends it, V1's
scope is the `cache_control` mechanism and nothing wider.

## Status
**Status**: Finished
**Next Action**: Task complete — suggest merge to main
**Blockers**: None identified
**Completion Date**: 2026-08-15
**Sign-off**: CwF maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Workflow files: `implementation-guide/240-discovery-subagent-cache-write-ttl-and-prefix-sharing/a..j`
- Checkpoints: `9bdbb88` (a), `cb2a573` (b), `37a38fe` (c), `6cc449b` (d), `60a5807` (e),
  `3708e6d` (f), `fe8a056` (g)
- Verdicts V1–V4: `f-implementation-exec.md:303-470`
- Test results TC-1..TC-17 and the three named coverage gaps: `g-testing-exec.md:42-246`
- Reviewer reports (7): pointers recorded in the `## ... Review` sections of `f` and `g`
- Throwaway instruments (outside the tree, not archived): `~/.cwf-analysis/240/store-guard`,
  `capture-subagent-usage`, `ttl-mix`
