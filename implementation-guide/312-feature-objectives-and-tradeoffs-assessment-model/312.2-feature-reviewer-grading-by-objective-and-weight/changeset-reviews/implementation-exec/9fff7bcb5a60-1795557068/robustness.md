<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 312.2
     Window start: 9fff7bcb5a6090fc44fcbd097850e736fa768a71   Run key: 9fff7bcb5a60-1795557068
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — the helper's refusal message, comment and POD show the reversal part, so the form an author copies carries it; the helper still checks only the verb, as c- DD4 decides (Correct)

## Robustness review: 312.2 implementation-exec changeset

**What I checked**

- **Test pin** (`t/limit-decision-units.t`, TC-16). The capture regex is anchored with `/ms` and `.*?` is lazy, so it stops at the first "This entry is the one statement of when to raise." line, and that line exists right after the `raised` item. There is only one `- \`raised\` —` line in the glossary. `ok(defined $raised)` guards the capture, and the `// ''` fallbacks keep a failed capture from turning into undef warnings. The site list is fixed, but a repo-wide grep (outside `implementation-guide/`) for "only an important", "correctness ordering" and "correct > maintainable" finds nothing apart from the test itself. Nothing was missed.
- **Report parsing.** The classifier in `.cwf/lib/CWF/SecurityReview.pm` takes only fenced blocks tagged `cwf-review` (line 214) and counts findings only from `^\d+\.\s+\*\*` lines (line 182). So the new `Grade:` line, and its fenced example in the shared rules, cannot move a verdict or change a count.
- **New links.** The three new anchors exist: `dead-code-audit.md` § "Caller categories" and § "Plan-time heuristics", and `standing-requirements.md` § "Applying the model".
- **Glossary against the helper.** The glossary now says "a security finding cannot be declined". The helper refuses exactly that (lines 220–221), so the doc matches what the code enforces. The glossary also says the security-removal raise exception is advisory, which is accurate: no helper can tell such a finding from its text.
- **Step-back line.** Adding `; reversal: …` after the dash does not break the line. The helper checks only the verb (yes or no) and that some text follows the dash (lines 202–208), and nothing under `.cwf/lib` parses step-back lines.
- **Recovery text in d-.** The amended recovery text fixes the mixed-tree hazard from the previous round. f- records that the primary Edit route was used, so the fallback script never ran.

The edits otherwise hold up: the robustness bodies cite the shared rules for the model rather than copying it, and `podchecker` and `prove` are reported green. One fragile path remains.

## Findings

1. **The reversal check is silent when skipped, and the helper still teaches the old line.** `plan-review.md` step 5 (changeset lines 299–302, 313–319) adds the `reversal:` part to the step-back line, and this is the only place the new reversal question is answered. The helper gates only the step-back verb and that some text follows it. Worse, its refusal message, which is the point where an author actually learns the line's form, still prints the old shape:
   - the refusal text: `'- step-back: yes — <what changes>' or '- step-back: no — <why>'` (`.cwf/scripts/command-helpers/cwf-record-finding-resolution` lines 213–216);
   - the same shape in the comment at line 189 and the POD at about line 349.

   An author who fixes the refusal by copying that text writes a line with no `reversal:` part, and it passes. The reversal check, which exists so a later round cannot quietly undo an earlier fix (including a security fix), is then skipped with no signal. f- Step 2 says the helper "needs no change" because the reason is free text. That is true for parsing but not for the guidance the helper prints. The cheapest fix touches only text: add `; reversal: none|<lens>-<n> of round <k>` to the refusal message and the POD, and refresh the hash. Whether the helper should also require the part is a bigger change, against this task's "no new code" constraint, and is for the owner.
   Grade: Correct, minor

Advisory, not graded: a round whose only reversal is resolved `raised` needs no step-back line at all, because `raised` is not gated (line 191). Nothing then records that reversal on the step-back line. The raise itself still reaches the owner, so this is not a break.

```cwf-review
state: findings
findings: 1
summary: the new reversal part of the step-back line is unchecked, and the resolution helper's refusal message and POD still show the old step-back form without it, so an author fixing a refusal by copying it skips the reversal check silently
```