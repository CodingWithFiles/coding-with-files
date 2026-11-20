<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 310
     Window start: aa981283f14da2061525770d2a43fcaf70941d1c   Run key: aa981283f14d-1794904601
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — raised to the owner as OD1; the owner kept FR3 in this task (2026-11-17), and OD1 is recorded as resolved in the plan.
- improvements-2: applied — NFR3 reworded to the absent-case value plus a divergence test; nine-site consolidation stated out of scope.
- improvements-3: applied — FR5 says no new code is expected and is met inside FR1's test.
- improvements-4: applied — duplicates removed (old AC2, NFR4 bullets 1 and 4, NFR5 bullet 2).
- improvements-5: applied — FR1 is outcome-shaped ("verified in place or applied"); in-place verification named as a c- option.

Improvements review: requirements plan, Task 310

**Inputs.** I read the whole plan file and the whole of `a-task-plan.md`, the only prior plan file supplied as written. No prior-round report was given (first round). The changeset `.out` covers only the a- and b- plan files and has no code paths, so no rubric applied to it. I did not open the three plan-source history artefacts because none of the findings below depends on history. No needed path was missing from the supplied set.

**What I checked in the code.** `derive_base_path` (`.cwf/scripts/command-helpers/cwf-apply-artefacts:432`). `CWF::ReportPreserve::_task_tree_name` (`.cwf/lib/CWF/ReportPreserve.pm:577`). `CWF::Versioning::base_path_checked`, which returns nothing for both the absent and the rejected case. The rules-bundle manifest entry (`.cwf/install-manifest.json:28`: source `.claude/rules/`, dest `.cwf-rules/`). The `source SHA mismatch` sites (`cwf-apply-artefacts:571, 668, 726`). The existing re-run tests in `t/cwf-apply-artefacts.t` and `t/cwf-apply-artefacts-hooks.t`.

## Findings

1. **FR3 makes the task bigger than its stated goal.** The a- Goal and Success Criteria ask for two things: the bootstrap completes, and the `.gitattributes` entry is written. Neither mentions how the error message reads. FR3 changes the "unreadable source" message wherever a laydown source is read, and there are at least three `source SHA mismatch` sites. It is useful, since the empty `file=` value did mislead the diagnosis, but it adds work and new test cases beyond what the owner asked for. Under goal-integrity rules I should not decide this either way. Action: put it to the owner as a scope decision: keep it as a named addition, or drop it or move it to the backlog. Trade-off: keeping it costs a few lines and a test. Dropping it leaves a misleading message for the next failure of the same kind.

2. **NFR3 asks for "one fallback rule", but there are already about nine copies.** The literal `implementation-guide` fallback appears in ReportPreserve, TaskPath, TaskStack, PhaseBaseline, Validate/Workflow, cwf-manage, security-review-changeset, template-copier-v2.1 and record-phase-sets. "Must not be able to disagree" can be read as a requirement to consolidate all of them, which widens the task. It also clashes with `base_path_checked`'s interface. That function treats absent and rejected the same way, while FR4 needs absent to mean "write the default entry" and rejected to mean "write nothing". So making "one rule" true means changing the shared function's interface. Action: either reword NFR3 to "uses the same fallback value as `CWF::ReportPreserve` for the absent case, and test that they match", or put consolidation to the owner as a scope question. The reworded form costs one more literal against a test that catches drift. The full consolidation is a refactor across nine files.

3. **FR5 is mostly covered already.** Each step already re-runs cleanly and has tests for it: `t/cwf-apply-artefacts.t:121`, where a second run is byte-identical, and hooks TC-I16, TC-N5 and TC-N8. Once FR1 is fixed, the half-applied state recovers through behaviour that already exists. Action: keep the a- success criterion, but meet it with a second-run assertion inside FR1's installed-layout test, not as a separate requirement and fixture. FR5 should say that no new code is expected. The only trade-off is one fewer test file to maintain.

4. **Requirements are stated twice.** FR6 and AC2 say the same thing. NFR4's first bullet repeats FR2, and its fourth bullet repeats FR4's rejected case. NFR5's second bullet repeats FR2's "nothing is written". Each duplicate is a second place to update and a chance for the two copies to drift apart. Action: state each requirement once and have the ACs refer to FR numbers (AC1 already does). This is R2/R3; it changes no behaviour.

5. **FR1's wording leans the design towards reading through symlinks; a simpler option exists.** In `--bootstrap-init` the source and destination root are the same. On an installed layout, the bytes the manifest pins already sit in `.cwf-rules/` as regular files, and `.claude/rules/*` only point at them. So the step has nothing to copy, only bytes to check. The option nobody listed: on bootstrap, hash the destination's regular files instead of following the links. Then no link-following read is added, NFR4's second bullet (the exemption registration) has nothing to apply to, and Task 303's refusal stays as it is. Action: reword FR1 by outcome ("the rules bundle is verified in place, or applied, and exits 0") rather than "applies". Add this alternative to the c- open decisions next to the three that a- lists. Trade-off: it creates a special case for the bootstrap path. Following links instead weakens Task 303's general rule and needs an exemption entry.

Otherwise the plan's size fits its goal. Both defects, the pin-still-refuses guard and the rejected base-path guard are each needed and minimal.

```cwf-review
state: findings
findings: 5
summary: error-message requirement and nine-site fallback consolidation widen scope; re-run recovery is already existing idempotence; requirements duplicated; verifying in-place rule files avoids any symlink-following read
```