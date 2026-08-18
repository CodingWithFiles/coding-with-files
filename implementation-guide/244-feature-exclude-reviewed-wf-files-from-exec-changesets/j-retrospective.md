# Exclude reviewed wf files from exec changesets - Retrospective
**Task**: 244 (feature)

## Task Reference
- **Task ID**: internal-244
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/244-exclude-reviewed-wf-files-from-exec-changesets
- **Template Version**: 2.1
- **Retrospective Date**: 2026-08-18

## Executive Summary
- **Duration**: 2 days (estimated 1–2 days — on estimate)
- **Scope**: Lever 1 delivered. Lever 2 (per-lens payload) deferred with the owner's
  agreement pending `g-` figures, and the figures then showed lever 1 alone carried the
  bar. Lever 4 discharged as a maintenance concern rather than a build deliverable, as
  `a-` set out. Lever 3 remains to be re-seeded.
- **Outcome**: The reduction works and is measured. The task also produced 3.7 lines of
  process prose per line of work, in a task whose entire purpose was to stop paying for
  process prose. That is the finding that matters here.

## Variance Analysis
### Time and Effort
Estimated 1–2 days; actual 2 days (17–18 Aug), across ten checkpoint commits. Phase
distribution was heavily back-loaded: `a-`–`e-` on day one, `f-` and `g-` on day two,
with `g-` alone carrying the two-reviewer MAP, seven adjudications, the merge-commit
investigation and the full measurement.

No phase over-ran. The estimate held because the design decision — purity — was taken
early and did not need revisiting.

### Scope Changes
- **Deferred**: lever 2 (differentiate payload by lens). Recorded as an open Owner
  Decision in `b-`, implemented under the stated assumption, and left deferred once
  `g-` showed lever 1 hit the bar on its own (−98.9% against a 60% target). Reversal is
  one line if wanted.
- **Deferred**: FR6's consistency check fires on drift rather than on every run. Also
  an open `b-` Owner Decision, also a one-line reversal.
- **Added, unplanned**: `--diff-merges=first-parent`. Not in any plan. Two reviewers
  independently found that `git log --name-only` emits no paths for merge commits, which
  meant a file changed *by* a merge kept `|L| == 2` and was omitted unreviewed. Verified
  with a fixture before acting. This is the single most valuable thing the exec MAP
  produced.
- **Impact**: none on timeline. The deferrals shrank scope in the direction the
  measurement supported.

### Quality Metrics
- **Tests**: 1375 total after the change. 26 new unit subtests
  (`t/changeset-reduction.t`), plus 14 integration cases across three existing files.
