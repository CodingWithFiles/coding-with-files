# Define what belongs in a reviewer changeset - Retrospective
**Task**: 252 (feature)

## Task Reference
- **Task ID**: internal-252
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/252-define-what-belongs-in-a-reviewer-changeset
- **Template Version**: 2.1
- **Retrospective Date**: 2026-08-24
- **Review Anchor**: f2b150e54f44cd4ab51bb6ebc3b3f6c7d7988780

## Executive Summary
- **Duration**: 2 days (2026-08-23 → 2026-08-24), 12 checkpoint commits. Estimated 2–3 days.
  **On estimate.**
- **Scope**: All three parts of the request delivered — the rule written, the rule
  implemented, the effect re-measured. One named implementation site changed by owner
  decision (`CWF::ChangesetReduction` deleted rather than modified). Nothing deferred.
- **Outcome**: **−42.9% reviewer window** on this task's own changesets, measured
  like-for-like against the Task 251 method. Every omission declared in-band. One acceptance
  criterion (NFT1) failed and was adjudicated as **the criterion being wrong**, not the code.

## Variance Analysis

### Time and Effort

The template asks for per-phase day estimates. `a-task-plan.md` gave one figure for the whole
task and no per-phase split, so there is nothing to compare per phase and inventing a
retrospective split would be fabricated precision. What is real:

| | Estimate | Actual |
|---|---|---|
| Whole task | 2–3 days | 2 days (2026-08-23 → 2026-08-24) |
| Complexity | High | High — confirmed, not overstated |

**Variance: none worth analysing on time.** The interesting variance is elsewhere: two
distinct defects in the *same four lines* of the freshness guard, both found after the code
was written and the tests were green. Neither cost a day; both would have cost the feature.

### Scope Changes

**Additions** — none unilateral. Two changes to the plan, both owner-decided and recorded in
`6902c91`:

1. **`CWF::ChangesetReduction` deleted rather than modified.** `a-task-plan.md` § Constraints
   names it as an implementation site. The design found that the anchor mechanism subsumes
   the reduction ladder entirely, leaving the module with no callers. Deleting a named
   surface is a scope change in the direction the goal's anti-deferral text guards against
   being made silently, so it went to the owner rather than into the diff.
2. **`cwf-checkpoint-commit` and `CWF::TaskState` added as implementation sites.** The
   write-time-completeness design (D1.3) needs the anchor written at commit time, which is
   neither of the two files the request named. Also surfaced rather than absorbed.

**Removals** — none. Every part of the request landed. The anti-deferral instructions in the
goal were the sharpest constraint in the task and they held: nothing was recorded as
"deferred to entry N".

**Impact**: net **+589 lines**, of which **+345 executable code**. The task deleted one
mechanism and added six.

### Quality Metrics

