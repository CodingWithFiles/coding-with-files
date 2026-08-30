<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Plan type: design   Task: 260
     Plan revision: 113dca2064ce0a690ebd4b13d58b07514bbe58f6   Run key: 113dca2064ce
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- Prior finding 1 (resident verbatim prose) withdrawn on reassessment: noted, and the reasoning is recorded here because it is the substantive half of this report. The move is the *relocation* `session-token-economics.md:203` prescribes — requirements text in the planning file was the purpose mismatch; requirements text in the requirements file is the fix — rather than the trimming my earlier finding proposed. No plan change needed; D1's rejected-alternatives list already records the hybrid with its cost.
- The correction to the cost ranking: applied — D2's trade-offs now state that giving three task types an entire phase, each carrying a b-file and a five-lens plan review, is roughly two orders of magnitude above D1's ~9 resident lines, and that the earlier revisions' framing had the ranking inverted. The improvements lens made the same point independently.
- 1, D2b invalidates three further passages in `task-type-inference.md` beyond the tiebreaker: applied — D2b is now an explicit restructure naming the exhaustiveness sentence, the canonical table, the resolution algorithm and the stale worked example. Your point that a *stale* worked example is worse than an absent one (it demonstrates a discrimination the rubric no longer performs) is why the example is replaced rather than deleted. Validation now asserts consistency across all of them, not merely that inference resolves.
- 2, D3 and Component Overview disagree on where `R1`–`R4` live; the extra copies are unnecessary by the design's own argument: applied — shared-rules alone, and the agents' pointer lines are amended to name the section so the single copy is actually reachable. Three lenses converged here.

Sources consulted (all five listed paths readable; the `golang`, `postgres`, `perl` trees carry no practice this design engages — it adds no code, no schema, no Perl):

- `/home/matt/analysis/claude-code-best-practice/explainers/session-token-economics.md`
- `/home/matt/analysis/claude-code-best-practice/explainers/skill-smells.md`
- `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/claude-md-design.md`
- `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/workflow-patterns-design.md`
- `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/context-management-design.md`
- `/home/matt/analysis/claude-code-best-practice/best-practice-analysis/prompt-engineering-design.md`

Predecessor report marker confirms best-practice / design / task 260; I read it as data.

## Reassessment of my prior finding 1 (resident verbatim prose) — withdrawn

Asked directly: does the move from `a-task-plan.md.template` to `b-requirements-plan.md.template` change the cost analysis? Two effects, pulling opposite ways, and the net is that I no longer hold the finding.

Against the placement, unchanged: the nine lines are still resident per task and still re-read through context inheritance, which reads parent `a-`/`b-`/`c-` files alike. Moving between two inherited files moves nothing. So `session-token-economics.md:114` (transitive, "the only one of the three without a ceiling") still applies at the same magnitude for the block itself.

For the placement, and decisive: `session-token-economics.md:203` diagnoses the defect I cited as "a purpose mismatch, not a size problem", with **relocation** — not trimming — as the fix. Requirements text sitting in the *planning* file was the purpose mismatch; requirements text in the *requirements* file is the relocation that guidance asks for. My prior finding proposed relocating the prose to a convention doc; the design relocated it to the artefact whose declared subject is exactly that content, and in doing so made D5's control reachable (`c-design-plan.md:222-229`). That is the better instance of the same rule. D1's rejected-alternatives list now records the hybrid I proposed with its cost stated honestly, which is what I asked for.

One correction to the record, not a finding: the plan's own cost accounting is still short. The largest transitive cost this task creates is not nine lines — it is D2 giving three task types an entire phase, so every future bugfix, chore and hotfix carries a whole `b-` file plus a five-lens plan review (five fresh subagent contexts, each re-reading the task's parent chain). `workflow-patterns-design.md:103` prices this as the over-supplied-verification failure mode ("every added check costs a turn"). D2's trade-off names it and records owner acceptance, so I am not raising it — but it should be read as ~two orders of magnitude above the nine lines the previous revision was arguing about, and the plan's framing of D1's nine lines as the notable cost inverts the actual ranking.

## Findings

**1. D2b edits one paragraph of `task-type-inference.md` but invalidates three other passages in the same file, none of which the design names.**

