<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: requirements   Task: 294
     Plan revision: 8c50896969a95a82b3112eb8d5aa7fb7075310ad   Run key: 8c50896969a9-1791117829
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 FR11 duplicates existing guard: applied — FR11 folded into FR10 as "keep the existing
  test passing".
- 2 reuse shared rules / tmp-paths / agent-links test: applied — FR7, FR8 and AC3 rewritten
  on that basis; the rule binds every agent.
- 3 survivor is the lookup with production callers: applied — in FR12.
- 4 per-class not per-caller tests: applied, with robustness's caveat — design must map
  every caller to a class, so none is left unclassified.
- 5 "status-like field" undefined: applied — FR6 defines the token set; `**Status**` is
  excluded.

**Prior context:** read `a-task-plan.md` in full. The prior-round, plan-change and source-history inputs were not needed: this is the first round, and the plan's claims were checked directly against the code.

**Overall:** the requirements are mostly minimal and match the five owner-chosen items. The findings below are small cuts or reuses. None cuts a goal or a named deliverable.

1. **FR11 duplicates an existing guard (R3).** FR11 says `plan-mechanical-check` keeps its byte-identical non-ASCII output. `t/plan-mechanical-check.t:434` already tests exactly this (a-task-plan line 28 says the same). AC7 (`prove -r t/` passes) enforces it, and FR10 already requires correct UTF-8 for every caller. **Action:** drop FR11, or turn it into a note under FR10 that the existing regression test must stay unchanged. Trade-off: one less requirement, and no protection lost.

2. **FR7/FR8/AC3 can reuse what already exists rather than add new machinery (R3).**
   - Every agent body already links `.cwf/docs/skills/cwf-agent-shared-rules.md`.
   - `t/reviewer-report-contract.t:141` already asserts this for each agent ("points at the shared rules").
   - `.cwf/docs/conventions/tmp-paths.md` already defines the per-task scratch path and how to derive it from the effective UID.
   - No agent definition or shared rule mentions scratch today (grep confirmed).

   **Action:**
   - Rephrase FR7 so the rule lives once, in the shared rules, and binds every agent. "Only Bash-granting agents" stops being a scoping decision: binding all of them costs nothing extra and survives a future grant change.
   - FR8 is then met by citing `tmp-paths.md`, not by any new resolver or injected path.
   - AC3 shrinks to one assertion that the shared-rules file contains the rule. The existing test already proves every agent can reach it.

   Trade-off: an agent that has no Bash reads a rule it cannot break. That costs a few lines, against no per-agent test and no list of agents to keep in step.

3. **Item 5: the requirements could state the simpler route outright.**
   - `status_to_percent` (`.cwf/lib/CWF/WorkflowFiles.pm:780`) has no production caller. Its only use is `t/workflowfiles.t`, which also pins the 0-for-unknown behaviour that FR14 removes.
   - FR12 is therefore met by deleting it and its subtests, and keeping `CWF::TaskState::status_percent` (line 407).
   - FR15's "unchanged output" then only has to survive the case-policy and sentinel changes to `status_percent`, not a merge of two lookups.

   **Action:** keep FR12 as written, but add to NFR3 that the survivor is the lookup with production callers, unless design shows a reason otherwise. This settles one of the a-plan's open decisions here, where it costs nothing. Trade-off: none found. The other function's only callers are its own tests.

4. **AC4: per-caller testing is costly.** Grep finds about 17 production files that use `atomic_write_text`. AC4's "per-caller (or per-caller-class)" wording leaves the expensive reading open.

   **Action:** require one test per caller class (text-passing and byte-passing), plus a conformance check that no caller still encodes after the contract is chosen. FR9's "stated once at the sub" already makes the contract the place that matters.

   Trade-off: a per-caller test catches a misclassified caller, but it costs about 17 near-duplicate tests to maintain. Design's caller listing (a-plan mitigation) catches the same misclassification once, at build time.

5. **FR6/AC2 "status-like field" is undefined and broader than the defect (minor).** The only verdict token in `.cwf/templates/pool/` is the `PASS` cell at `g-testing-exec.md.template:29`. Scanning every pool template is cheap and fine as a regression guard. But as worded, "status-like field" could flag `**Status**: Backlog`.

   **Action:** limit AC2 to verdict tokens (`PASS`, `FAIL`, ticks) in table cells and result fields. Trade-off: a slightly narrower guard, but no false positives to maintain.

No premise finding: all five items fix defects that adopters can see, and the a-plan states each problem.

```cwf-review
state: findings
summary: Requirements are near-minimal, but one requirement re-asserts an existing plan-mechanical-check UTF-8 regression test, the scratch rule should reuse the shared rules, tmp-paths.md and the existing agent-links test, and the uncalled status_to_percent should simply be deleted
```