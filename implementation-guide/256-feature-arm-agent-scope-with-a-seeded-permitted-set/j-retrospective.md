# Arm agent-scope with a seeded permitted set - Retrospective
**Task**: 256 (feature)

## Task Reference
- **Task ID**: internal-256
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/256-arm-agent-scope-with-a-seeded-permitted-set
- **Template Version**: 2.2
- **Retrospective Date**: 2026-08-26

## Executive Summary
- **Duration**: 1 day (estimated: 2–3 days). Under estimate on elapsed time, which
  says more about session continuity than about the work — the estimate assumed
  the fresh-session verification would force a multi-day gap, and it did not
  because the verification was deferred rather than performed.
- **Scope**: delivered as planned, plus one unplanned mechanism (the drift
  detector, DD9) and one unplanned reversal (an ownership predicate added and then
  removed inside `f-`). No scope was cut.
- **Outcome**: **Partial.** The mechanism ships and is asserted end to end. Three
  of six success criteria are unmet, and they share one root cause: the live
  observation was postponed to the end and, when finally run, failed. **This task
  should not merge on its own recommendation.**

## The headline: the thing this task existed to prove, it disproved

Task 253 shipped `agent-scope` with `ACTIVATION_DEFAULT => 'enforce'` and no
caller for the seeder, so the bound was in force nowhere. This task's whole
purpose was to arm it and then *watch it work*. Arming: done, and asserted by
TC-S1 on a fresh `HOME` with no hand-typed command anywhere in the path. Watching
it work: run at the very end of the workflow, against this task's own `h-` file,
and it produced **13 would-be denials in a single reviewer run**.

That result is not a disaster and it is not a pass. It splits cleanly:

- **The plumbing is confirmed live for the first time.** `is_subagent_call` fires
  on real reviewer traffic; the layer is found, decoded, compiled, and consulted.
  This is precisely what Task 253's TC-V1 could not observe and what `g-` recorded
  as `NOT OBSERVED`. It is now observed.
- **The permitted set is too narrow for what a reviewer actually does**, by a
  margin nobody has yet quantified. All 13 records carry `layer: "plugin"` — the
  allow-on-match default deny — so they are commands matching none of the five
  rules, not rules misfiring.

**And the margin cannot currently be quantified.** Some of the 13 are certainly
intended: the reviewer's own findings cite `git diff`, and the `git` exclusion was
ruled deliberately under AC5/FR4. Separating deliberate exclusions from missing
permits needs command text. The observe record carries none, by DD11's design.
Payload-capture would supply it and stays off, because it records every Bash
command including credentials. Asking the reviewer directly was tried, and it
**refused** — correctly identifying an instruction arriving inside a tool-result
block, claiming to instrument the very feature under review, as an injection lure.

That refusal is the sharpest thing this task produced. It was the right call by
the agent, and it means **the feature's own diagnostic channel is architecturally
indistinguishable from an attack on it.** The only sanctioned route to "which
command was denied" is the sink that records everything.

## Addendum (Task 257): the paragraph above is wrong, and it is left standing

**Everything from "And the margin cannot currently be quantified" to the end of the
section above is preserved as originally written, because it is wrong and the way
it went wrong is the most useful thing in this file.** The owner's ruling was to
record the error rather than quietly acquire the right answer: a retrospective that
silently becomes correct loses the only thing worth keeping.

**What was wrong.** Three routes to the denied command text were named and each was
genuinely checked and genuinely closed — the observe record carries none by DD11's
design, `payload-capture` supplies it but records every command including
credentials, and asking the bounded agent was refused. From those three the section
concludes that the credential-bearing sink is *the only sanctioned route*. That
does not follow. A fourth route existed and was overlooked: the subagent's own
transcript, returned as `output_file` on every `Agent` spawn, carrying every
`tool_use` block with its `input.command`. It needed no capability and was on disk
throughout.

**Why it was reached.** Not by failing to check — each named route *was* checked.
The error was treating "the routes I thought of are closed" as "the routes are
closed": a completeness claim asserted without a completeness check. Three
confirmations produced more confidence than three confirmations warrant.

**What survives.** The reviewer's refusal was correct and remains the sharpest
thing this task produced. Asking a bounded agent to report its own denied commands
*is* architecturally indistinguishable from an injection lure, and the conflict
between the well-behaved response and the diagnostic need is real. That half stands
unaltered. Only the inference drawn from it — *therefore* the sink is the only
route — was false.

