<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 338
     Window start: 02f17e878d98aa85e785b5e80eaa9acc6bad1261   Run key: 02f17e878d98-1798094816
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; the two glossary entries, the skill lines and the code comment are named in D5 (Correct)
- misalignment-2: applied — minor; the reference table joins the list (Correct)

I checked the design against the alignment set and against the code it changes: `limit_decision` and its five readers, `owner_question`, `_closure`, `agent_closed_note`, `_findings_numbers`, `author_response_line`, the flag helper and the glossary.

**Degradation:** the set's header shows one defect, a truncated `applies-when` on `central-template-pool`. The plan touches no template or phase set, so the result does not depend on it.

**Last round's findings, checked in the current plan:**
- The grade reader now sits in `SecurityReview.pm`, on the walk `_findings_numbers` already does. A finding whose heading is not found holds the phase open.
- The flag helper's header and help text are now in D5.

**What aligns:**
- `Seal.pm`, `control`, the status walk and `validate` already act on `agent-close` and pass `not-at-limit` through, so "stay" is right for them. The optional `{why}` breaks none of them, because they test only the first value.
- `note agent-closed undetermined` is reused, not replaced by a new token.
- `judged_weight` has two callers. The third return value of `author_response_line` avoids matching on its cause text.

## Findings

1. **D5 leaves the old rule in other glossary entries and skill lines**

   D5 makes "agent close" and "Weighing a finding" the two homes and says every other *document* links there. It does not mention the other glossary entries that state the rule themselves, or the skill lines outside the "At the round limit" paragraph.
   - **Glossary (`.cwf/docs/glossary.md`):** the `flag` entry says of `applied`, "Below the limit the fix round reviews it". The `settled finding` entry counts `applied` as settled only "(at the limit)". Both are wrong for a below-limit agent close.
   - **Implementation skill (`.claude/skills/cwf-implementation-exec/SKILL.md`):** line 52 says "After a round, apply the fixes, then re-run Step 8". Line 224 says to fix an applied finding and that "the fix round reviews it". Both contradict D3's order: flag, run `control`, then do what it says. An author who follows line 52 fixes too early and loses the close.
   - **Code comment (`.cwf/lib/CWF/SecurityReview.pm`):** the comment above `verdict_detail` says an unreadable count "matters only at the round limit". It will now matter below the limit too.
   - **Do:** name these in D5. Reduce the two glossary entries to a link to "agent close", and bring the skill lines into the one order.

   Grade: Correct, minor

2. **The fence-rule roster describes `_findings_numbers` and is not in the list of changes**

   `.cwf/docs/reference/cwf-markdown-reader.md` line 386 records this walk and says that only its top-level `<n>. **` lines are counted. The design makes the same walk also bound each finding and supply its lines to `grade_holds_open`.
   - **Do:** add that file to the documents that change, with one clause saying the walk also bounds a finding for the grade reader. If the sub is renamed, update the name there too.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the design reuses existing code well, but its list of text to change omits two glossary entries and two implementation-skill lines that still say every applied fix gets a fix round, and the reference table describing the findings-list parser it extends
```