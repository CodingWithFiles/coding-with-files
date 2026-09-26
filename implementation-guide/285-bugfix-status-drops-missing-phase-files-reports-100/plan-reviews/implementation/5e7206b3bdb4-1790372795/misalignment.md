<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 285
     Plan revision: 5e7206b3bdb437659c1c22d15c47abac6788074a   Run key: 5e7206b3bdb4-1790372795
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 StatusAggregator::Core dead parallel copy: applied — named as not changed; removal put to owner as D-B.
- 2 `exempt` field has no reader: applied — dropped; name omitted from `missing` (recorded as a deviation from c-).
- 3 use shared Fixtures helpers: applied — Supporting Changes and Step 1.

Misalignment review of `/home/matt/repo/coding-with-files/implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/d-implementation-plan.md` (implementation).

**Inputs.** The predecessor's marker names the misalignment lens (design phase), and all four of its findings are applied in this plan:
- The carve-out moves into `compare()` (Steps 3–4).
- No task-number reader remains.
- `central-template-pool.md` is corrected (Step 7).
- Both TaskLayout comments are updated (Step 3).

This is the first round on this plan file, so there is no change record. The alignment set has one defect: central-template-pool's applies-when is truncated. It has no effect, because the entry clearly applies (the plan reads and acts on the phase set). The entries that apply are hash-updates, central-template-pool, glossary, perl, standing-requirements and cross-doc-references. I also checked the plan-time heuristics in the dead-code audit.

**What the plan gets right.** It takes `missing` and `present` from the single owner, `compare()`, and has no `-f` loop of its own. It reuses `%_warned_types` for the D5 dedup and the existing `_is_closed`/MIN-bottleneck path in `state_done`. The hash refresh follows `hash-updates.md` § "Pre-refresh verification", including restoring the recorded permission ceiling. The glossary gets the new term.

I checked D2's claim that no existing answer moves. The only readers of `compare()->{missing}` are SubtaskGate and `_get_all_statuses`. `Validate::Workflow` reads only `off_set`, and `context-inheritance-v2.1` reads `layout` and `present`. So the claim holds.

**Findings**

1. **The plan leaves a zero-caller parallel copy of the two functions it changes, and never says so** (Files to Modify; Step 6). `.cwf/lib/CWF/StatusAggregator/Core.pm` implements `aggregate` (the same MIN-bottleneck formula, plus its own `Warning: Unknown status` loop) and `get_workflow_status`. Its only user is `t/statusaggregator.t`: no script or module calls it. After this task it will still give the pre-fix answer, with missing phases dropped and no `missing` key, while the live aggregator does not. This is the dead-code "Parallel implementation" heuristic, and the plan needs to state its disposition.
   - **Related:** c-design's FR9 table says "`t/statusaggregator.t` and fixtures updated for the additive `missing` key". The plan drops that item without comment. Dropping it is correct, since that test exercises Core.pm and not the helper, but the plan should give the reason so f- does not re-add it.
   - **Fix:** name Core.pm in the plan as known dead and not updated, and put its removal to the owner as a decision (or a BACKLOG entry). Do not change it silently in either direction.

2. **Nothing in production reads `exempt`** (Step 3; c- Interface Design). No consumer reads the new `compare()` field. SubtaskGate and `_get_all_statuses` only need the name gone from `missing`, and `list_v21` just skips it. As planned, only `t/tasklayout.t` reads it. That is the dead-code "Extension point without consumer" heuristic.
   - **Fix:** either name the consumer (for example, if the view or the glossary's "deliberately not counted" wording is meant to rely on it), or drop the field and just leave the name out of `missing`, stating that in the POD.

3. **The test-fixture pattern the plan cites is the copied one, not the shared one** (Step 1). `run_cmd` in `t/phase-set-consumers.t` and `mk_task`/`all_at` in `t/subtask-gate.t` are file-local subs. `t/lib/CWFTest/Fixtures.pm` already exports `run_cmd` and `create_task_dir`.
   - **Fix:** say the new `t/status-missing-phase.t` imports `run_cmd` and `create_task_dir` from `CWFTest::Fixtures` rather than copying either local version. That makes the current parenthetical "(`CWFTest::Fixtures`)" unambiguous.

No other misalignment found: the steps match c- D1–D5, and the hash, glossary and abstraction obligations are all covered.

```cwf-review
state: findings
summary: unused StatusAggregator::Core duplicates the score and per-phase view being fixed and will silently keep the old answer; new compare() exempt field has no production reader; new test should import shared Fixtures run_cmd/create_task_dir, not copy file-local helpers
```