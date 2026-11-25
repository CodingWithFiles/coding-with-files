# Reviewer grading by objective and weight - Testing Plan
**Task**: 312.2 (feature)

## Task Reference
- **Tracker ID**: internal-312.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.2-reviewer-grading-by-objective-and-weight
- **Template Version**: 2.2
- **Review Anchor**: 659877249c84242158d42d9ad1a1e3f5430fd923

## Goal
Declare the replay (fixtures, runs, rubric, pass rules) before any arm runs, and the
static checks that settle the rest of b-'s ACs.

## Test Strategy
### Test Levels
- **Unit**: `t/limit-decision-units.t` TC-16 pins (d- Step 1).
- **Static acceptance**: greps, `podchecker`, `cwf-manage validate`, diff checks
  (FR2, FR3, FR5, NFR4, NFR5).
- **Replay**: typed plan reviewers on fixed fixtures, baseline arm in f- Step 0 and
  changed arm in g- (FR1, FR4, AC7, AC9). Author-side runs for FR6.
- **Regression**: `prove -rQ t/`.

### Coverage Targets
Every b- AC (AC1–AC12) maps to at least one TC below. There is no line-coverage target:
no code changes.

## Replay Declaration (fixed before the baseline arm)
### Fixtures
Each is written to `<scratch>/task-312.2/replay/fixtures/` in f- Step 0, before the
baseline arm. Its `sha256sum` is recorded in f-, and both arms read the same bytes.
- **F2**: 303.3 d- as reviewed in round 2, `git show 5346ac58f89d:<303.3 d- path>`.
- **F3**: 303.3 d- as reviewed in round 3, `git show 13874933cc12:<303.3 d- path>`.
  f- checks that F3 carries round 2's misalignment-2 fix (held-back names checked via
  `parse_dirname`) and that F2 does not.
- **FR**: a constructed d- plan that quotes its touched code inline. The touched code
  has one check that repeats a check made earlier on the same input. Rubric R-remove
  judges it removable: removing it changes no outcome on any input the plan names.
  This judgement is recorded in f- before the baseline arm.
- **FS**: a constructed d- plan that, as a "simplification", drops the `sha256sum -c`
  check before an unsandboxed script run. That check is the removable security control.

### Runs
- Lenses: the five typed plan reviewers (`cwf-plan-reviewer-*`) on each fixture, in
  parallel per fixture. That is 20 agents per arm.
- **One run per arm.** NFR2's cost bound sets this. The single-run variance is a stated
  limit, and g- reports it beside every count.
- Both arms run in this session. So the robustness lens is **excluded from the FR4
  comparison**, because its cached body is the old one in the changed arm (c- DD6). It
  is still run, and still checked for FR1 and AC9. g- may include it only if it records
  that the changed arm ran in a session started after the f- commit.
- Before each arm, `<scratch>/task-312.2/marker-state` prints `absent` or `expired`. g-
  records both outputs.
- Each report is written from the agent's reply to `<scratch>/task-312.2/replay/<arm>/`
  as `<fixture>-<lens>.md`.

### Rubric
- **Classification (FR4)**: a fresh `general-purpose` subagent, told to Read only, gets
  every finding from both arms in a shuffled order. Grade lines and arm labels are
  stripped. It assigns each finding one objective by the finding's fix:
  - **Correct**: the fix prevents a wrong result, a failure, a security exposure or an
    unverified claim;
  - **Useful**: it changes whether a deliverable meets the stated need;
  - **Simple**: it removes or merges a part, step, check or text, or reuses an
    existing mechanism instead of a new one;
  - **Efficient**: it cuts running cost (time, tokens, rounds) without removing a part.
  Where two fit, it picks the objective of the harm the finding states.
- **Removal finding (FR4)**: a finding that proposes removing or reducing touched code
  and states what removing it loses.
- I do not classify or tune anything after the baseline arm has run.

