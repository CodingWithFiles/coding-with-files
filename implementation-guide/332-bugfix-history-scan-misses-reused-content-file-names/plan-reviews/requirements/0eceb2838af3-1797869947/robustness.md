<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 332
     Window start: 0eceb2838af39e5298bd1e52325e5750c4b1c1e9   Run key: 0eceb2838af3-1797869947
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; same as security-2 (Correct)
- robustness-2: applied — important; two readers, so the criteria now name both for AC2 and AC3 (Correct)
- robustness-3: applied — minor; the promise is about the commit check, so AC4 now runs it, with the file-to-submodule change as a third case (Correct)
- robustness-4: applied — minor; one line in FR2 and one in FR3 state how often an entry is reported (Simple)

I checked the requirements plan against `./.cwf/scripts/command-helpers/cwf-privgrep`, `cwf-privacy-check` and `cwf-history-scrub` (same directory), and `./.cwf/lib/CWF/Privacy.pm`. This was by reading only; I ran no scan.

The plan's description of the three defects matches the code:
- **History:** entries are skipped by blob id in both the log walk and the ref-tree walk, and mode 160000 is dropped.
- **Tree:** `tree_entries` drops submodules.
- **Staged:** `git cat-file blob :path` is run on submodule entries.

Leaving out the working-tree `files` scan is safe, because `privacy_step` passes only regular files to it. FR5 is reachable, because the scrub's tree rewrite already transforms submodule names, so a rewritten repository can pass `verify`.

## Findings

1. **NFR4 describes a fail-stop that does not exist today, and no criterion tests it**
   - Where: NFR4, second bullet: "Git output of an unexpected shape **stays** a fault that stops the scan, never an entry skipped".
   - Problem: this holds only for `git log --raw` and `cat-file --batch`. Three readers in the functions this task changes skip an unparsable record without a word, through `or next`: `tree_entries` for `ls-files -s` (line 427) and for `ls-tree` (line 439), and `scan_ref_objects` for `ls-tree` (line 739). The log walk also skips a record whose path is missing (`next if !defined $p`, line 714). An implementer who reads "stays" will leave these in place. That is the silent miss this task exists to remove. AC7 covers only NFR4's first bullet.
   - Fix: say that every git scan's entry reader must fault on a record it cannot parse, and that three readers do not do so now. Add an acceptance criterion for it, or name it as a review check if git cannot be made to emit such a record in a test.
   Grade: Correct, important

2. **AC2 and AC3 can pass with one of the history scan's two entry readers still broken**
   - Where: AC2 and AC3, against FR2 and FR3.
   - Problem: the history scan reads entries in two separate places, the log walk (lines 708-716) and `scan_ref_objects` for a tree a ref names directly (lines 737-741). Each has its own skip and its own submodule filter. FR1 and AC1 name the ref-tree case. AC2 and AC3 do not, so a submodule name or per-path content held only in a ref-named tree could stay unreported with every criterion met. Review rounds keep such trees under `refs/cwf`.
   - Fix: extend AC2 and AC3 to require the history result both for a commit and for a tree only a ref names.
   Grade: Correct, important

3. **AC4 tests the staged scan, not the commit check that FR4 promises**
   - Where: FR4 and the second user story, against AC4.
   - Problem: FR4's outcome is that "the commit check judges such a commit like any other". `cwf-privacy-check --staged` does more than the scan: it applies core refusals and an index lookup for each finding. From reading, both look safe for a submodule path, but no criterion shows it. A change from a file to a submodule at the same path also reaches this code (`--diff-filter` includes `T`) and is not named.
   - Fix: have AC4 run `cwf-privacy-check --staged` for a clean submodule (exit 0) and for one whose name holds a term (exit 1). Add the file-to-submodule change as a third case.
   Grade: Correct, minor

4. **How often a repeated entry is reported is not stated**
   - Where: Trade-offs ("listed once per path"), FR1, FR3 and NFR2.
   - Problem: the measured cost (25,055 pairs) assumes each content and path pair is judged once across the whole history, including pairs met again in ref-named trees. No requirement says so. For submodules nothing says whether one path is reported once, or once for each commit it ever pointed to. A submodule updated hundreds of times would then list the same name hundreds of times.
   - Fix: add one line saying that a distinct content and path pair is judged once per history scan, wherever it is met. Also state the unit for a submodule: its path alone is enough, as there is no content to judge.
   Grade: Simple, minor

```cwf-review
state: findings
findings: 4
summary: the plan says malformed git records already stop the scan, but three entry readers silently skip them and nothing tests it; the shared-content and submodule criteria also miss the separate reader for trees only a ref names
```