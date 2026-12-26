<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 344
     Window start: 0033d9358723904fb1a2df4636fe1651a7b99a2e   Run key: 0033d9358723-1798293145
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; the gate's list has one order, which control takes the first of, so `next_subtask` goes (Simple)
- improvements-2: applied — minor; the near match is a closed rule: case, spaces and hyphens are ignored, and a final s is optional (Simple)

Improvements review of the design plan for Task 344 (first round on this file).

**Read in full:** the plan, a-, b-, the changeset, `SubtaskGate.pm`, `workflow-manager.d/control`, the decomposition guide and the `d-` template. **Read in part:** `template-copier-v2.1`, `Common.pm` (`md_section`), `Seal.pm` (`phase_close_state`), `TaskPath.pm` (branch and child helpers) and the new-subtask skill. I did not open the two source-history artefacts. I read the current files instead, and no finding turns on history.

**Weighed, and the plan's choice holds:**
- **Should it be built?** Yes. The status quo does not cover it. `nonterminal_children` walks only directories that exist, so a planned but absent subtask passes silently. The owner named the check as a deliverable.
- **Rule inside `nonterminal_children` (D3), or a new check at each caller?** D3 is smaller. The gate entry, the phase commit and the squash all call that function and print `format_blocked`.
- **Record as a `d-` section (D1), or a header key or separate file?** The section wins. The other two parse more easily but sit further from what the plan review reads.
- **No helper for changing the record (D7).** Right: it is a one-line edit.
- **`control` asks the gate only when there is a record (D4).** Asking always would remove a condition, but FR4 requires today's next step for a plan with no record.
- **`CWF::Seal` for "closed" (D5), or reading status alone?** Status alone is cheaper, but it would count a Finished, uncommitted phase as closed. `control` already treats that phase as not closed, so reusing Seal keeps the two consistent.
- **Per-name `branch_exists` instead of the single branch listing?** It loses. It needs the full branch name, and a planned subtask is known only by number. It also matches as a glob.

## Findings

1. **`next_subtask` is a second function for an answer the gate's list can already give**
   - **Where:** Interface Design table; D3 and D4.
   - **What is wrong:** D3 has `nonterminal_children` return unfinished children first, then absent planned ones. D4 needs a different order: planned subtasks in record order, then unplanned ones. So the design adds `next_subtask` only to re-sort the same items. That leaves two orderings of one list to keep in step, and the refusal can list a different subtask first from the one `control` names.
   - **What to do:** have `nonterminal_children` return its items in the order D4 wants: a damaged record alone or first, then planned subtasks in record order whether unfinished or absent, then unplanned ones. `control` takes the first element, and `next_subtask` goes. With no record the order is as today, so AC4 is unaffected. `out_of_order` can likewise take its "in this checkout and unfinished" causes from that list (the items without `absent`) rather than judging siblings again.
   - **Trade-off:** where a record exists, the refusal lists subtasks in planned order rather than unfinished first. That arguably reads better. Nothing is lost.
   Grade: Simple, minor

2. **"Another spelling" of the heading is an open-ended match**
   - **Where:** D2, second "Damaged" bullet.
   - **What is wrong:** a heading in another case or at another level is a closed test. "Another spelling" is not. It needs either a list of variants or a similarity rule, and each brings its own false positives, tests and upkeep. The benefit is small: the template writes the heading, so it is wrong only after a hand edit. b- already accepts, as a known limit, that removing the whole record passes. FR3 and AC3 ask for a "recognisable" damaged heading and do not mention spelling.
   - **What to do:** define it as the same words, ignoring case and runs of whitespace, at any heading level, and drop "spelling". The reader's `sections` output supplies the headings with code fences already handled, so this is one comparison per heading.
   - **Trade-off:** a mistyped heading such as "Planed Subtasks" reads as no record and passes as today. The committed diff shows it, as it does a removed record.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 2
summary: a separate next-subtask function only re-sorts the list the gate already returns, and treating any misspelt record heading as damaged needs open-ended matching; both can be cut at little loss
```