<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 315
     Window start: 479e29b70227e2c8b2f110c27c930acc9a03afe7   Run key: 479e29b70227-1795972509
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — work-gap N = 3 run (6 pass, the same set); N = 1 passers named; N = 6 and 8 added; the claim now matches what was run (Correct)
- best-practice-2: applied — a third, filter-exempt rule was run at every N and tabled; the assumption that between-helper shell work is glue is stated and measured for the recommended chain; turns saved are stated to include gap components; the two definitions now match (Correct)
- step-back: no — the findings correct the record and the splitter; the method, the primary gap rule and the recommendation stand; reversal: none

Best-practice review, Task 315 implementation-exec, fix round (prior run key f08405a3ad7d-1795971780).

**What I checked.** The changeset is documentation only: `f-implementation-exec.md` (results rewritten under a new primary gap rule, sensitivity sweep, turn shares, review-round measurements, caller audit, glue/adherence/currency), a one-line edit to e- TC-7, and the BACKLOG change (the new entry is gone and its points are now an update on the earliest entry). I confirmed all nine source directories exist and can be read. I read these sources:
- `~/analysis/product-development-best-practice/best-practice-analysis/discovery.md`
- `~/analysis/software-design-best-practice/best-practice-analysis/decisions.md`
- `~/analysis/software-design-best-practice/best-practice-analysis/validation.md`
- `~/analysis/requirements-best-practice/best-practice-analysis/quality-criteria.md`
- `~/analysis/claude-code-best-practice/explainers/session-token-economics.md`

I judged the Go, agentic-SaaS, Perl and Postgres sources inapplicable because nothing in the diff is code or SQL. The prior round's report names this lens, and I read it as data.

**Prior findings, checked against the changeset as it stands now:**
- **1 (rule changed after the counts):** largely fixed. The owner's decision is recorded, a sensitivity table is shown, and Findings item 2 says the rule was set after the first counts. Residue is in Finding 1 below.
- **2 (turns vs components):** fixed. Turn shares now come from request ids, and component shares are labelled separately.
- **3 (unmeasured "best fit"):** fixed. Rates are given and the claim is removed.
- **4 (query edited after approval):** the late approval is now disclosed in Step 0 and its Deviations. Approval after the run is still not the c- D2 gate, but the record is now accurate and nothing more can be fixed in this diff.
- **5 (`&` split):** fixed in the Step 3 deviations and in e- TC-7.
- **6 (file names):** fixed.

## Findings

1. **The sensitivity claim covers a gap value that was never run**
f- Findings item 2 says the retrospective chain "passes at every work-gap N from 1 to 4". The sensitivity table's work-gap column marks N = 3 "not run". For N = 1 it gives only a count of 3 and does not name which sequences pass, so the claim is only shown for N = 2 and N = 4. `decisions.md` § "Record Each Significant Decision With Its Forces and Consequences" asks for the decision's sensitivity to be recorded. `discovery.md` § "Expect Most Ideas to Fail, and Test Them Rather Than Predict" asks for a test rather than a prediction. This matters more because the rule was chosen after the counts were seen.
Fix: run work-gap N = 3 and name the N = 1 passers, or narrow the claim to the values actually run.
Grade: Correct, minor

2. **The primary rule exempts all shell work from the gap, but its stated reason covers only pipeline filters**
- f- Method "Mining" and Step 4 justify the work-only gap on the grounds that counting all components "counted absorbable pipeline filters as work". The rule, however, exempts every shell, git and other component.
- The record's own measurement contradicts that reasoning: 77% of filter stages (19,576 of 25,380) follow commands that are not helpers. Shell heads include `prove` 2,898, opaque `bash:other` 11,153 and scratch scripts 1,390, which is work a controller cannot absorb by Step 4's own reasoning.
- The record does not say whether the median turns saved exclude the up to 2 work components that a gap may now hold.
- The definition is also stated two ways: Method lists "skill calls" as work, and Findings item 2 does not.

The recommended chain is probably unaffected, because its glue table lists what sits between its helpers (git reset, git commit). The general counts (794 at support, 6 passing) and the turns-saved medians rest on an assumption the record does not state. `decisions.md` § "Record Each Significant Decision…" (Assumptions: record them, so a change triggers re-examination) and § "Send What Implementation Reveals Back Into the Design" apply.
Fix: state the assumption that intervening shell work is absorbable, and either limit the exemption to filter stages and helper glue or show its effect. Say whether turns saved exclude the gap's work components, and make the two definitions match.
Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the record claims the retrospective controller passes at every work gap from 1 to 4 though gap 3 was never run, and the primary gap rule exempts all shell work as absorbable though the record measures most of it as not helper glue
```