<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 327
     Window start: baed1d11766402fcbaf47b3e6ad81cbcb7c981fd   Run key: baed1d117664-1797685001
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; D5 states why the status walk and the `note agent-closed` keep their test (agent-close plus Finished): they ask whether a phase's review ended at the limit, while `control` asks whether its closing commit is made; different questions, so not a parallel implementation (Correct)
- misalignment-2: applied — minor; the closing subject gets one builder and one matcher in `CWF::TaskLayout`, beside the phase stems, used by the writer (`cwf-checkpoint-commit`), `ActiveHours`, `task-workflow.d/delete` and `control` (Simple)
- misalignment-3: applied — minor; D4 drops its own no-own-seal rule: `control` runs `CWF::Seal::closure` for a reviewed Finished phase and reports its refusal, so `control` and the gate decide alike (Correct)
- misalignment-4: applied — minor; as improvements-3 (Correct)

Misalignment review, round 1: design plan, Task 327 (`./implementation-guide/327-feature-fix-regressions-from-recent-cwf-updates/c-design-plan.md`)

**What I checked**
- **Previous phase's report:** the marker names the misalignment lens and the requirements phase. All five b- findings now appear in b-requirements-plan.md:
  - FR4b's removal list now includes the constants, the wrapper and the test fixtures.
  - Phases that keep no review rounds are now defined as chaining.
  - FR2 and FR3 now name the seal chain and `_write_seal`.
  - "Owner condition" is now defined in the glossary's terms.
  - The owner-pause statement went to a different home from the one I proposed. D6 puts it in `.claude/rules/cwf-owner-questions.md` instead of the glossary and gives a reason: that file is hash-tracked and loaded into every session. I accept that.
  - No finding was dropped without a reason.
- **Requirements fixes in the window:** the FR1a split, FR4a/FR4b and the FR5 rewording do not diverge from any existing convention.
- **Alignment set:** no entries were dropped. One defect is recorded (`central-template-pool`, whose `applies-when` text is truncated); it does not apply here. I applied these entries: glossary, standing-requirements, hash-updates (D6 refreshes the hash in the same commit), perl and wf-phase. I also applied the dead-code plan-time heuristic "Parallel implementation".
- **Live code I read:**
  - `limit_decision` / `_flag_owner_cause` (`TaskState.pm:2840–2852`, `:3479–3571`): the claims D1 makes about them hold.
  - `owner_question` (`:3128–3147`).
  - `control:115–203`.
  - `CWF::Seal::tip` and `_closure` (`Seal.pm:681–798`).
  - `measure_and_exit` (`security-review-changeset:2020–2062`).
  - `ActiveHours::parse_boundaries` (`:275–304`).
  - `status-aggregator-v2.1:368–396` and `agent_closed_note` (`security-review-changeset:2221–2249`).
- **Not supplied:** source history #3 was refused for its path shape. I do not know which path it was. None of the findings below depends on it.

## Findings

1. **D5 adds a third definition of "agent-closed" alongside two that already exist**
   Two readers already decide that a phase is agent-closed when `limit_decision` answers `agent-close` and the status is `Finished`:
   - `status-aggregator-v2.1:379` ("the close is the commit");
   - `agent_closed_note` in `security-review-changeset:2235–2245`.

   D5 adds a different test in `control`: agent-close, plus Finished, plus a closing-subject commit after the round's seal. The status walk and the next phase's changeset note will then call a phase agent-closed before its closing commit exists, while `control` says it is not. That is the "Parallel implementation" case of the dead-code plan-time heuristics.
   Fix: put one predicate (for example in TaskState) behind all three readers, or state in D5 why the walk and the note should keep the weaker test.
   Grade: Correct, minor

2. **The closing-subject pattern already has a writer and two readers, and D5 exports it from the wrong one**
   The contract `Task N: Complete <phase> phase` is:
   - written by `cwf-checkpoint-commit:142`;
   - read by `ActiveHours.pm:286`;
   - read by `task-workflow.d/delete:325`.

   The comment at `ActiveHours.pm:277–279` records this contract. D5 says the export lets "one pattern serve both readers", but it leaves out `delete` and the writer, so after D5 the format still exists in three places. It also makes `control` depend on the active-hours module for a commit-subject format.
   Fix: put the subject builder and matcher in one place, next to the writer's concern rather than inside `ActiveHours`. Use it from the writer, `ActiveHours`, `delete` and `control`, or state why `delete` keeps its own copy.
   Grade: Simple, minor

3. **D4's no-own-seal rule is in `control` only, against the established pattern that `control` and the gate decide alike**
   The codebase deliberately shares one decision between `control` and the closure gate:
   - `_flag_owner_cause` exists "so the below-limit route and the at-limit decision cannot drift" (`TaskState.pm:2835–2837`);
   - `Seal.pm:743` reads "the limit decision answers, as control does".

   D4's new exit is in `control` only. `CWF::Seal::_closure` does not refuse a reviewed phase whose tip is not its own seal; with no changed work it returns `()` at `Seal.pm:788`. So `control` would answer `ask-user` while `cwf-checkpoint-commit` accepts the close.
   Fix: either put the check in a predicate that `_closure` and `control` both call, or state in D4 that the gate deliberately admits this case and why.
   Grade: Correct, minor

4. **D2 says the seal walk is "already loaded" for `--measure`; it is not**
   `measure_and_exit()` runs at `security-review-changeset:469`. That is before the seal context and `CWF::Seal::tip` are built at `:505–509`, and the mode is documented as running "before the round stop" (`:2008`). D2 therefore needs its own `task_context` and `tip` call inside `measure_and_exit`, with its own failure handling: a refusal, or a task with no commit yet. That changes D2's cost and fallback reasoning.
   Fix: correct the claim, and say how a `task_context` refusal maps onto the existing `measurement failed` lines.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 4
summary: design adds a third agent-closed test that diverges from the status walk and the changeset note, re-exports the closing-commit subject from active-hours while a third copy stays in task delete, puts the no-own-seal check in control while the closure gate stays silent, and wrongly says the seal walk is already loaded for the exec size measure
```