| Metric | Result |
|---|---|
| `prove -r t/` | **1,423 / 1,423 green** |
| New/reworked coverage | 109 subtests across `t/security-review-changeset.t` and `t/checkpoint-anchor.t` |
| Red-before-green evidence | TC13b fails against guard v1; TC13c fails against v1 **and** v2; TC13 passes against all three |
| `cwf-manage validate` | OK |
| Defects found after code was written | **2**, both in the freshness guard, both found by review or measurement rather than by tests |
| Defects found by the pre-deployment gate | **1** (`t/backlog-roundtrip-live.t`, caused by this task's own BACKLOG entry) |
| Reviewer window | 559,527 → 319,589 bytes; 7,783 → 5,824 lines; 51 → 30 files (**−42.9%**) |
| **This task's code reviewed by a reviewer** | **No.** Both exec phases went over cap and deferred |

## What Went Well

**Measurement caught what tests could not.** The first freshness-guard phrasing was
syntactically fine, passed every test, and silently rejected every carried-forward anchor —
the window reverted to the task baseline on every phase and the feature did nothing. The
first D7 measurement came back **20.2% worse than before the change**. No test would ever have
failed. Re-running the measurement mid-implementation, rather than only at the end, is the
single practice that saved this task.

**Two reviewers independently found the fail-open half.** The corrected guard — "the anchor
must touch no wf file at or after the current step" — is satisfied *vacuously* by a code-only
commit. Two of the five lens reviewers on `f-` found it separately. The four-line guard block
in `security-review.md` now states both halves, and TC13c pins it.

**The feature verified itself, unprompted.** The `f-` checkpoint carried `f2b150e` forward
rather than advancing to `93e1cce`, because `f-` records
`## Changeset Review — Code (Deferred)` and `review_complete` treats a deferred code review as
decisive. D1.4's most load-bearing case fired on its own author's changeset without anyone
arranging it.

**The anti-deferral constraint held under real pressure.** Three separate moments in this task
were natural places to file a follow-up and move on — the module deletion, the `wf_layout`
consolidation, and NFT1. Two went to the owner as decisions and one was adjudicated in place.
None was recorded as "deferred to entry N", which is what the entry existed to prevent.

**The pre-deployment gate did its job for once.** `prove -r t/` had been green through both
exec phases and there was no reason to expect otherwise. It was red, and the cause was this
task's own BACKLOG entry.

## What Could Be Improved

**This task's code was never read by a reviewer.** Both exec phases breached the cap, so both
recorded a deferred code review and five reviewers read only the docs. The mechanism that
would have narrowed the window is disabled by the same deferral, because `review_complete`
correctly refuses to advance past unreviewed code. **The reduction is weakest on exactly the
changesets that most need it.** This is the largest single defect in the outcome and it is
open as a `High` BACKLOG entry with four options weighed.

**A requirement constrained the artefact instead of the system, and nobody caught it for four
phases.** `b-` NFR3 said "a design that grew the helper overall would indicate the window fix
was not actually made" — a design-review heuristic written one phase before the design
existed, against `cwf-requirements-plan`'s explicit "Not this step: Design decisions". `c-`
D1.3 then chose a design that forecloses it. Five plan-review lenses ran over `c-` and none
reported the contradiction. It surfaced at `g-` as a gate failure on correct code.

**Each restatement of that criterion lost information.** `b-` sized the claim (~220 lines of
ladder) and framed it diagnostically. `d-` compressed it to "net line count falls". `e-` NFT1
compressed it to a bare inequality. By the time it was a gate, the reasoning that would have
exposed the conflict had been dropped. **A criterion restated without its sizing is a
different criterion.**

**Measurements were taken loosely twice before being taken properly.** The intermediate
figures (+445 net, "the helper is flat once the deleted module counts with it") counted blanks
in one pass and swept POD into "code" in another. Both were reported to the owner before the
correct attribution (+345 code / +235 comment / +23 blank / −14 POD) was derived. A number
given to the owner should be measured once, properly.

**A permissions inversion, correctly criticised in review.** Eight `.claude/agents/*.md` files
sat at `0400` against a recorded `0444`. Recorded modes are a **ceiling**, so `0400` was
compliant and `fix-security` correctly refused to touch it. Raising them to `0444` was the
wrong direction, and the security reviewer said so. See § Recommendations for the consequence.

**Four checkpointed files still state superseded content.** `c-` § D1.5 and `e-` TC13 carry
the first guard phrasing; `e-` NFT1 and `d-` § "Validation criteria" carry the withdrawn
shrink criterion. The normative surface is correct; the checkpointed record is not. Left as an
open owner decision rather than rewritten, because rewriting a checkpoint is not obviously
right either.

## Key Learnings

### Technical Insights

**A commit cannot contain its own sha, so the anchor is written forward.**
`cwf-checkpoint-commit` records `- **Review Anchor**: <sha>` into the *next* phase's
`## Task Reference` after committing. Obvious in retrospect; it shaped the whole design.

**Write-time completeness beats read-time.** D1.3 evaluates whether a phase was fully
reviewed at the moment the checkpoint is made, and carries the decision forward. The
alternative — deciding at read time — would have to re-derive the review state of every
earlier phase on every run. The cost is that the completeness logic is real code (~143 lines
of review-record parser in `CWF::TaskState`), and D1.3 said so out loud, which is why NFT1's
shrink criterion was already dead when it was written.

**Fail-wide is safe; fail-narrow is not; and only fail-narrow has a signal.** Every failure
mode here except one produces a *wider* window — the reviewer gets more, reviews correctly,
and nothing indicates anything is wrong. The dangerous direction (window too narrow, real work
unreviewed) is guarded by the second half of the two-part rule, which exists only because two
reviewers found the first correction fail-open.

**Exclusion magic beats a positive pathspec, so the floor is enforced by set membership.**
A git exclude pathspec wins over a positive one for the same path, meaning a badly-written
exclusion rule can silently remove the `--wf-step` file itself. The floor is therefore enforced
over git's per-rule output rather than by trusting the pathspec — the `--wf-step` file and
`cwf-project.json` are never excludable.

**Two charsets, not one.** `$SAFE_PATH = qr{\A[A-Za-z0-9._/-]+\z}` for paths;
`$SAFE_RULE = qr{\A[A-Za-z0-9._/*?\[\]-]+\z}` for patterns. Scrubbing a rule with the path
charset renders `t/**` as `t/??`. Caught by TC19/TC21 failing, which is what those tests are
for.

**Perl file-scope `my` is invisible to subs compiled earlier.** Cost two debugging cycles —
one compile error, one silent `undef` at runtime. Declarations go above first use.

### Process Learnings

**Re-run the measurement mid-implementation, not at the end.** Risk 4 in `a-` anticipated
that the method might not be reproducible and mitigated it by measuring early (Milestone 1).
That mitigation paid off for a reason nobody predicted: the early re-run is what exposed the
20.2% regression.

**An NFR may constrain the running system; it may not constrain the size or shape of the
artefact implementing it.** Latency, memory, failure direction and blast radius are the
system. Net line count, file count and "does component X grow" are the artefact, and each
pre-empts a design decision not yet made. Filed as a backlog entry with the worked example.

**A benign failure can guard a malignant one.** NFT1 failing was harmless — a false gate on
correct code, surfaced and adjudicated. What it *risks* is not: an author who believes the
criterion compresses a design to make a line count fall, chooses a worse design, and the
artefact then looks like it met its requirement. That is the reason to fix the class, and it
is invisible once it happens.

**Estimation was accurate because the plan refused to decompose.** Two decomposition signals
fired (Complexity, Risk) and `a-` declined on the Independence signal: the three parts are a
chain and the entry forbade splitting any into a follow-up. That judgement held.

### Risk Mitigation Strategies

| Risk from `a-` | Outcome |
|---|---|
| **R1 — Under-supply** (removing more content is one step from hiding real changes) | **Materialised, and caught.** The fail-open guard was exactly this. Mitigation held: the in-band declaration is absolute, the omission path is tested, and TC13c pins the narrowing case |
| **R2 — Part 1 ships without Part 2** | **Did not occur.** All three parts landed |
| **R3 — "Authored vs instantiated" has no mechanism** | **Resolved differently than expected.** Instead of a template-identity content check, position + untracked-ness does the work: a later-lettered untracked wf file is derived-excluded. The entry's "gate is the status, not the position" is met in effect, not in mechanism — recorded as such in CHANGELOG |
| **R4 — Measurement not reproducible** | **Mitigation was decisive**, for an unanticipated reason (see above) |
| **R5 — Hash-registered surfaces drift** | **Held.** Digests refreshed in-commit throughout; `validate` OK at every checkpoint |
| **R6 — This task's changeset changes shape mid-task** | **Materialised as predicted, and read as signal.** The `f-` checkpoint's carried-forward anchor is the confirmation run R6 asked for |

**The early warning that proved valuable**: a measurement moving the *wrong way*. Nothing else
in the task would have said anything.

## Recommendations

### Process Improvements

**Ask the misalignment lens, at design review, whether any design decision contradicts a
stated NFR.** That single question would have caught NFT1 four phases before it fired. The
five-lens MAP ran over `c-` and had everything it needed.

**A criterion restated in a later phase should cite its origin rather than re-type it.** Three
restatements, three losses of information. This is the same duplication-drift the improvements
lens raised twice within this task for unrelated criteria.

**Measure once, properly, before reporting a number to the owner.** Two loose measurements
preceded the correct one. The correction cost more owner attention than measuring properly
would have.

**Do not let a green test stand in for a resolved contradiction.** `t/cwf-manage-fix-security.t`
TC-8 asserts a permissions **floor** (`perms & recorded == recorded`) against a system that
implements a **ceiling**. It is green today only because the working tree happens to sit
exactly at `0444` — which it does because this task raised it there, in the inversion the
security reviewer flagged. A checkout under a restrictive umask lands at `0400` and it goes red
again. **The contradiction is unresolved and the green is environmental.**

### Tool and Technique Recommendations

**Red-before-green against superseded implementations, not just against absence.** TC13b and
TC13c are checked out against guard v1 and v2 specifically. A test that only fails when the
feature is missing would have passed against both defective versions.

**Adversarial review of a rule's *statement*, not only its code.** Both guard defects were in
the prose of the rule, and both were caught by reading it rather than running it.

**`# changeset-context:` on line one of every artefact, always emitted.** The always-emitted
form is what makes `absent` meaningful. An optional block cannot distinguish "nothing to
declare" from "the helper did not run".

### Future Work

Filed during this task rather than deferred to it:

1. **Over-cap review defers the code a re-review exists to check** (`High`) — the
   self-perpetuating freeze. This task is the worked example. Worth taking next.
2. **An NFR may constrain the running system, not the size or shape of the artefact
   implementing it** (`chore`, `Medium`) — the NFT1 root cause, with all three contributors.
3. **`backlog-manager add` accepts a body that breaks the live round-trip test** (`bugfix`,
   `Medium`) — accepts, exits 0, fails somewhere else later, points at neither the entry nor
   the command.

New, from this retrospective — see § Status for what was added:

4. **Six BACKLOG entries describe the same permissions floor-vs-ceiling contradiction**, and
   the test that pins it is green for environmental reasons. Consolidate them and close the
   contradiction properly.
5. **`wf_layout` consolidation** — ~26 lines, five derivations of the same layout reduced to
   one. Identified at `g-`, recorded as a follow-up rather than taken, because it is a
   refactor of code no reviewer read this task.

Left open as owner decisions, not filed:

- Whether `c-` § D1.5, `d-` § "Validation criteria", `e-` TC13 and `e-` NFT1 are written back.

## Status
**Status**: Finished
**Next Action**: Task complete — merge suggested to the owner, not executed
**Blockers**: None. Two items are open by owner decision and one acceptance criterion is
recorded **FAIL, criterion withdrawn as incorrect**. This task's own code was never read by a
reviewer; that is recorded in `h-` § Pre-Deployment Checklist as an unticked box and is not to
be read as reviewed.
**Completion Date**: 2026-08-24
**Sign-off**: Retrospective completed under the CwF workflow; merge and tag remain human-only

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Archived Materials
- **Planning**: `a-task-plan.md` … `e-testing-plan.md` in this directory
- **Execution**: `f-implementation-exec.md`, `g-testing-exec.md`
- **Release**: `h-rollout.md`, `i-maintenance.md`
- **The normative artefact**: `.cwf/docs/skills/security-review.md` §§ "The rule", "The
  anchor", "Exclusions", "The changeset context block", "When the block is absent"
- **Commits**: `7064784..HEAD`, 12 checkpoints, preserved on the checkpoints branch
- **Backlog**: three entries retired, five recorded — see CHANGELOG.md § Task 252