**How it was found.** Not by review and not by test. Both were clean over this
file: the suite was green and `j-` is a phase no reviewer lens covers. It was found
because the owner asked which commands had actually been refused — a question
nothing in the workflow prompts, about a claim the artefact said could not be
answered.

**What it cost.** The follow-up priorities were derived from the false
impossibility. One entry was raised at **High** demanding a capability that already
existed; it is now **Medium** and re-scoped to tooling over an existing route. The
measured answer, once taken, replaced "too narrow by an unquantified margin" with
**14 calls, 0 allowed, 14 denied — 12 refused for shell composition before any
permit was consulted, and exactly one a demonstrated allowlist-width miss** —
recorded with its provenance in `h-rollout.md`, the `CHANGELOG.md` entry, and
`implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/evidence/`.

**And the route has a bound that must travel with it.** A transcript read *whole*
carries full tool **outputs** and environment paths — a broader payload than the
observe record deliberately withholds. It is usable only through a projection of
`input.command`, and never by reading a transcript into an agent's context. Stated
here so this correction does not read as licence, or as evidence that DD11's
withholding was pointless. It was not.

## Variance Analysis

### Time and Effort
Phase-level day estimates were never made and are not reconstructed here; the plan
carried a single 2–3 day figure. Elapsed: one day, all phases a–j.

The estimate's real error was structural, not numeric. It assumed verification
would happen and would cost time. Verification did not happen inside the estimate,
so the task came in "under" while leaving the criterion that justified the
estimate unmet. **An under-estimate variance produced by skipping the expensive
step is not a saving.**

### Scope Changes
**Additions**
- **DD9, the drift detector** — not in the original plan. Fell out of the
  create-once decision: if a seeded host never receives new rules, something has to
  tell the operator how far behind they are. Justified, and `h-` now records three
  blind spots it turned out to have.
- **`CWF::Common::owned_and_private`** — extracted so the seeder and the capture
  hook share one predicate rather than two.
- **`mdr-frontmatter` permit** — added because a corpus re-sweep found
  `cwf-markdown-reader frontmatter` mandated at four sites, not the one the first
  sweep recorded. The first sweep's grep required subcommand adjacency the
  instruction prose did not supply.

**Removals**
- None descoped. One thing was added and then removed within `f-`: an ownership
  predicate on the trusted layers in `read_layer_file`, planned in `d-` step 6,
  built, and then **reversed** when a reviewer showed it had its safety direction
  backwards — dropping the sole `agent-scope` layer means abstain, which means
  fail-open. TC-U10 pins the reversal; the residual need is a BACKLOG entry.

**Impact**: none on timeline. The reversal is the notable one — a planned
hardening that would have silently disarmed the plugin shipped as far as a working
tree before review caught it.

### Quality Metrics
- **Tests**: 90 files, 1504 assertions, green. `cwf-manage validate` clean.
- **Defects found by review, not by test: six.** Three in `f-` (the `$HOME`
  predicate that would have disabled the feature on every `HOME_MODE 0750` host,
  including this one; the reversed ownership predicate; exit `1` aborting upgrades)
  and six more in `h-` (see below). **Defects found by the green suite: zero.**
- **Defects found by the live run: one, and it is the one that matters** — the
  permitted set is too narrow in practice.
- **Defects found after close: one, and no gate could have caught it** — the
  false-impossibility claim in this file's executive summary. Neither the suite nor
  any reviewer lens covers `j-`. See the addendum above.

## What Went Well

- **Review caught what testing structurally could not.** Every defect of substance
  came from a reviewer. The suite was green at every point at which it was wrong.
- **The `$HOME` catch was worth the whole review budget.** Gating on the full
  `owned_and_private` predicate would have meant the feature never engaged on
  Debian-family hosts, where `HOME_MODE 0750` is the shipped default — including
  the maintainer's own. It was hidden because a `chmod 0700` in the same diff's
  test fixture made the fixture pass.
- **Recording things as unmet rather than arguing them into passes.** `g-` wrote
  `NOT OBSERVED` five times and `NOT IMPLEMENTED` once. That discipline is why the
  live run happened at all — a phase that had talked itself into a pass would have
  had nothing left to run.
- **The owner's intervention.** Arming the real host by hand was the only way past
  a genuine deadlock (subagents inherit the session `$HOME`; create-once means a
  test-driven write consumes the one write). Choosing `observe` over `enforce` was
  the right call: it answered AC3's question without risking a host-wide lockout.
