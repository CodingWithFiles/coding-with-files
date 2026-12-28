<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 347
     Window start: 9f562834387114de37960b38fab07ce8f80fe589   Run key: 9f5628343871-1798450664
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; as misalignment-1. Corner case: an unreadable ledger is refused the same way (Correct)
- robustness-2: applied — minor; the route is to answer again as each finding is raised, and the baseline form is named only for one-file entries (Useful)
- robustness-3: applied — minor; as misalignment-2 (Correct)
- robustness-4: applied — minor; the index copy is read by the code that already treats a submodule as a name, and an unreadable working copy is a warning (Correct)
- robustness-5: applied — minor; a place is compared with every name an entry can have (Correct)
- robustness-6: applied — minor; all other lines are kept byte for byte, and a record that does not parse is refused before the confirmation (Correct)
- robustness-7: applied — minor; the ask prints the file to write, with task number 0 when no task is current (Simple)

I read the current design plan whole, the round's changeset (both files' edits), the requirements plan, and my lens's previous report, whose marker names robustness. I checked them by reading `cwf-privacy-accept`, `cwf-privacy-check`, `cwf-privgrep`, `CWF::Privacy`, `read_free_text_file` in `CWF::Common`, `display` in `CWF::IO`, and the scan and acceptance part of `cwf-history-scrub`. I ran no scan. The one plan source history was not supplied (refused path shape). I read the live source instead, and no finding needs that history.

What holds up:
- **Earlier findings:** all six are answered in the current text. One narrow remainder is finding 4.
- **External scanner:** the 3.0.0 contract is refused by the existing major check in `scanner_probe`, before any scan.
- **History ask:** the rewrite scans the clone before anything is rewritten, so the commit and blob ids it prints also exist in ORIGIN.
- **Retry:** a retry after a failed ledger write is idempotent.
- **Narrow answer:** the `once` rule now covers `:message` and names that do not print as they are.

## Findings

1. **When the ledger is not trusted, "remove the line and answer again" never ends**

   Where: D6; "`cwf-privacy-accept --answers`" in the Component Overview; requirements AC6 ("both say to remove it").

   - `acceptance_vouch` returns every added line as unvouched when the sandbox is off or the denies are missing. That includes lines the owner has just confirmed.
   - Today both the privacy step and the commit check word this case separately: enable the sandbox and run `cwf-claude-settings-merge`. D6 gives one instruction for any entry "that the ledger does not hold" and does not mention this case.
   - If the removal text is used here, the owner is told to delete a valid entry. The finding returns, the owner answers it, the command reports success, and the next check refuses the entry again.
   - The accept command never tests ledger trust, so nothing breaks the loop. The existing wording also ends with "confirm it with `cwf-privacy-accept`", a form that will no longer exist.

   Do:
   - State the untrusted case in D6: the ask names the settings remedy and does not say to remove the line.
   - Have `--answers` refuse before the confirmation when the ledger is untrusted or unreadable, with the same remedy.
   - Correct AC6 to match, and add a test with the sandbox off.

   Grade: Correct, important

2. **The lost-ledger route turns every always-fine answer into a one-file answer**

   Where: D6, Trade-offs, last sentence.

   - The scanner's `baseline` writes one entry per id and file path, and scans the tracked tree only.
   - After the owner removes the lines and runs it, every `**` entry comes back as narrow entries. Those findings are raised again in the next new file or review round, which is the fault this task exists to fix. Findings in messages, or only in history, are not covered at all.
   - The removal is not needed. `places` ignores the record, and `record_acceptance` now replaces a line with the same id and glob. An `always` answer given again therefore vouches for the existing `**` line.

   Do: say that a lost always-fine entry is answered again with `always`, and that the baseline form suits only the one-file entries. Otherwise, state the loss in the trade-off.

   Grade: Useful, minor

3. **"Remove the line" does not say from which copy**

   Where: D6; "Existing code", the changed ask texts.

   - The scanner reads acceptances from the index, and the privacy step lists unvouched lines from both the working tree and the index. The history rewrite reads HEAD.
   - If only the working-tree line is removed, the step lists the same entry again with the same advice, and the staged copy still hides its finding.

   Do: have the step and the commit check say to remove the line and stage the file. Have the history rewrite say to remove it and commit, as it does today.

   Grade: Correct, minor

4. **A finding in a submodule's name cannot be answered**

   Where: "`cwf-privgrep places`", second bullet ("one that cannot be read is a fault that names it").

   - `scan_blobs` scans a submodule's name, so the commit check can raise a finding whose place is the submodule path.
   - In the working copy that path is a directory. Read as a file, it is a fault, so every answer in that file is refused each time.
   - A similar case is a staged copy that holds the finding while the working copy is unreadable.

   Do: for a submodule, scan the name only, as `scan_blobs` does. Raise the unreadable-file fault only when the id was not found in the index copy. Add a submodule test.

   Grade: Correct, minor

5. **A history place can change its printed name between the ask and the answer**

   Where: "The place", second bullet; "`cwf-privgrep places`", second bullet.

   - `add_entry` keeps only the first name for a given blob and path, and the commit log is read before the refs that name a tree. The same content is `<ref>:<path> (<blob>)` until a commit holds it, and `<path> (<blob>)` afterwards.
   - A `--refs-from` rewrite scans fewer refs than ORIGIN has, so its ask can print the first form where ORIGIN's list has only the second.
   - The accept command then says that the id is not in its place. Running the ask again does not help in the `--refs-from` case.

   Do: when matching a place, compare it with every name the list could give an entry, before duplicates are dropped. Add a test with a tree ref whose content is also committed.

   Grade: Correct, minor

6. **Replacing a line does not say what happens to the rest of the record**

   Where: Component Overview, `record_acceptance`.

   - Today the function only appends, so comments, blank lines and order survive. Replacing means rewriting the file, and the shared reader `acceptance_lines` drops comments and blank lines. A rewrite built on it would delete the owner's comments without notice.
   - The reader also refuses a malformed line. If the working-tree copy is malformed, that would appear only after the owner has typed the confirmation.

   Do: say that every other line is kept byte for byte, and that a record that does not parse is refused before the confirmation, as the baseline form does. Test with a comment beside a replaced line.

   Grade: Correct, minor

7. **An ask outside a task gives no usable location for the answers file**

   Where: "The answers file", first sentence; "The choices in an ask", last line.

   - `read_free_text_file` accepts a file only directly inside a `task-<num>` directory under this repository's scratch parent, and refuses when that directory does not exist.
   - The commit check also runs from plain git, and the history rewrite may run with no task current. The owner may then be answering without an agent, with no such directory and no way to know the rule.

   Do: have the "how to answer" line print the directory to use, and say what is used when no task is current. Test from a repository with no scratch directory.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 7
summary: when the acceptance ledger is untrusted, the advice to remove an entry and answer again loops forever because the accept command never checks trust; also, rebuilding a lost ledger narrows always-fine answers to single files, removal advice omits staging, submodule names and renamed history places cannot be answered, replacing a record line may drop comments, and asks outside a task give no location for the answers file
```