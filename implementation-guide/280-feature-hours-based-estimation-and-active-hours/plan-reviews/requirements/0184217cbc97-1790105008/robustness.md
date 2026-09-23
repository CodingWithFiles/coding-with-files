<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: requirements   Task: 280
     Plan revision: 0184217cbc97a30d35153ba22d3ac0833ac76d19   Run key: 0184217cbc97-1790105008
     Over cap: n/a
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 Shape check stops on kinds that lack the key: applied — D7 and NFR5 judge used keys per entry kind; AC for mixed kinds added.
- 2 Branch-name membership loses renamed/detached-HEAD time: applied — FR4 membership requirement + AC; design open question reworded.
- 3 Open phase "to now" breaks determinism: applied — open phase ends at last recorded activity (NFR2, FR3 AC note).
- 4 No-silent-zero has no signal or AC: applied — NFR5 defines the unmeasured signal, `Skipped` → n/a, with an AC.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/280-feature-hours-based-estimation-and-active-hours/b-requirements-plan.md` (requirements lens).

**Inputs.** `prior_lens_review` came as "absent" rather than a path, so there was no predecessor to read. I read the superseded chore-round robustness report (`plan-reviews/requirements/eaafaa6f4bd9-1790102345/robustness.md`) as context only. All seven of its findings are applied in the current file: overlap merge, the open-phase label, the unattributed figure, boundaries that survive a rewrite, ACs for FR5 and FR6, NFR1 as a target, and the static list. I did not open the four supplied source-history artefacts because no finding depends on them.

**What I checked.**
- The pool templates still ask for days (`a-task-plan.md.template:30`, `j-retrospective.md.template:13-32`), which matches the plan's premise.
- The glossary lines 507-518 carry the rejection that FR6 cites.
- `~/bin/claude-session-hours` exists.
- I sampled the most recent transcript in this project's live transcript directory, counting keys only and reading no content. Of 763 lines, 186 have no `timestamp` and 224 have no `gitBranch`. The `gitBranch` values include `HEAD`, `main`, `chore/280-complexity-tier-and-risk-register-estimation`, `feature/280-hours-based-estimation-and-active-hours` and `feature/280-hours-based-estimation-and-active-hours-measure`.

Most ACs can be tested with fixtures. The findings below are edge cases where the measure would stop when it shouldn't, give an unstable number, or drop time without saying so.

1. **D7's "stop if a used key is missing" would stop on every real transcript (D7, NFR5).** Transcript entries differ in shape. Many entry kinds never carry `timestamp` or `gitBranch`, as the counts above show. As written, a missing used key is a shape change, so the measure would always stop. NFR5 also says malformed lines are skipped and counted, but nothing says what happens to a valid JSON line that lacks a used key: skip it or stop? Fix: state the rule per entry kind. A used key is required only on the entry kinds that carry it. Its absence from other kinds is not a shape change. Say which unexpected-shape cases stop and which are skipped and counted. Add an AC: a fixture mixing entry kinds that legitimately lack the key does not stop.

2. **Deciding task membership by branch name loses this task's own history (FR4, AC5).** This task was re-typed, so its time sits under at least two branch names, plus a `-measure` variant. There are also `HEAD` (detached, e.g. mid-rebase) and `main` entries, which may be task-plan work done before branching. Membership by exact branch name would under-count, silently, the very task AC5 measures. Fix: require membership keyed to something that survives a branch rename, re-type or detached HEAD (e.g. the task number or the task directory). Otherwise, require such entries to go into the unattributed figure, never be dropped. Add a fixture AC with a renamed branch and a detached-HEAD span.

3. **The determinism AC conflicts with the open phase (FR3, NFR2).** The open phase is measured "up to now", so two runs on unchanged inputs give different totals, which breaks FR3's "run twice, identical output" AC. Fix: have the open phase end at its last recorded activity, not the clock, or let the reference time be injected, and say which in the requirement. The determinism AC then holds by construction.

4. **"No silent zero" has no AC, and can't be tested as written (NFR5).** "Pruned transcripts … names the affected phases" and the cloud/other-machine constraint both need a way to notice activity that isn't there. That signal is not specified, and none of NFR5's ACs covers it. AC4 indexes NFR5's ACs, so this rule passes unchecked. Fix: define the signal, e.g. a phase with a recorded boundary or `Finished` status but no attributed activity is reported as unmeasured. Add a fixture AC. Also state that a `Skipped` phase reports as n/a, not as unmeasured: without that, the rule above flags every skipped phase.

```cwf-review
state: findings
summary: the transcript shape check would stop on entry kinds that normally lack the key, branch-name task membership loses renamed and detached-HEAD time for this very task, the open phase measured to now breaks the identical-output criterion, and no-silent-zero has no detection signal or test
```