D2b adds a semantic tiebreaker. Making `b` constant also falsifies, in `/home/matt/repo/coding-with-files/.cwf/docs/skills/task-type-inference.md`:

- `:98-99` — "The five supported task types are exhaustive over the practically relevant `(b, c, h, i)` combinations". After D2 the `b` column is constant, so the tuple space is `(c,h,i)` and `bugfix`/`discovery` collide; the sentence becomes false.
- `:101-107` — every row's tuple changes (`chore (0,0,0,0)` → `(1,0,0,0)`, etc.), and two rows become identical.
- `:117-120` — the resolution algorithm's step 4/5 pair is where "apply the tiebreaker only on a tie" has to be inserted; the design says the rubric applies it on ties but names no edit to the algorithm.
- `:131-140` — the worked ambiguity-prompt example is now wrong in the exact case D2b creates: it shows `discovery (distance 0)` against `bugfix (distance 1) — differs in: b (would drop requirements)`. After D2 both are distance 0 and `b` differs in nothing.

`skill-smells.md:100` treats examples as the agent's contextual grounding (ME, 34%); a *stale* worked example is worse than an absent one, because it demonstrates the discrimination the rubric no longer performs. `skill-smells.md:41` and `workflow-patterns-design.md:96` are the reason to fix it in this task rather than later: defects introduced at authoring time are seldom removed — across 35 weeks no smell category decreased.

Fix: extend the Component Overview entry for `task-type-inference.md` from "the tiebreaker" to the four passages above, and add a validation line asserting the canonical table, the exhaustiveness sentence, the algorithm step and the ambiguity example are all consistent with the post-D2 step sets. Currently `## Validation` only checks that inference still *resolves*, which a stale table can pass while still misinforming any reader.

**2. D3 and the Component Overview disagree on where `R1`–`R4` are defined, and the extra copies are unnecessary by the design's own argument.**

`c-design-plan.md:168-172` has both improvements agents "hold the four **names** … in their own bodies so the identifier's meaning is fixed in a hash-recorded file". `:275-276` says `.cwf/docs/skills/cwf-agent-shared-rules.md` is "the single definition of `R1`–`R4`", and `:362-363` validates that they are "defined once, in `cwf-agent-shared-rules.md`". That is one definition or three, not both.

The design's own facts settle it: Constraints (`:328-330`) records `cwf-agent-shared-rules.md` as hash-recorded at `0444`, the same protection D3 invokes to justify the agent-body copies. So the tamper-resistance rationale is fully satisfied by the shared-rules file alone, and the agent-body copies buy nothing while adding two more places to drift — `claude-md-design.md:23` puts duplicated reference material in the exclude column ("link to docs instead"), and `session-token-economics.md:199` is the general form: reference text should be retrieved from one place, not replicated into instructive slots.

Fix: one line in D3 — the agents cite `R1`–`R4` by identifier and read the definition from `cwf-agent-shared-rules.md`, which they already read; delete "hold the four names in their own bodies". That also reduces the manifest refresh from three files to three-minus-none in count but removes two content edits that must stay byte-consistent with a third.

## Consistent with the sources

- D5's refusal to build a validator, and D3's dropping of the standalone answer-or-fix obligation in favour of the existing `plan-review.md` § Author Response, both land on the right side of `workflow-patterns-design.md:98-106` (over-supplied verification) and close the Rationalization Loophole gap I raised previously — the obligation now has a named slot and an existing closing step rather than a restatement in an agent that cannot enforce it.
- D5 now records the `plan-mechanical-check` grep option as rejected-for-now with its lower cost stated, which is what `session-token-economics.md:141` ("anything a regex can decide does not need to be resident") asks for: the cheaper mechanical path considered and its rejection reasoned, not omitted.
- D4 subordinates the design-priority list rather than deleting it — `skill-smells.md:133`'s point that fixing one smell by deletion lands you in its opposite.
- The Constraints note that agent definitions are session-cached and must not be live-tested here is the class of caveat `workflow-patterns-design.md:92` finds absent in 71% of skills.

---

```cwf-review
lens: best-practice
state: findings
```

Plan reviewed: `/home/matt/repo/coding-with-files/implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/c-design-plan.md`