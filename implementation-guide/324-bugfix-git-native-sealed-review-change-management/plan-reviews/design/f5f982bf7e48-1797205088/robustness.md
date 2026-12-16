<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 324
     Window start: f5f982bf7e48ec99288abc3b04ffedb7dfae90d7   Run key: f5f982bf7e48-1797205088
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; the producer records its end sha; seal_review refuses unless HEAD equals it (Correct)
- robustness-2: applied — important; seal_review stages the round directory first; re-running preserve seals an already preserved round with no seal; a failed seal prints that route (Useful)
- robustness-3: applied — important; a signing preflight refuses with the missing global key before reading the chain, in closure and waive; the repo-local refusal applies only at the required level (Correct)
- robustness-4: applied — minor; strict parse covers CwF-* trailers only (Correct)
- robustness-5: applied — minor; a seal's pass state depends only on its own commit and the level; resolutions are checked in D4 against the tip (Correct)
- robustness-6: applied — minor; refuse at the newest passing seal's first break (Correct)
## Robustness review: 324 c-design-plan.md (round 1)

**What I checked.** I read the plan, my requirements-phase report (marker: robustness, so it is mine) and the changeset. The changeset touches only b- and c-, so the code rubric had nothing to apply to. All five requirements findings carried through to this design. D2 lets the later seal govern any overlap. D8 refuses an empty or unknown lens set. D7 and D2 fail a rewritten seal, which leaves a gap that one waiver closes. The untracked-file gap stays accepted, and D1 removes the line rules. I also looked at the code. `review-report-preserve` (around lines 1015–1033) currently checks the reviewed end against the artefact's `# window-record`, and the design deletes that check. The repo's `.githooks` runs a privacy check at both pre-commit and commit-msg.

Overall the design is robust. Order, integrity and coverage become facts git checks, and old records simply fail and route to one waiver, so nothing gets stuck. The gaps are in how a seal gets written and in how signing fails.

## Findings

1. **A seal can cover commits nobody reviewed**
   Where: Data Flow steps 1–4 and D3 (`CwF-End: <sha, = parent>`).
   The seal's parent is whatever HEAD is when preserve runs. The design deletes the window-record readers, which are today's only check that the reviewed end matches. If anything is committed between the producer run and preserve (the agent, a checkpoint, a `cwf-seal work` rerun), `seal_review` writes `End = HEAD`. Every D2 check then passes, and the extra commits read as reviewed.
   Fix: the producer records the end sha in the changeset artefact, as today. `seal_review` refuses unless HEAD equals that sha. Add a `t/seal.t` case: commit between the producer and preserve, and the seal is refused.
   Grade: Correct, important

2. **If preserve succeeds but the seal commit fails, there is no way to retry just the seal**
   Where: Data Flow step 4 and Component Overview (preserve "then seals").
   The seal commit can fail after the reports are on disk in three ways:
   - the pre-commit or commit-msg privacy hook refuses report text;
   - `-S` cannot reach the signing key, for example from the agent's sandbox;
   - `git commit --only -- <round dir>` fails on new files, because they are untracked: pathspec mode does not add files.
   Closure then sees no new seal and offers two routes: a whole new review round, or an owner waiver. A failed git step should not cost a review round.
   Fix:
   - say that `seal_review` stages the round directory first;
   - give a re-entry point, such as `cwf-seal review <num> <letter> <run key>` or preserve being idempotent, that seals an already preserved round after checking the end as in finding 1;
   - have a seal failure print that route.
   Grade: Useful, important

3. **When signing is required but cannot work, the phase can never close**
   Where: D6, D2 ("verifies at the current level") and D5.
   With `cwf.reviewSigning=required` and no `gpg.ssh.allowedSignersFile` in the global config, or no usable key, `verify-commit` fails on every seal. The tip falls back to the baseline and the refusal routes to a waiver. The waiver then cannot be signed or verified either. The owner is sent around the same loop with a misleading "gap" message. Separately, D6 refuses closure whenever the repo sets `gpg.*` or `user.signingkey` locally, even when the level is unset. A per-repo signing identity is a common setup, so that is a false refusal, and it names no route, contrary to b- NFR2.
   Fix: before reading the chain, check that signing works at the required level. On failure, refuse with that cause and the global config key that needs setting. Do this in both closure and `waive`. Either limit the local-scope refusal to `required`, or keep it unconditional, say why, and name a route. Add tests for both.
   Grade: Correct, important

4. **Rejecting every unknown trailer will fail seals that commit hooks touch**
   Where: D3 ("Unknown or repeated trailers → the seal fails").
   A seal or waiver passes through the user's hooks and commit template, and for a waiver also the owner's global config. In a CwF install those can add trailers: a `prepare-commit-msg` hook adding `Change-Id` or `Signed-off-by`, or a template. One added trailer makes the seal fail silently and turns the round into a gap.
   Fix: apply the strict check only to `CwF-*` keys: unknown or repeated `CwF-` keys fail the seal, and other trailers are ignored. Add a case to `t/seal.t`.
   Grade: Correct, minor

5. **A seal's pass state changes when its findings are resolved, so the tip moves and the refusal names the wrong cause**
   Where: D2 (a review passes FR2), D8 (resolutions read at HEAD) and D4.
   If unresolved findings count toward a seal passing, a seal with open findings fails D2. The tip falls back to an older seal, and closure refuses with "work changed since the last review" instead of `finding_resolution_refusal`. Resolving the finding later moves the tip again. Requirements finding 1 named this effect (a late resolution flipping a seal's pass state); D2's later-governs rule removes the deadlock but not the misleading route.
   Fix: say that whether a seal passes depends only on what is fixed at the seal's own commit (trailers, diff, roster and lens states) plus the level. Resolutions are checked only in D4, against the tip.
   Grade: Correct, minor

6. **D2 contradicts itself on a broken link**
   Where: D2.
   "The first such chain found newest-first is the coverage" implies trying older seals until a chain reaches the baseline. "A broken link is a gap: refuse with the gap's range" implies stopping at the first break. These give different tips and different refusals.
   Fix: choose one. Refusing at the newest passing seal's first break matches "later governs" and b- NFR2. State it and test it.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 6
summary: a seal takes whatever HEAD is at preserve time, so commits made during a review get sealed unreviewed; a seal-commit failure (privacy hook, unreachable signing key, untracked round files) has no retry short of a new round or waiver; required signing without verification config loops closure through a waiver that also fails; strict trailer parse fails seals that hooks add trailers to
```