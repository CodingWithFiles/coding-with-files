<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 312.1
     Window start: 220ebd1d55032e1f5a6d6b3ff78a9d16ce3a286d   Run key: 220ebd1d5503-1795562688
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied. AC5 runs over the pool templates and phase docs, and says why it skips created files (the spliced block holds "3–30×"). The Acceptance Criteria line checks AC1–AC4 on created tasks.
- robustness-2: applied. NFR3 drops the "each type" claim and adds a chore case through `create_task`'s type argument.
- step-back: no — both findings narrow where one check runs, and the plan's shape is unchanged; reversal: none

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.1-feature-plan-phase-prompts-for-objectives-and-trade-offs/b-requirements-plan.md` (requirements, round 3)

**What I checked:** the per-type template sets under `.cwf/templates/`, the pool a- to d- templates, the four phase docs (`planning.md`, `requirements.md`, `design.md`, `implementation-planning.md`), `standing-requirements.md` § "Applying the model", `t/template-copier-standing-requirements.t`, `plan-mechanical-check`, and whether `script-hashes.json` records the pool templates. I also read this round's changeset.

**Last round's three findings, checked against the file as it stands now:**
- Finding 1 (size basis) is fixed. FR4 now names the basis: added plus deleted lines over the whole f- phase.
- Finding 2 (banned-string test) is fixed. The ranking-word clause is gone. AC5 now bans literal strings over whole files. I confirmed none of the pool a- to d- templates or the four phase docs contains those strings today.
- Finding 3 (task-level answer) is fixed. AC1 now puts the task's own answer under the list, and requires it even when the request is "none stated".

**Other things that hold up:**
- Chore and hotfix have no c- template, and FR2 sends their touched-code answer to d-.
- The three bullets FR2 and FR3 cite all exist in "Applying the model".
- No pool template is recorded in `script-hashes.json`, which matches NFR4.

## Findings

1. **AC5 fails against a created b- file.**
   - Where: AC5, together with the Acceptance Criteria line "checked on a feature task and a chore task created from the new templates", and NFR3, which puts AC5's checks in a test that inspects created tasks.
   - Every created b-requirements-plan.md gets the standing block copied into it at creation, and that block contains "3–30×" (`standing-requirements.md:83`).
   - If AC5 is checked on the created tasks, as the Acceptance Criteria line says, it fails for every task. The pool template itself passes.
   - Fix: say that AC5's string check runs over the pool templates and phase docs, not over created task files. Or say it skips the Standing Requirements section.

   Grade: Correct, minor

2. **NFR3 says the test it extends does more than it does.**
   - Where: NFR3, "which already creates a task of each type".
   - `t/template-copier-standing-requirements.t` only ever creates feature tasks. `create_task` defaults to `feature`, and no subtest passes a different type.
   - The AC needs a chore task as well: chore has no c-, so it is the only route to FR2's d- answer.
   - Fix: drop the claim, and say that the test adds a chore-task case. `create_task` already takes a `type` argument, so this is a small addition.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the banned-string check would fail on every created requirements file because the copied-in standing block contains the weighting ratio; the test the plan extends creates only feature tasks, so the chore case needs adding
```