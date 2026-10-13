<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: requirements   Task: 302.3
     Plan revision: 2936f15b0eeca471aafd2a6760036fae1170ab05   Run key: 2936f15b0eec-1791717593
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 FR4 self-contradiction on 302.2: applied — "named" defined (owner, 2026-10-11: `Run key:`, `Report:`, or backticked key), with a prose-mention case.
- 2 forward-only rule and ordering: applied — phase file naming no run ⇒ skip reported; order by key epoch; no epoch ⇒ reported unless named.
- 3 FR3 enforcement point and no-task branch: applied — pre-squash guard; a branch naming no task passes, stated as a boundary (no task directory to check).
- 4 nested subtasks: applied — included, with a case.
- 5 FR1 promise: applied — message states what this record does, not coverage; per-route sentence; refused write exits non-zero.
- 6 FR2 cases: applied — reason derived from the changeset, so mismatch and hand-supplied cases cannot arise; no-decline case added; multi-reason left to `c-` (the producer emits one credited line).

**Robustness review of the 302.3 requirements plan**

I read the plan, its `a-` file, `cwf-record-code-review-disposition`, `checkpoints-branch-manager`, and the 302.1 and 302.2 run-directory layout on disk and in git. I read the supplied `workflow-steps.md` history only as far as it was relevant. It is status-value history and has no bearing on this lens. The inherited parent requirements are tested by the parent `e-`, so I did not review them again. The plan has six robustness gaps.

1. **FR4 contradicts itself on 302.2's committed tree.**
   - 302.2's `f-implementation-exec.md` names round `eb2b5a359c9e-1791653312` through its `Run key:` line.
   - Two later run directories, `-1791655149` and `-1791712531`, are committed, are not named by any `Run key:` or `Report:` line, and have no `round` file. They are mentioned only in prose, at lines 224–225 and 245.
   - FR4's acceptance says a run "later than the named round and not named" is reported. It also says 302.2's committed tree "produce[s] no report". Both can be true only if a prose mention counts as "naming", which is `a-` Open Decision 3 and is still unresolved.
   - Fix: define "named" in FR4 itself (a `Run key:` line, a `Report:` pointer, or any mention of the run key). Then either keep the 302.2 no-report claim or drop it, whichever that definition implies, and add an acceptance case for a run mentioned only in prose.

2. **FR4's forward-only exemption is a measurement, not a rule.**
   - "Run directories recorded before phase files named their round stay valid" gives the check no way to tell such a directory apart.
   - 302.1's eight plan-review runs are named by no phase file. Under the rule as written, with no named round, every run there is either unaccounted for (reported) or exempt, and nothing says which.
   - "Earlier" and "later" also have no stated ordering source: the epoch in the run key, the `round` file, or commit order.
   - Fix: state the condition that exempts a phase. For example: "a phase file that names no run is skipped, and the skip is named in the output". Also state what orders runs, and what happens to a run key whose order cannot be parsed. Under NFR5 it should be reported, not skipped. Add an acceptance case for each.

3. **FR3 "the squash is refused" names no point where it can be enforced.**
   - The squash is a raw `git reset --soft` run by the retrospective. The only helper on that path is `checkpoints-branch-manager create`, which its own comment says "runs immediately before the retrospective's `git reset --soft` squash".
   - `create` also deliberately passes through a branch that names no task, because `parse_branch` returns nothing for it.
   - As written, the acceptance cannot be tested and could pass without anything blocking the squash.
   - Fix: say the refusal sits at the pre-squash helper step, and state the outcome for a branch that names no task. NFR4 (fail closed) implies refusing, but that conflicts with the helper's current pass-through, so it needs an explicit decision.

4. **FR3 leaves nested subtask directories unspecified.**
   - A parent task's directory contains its subtasks' directories: 302's directory holds 302.3's.
   - The acceptance case "a file under another task's directory ⇒ no refusal for this task" does not say whether a child's directory counts as "another task's" when the parent squashes.
   - Fix: state it. Including children is the fail-closed choice, since they are terminal and committed by then. Add a test case.

5. **FR1 could promise coverage the producer then declines.**
   - "Says what the next review of that phase will cover" is asserted at record time. Under parent FR6 and NFR5, the producer may still widen at review time because of a degraded or unattributable record, or a non-terminal lens.
   - Halt, defer and clear never move the start, and the acceptance does not say what their message must say.
   - The only concrete check is the absence of the internal terms. "Names what the next review covers" has no expected content per route, so it is not testable.
   - Fix:
     - require the message to come from the same tip computation the producer uses (`latest_end`), or to be worded conditionally;
     - give the expected substance per route (narrows to end X, or start unchanged);
     - state that a recording that genuinely fails still exits non-zero, so "succeeds with exit 0" cannot be read as covering a refused write.

6. **FR2's acceptance tests the token grammar but not the requirement.**
   - Untested cases:
     - that a waiver following a degraded review actually carries that review's reason;
     - a supplied reason that is a member of the set but does not match the changeset's actual decline;
     - a reason supplied when no degraded state occurred ("carries none" is stated but not enforced);
     - a changeset naming more than one decline reason.
   - The existing `--reason` is free text and required on `--waive`. The plan does not say how the token field is kept apart from it, so "a waiver given a reason" is ambiguous.
   - Fix: say whether the token is derived from `--from-changeset` or supplied by the owner and cross-checked against it. Add acceptance cases for a mismatched token, a token given when no degraded state occurred, and a changeset with several reasons.

FR5, NFR1–NFR5 and the constraints are sound for this lens.

```cwf-review
state: findings
summary: run-directory check contradicts itself on 302.2's committed tree and has no rule for exempting old runs or ordering them; untracked-file refusal names no enforceable pre-squash point and leaves nested subtask directories undefined; disposition message can promise narrowing the producer later declines; waiver-reason acceptance misses mismatch and no-degraded-state cases
```