<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 312.3
     Window start: d7bf5053c5cf81a11f7b39d4b42fed6125e2aedb   Run key: d7bf5053c5cf-1795537832
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — FR7 names the per-round roll-up and the AGENT-CLOSED rename, AC below and at the limit (Correct).
- misalignment-2: applied — FR5 cites limit_decision's existing check; the below-limit gate reuses is_security_finding (Simple).

Misalignment review (requirements), round 2, of `/home/matt/repo/coding-with-files/implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.3-feature-finding-resolution-weighed-by-objectives/b-requirements-plan.md`.

**What I checked**
- All three findings from last round are now in the plan as written:
  - FR6 covers the Author Response verbs.
  - FR1 says REDUCE steps 3–4 and the glossary `flag` entry should point to the new home.
  - FR2 names the Author Response line as the record.
- The "Today" paragraph and FR2 match the code. `cwf-record-finding-resolution` lines 159–176 refuse `dropped` below the limit, on a security finding, or without an Author Response line, the right verb and a reason.
- FR5's three kinds of security finding match `CWF::TaskState::is_security_finding` (TaskState.pm 3878). "Raise-only" is existing behaviour (glossary 1394; recorder line 143). "Owner Re-review" is an existing glossary term (1296, 1339).
- Alignment entries that apply here: `standing-requirements.md` (objectives are cited by name), `glossary.md`, `hash-updates.md` (NFR5 covers it) and `perl.md` (stated as a constraint). The set has one defect, a truncated `applies-when` on `central-template-pool`, which doesn't apply to this plan.
- The changeset holds only task-doc files, so there was no code to judge against the changeset rubric.
- The supplied history for `phases.md` was not needed.

## Findings

1. **FR7's "as it counts drops today" is wrong, so it hides where the count needs to go**
   The status walk does not count drops per round. `phase_review_audit`'s per-round `resolutions` roll-up (TaskState.pm 3489–3491) counts only `applied`, `raised` and `backlog`. `dropped` is counted only in the at-limit AGENT-CLOSED line (`limit_decision` 4011; status-aggregator-v2.1 377 and 390). Under FR3, declines will close rounds below the limit, and those rounds never reach that line. If d- copies "today's" mechanism, declines below the limit stay invisible.
   Fix: change FR7 to say the per-round `resolutions` roll-up in `phase_review_audit` gains a `declined` count, and the AGENT-CLOSED line renames `dropped`. Make the AC cover one round below the limit and one at it.

2. **FR5 doesn't say the security check at closure already exists at the limit**
   `limit_decision` already re-checks `is_security_finding` against every flag at closure. It sends a security `dropped` to the owner (TaskState.pm 3996–3999), and that is the rule FR5's "again at closure" describes. Below the limit, the gate (`finding_resolution_refusal`, 3419–3421) never asks whether a finding is security, because any flag other than `backlog` or `applied` already goes to the owner. FR3 changes that, so only the gate below the limit needs the new check. As written, d- could add a second, separate security check at closure.
   Fix: in FR5, cite `limit_decision`'s existing check as the rule. Require the gate below the limit to apply the same check through `is_security_finding`, so there is one rule and not a parallel one.

```cwf-review
state: findings
findings: 2
summary: the plan says the status walk counts drops per round, but today they are counted only when a round closes at the limit, and the security check at closure already exists at the limit, so the gate below the limit should reuse it rather than add a second
```