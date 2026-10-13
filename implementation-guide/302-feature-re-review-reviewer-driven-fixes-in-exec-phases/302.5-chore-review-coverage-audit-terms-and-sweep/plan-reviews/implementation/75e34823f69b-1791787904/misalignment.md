<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 302.5
     Plan revision: 75e34823f69bacc680773659807079978dc1c56f   Run key: 75e34823f69b-1791787904
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — the `j-` file comes from `TaskLayout::compare(...)->{present}` (lstat), under the worktree top; the walk reuses its own `j-` record.
- misalignment-2: applied — the runs come from `_phase_runs`; no second pairing.
- misalignment-3: applied — an absent `resolutions` prints `flags: absent`, never zero counts, so the audit cannot contradict the gate.
- misalignment-4: applied — the line prints `round_shape`'s own `terminal`, not `reviewed`.
- misalignment-5: applied — `phase_review_audit` is not exported; the walk calls it fully qualified.

**Misalignment review: 302.5 `d-implementation-plan.md`**

**Input notes:**
- The caller said `prior_round_lens_review: none — first round on this plan file`. But the plan already holds a round `20ee58fa5ec9-1791787050` with a misalignment report, and an owner Re-review record. So this is not the first round on this file. I did not read that report, because it was not supplied. The current text appears to address its summary (evidence-free wording, `round_family`, naming the status readers).
- The alignment set header shows `defects: 1`: `central-template-pool`'s applies-when is truncated. I applied that entry anyway, because the plan reads a task's phase set.

**What I checked:**
- Reuse claims against the code: `cwf_ref`, `round_family`, `phase_round_records`, `resolutions_read`, `%REVIEW_TERMINAL`, the `ROUND_*` constants, `capture_git`, `refuse_task_record_gaps`, `code_review_json`, and the round token at `security-review-changeset:1449`.
- Glossary terms, including the review-end kind `reviewed`.
- The dead-code plan-time heuristics.

**What is aligned:**
- `round_shape` returns the token set `security-review-changeset` already uses (`terminal`/`partial`/`none`, consumed at `TaskState.pm:1760`) and consolidates three real copies.
- `cwf_ref_patterns` extends `cwf_ref` as 302.1 intended.
- The walker builds JSON field by field, like `code_review_json`.
- `capture_git` is used per `docs/conventions/perl.md`.
- The hash refresh follows `hash-updates.md`.
- The departures from D-H are recorded as amendments.

**Findings:**

1. **The sweep gate locates the `j-` file in its own way instead of through `CWF::TaskLayout::compare`.** Steps "Decisions 2" and "`sweep_refs` step 1" say the `j-` path comes from `resolve_num` plus the phase set, and is read with `status_get`.
   - The project's established route is `TaskLayout::compare`, used by `SubtaskGate::_blocking_phases` (`.cwf/lib/CWF/SubtaskGate.pm:273-302`) and by the status walker (`status-aggregator-v2.1:129`). Its `present` list is classified by lstat.
   - `compare`'s header (`.cwf/lib/CWF/TaskLayout.pm:459-464`) records why: a symlinked phase file pointing at any `Finished` file otherwise opens the gate.
   - Here the gate in question authorises deleting review evidence.
   - Fix: take the `j-` name from `compare(...)->{present}`. Treat undetermined, missing or not-regular as "kept", the same as `Unknown`. Cite `.cwf/docs/abstractions/central-template-pool.md` (the phase-set contract).
   - In the walker, the audit's "`j-` reads Finished" predicate (Decision 3) should reuse the walk's existing `j-` record rather than read the file again.

2. **`phase_review_audit` rebuilds what `_phase_runs` already does.** The plan says the audit is "built from `phase_round_records`" with the family from `round_family($letter)`.
   - `TaskState::_phase_runs` (`.cwf/lib/CWF/TaskState.pm:2611`) is exactly that pairing. It returns `(undef, 'enumeration-failed')` in the shape the plan specifies, and every existing gate uses it.
   - Fix: name `_phase_runs` as the source, so this does not become another copy.

3. **The audit's handling of an absent `resolutions` record departs from the gate that reads the same record.**
   - `finding_resolution_refusal` (`TaskState.pm:2769-2772`) treats an absent record that git knows about as a deletion that erases a `raised` flag, and refuses.
   - The plan maps `resolutions-absent` to "no flags", so the retrospective sees `raised 0` exactly where the gate would refuse.
   - Fix: either have the audit ask `known_to_git`, which drops "spawns no git" for that one case, or print absence as its own state (`flags: absent`) rather than zero counts. Then the retrospective's audit for this case agrees with the gate rather than contradicting it.

4. **The word `reviewed` on a round line contradicts the vocabulary the plan itself adds.**
   - The new `round record` glossary entry says a verifying round "is not evidence that the reviewers ran".
   - The existing walker deliberately prints `DISCHARGED`, not "reviewed", for a `reviewed` disposition, "not a claim that review happened" (`status-aggregator-v2.1:539-544`).
   - So the line directly beneath it would print `review round <key>: reviewed`, which makes exactly that claim.
   - Fix: print `terminal`, the token the record layer already uses, or a word the glossary qualifies the same way. The glossary review-end kind `reviewed` is the kind of a review end, not a claim about the record.

5. **Minor (dead-code heuristic "Public API without internal use").** `phase_review_audit` has one caller, the walker. Keeping it in `TaskState` for testability is reasonable. If it is exported, say so; otherwise leave it unexported.

```cwf-review
state: findings
summary: the keepalive sweep finds the retrospective file its own way instead of through the existing lstat-based phase-file lookup, so a symlinked retrospective could unlock deletion; the audit duplicates the existing per-phase round listing, reads a deleted resolutions record as zero flags where the gate refuses, and labels an unattested round "reviewed"
```