<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 311
     Window start: 8aafa49b3fe3c1149a2b00875e59723461a416f4   Run key: 8aafa49b3fe3-1795350775
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — FR3c and AC3b deleted; the fact is a Context bullet, with the changelog note an f- deliverable.

**Improvements review: requirements plan, Task 311 (round 3)**

The requirements are close to minimal. I found one requirement the status quo already satisfies. It asks for a test of a mechanism nobody is proposing to build.

Prior context: I read `a-task-plan.md` in full. `prior_round_lens_review` was not supplied because last round recorded no findings for this lens. I read the changeset file in full; it is the round-2 to round-3 diff of `b-requirements-plan.md`, and the window has no other paths in scope. I did not open the `plan_source_history` artefacts. This lens's assessment did not depend on them, and nothing I needed was missing from the supplied set.

**What I checked**
- Since the last round, the plan has grown in these places:
  - FR3 was split into FR3a, FR3b and FR3c.
  - FR5 now states the seed algorithm.
  - New acceptance criteria: AC3a, AC3b, AC4a, AC5b.
  - NFR5 now lists the current handling of each malformed shape.
- I traced each addition to an owner decision (OD4 round 2) or to a prior-round robustness or best-practice finding.
- FR5 needs a deterministic seed helper. The config is created by the model following `.claude/skills/cwf-init/SKILL.md:50` ("Create … from template"). No existing code lists tags and picks the highest: `CWF::Versioning::tag_at` (`.cwf/lib/CWF/Versioning.pm:375`) only checks whether one tag exists. So the helper is new code, and the requirement for it is justified.
- I weighed cutting FR5's "tags cannot be listed → warn" branch. Since `/cwf-init` prints the seeded value anyway, the warning adds little. It is cheap, though, and it tells "no tags" apart from "tags could not be read". I kept it.
- AC5b pins behaviour that is meant to stay unchanged. That is worth having, because the task replaces the reader underneath that behaviour.

## Findings

1. **FR3c / AC3b need a test of a guarantee the code already gives.**
   - **What is wrong:** FR3c says reports already preserved under the fallback tree are not moved once a non-default `base-path` takes effect. AC3b requires a test of that.
   - **Why it is unnecessary:** Nothing in the plan moves reports, and the code has nothing that does. `CWF::ReportPreserve` and `review-report-preserve` only write new reports. The one `rename` (`.cwf/lib/CWF/ReportPreserve.pm:332`) is part of writing a single report, not a relocation. So the guarantee holds today. The test would pass by construction, needs its own fixture with a `base-path` switch, and protects against a migration nobody has proposed.
   - **What to do:** Delete FR3c and AC3b. Keep the fact as a Context bullet: switching `base-path` leaves earlier reports where they are. Keep the changelog note, which the plan already assigns to f-.
   - **Trade-off:** If a later task adds report migration, it would have to write its own requirement and test, and it should. Against that, this task drops one requirement, one criterion and one fixture, and no longer carries a test that cannot fail.

```cwf-review
state: findings
findings: 1
summary: the requirement that already-preserved reports stay put, and its test, guard against a report migration nobody proposes; no code moves preserved reports, so state it as context and drop the test
```