- **Defects found in review**: 11 substantive, all actioned. Ten were mine; the
  eleventh (`e-`'s flat-two-processes claim about NFR1) was a plan error corrected at
  `g-`. Two of the eleven were found by two reviewers independently.
- **Defects found by running things**: 6 further, including one that broke the `D == 0`
  contract and one that broke six existing assertions — the over-reach signal `d-`/`e-`
  had set up, doing exactly its job.
- **Regressions**: zero. Three test files stay red, identically before and after, from
  ten pre-existing `.claude/agents` permission violations this sandbox cannot clamp.
- **Measurement** (like-for-like, both helper versions over the same repo state):
  4424 → 2283 changeset lines (−48.4%); 235K → 110K bytes (−53.3%); earlier-phase wf
  prose 1802 → 19 lines (−98.9%, bar 60%); production lines 855 → 855.

## What Went Well

**Purity as a testing decision.** Making `classify_wf_files` take literal inputs — no
git, no filesystem, no config — turned nine reason codes and seven precedence overlaps
into a table rather than nine fixture repos. It paid again at `i-`, where the diagnosis
path starts with a table row. One extra argument-collection layer in the caller bought
all of that.

**Measuring the strong way.** The pre-change helper is retrievable from git and
deterministic, so `g-` ran both versions over the *same* repo state instead of comparing
a live baseline against a later run. That removes session position, cache state, model
and effort as variables rather than controlling for them. The same property makes
rollback a plain revert.

**Verifying reviewer claims before acting.** Every finding was checked against the code
or a fixture first. That caught the improvements reviewer and the misalignment reviewer
contradicting each other on root resolution, and the correct answer came from a rule
neither had stated: the root stripped must be the one the path being stripped was built
from.

**Recording a failed bar as failed.** NFR3 said "no existing test modified". One was —
`TC-D2`'s exact-stdout assertion, where `reduction: absent` is the correct report for
its fixture. Suppressing a correct signal to preserve a string literal would have been
the wrong trade, but the bar said what it said, so `g-` records a failure rather than
footnoting it into a pass.

**Correcting a plan rather than inheriting it.** `c-`'s "self-concealing anchor"
rationale for unbounded history overstated the threat; bounding history would in fact be
fail-safe for omission. `TC-244-8` was rewritten to prove what unbounded history actually
buys — a review point predating the anchor — and the rationale corrected in `c-` and in
the module POD.

## What Could Be Improved

**The prose-to-work ratio, which is this task's own subject matter.**

| | lines |
|---|---|
| runnable code (helpers + module + hashes) | 701 |
| tests | 846 |
| shipped docs (`security-review.md`, glossary) | 128 |
| process prose (`a`–`g` + BACKLOG) | 2586 |

3.7 lines of prose per line of work, and 753 of those prose lines are this task's own
`f-` and `g-`. A task that cut reviewer input by 48% generated the input for the next
task's reviewers at nearly four times the rate of the work itself. The feedback loop
`a-` describes is not something this task escaped; it is something this task fed while
cutting one of its arms off.

**Adopting reviewer threat framing without weighing it.** The security and robustness
reviewers framed the `|L| == 2` counting gap in threat terms — `--amend` and rebase
rewrite reviewed bytes while the count stays at 2. I took that framing wholesale: filed
it High priority in `BACKLOG.md` and wrote several paragraphs across `f-`, `g-`, a commit
message and the backlog entry.

The proportionate version is one sentence. The omittable set is `a-`–`e-` markdown in one
task directory; no code can ever be omitted (`g-` measured production lines as identical
either side); and anyone able to rewrite this repo's commits can edit the helper itself.
The realistic consequence is one planning document not re-read during an exec review.
`i-` now carries it at that weight.

**Communicating in compressed jargon.** Summarising the above as "the `|L| == 2` rule
counts commits, not content" was, in the owner's words, jibberish without context — and
the context was several thousand tokens back. A finding stated in symbols the reader
cannot expand is not a finding communicated. Restating in the object language costs a
handful of tokens; making the reader ask costs a round trip.

**Offering to undo output already paid for.** Having recognised the over-escalation, I
offered to strip the framing back. The owner's answer was the right one: the tokens were
billed when they were written, and deleting the prose spends more. The correction belongs
to how the next finding is judged, not to a cleanup commit.

## Key Learnings

### Technical
- **A rule expressed as a count is a rule about the shape of history, not about content.**
  `|L| == 2` means "created by the template copy, authored once" *only* because
  `/cwf-new-task` commits all ten templates together. Nothing enforces that, and no test
  spans both files. Recorded in `i-` § External Coupling as the most likely silent
  degradation path.
- **Guard order is behaviour.** The nine reason codes are not mutually exclusive, so the
  ladder's order is load-bearing: `|L| == 2` plus a clean tree plus a newline in the path
  satisfies the omitting rule, and only guard 1 stops it. `TC-U11` pins it.
- **`git log --name-only` says nothing about merges by default.** `--full-history`
  governs history simplification, not merge diff emission. Two separate reviewers found
  this; I had asserted the opposite in a comment.
- **Sanitising an interpolation point is not sanitising the format.** `render_block`
  scrubbed its header and not its record lines, and `s{.*/}{}` does not strip a newline
  because `.` does not cross one. The guard has to cover every field that reaches the
  output, not the field that looked risky.

### Process
- **A trigger that must be evaluated inside the thing it is meant to cheapen saves
  nothing.** `a-`'s Risk 1 named this before any code existed, and it drove the whole
  design: "inconsistency" had to become "git says it drifted", decidable before any agent
  is spawned. Naming the self-defeating shape at plan time was worth more than any later
  review.
- **An over-reach detector earns its place the moment it fires.** `d-`/`e-` set "no
  existing test modified" as a signal. It fired on six assertions, five of which were a
  genuine mistake (an unconditional `reduction:` line) and one of which was a correct
  change recorded as a bar failure. Both outcomes were useful.
- **Weigh a finding's blast radius before adopting its framing.** A reviewer states a
  mechanism; the reviewer does not state what it is worth in this repo. That judgement is
  mine and I skipped it. The cost of skipping it was measured in thousands of tokens of
  defensive prose about a markdown file not being re-read.

### Risk Mitigation
- Risk 1 (trigger cannot live in the reviewer) — mitigated exactly as planned; it became
  the design.
- Risk 2 (discretionary reads get skipped) — the mandatory part is the computed trigger;
  no pull affordance was added.
- Risk 5 (agent definitions session-cached) — held. The read-only `.claude/` mounts in
  this session meant nothing agent-side could be live-tested; tests against the helper
  carried in-session verification, as the mitigation said they would.
- Risk 6 (before/after not comparable) — over-mitigated in the good direction: the
  pre-change helper was re-runnable, so no normalisation was needed at all.

## Recommendations

### Process
- **Judge a finding's consequence in this repo before adopting its language.** Write the
  blast radius in one sentence first; if that sentence is "a markdown file is not
  re-read", the finding gets one line, not a section and a High-priority backlog entry.
- **Expand compressed notation on first use in owner-facing text.** Symbols earned inside
  a design document do not survive the trip out of it.
- **Do not offer to delete output as remediation.** It is already paid for. The only
  remedy is the next judgement.

### Tools and Techniques
- **Prefer changes whose "before" can be re-run.** A deterministic, git-retrievable prior
  version turned the measurement from an argument into a diff, and rollback from a plan
  into a command.
- **Reach for purity when the decision table is the risk.** Nine codes and seven overlaps
  became 26 subtests with no fixtures.

### Future Work
1. Re-seed lever 3 (audit instruction growth for re-statement) — `a-` promised this at
   rollout and it is the one lever of the four with nothing recorded against it.
2. Teach the exec SKILLs the third `security-review-classify` line shape. Blocked here
   only by the read-only `.claude/skills/` mount.
3. Clamp the ten `.claude/agents` permission violations (`cwf-manage fix-security`, run
   outside this sandbox). Pre-existing; sole cause of three red test files.
4. Bind the reduction to reviewed content rather than a commit count — carried at
   proportionate weight, not as a security item.
5. Consider a test spanning `/cwf-new-task` and the reduction, pinning the single-commit
   template copy that `|L| == 2` silently depends on.

## Status
**Status**: Finished
**Next Action**: Task complete
**Blockers**: None
**Completion Date**: 2026-08-18
**Sign-off**: Maintainer

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- Planning: `a-task-plan.md` (folded backlog item, seeded design position, lever split)
- Design: `c-design-plan.md` (D1, the `|L| == 2` rule)
- Execution: `f-implementation-exec.md`, `g-testing-exec.md` (five- and two-reviewer MAPs)
- Release: `h-rollout.md` (measurement table, merge command, known issues)
- Operations: `i-maintenance.md` (guard-ladder obligations, known gap, external coupling)
- Code: `.cwf/lib/CWF/ChangesetReduction.pm`,
  `.cwf/scripts/command-helpers/security-review-changeset`,
  `.cwf/scripts/command-helpers/security-review-classify`
- Tests: `t/changeset-reduction.t`, `t/security-review-changeset.t`,
  `t/security-review-classify.t`, `t/alignment-resolve.t`
