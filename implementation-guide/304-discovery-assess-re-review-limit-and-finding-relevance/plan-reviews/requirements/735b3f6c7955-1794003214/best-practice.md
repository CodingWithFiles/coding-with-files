<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: requirements   Task: 304
     Window start: 735b3f6c795545be31f9d14a87b9cfac1259b5be   Run key: 735b3f6c7955-1794003214
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — FR3 defines scope and the classification set (census for counts, stratified sample plus full waived/cut-round sets for judgement).
- best-practice-2: applied — FR12 gives the sample a stratification, mandatory members and a design-set minimum.
- best-practice-3: applied — NFR1 restated as the need (every count from a judgement-free re-runnable step); the deterministic-in-code rule moved to Constraints.
- best-practice-4: applied — FR11 drops the open-ended re-run clause; NFR3 points at FR11.
- best-practice-5: applied — recommendation split into FR8; AC6 checks the "worked / did not" evidence.

Best-practice review of `/home/matt/repo/coding-with-files/implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance/b-requirements-plan.md` (requirements).

**Sources consulted.** I read all of `/home/matt/analysis/requirements-best-practice/best-practice-analysis/`: quality-criteria, precision, requirements-versus-design, software, flow, elicitation and domain-properties. From `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/` I read workflow-patterns-requirements and security-requirements. I enumerated the golang, postgres and perl directories and the claude-code explainers but did not apply them. This task ships no Go and no Postgres changes, and at the requirements level Perl only matters as a constraint: "Perl core modules only" is a project-mandated platform, so it is allowed under software.md § "Name No Technology Unless It Is the Requirement". The changeset window holds only the task's own a- and b- phase files, so there was no code to assess. I did not need the plan-source history for `workflow-steps.md`, because the plan cites it only for status values.

**Consistent with best practice.** Requirements state what is needed, not how (requirements-versus-design.md). The rubric is fixed before classification. NFR2 and NFR5 make figures measurable by naming unit, era and denominator. Treating untrusted-corpus text as evidence, not instruction, matches claude-code security-requirements.md. FR5's removability field is the "ask whether it should exist" test from precision.md. User stories name a user and a goal.

**Findings**

1. **"In scope" is never defined** (FR3, FR5, AC3). FR5 and AC3 require "every finding in scope" to be classified, but the plan never says which tasks, phases or eras are in scope. It also does not settle the census-versus-sample question that a-task-plan left open. As a result, AC3 cannot be checked: any scope passes. Source: domain-properties.md § "Write Down What Each Term Means in the World"; quality-criteria.md, the Verifiable and Unambiguous criteria. Fix: add a short designation of "in scope", e.g. the task range and phase types, and say whether FR5 is a census or a stated sample. A placeholder bound would do, with design picking the exact value.

2. **FR10's sample has no size or selection rule.** "A sample of FR4 and FR5 classifications" is satisfied by one item, so AC8 cannot fail. That undermines FR10's stated purpose as the counterweight to the model's self-classification bias. Source: quality-criteria.md § "Replace Unmeasurable Qualities With a Threshold and Conditions"; precision.md § "Constrain to the Cusp". Fix: state a minimum size or share and how the sample is drawn, e.g. stratified across lens and era and including every FR4 disagreement.

3. **NFR1 is a means presented as a performance requirement, and it has no threshold.** "Done by scripts; the model reads source text only where a judgement needs it" names a solution. It also states no measurable quality or load. The need behind it is already carried by FR9 (counts can be regenerated) and the context-cost concern. Source: requirements-versus-design.md § "State the Problem, Never the Solution"; software.md § "State the Load a Non-functional Requirement Holds Under". Fix: either restate it as the need with a measure, e.g. every count comes from a re-runnable step with no model judgement in it, or move it to design. If the owner's deterministic-in-code rule is the reason, cite it as a mandated constraint under Constraints.

4. **FR9's second clause duplicates NFR3 and has no acceptance criterion.** "The analysis can be re-run when the subsystem changes" overlaps with NFR3 (a later re-assessment can apply the method). AC7 checks only that today's counts reproduce. As written, it is an open-ended commitment to keep the scripts working against future record formats, and nothing verifies it. Source: precision.md § "Every Requirement Must Earn Its Ongoing Cost"; quality-criteria.md, the Singular and Verifiable criteria. Fix: drop the clause and keep NFR3, or narrow it to something AC7 can check.

5. **Minor: FR6 and FR7 each bundle a measurement with a judgement.**
   - FR6 combines replaying the rules with recommending one; AC4 tests both together.
   - FR7 includes "what worked and what did not", which AC5 does not check.

   Source: quality-criteria.md § "Split Compound Requirements". Fix: either split the recommendation and the "what worked" part into their own requirements, or add the missing "what worked" check to AC5.

```cwf-review
state: findings
summary: classification scope and owner spot-check sample size are undefined so their acceptance checks cannot fail; the scripts-only performance requirement names a means with no measure
```