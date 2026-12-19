<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 326
     Window start: 9b284d63a2b02f146a7bba551e8dbbdd9ac11be5   Run key: 9b284d63a2b0-1797438557
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — important; Constraints now take FR3's first commit and FR2's version from `CWF::PhaseSetHistory`'s origin and first-raise derivations, reused, with a per-task variant allowed for NFR1 (Simple)
- improvements-2: applied — minor; the tasks-in-flight bullet is gone; FR8 names this task (Simple)

## Improvements review: Task 326 requirements plan (round 2)

**What I read.** I read the plan in full. I read `a-task-plan.md` (written) in full. I read the round-1 improvements report; its marker names this lens. I read the changeset in full. It has one path in scope, the b- plan itself, with no code, so no code rubric applied. I did not open the `phases.md` history artefact, because the plan cites that file only for status values. I checked `.cwf/lib/CWF/Seal.pm` (`task_context`, `records`, `bookkeeping_offenders`, `closure`), how `checkpoints-branch-manager` names branches, and `.cwf/lib/CWF/PhaseSetHistory.pm` (`_replay`, `_take_gone`, `_first_raise`).

**Previous round.** Finding 2 (reuse the waiver) was applied as FR12(a). Finding 4 (name `verify` as the entry point) was applied in Constraints. Findings 1 and 3 were declined with reasons: the first on the owner's 2026-12-16 decision, the third to keep the owner's reading of "all our actual and potential users". I am not raising either again.

**Premise.** The plan should still be built. `closure` returns early, with no check at all, when `detect_format` reads a non-2.2 header (Seal.pm lines 372–373). So FR2's version clause closes a real opt-out, not one I made up. The plan grew from 8 to 13 FRs. Most of the new material is there because a reviewer found a gap, and I found nothing new that should be cut outright. Two findings remain.

## Findings

1. **FR3 (and FR2's version clause) asks for a definition the codebase already has**
   FR3 wants a first commit that renaming the directory or deleting and re-adding the files cannot make later. `CWF::PhaseSetHistory::_replay` already works this out. It records each task's origin `{commit, parent, path}`, follows renames with `-M --diff-filter=ADR`, and `_take_gone` keeps the origin across a delete and re-add under the same task number. `_first_raise` already finds the first commit whose `a-task-plan.md` header reads 2.2, using the one header reader. That covers FR2's format-version input. Neither requirement names them, so the design could write a second definition of "first commit". That second copy could drift from the one `cwf-manage validate` uses, and FR3 exists to stop the range being narrowed. The plan's own "one implementation" constraint argues against a second copy here as well.
   - Fix: say in Constraints that FR3's first commit and FR2's version-at-first-commit come from `PhaseSetHistory`'s origin and first-raise derivations, made public and reused, not rewritten.
   - Trade-off: `_replay` reads the history of the whole task base in one pass, and the closure gate needs one task. The design may need a variant limited to the task's path to stay inside NFR1's 2× limit. That is still cheaper to build and maintain than a second rename-aware, delete-aware definition.
   Grade: Simple, important

2. **The "tasks in flight" constraint repeats FR8 and FR11**
   The Constraints bullet says tasks in flight must still close, because their derived start equals their recorded line or else FR11's route applies. FR8 already keeps results unchanged when the two are equal, and FR11 (with FR12) already gives a route when they are not. The bullet adds nothing an AC tests. AC5 and AC8 already cover both halves.
   - Fix: delete the bullet, or keep it as a single clause in FR8 that names this task as one of the cases.
   - Trade-off: none of substance. Only the reminder that this task must close itself is lost, and FR8 can name that.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: the rename- and delete-aware first-commit and format-version history derivations already exist in the phase-set history module and should be reused rather than redefined; one constraint duplicates the no-regression and no-verifiable-start requirements
```