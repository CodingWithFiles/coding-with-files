<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 312.3
     Window start: 1a0836a2b82089104dabbec5e2c6c6f75c804221   Run key: 1a0836a2b820-1795538420
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — DD6 lists the status JSON key, retrospective-extras.md and the recorder's refusal and POD text; the JSON key is renamed declined (Simple: one name).
- misalignment-2: applied — the predicate is is_declined_resolution; the glossary separates it from the window-step decline reasons (Simple).

Misalignment review (design), first round, of `/home/matt/repo/coding-with-files/implementation-guide/312-feature-objectives-and-tradeoffs-assessment-model/312.3-feature-finding-resolution-weighed-by-objectives/c-design-plan.md`.

**What I checked**
- **Reuse is right.** DD5 reuses `CWF::ReportPreserve::author_response_line`. Its verb pattern `[a-z]+` accepts `yes`/`no`, so the step-back line parses with no new parser. DD3 keeps the recorder's existing `dropped` block. DD4 reuses `is_security_finding`, which the recorder and `limit_decision` already use. DD1 puts the weighing rules in `plan-review.md` § "The header, and the Author Response block" (line 814), which is where the line is already written.
- **Last phase's finding was applied.** DD1 now names each skill's Step 8a / at-limit paragraph, and DD7 names the five usage lines.
- **Alignment entries that apply:** `standing-requirements.md` (objectives cited by name), `glossary.md`, `hash-updates.md` (Constraints), `perl.md` (Constraints) and `docs/conventions/design-alignment.md` (a renamed value and output key). The set has one defect: `central-template-pool` has a truncated `applies-when`. That entry does not apply here.
- **Dead-code heuristics:** no single-callsite abstraction, parallel primitive or dead knob. `is_declined` has several callers.
- **Changeset:** it holds only the b- and c- plan files, so there was no code to judge against the changeset rubric. I did not need the supplied `phases.md` history.

## Findings

1. **DD6's rename of the `dropped` count misses two consumers of the emitted output**
   DD6 says the key is renamed "in three places": `limit_decision`'s hash, the AGENT-CLOSED line and the `control` message. Two more places carry it:
   - `status-aggregator-v2.1` line 688 (`limit_code_review_json`) publishes `dropped` as a field of the status JSON document. Line 377 copies it into that record.
   - `.cwf/docs/skills/retrospective-extras.md` line 69 tells the retrospective to read "`dropped <n>`" from the AGENT-CLOSED line.

   `design-alignment.md` § 3 asks for a repo-wide grep and a check of emitted output on a rename. Without it, the JSON field and the retrospective guidance go out of step.
   Fix: in DD6/DD7, list the JSON key and `retrospective-extras.md`. Decide whether the JSON key is renamed, or kept as `dropped` for consumers. Also list the recorder's own refusal and POD text (lines 76, 249, 271–273), which DD3 implies but does not name.

2. **`is_declined` reuses a word `CWF::TaskState` already exports with another meaning**
   `CWF::TaskState` already exports `is_decline_reason` and `@DECLINE_REASONS` (lines 77–79, 1964–1980). There, "declined" means step 0 refusing to narrow a changeset window (the "latest round … declined" wording at line 2172). DD2 adds `is_declined($res)` beside them in the same export list, for a different concept: a finding resolution. Two predicates in one module, one character apart, for unrelated meanings make it easy to call the wrong one. The glossary defines neither sense.
   Fix: give the predicate a name that says what it tests, e.g. `is_declined_resolution`. In DD7, note in the glossary `flag` entry that this `declined` is a resolution value, distinct from the window-step `DECLINE_REASONS`.

```cwf-review
state: findings
findings: 2
summary: renaming the agent-close dropped count misses the status JSON field and the retrospective guidance that reads it, and the new declined predicate sits beside an existing exported decline-reason test that means something unrelated
```