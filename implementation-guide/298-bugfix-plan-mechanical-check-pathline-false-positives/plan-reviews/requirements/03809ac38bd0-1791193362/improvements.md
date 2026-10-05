<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: requirements   Task: 298
     Plan revision: 03809ac38bd087b9c07749420723668d67e412c4   Run key: 03809ac38bd0-1791193362
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 FR6 shares too much: applied — only the textual strip is shared (FR5).
- 2 merge FR3/FR4: applied — now FR2.
- 3 fold FR2 into FR1: applied — literal-first probe is a clause of FR1.
- 4 NFR5 untestable: applied — reduced to "existing fail-open behaviour unchanged".

**Improvements review: requirements, Task 298**

**Inputs.** I read the plan and `a-task-plan.md` in full. There was no prior-round report or change record (first round). `prior_lens_review` was given as "absent — no previous reviewed phase" with no path, so there was nothing to read. From the source history I read the first 40 lines of the one supplied artefact (cross-doc-references.md). The other 7 slots were not supplied, and the path cap was filled by the plan's own example tokens (`x/y.md`, `nope/SKILL.md`, `n/a`). As a result I did not get history for `t/plan-mechanical-check.t` or the two helpers, so I read their current code directly.

**Code checked:**
- `.cwf/scripts/command-helpers/plan-mechanical-check:267-322`. It probes the literal path first, then strips only `#anchor`. `basename_index` keeps the first path for each basename.
- `.cwf/scripts/command-helpers/plan-round-resolve:874-880` strips only the anchor.
- `.cwf/lib/CWF/MarkdownParser.pm:63-79`. `extract_path_tokens` requires a `/`, and its refusal set is documented as load-bearing for `plan-round-resolve`.
- No tracked file ends in `:digits`. There are 21 tracked `SKILL.md` and 1 `TaskState.pm`, so the ACs' premises hold.

Overall the requirements are close to the four-part request. Two of them are broader than they need to be, and one pair can be merged.

1. **FR6 shares more than it needs to (R3).** As written, `plan-round-resolve` "uses the same cited-path rule as FR1–FR5". That would include FR5's admission of bare `file.ext:N` tokens. A bare basename is not a repo path, so `plan-round-resolve` can't pass it to `git log`. Every bare token would become another "not tracked" line counted against its 8-path cap. This round shows the cost already: example tokens filled the cap and the real citations were left out. NFR3 ("defined in one place and reused by every consumer") pushes toward putting all of this in the shared extractor.
   - **Fix:** make the shared rule only "remove `#anchor` and a trailing `:N`/`:N-M` to get the cited path", which is one function both callers use. Keep bare-token admission (FR5) and the basename classification (FR3/FR4) local to `plan-mechanical-check`. The extractor then stays unchanged, and TC-40 passes trivially.
   - **Trade-off:** there are two places that decide which tokens get admitted. That is acceptable, because the two callers need different answers.

2. **FR3 and FR4 are one rule split in two.** Together they say: a missing cited path is in the strong class, naming the file, only when exactly one tracked file has its basename; otherwise it is weak and names nothing.
   - **Fix:** merge them into one FR with both ACs (`wrong/dir/TaskState.pm:99` → strong, `nope/SKILL.md` → weak). That gives one fewer requirement and the same coverage.

3. **FR2 should be a clause of FR1, not a separate FR.** "Probe the literal path first" is the existing code path (line 282) and the a-plan's Risk 2 mitigation. No tracked file has this shape. As a separate FR it needs its own colon-named fixture inside a synthetic repo.
   - **Fix:** fold it into FR1 as "the literal path is probed before the stripped one". Keep one regression assertion if wanted, because it is cheap; just don't give it its own requirement.

4. **NFR5 states nothing that can be tested (R3, minor).** A regex strip has no failure mode that could "degrade to today's behaviour", and the existing fail-open posture is already a constraint in the a-plan.
   - **Fix:** cut NFR5, or reduce it to "the existing fail-open behaviour is unchanged".

No premise finding: the defect is measured (93–100% false positives) and the fix is the smallest change that addresses it. Settling "line numbers past end-of-file" as out of scope is the simpler answer to the a-plan's open question, and I agree with it.

```cwf-review
state: findings
summary: sharing the whole citation rule with plan-round-resolve would feed bare file.ext:N tokens into its 8-path history cap; share only the line-suffix strip, and merge the duplicated basename-class and literal-probe requirements
```