- **Create-once held under pressure.** It was the constraint that made the
  experiment awkward, and it was not weakened to make the experiment easier.

## What Could Be Improved

- **The live verification was scheduled last, and it is the criterion the task
  existed for.** `b-` FR8 and `e-` both named it a hard gate, and both then placed
  it after everything else. By the time it ran, `f-`, `g-` and `h-` were written
  and committed against an assumption it then falsified. Had it run *first* — even
  crudely, even at `observe` with a throwaway rule set — the permitted set would
  have been derived from evidence instead of from a corpus sweep, which is what
  the success criterion asked for in the first place.
- **Twice, a fixture changed in the same diff hid the defect that change created.**
  Recorded in `f-` and worth repeating: a green suite proved nothing on either
  occasion.
- **A prose phase shipped with six findings in it.** `h-` carries no code and
  passes no test, so nothing would have gone red for any of them — including a
  rollback ladder whose last two rungs did not do what they said, and an absolute
  safety claim in a release note that is false for one population. The phases with
  no automated gate are the phases where review *is* the gate, and `h-` only got
  one because the live experiment needed a subagent to run.
- **AC3's bar may have been wrong, and nobody noticed while it was cheap to fix.**
  "Zero would-be-denials across a real reviewer run" presumes reviewers only ever
  need permitted commands. A reviewer reaching for `git diff` hits a *deliberate*
  exclusion, so a non-zero count was probably always the expected result. The
  criterion needed a denominator — *zero denials of commands not deliberately
  excluded* — and it did not get one, so its failure is now ambiguous.

## Key Learnings

### Technical Insights
- **Union, not intersection, across trusted layers.** `merge_rules`
  (`ToolCheck.pm:111-126`) unions by id, so seeding a host that already has a
  trusted project-local layer **widens** its effective set. This is the one
  population for which the change adds capability, and the release note's blanket
  "nothing gained capability" was false until review caught it.
- **An empty allowlist is a full disarm, not a maximal narrowing.** The lockout
  guard makes empty mean abstain, which means fail-open. Every hardening idea in
  this area has to be checked against that: the reversed predicate in `f-` looked
  like tightening and was the opposite.
- **Observe mode answers "how many", never "which".** That is deliberate (DD11)
  and correct, and it is also the reason a too-narrow allowlist cannot be
  diagnosed without turning on a sink that captures credentials. The design is
  self-consistent and the gap is real at the same time.
- **Detection of subagent calls works.** Previously an assumption, now observed.

### Process Learnings
- **"Verify last" is how a verification criterion becomes a backlog item.** This is
  the second task in a row (253, then 256) where the live half went unobserved
  until the very end. In 253 it was never observed at all. The fix is not more
  resolve; it is scheduling the observation before the artefacts that depend on it.
- **Estimates should be checked against which criteria they cover.** Coming in
  under a 2–3 day estimate meant nothing here, because the step the estimate was
  sized for is the step that did not happen.
- **A green suite is evidence about the suite.** Six substantive defects, zero
  caught by 1504 assertions.

### Risk Mitigation Strategies
- **Risk 1 (a wrong permit denies a check and looks like reviewer misbehaviour)
  materialised.** The register called it "the *only* way arming can leave a host
  worse off than before", and it is exactly what the live run found. Its
  mitigation — "derive the set from observed invocations" — was the mitigation
  that did not get performed; the corpus sweep half was done, the observation half
  was not. **The register was right and the mitigation was half-applied.**
