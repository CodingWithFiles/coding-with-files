<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 347
     Window start: 3ec5c74fba8b5fe5a812fa33bef206225d24b8fb   Run key: 3ec5c74fba8b-1798452836
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — minor; where the old record lacks its last line break, one is allowed first (Useful)
- robustness-2: applied — minor; the repair message says to remove the lines the ledger lacks and stage the file, and then to answer as the findings are raised, or use the baseline form. The design's sentence is corrected (Correct)
- robustness-3: applied — minor; without the coverage test, an answer given again stages the record again, so there is no circle (Correct)
- robustness-4: applied — minor; as improvements-1: the narrower marker lets both kinds of question through, where a longer refusal would still cost a retry (Useful)
- robustness-5: applied — minor; as best-practice-1, and until the tap is in place the ask names the terminal form (Correct)

I read the plan, the design and the changeset whole, and searched the requirements for the ledger and baseline rules. I also read both earlier robustness reports; their markers name this lens. I then checked the revised steps against the live source: the scanner, `CWF::Privacy`, the accept command, the commit check, the tap gate and its hook, and `CWF::Seal`. For `TrustFiles`, the checkpoint commit and the history rewrite I only searched for the relevant lines. I did not open the supplied source histories, as no finding needs them. Everything here comes from reading source; I ran no commit, hook or scan.

**Last round's nine findings:** all are answered in the current text.
- The contract bump and the removals are now one commit.
- A first-ever record counts as an addition.
- The digest covers places that are not shown.
- The answers must match the questions one to one.
- `past => 1` splits the ledger check from the form check at the right callers: `start_of` and `phase_close_state` pass it, and the commit hook does not.

Five smaller gaps remain, mostly in the new text.

## Findings

1. **A record with no final newline makes a true addition look like unreviewed work**

   Where: Step 6, first item ("the old bytes … are the start of the new"; "no comment, no blank line").

   - `record_acceptance` adds a line break first when the old record does not end with one. The added bytes then start with that line break, so the first added "line" is blank and the function refuses.
   - The closure gate or the squash then refuses the commit that was just waived, which is the case D9 exists to fix. The owner edits this file by hand (D8 tells them to remove lines), so a missing final newline can happen.

   Do: when the old bytes are not empty and lack a final newline, require exactly one line break first, then apply the line rule to the rest. Test it, together with an addition that continues the old last line, which must still refuse.

   Grade: Useful, minor

2. **The baseline form cannot refill a lost ledger, though the design says it does**

   Where: Step 3, `--baseline`; Step 2, the ledger's repair message; c- D8 and the Component Overview ("a lost ledger is filled without touching the record").

   - The baseline form now takes its entries from the ordinary tree scan. The scanner's `main` loads the index's record for `tree`, and `scan_line` drops every accepted finding. An entry still in the record is therefore never listed, so its ledger line is never written.
   - The note form cannot help either, because a covered finding is never raised. The `--id` form, which could do it, is removed.
   - The present repair message says "accept again with cwf-privacy-accept". With the lines still in the record, that does nothing.

   Do: choose one route and state it. Either the repair message says to remove the unvouched lines and stage the record first, then run the baseline form, and the design sentence is corrected; or the baseline form scans with no record applied. Test a lost ledger with a committed record from start to finish.

   Grade: Correct, minor

3. **"Already covered" does not say which copy of the record it reads, so an owner can be sent in a circle**

   Where: Step 3, second item.

   - The scanner honours the index's record. `record_acceptance` reads and writes the working copy, then stages it.
   - If the entry is in the working copy and the ledger but no longer staged (after a `git reset`, for example), the commit is refused again. If coverage is read from the working copy, the accept command says "covered", asks nothing and stages nothing, and the next commit is refused the same way. The agent cannot stage the file by name, as `TrustFiles` denies that.
   - The plan does not say what `--tap` does with an answer for a covered finding.
   - Deciding "covers" needs the scanner's glob matching, which is in `cwf-privgrep` and not in `CWF::Privacy`. A second copy could drift.

   Do: decide coverage from the index. When the working copy holds a vouched entry that the index lacks, stage the record and say so. State the `--tap` result for a covered finding. Have the scanner answer the coverage question, or move its glob function to one shared place. Test an unstaged vouched entry.

   Grade: Correct, minor

4. **The wide marker also refuses ordinary questions and seal waivers that mention a privacy finding**

   Where: Step 5, first and second items.

   - Any question with `Privacy finding` in any string becomes this kind, and none may then name a command. A waiver question for a privacy round, whose explanation says "Privacy findings remain", would be refused. So would an ordinary question about a privacy reviewer's finding.
   - The refusal "names the terminal form", which is the wrong route for both. The agent is not told that the wording caused it.

   Do: keep the wide marker, but have the refusal also say: "if this question is not about accepting a scanner finding, reword it without `Privacy finding`". Test a waiver question and an ordinary question that hold the words.

   Grade: Useful, minor

5. **Between Step 3 and Step 4 no finding can be accepted**

   Where: Implementation Steps, Steps 3 to 5.

   - Step 3 removes the `--id` form and makes the accept command read the note. Nothing writes the note until Step 4. This repository's commit check runs the working tree's code, so a finding raised on Step 3's or Step 4's own commit, before the asks are in place, gives "run the stopped step again, then answer", and doing that writes no note.
   - These steps change privacy tests and their fixtures, so a finding there is likely enough to plan for. After Step 4 the ask prints a dialog question that nothing acts on until Step 5, so only the terminal form works.

   Do: have the three callers write the note before the old form goes, for example at the end of Step 2, or remove the old form in Step 4. Say in Step 4 that the ask names the terminal form until Step 5 adds the tap.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 5
summary: last round's findings are resolved; five minor gaps remain: a record with no final newline makes a real addition count as unreviewed work, the baseline form cannot refill a lost ledger because accepted findings are never listed, an accepted entry that is no longer staged can loop the owner, the wide question marker also refuses waivers and ordinary questions that mention a privacy finding, and one step removes the old accept form before anything writes the note that replaces it
```