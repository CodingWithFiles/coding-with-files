<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 325
     Window start: d8ce173f9f5025b02ee9ff052d60ba71c2051f25   Run key: d8ce173f9f50-1797421336
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; round output written by the shared rules after the seal (the resolutions record) is permitted after it, with a fixture (Correct)
- robustness-2: applied — minor; closing lines defined as the lines the mask leaves out for a round-keeping phase, which j- must become, with a fixture (Correct)
- robustness-3: applied — minor; FR3 now defers to FR5 for what may follow the seal (Correct)

Robustness review of ./implementation-guide/325-bugfix-retrospective-sign-off-by-privacy-reviewer/b-requirements-plan.md (requirements)

## What I checked

I checked the four findings from the last round against the current plan:
- robustness-1 (step order) is applied. FR5 now states the outcome and has a fixture that runs j- in its documented order.
- robustness-3 (naming `versioning.last_released` and comparing parsed JSON) is applied.
- robustness-4 (AC3 needs the owner patch applied and a fresh session) is applied.
- robustness-2 is only partly applied. Round output is now a bookkeeping path. But the second half of that finding is still open: whether j-'s own resolution records may be written after its seal. Finding 1 below covers it.

The changeset contains only this plan file, so there is no code to review.

I checked the plan against this code:
- `chain_specs`, `closure` and `_round_problem` in `.cwf/lib/CWF/Seal.pm`.
- `review_record_masked`, `%KEEPS_ROUNDS` and `finding_resolution_refusal` in `.cwf/lib/CWF/TaskState.pm`.
- `%ROUND_LETTER` in `.cwf/lib/CWF/WorkflowFiles.pm`.

Every acceptance criterion can be tested. The gaps below are places where an implementation that follows the plan literally would refuse a legitimate close.

## Findings

1. **FR5 leaves no way to resolve a j- finding after the seal**
   FR5 allows only "j-'s closing lines" to change after the seal, and the Terms section defines those as lines in phase files. FR4(a) says an unresolved j- finding refuses the squash and names the flag route. That route writes a resolutions record into the round directory, read by `resolutions_read` in `finding_resolution_refusal`. That record can only be written after the seal, because the round's own result is what it resolves. Read literally, FR5 refuses that write. The flag route that FR4 promises would then always fail, and the only way out would be a waiver, which is the ritual the user story wants to remove.
   Fix: state in FR5 that this round's resolutions record (and any other round output the shared rules write after a seal) may change after the seal. Add acceptance: a j- round with a finding the owner has flagged squashes, with the resolutions record committed after the seal.
   Grade: Correct, important

2. **The plan says the existing mask already leaves out j-'s review-record lines, but for letter j it does not**
   Today v2.2 keeps rounds only for b, c, d, f and g (`%KEEPS_ROUNDS`, `%ROUND_LETTER`). As a result, `review_record_masked` with letter j finds no round family, no block heading and no lens sections. It masks only the Status line, the Next Action line and the roster, skipped and anchor lines. The lines that record j-'s round in its phase file (the lens heading, State, Summary, Report and Run key) would therefore count as changes. Any of them written after the seal would trip FR5's refusal. As written, the plan makes this look like existing behaviour that needs no work.
   Fix: change the Terms definition to "the lines the mask leaves out for a round-keeping phase". State that j- must be covered by that. Add acceptance: j-'s round record written into `j-retrospective.md` after the seal still squashes.
   Grade: Correct, minor

3. **FR3 says "nothing changes after it", which contradicts FR5**
   FR3 allows the squash when j-'s round passes "and nothing changes after it". FR5 allows the closing lines (and, per finding 1, the resolutions record) to change after the seal. A literal FR3 would refuse the normal post-seal Status commit that FR5's own acceptance requires.
   Fix: in FR3, replace "nothing changes after it" with "nothing but what FR5 permits changes after it".
   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: the nothing-after-the-seal rule blocks writing the resolutions record that the finding-flag route needs; the existing mask records nothing of a retrospective round, so its record lines written after the seal would refuse; and the sign-off rule forbids the status edit that the post-seal rule allows
```