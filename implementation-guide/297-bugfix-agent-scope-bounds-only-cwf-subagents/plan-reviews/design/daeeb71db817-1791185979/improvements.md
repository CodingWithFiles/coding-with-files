<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: design   Task: 297
     Plan revision: daeeb71db817791ca7564a072f0d3f2b82a22ba4   Run key: daeeb71db817-1791185979
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 table extraction cannot fail: applied differently — table kept but captured as the whole cell value regardless of prefix, inside a two-way set equality (robustness 2), so it can fail.
- 2 BACKLOG delete+add on unconfirmed premise: applied — D5 now edits in place then validates; premise corrected.

**Inputs.** I read the plan in full, and both written prior plan files (`a-task-plan.md`, `b-requirements-plan.md`) in full. I read the previous-phase improvements report whole. Its marker names the improvements lens, and all four of its findings show as applied in b-. This is the first round on this plan file, so there was no prior round and no change record. I did not read the three supplied source-history artefacts: the current code settles the improvements question, not the history. Paths #3–#7 were refused for path shape and never reached me. None of my findings depended on them.

**What I checked.** `is_subagent_call` and its single gate-1 caller (`.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm:520`, `:710`). Its other mentions are in comments and test prose only. Every `subagent_type` in `.claude/skills/` and `.cwf/docs/skills/`: none is non-`cwf-`. The plan-review column table (`.cwf/docs/skills/plan-review.md:307-313`). The `backlog-manager` `modify`/`delete`/`add` usage and code. The planning write guard and settings, for any refusal of direct BACKLOG edits.

D1 (rename the predicate in place, one regex, no `CWF::Common` lift), D2 (no change, recorded) and D4 are already the smallest options. Keeping a separate predicate, or lifting the prefix into a shared constant, would add parts for no gain. Two findings:

1. **D3's dispatch-type subtest would be vacuous for the table half, and that half can go (R3, R1).**
   - Where: D3, "Dispatch types": "…and for the `cwf-…` agent tokens in the plan-review column table. Assert each is in scope."
   - The problem: if the extractor selects tokens *because* they begin `cwf-`, asserting they begin `cwf-` cannot fail. The only failure that half could catch is a table cell naming a non-CwF type, and a `cwf-`-anchored pattern would skip exactly that cell.
   - The table's five values are also the frontmatter `name:`s of shipped definitions, which the manifest half already asserts. The `subagent_type=` scan (skills plus `security-review.md`/`best-practice-review.md`) is the part that guards against a fallback to `general-purpose` or `fork`.
   - Fix: drop the table extraction. Keep the manifest-names half and the `subagent_type` assignment scan, and have the scan capture the whole value whatever its prefix. If the table is kept, d- must state an extraction that captures the whole cell value regardless of prefix, so the assertion can fail.
   - Trade-off: a future table-only dispatch row naming a non-CwF type would go unchecked. Today every table row is a shipped definition, so the manifest half covers the realistic drift.

2. **D5 re-records the slug-directory BACKLOG entry via delete plus add, on a premise I could not confirm (R3).**
   - Where: D5, "BACKLOG": "`modify` amends priority only, and direct edits are refused."
   - The first half is confirmed. `backlog-manager modify` takes `--priority` only.
   - The second half is not. The helper's own usage (`backlog-manager:161-162`) says other fields "can be edited manually until follow-up tasks add them". `pretooluse-planning-write-guard:17` lets BACKLOG through, and I found no deny rule for it in the repo settings, hooks or rules. I report the refusal as the plan's claim, not as fact.
   - Delete plus add moves the entry to the end of the file and drops its position and identity in the history. It also turns a body amendment into a full re-entry of title, type, priority and identified-in, with transcription risk on each.
   - Named alternative: a direct body edit of that one entry, then `backlog-manager validate`.
   - Fix: f- should confirm whether a direct edit is actually refused. If it is not, edit in place. If it is, keep delete plus add, and D5 should cite where the refusal lives.

Otherwise the plan is about the right size for a one-condition stopgap: rename one predicate, invert one test, swap four fixtures, and update the docs and records.

```cwf-review
state: findings
summary: the planned test asserting that extracted cwf- tokens begin with cwf- cannot fail, so drop it and keep the manifest-names check and the subagent_type scan; the BACKLOG entry is to be deleted and re-added on an unconfirmed claim that direct edits are refused, when the helper's own usage permits a manual edit in place
```