- **Risk 2 (verification that cannot see what it claims to test) also
  materialised**, in the specific form it predicted: activation is read at session
  start, so nothing could be observed in-session. The mitigation ("verification
  runs in a fresh session, as a hard gate") was correctly specified and then not
  enforced as a gate — `g-` recorded it unmet and the workflow continued.
- **Risk 3 (overwriting an operator's set) was mitigated and held.** Create-once
  survived every pressure to relax it, including the experiment's own awkwardness.

## Recommendations

### Process Improvements
- **Move live verification to the front of any task whose success criteria depend
  on it.** Concretely: when a criterion says "observed, not argued", the phase that
  observes should precede the phase that builds against the observation. A cheap
  throwaway observation early beats a rigorous one after the artefacts are written.
- **A verification criterion recorded as unmet should block phase advance, not be
  carried forward.** `g-` recorded five `NOT OBSERVED` rows and the workflow moved
  to `h-` anyway. That is the mechanism by which "verify last" becomes "verify
  never".
- **Give prose-only phases a reviewer by default.** `h-` got one by accident and
  it returned six findings, four falsifiable against source in a single read.

### Tool and Technique Recommendations
- **Write acceptance criteria with a denominator when the metric is a count.**
  "Zero would-be-denials" should have been "zero denials of commands not
  deliberately excluded". A bare count cannot distinguish success from
  by-design behaviour.
- **`observe` mode is the right first instrument** and should be reached for
  before `off` in every surface — the shipped notice and `--check` already do this.

### Future Work
Recorded to BACKLOG; see § Backlog Items Recorded below.

## Backlog Items Recorded

Three entries were raised during `f-`/`g-` and remain open (trusted-layer re-check;
`fix-security` mode-clamp gap; unreachable `anchor-malformed` token). This
retrospective adds:

1. **Quantify and close the agent-scope permitted-set gap** (feature, Very High) —
   13 would-be denials in one reviewer run, attribution unavailable. Needs a
   controlled observation that can name commands without a credential-bearing
   sink, then a set revision, then AC3 re-run with a corrected bar.
2. **Observe records cannot be attributed to a command without payload-capture**
   (feature, High) — the diagnostic gap itself, and the fact that the cheap
   workaround (asking the subagent) is correctly refused as injection.
3. **Installer's seeder-absent path logs NOTE where the refusal path logs
   WARNING** (bugfix, Low) — two equally-unarmed outcomes at different log levels;
   reachable by ordinary `0500`→`0400` drift.
4. **The drift report never reports activation** (bugfix, Medium) — a host
   disarmed to `off` prints a clean-looking drift report forever, and `h-`
   nominates drift counts as a monitoring signal.

## Status
**Status**: Finished
**Next Action**: Owner decision on merge — see § Recommendation to the owner
**Blockers**: None for this phase.
**Completion Date**: 2026-08-26
**Sign-off**: Task maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Recommendation to the owner

**Do not merge on this retrospective's recommendation alone.** The mechanism is
sound, tested and reviewed; the permitted set it installs is demonstrably too
narrow for a real reviewer run, and how much too narrow is unknown.

Three defensible options, in the order I would rank them:

1. **Merge, and treat the set as the follow-up.** Defensible because the shipped
   state is still strictly better than the status quo for the population that
   matters: today the bound is in force nowhere. A too-narrow allowlist produces
   *reported refusals*, which are visible and recoverable via `observe`; the
   present state produces silent non-enforcement. This is the option I would take.
2. **Hold the merge, quantify the 13 first**, revise the set, re-run AC3, then
   merge. Cleanest, and it is what `b-` FR8 actually asked for. Costs another
   session and requires deciding how to get command attribution.
   **This ranking was made on a false cost** (see the addendum above): attribution
   was already available and free, so option 2's stated price was wrong when it was
   written. The quantification has since been done. Whether that changes the
   ranking is the owner's call, and the options are left as originally ordered.
3. **Merge with the shipped `activation` defaulted to `observe`** rather than
   `enforce`, so the first release gathers evidence rather than enforcing on a set
   known to be incomplete. This contradicts the Task 253 owner ruling
   (`ACTIVATION_DEFAULT` enforce) and would need that ruling revisited, so I raise
   it only for completeness.

Whichever is chosen, § Rollout Plan Step 2 has an exit condition attached: this
host is at `observe` by hand and nothing will ever flag it.

## Archived Materials
- Planning: `a-` through `e-` in this directory; plan reviews under
  `plan-reviews/{requirements,design,implementation}/`.
- Execution: `f-` (commit `004ee3d`), `g-` (commit `c1d1785`), `h-` (commits
  `220e0fd`, `53efe95`), `i-` (commit `0fc1ee5`).
- Live AC3 evidence: 13 records, snapshotted to the task scratch dir as
  `observe-run1.log`. Records carry `{plugin, outcome, kind, layer}` only — no
  command text, so the snapshot is safe to retain.
- Attribution evidence (Task 257): the transcript extractor, the classifier, the
  14-command list, the layer as it stood, and the full classification are committed
  at
  `implementation-guide/257-hotfix-correct-task-256-post-finish-artefacts/evidence/`.
  In-repo deliberately — the scratch scripts are per-session and the transcript is
  retention-pruned, so a `$TMPDIR` citation would name a claim that expires.
- Full checkpoint history: the `checkpoints/256-*` branch.
