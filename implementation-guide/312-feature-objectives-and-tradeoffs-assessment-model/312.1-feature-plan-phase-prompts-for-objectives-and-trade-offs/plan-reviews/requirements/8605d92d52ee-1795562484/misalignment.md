<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 312.1
     Window start: 8605d92d52ee2ee738ec33fffc2db5890a7da989   Run key: 8605d92d52ee-1795562484
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Misalignment review of the 312.1 requirements plan (`b-requirements-plan.md`)

I checked the plan against the alignment set, the pool templates for a-, b- and d-, each task type's symlink set, the phase docs the plan skills read at Step 5, `standing-requirements.md`, `script-hashes.json` and the existing tests in `t/`. The changeset holds only the plan file, and its production count is 0. The `plan_source_history` artefacts were not needed. The alignment set reports `defects: 1`: the `applies-when` text of central-template-pool is truncated. That entry clearly applies, so I judged it on its summary.

All four findings from last round are fixed in the current file:
- AC2 now cites "Applying the model" instead of copying it, and FR5 covers that whole section.
- The c- trade-off line is left alone.
- FR3's statement is now the one place for a task's own factors.
- AC1 puts the answer beside `Explicit request` and points to the existing goal-ownership comment.

Factual claims I confirmed:
- chore and hotfix have no c-; every type has b- and d-.
- No pool template is recorded in `script-hashes.json`, and all four phase docs are recorded, so NFR4 holds.
- The banned phrase "always been done this way" in FR5 does not collide with the existing wording at `requirements.md:29`, which is not added text.

## Findings

1. **NFR3 and the Acceptance Criteria imply a new test where one already does this job**
   `t/template-copier-standing-requirements.t` already creates a task of each type from the live templates. It already checks that the a- estimate and j- template sections are present, and that b-'s standing block is byte-equal to `.cwf/docs/conventions/standing-requirements.md`. That is exactly what AC5 and the Acceptance Criteria line ("checked on a feature task and a chore task created from the new templates") need. NFR3's "One test checks…" names no home, so the design could add a second template-from-fixture harness. Fix: have NFR3 say the checks extend `t/template-copier-standing-requirements.t`. The phase-doc half of AC5 (citation and banned strings in the four hashed phase docs) can sit in the same file.
   Grade: Efficient, minor

```cwf-review
state: findings
findings: 1
summary: plan's template-text test would duplicate an existing test that already creates tasks of each type from the templates and checks their sections; extend that one instead
```