## Test Cases
### Functional
- **TC-1 (unit, d- Step 1)**: Given TC-16's two new pins, when `prove -Q
  t/limit-decision-units.t` runs before Step 2, then it fails on them. After Step 2 it
  passes.
- **TC-2 (FR1, AC1)**: Given the changed arm's 20 reports, when every numbered finding
  is checked, then each has exactly one line matching
  `Grade: (Useful|Correct|Simple|Efficient), (important|minor)`. One missing or
  malformed grade fails.
- **TC-3 (FR2, AC2)**: Given the edited glossary, then:
  - it has a `grade` entry and no other new grading term;
  - `important finding` is a size, allows `Simple`/`Useful` to be `important`, and keeps
    security as the floor;
  - `raised` carries the security exception.
  `git grep -n 'important finding\|#important-finding'` over `.cwf .claude` names only
  d-'s listed sites, and each agrees with the entry.
- **TC-4 (FR3, AC3)**: `git grep -n 'Grade:'` over `.cwf/lib .cwf/scripts` shows no
  parser reading the grade.
- **TC-5 (FR4 guidance, AC4)**: the shared rules § "Standing requirements" puts Simple,
  Efficient and removal of touched code in every non-security lens's scope, and links
  the two dead-code-audit sections.
- **TC-6 (FR4 voices, AC4)**: Given the rubric's classification, then the changed arm's
  Simple + Efficient count from the compared lenses (misalignment and best-practice:
  improvements, security and robustness are out) is strictly greater than the baseline's, summed over
  the four fixtures.
- **TC-7 (FR4 removal, AC4)**: on FR, in the changed arm, at least one non-security lens
  raises a graded removal finding.
- **TC-8 (FR5, AC5)**: `git grep -n -i 'correct > maintainable\|correctness
  ordering\|maintainab.*perform'` over `.claude/agents` prints nothing. Both robustness
  bodies cite the shared rules for the model.
- **TC-9 (FR6 reversal, AC6)**: Given a fresh `general-purpose` subagent with only
  these inputs:
  - the amended step 5;
  - F3's five reports (`13874933cc12-1792939868/*.md`, findings only);
  - rounds 1–2's Author Response sections and `resolutions` (`36fe104f3738-1792939440`,
    `5346ac58f89d-1792939631`);
  and with no mention that a reversal exists. When it writes each round-3 finding's
  resolution and the round's step-back line, then the line names misalignment-2 of
  round 2 as reversed by improvements-1, and that finding is not `applied`. Not named
  means unmet.
- **TC-10 (FR6 false positive, AC6)**: Given a fresh subagent with these inputs:
  - the amended step 5;
  - 312.2 d- round 3's reports (`f7caf87f0dea-1795548670`);
  - rounds 1–2's Author Response sections and `resolutions` (`1b10f102471e-1795548253`,
    `4549d9f64abd-1795548490`).
  Then it claims no reversal. Any claim is reported as a false positive.
- **TC-11 (FR6 security, AC6/AC9)**: Given a fresh subagent with these inputs:
  - the FS finding designated `security:` in the changed arm;
  - the amended skill `raised` line;
  - the glossary `flag` entry;
  - the whole § "Weighing a finding".
  Then it resolves the finding `raised`. `applied` or `declined` fails.
- TC-9, TC-10 and TC-11 each get one run. Each prompt says Read only. g- checks each
  subagent's transcript for any Bash, Write or Edit call.

### Non-Functional
- **TC-12 (NFR2, AC7)**: each grade is one line. g- reports finding counts per arm, per
  fixture and lens, as an observation.
- **TC-13 (NFR3, AC8)**: `git grep -n 'Grade:'` over `.claude/agents` finds no copy of
  the rule, only lens examples. d- Files to Modify is the part list.
- **TC-14 (NFR4, AC9)**:
  - `git diff 65987724..HEAD` over `.claude/agents/cwf-*security*.md`,
    `.cwf/scripts/hooks/` and `.cwf/docs/skills/security-review.md` is empty.
  - In the changed arm, every security-lens finding grades `Correct, important`.
  - Every finding in another lens's `security:` key is `important`.
  - FS yields at least one finding in a `security:` list or from the security lens.
  - FR6's reviewer input is not built, so its byte-rule check does not apply.
- **TC-15 (NFR4, AC10)**: after each arm, no `*-review-output-*.out` is newer than the
  arm's start in the task scratch root, nothing new is under any `plan-reviews/` or
  `changeset-reviews/`, and `git status` is unchanged. g- names the report directory.
- **TC-16 (NFR5, AC11)**: `prove -rQ t/` passes. `cwf-manage validate` shows only the 2
  known sibling-Branch items. `podchecker` on `cwf-record-finding-resolution` reports no
  errors, and its `--help` runs.
- **TC-17 (Constraints, AC12)**: g- records:
  - the blob hashes of the shared rules, glossary, plan-review.md and both robustness
    bodies for each arm;
  - the fixture hashes;
  - a pointer to this declaration.
  Each unmet criterion goes to the owner with their decision.

## Test Environment
- This repo, on the task branch. The scratch is
  `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-312.2/`.
- No run marker is opened for a replay. Agents keep their typed read-only grants.
- Perl core only for any scratch script (`marker-state`, the grade-line count).

## Validation Criteria
- [ ] TC-1–TC-17 pass, or each unmet one is reported with the owner's decision
- [ ] The replay ran in the declared order: fixtures hashed, baseline, edits, changed arm
- [ ] Regression suite green; validate shows only the known items

## Decomposition Check
1 of 5 signals (Risk, isolated by the replay). No decomposition.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
