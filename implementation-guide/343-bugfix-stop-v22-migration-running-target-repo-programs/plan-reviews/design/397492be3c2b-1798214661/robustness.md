<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 343
     Window start: 397492be3c2b983e1d3bb3c66c734c9d3860bd22   Run key: 397492be3c2b-1798214661
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; the run ends at the failed read, so no early return can skip the check (Correct)
- robustness-2: applied — minor; the same exit covers reads inside `changed_paths`, before an undo touches a file (Correct)
- robustness-3: applied — minor; the `readlink` comparison comes back for symlinks outside the phase and review files (Correct)
- robustness-4: applied — minor; the variables are set in the process environment around each call, so helper defaults such as the lock setting stay, and a test checks that the target's index is unchanged (Correct)
- robustness-5: applied — minor; the directory's files are written by the script, not `git init`, so the operator's defaults do not matter, a failure to make it stops the run with its cause, and the `HEAD` re-read asks the target (Correct)
- step-back: no — the private directory holds in all six reports; the findings are about its set-up and about the size of D3, which shrinks; reversal: none

I read these inputs:
- the plan, its requirements and the changeset
- both prior robustness reports (each marker names my lens)
- the migration script
- `CWF::Common`'s git helpers and `CWF::IO`'s child-environment code
- the format rule in `CWF::TaskPath`

I did not open the `phases.md` history, because the plan cites that file only for status values. I ran no git probes. The findings rest on reading the repository's code, and a git behaviour I state from general knowledge is marked "unconfirmed".

All four of last round's findings are resolved in the current text:
- The unreadable check comes before the stopped-run branches.
- `changed_paths` still dies when git fails.
- Staged output from a stopped run is addressed.
- The opening words of the index-flag note stay.

The private git directory (D1) is a sound change of shape. It removes the class of route instead of listing its members, and most ways it can go wrong end in a refusal. D4 and D5 are sound for this lens. Five gaps remain, one important and four minor.

## Findings

1. **The unreadable note is read too late: a missing tree object is still skipped with a success status**
   - Where: D3, "at the end of `plan_tree`, which returns the state `unreadable`".
   - What is wrong: `plan_tree` returns early at script lines 370-372, before its end.
     - When the top task's tree object is missing, `head_paths` now notes the failure and returns nothing. Today it dies.
     - `format_of_phase_files` then sees no phase files and refuses with `format-version-unknown`. `plan_tree` returns "not v2.1 (format-version-unknown)" at line 372.
     - The main loop prints that and goes on (line 184) with the exit status unchanged. This is the silent skip that FR5 forbids, and AC6 names the tree-object case.
     - The "already v2.2" return has the same problem.
   - What to do: say that the note is checked straight after the top task's version is read, before any early return, and again at the end. Alternatively, have the loop check the note after `plan_tree` returns, whatever state it returned.
   Grade: Correct, important

2. **Reads inside `changed_paths` can note a failure that nobody reads, and an undo can then delete a file**
   - Where: D3, the list of where the note is read, and "`changed_paths` still dies when git fails".
   - What is wrong: `changed_paths` calls both `head_paths` (line 663) and `at_head` (line 669). Under D3 both record a note instead of dying, and neither listed reading point comes after them. A failure that first appears here, such as a failed fork or an object removed by a concurrent `gc`, has these results:
     - **`head_paths` fails**: the list of files to compare by bytes is empty, so D2's comparison is skipped without a word. `stopped_elsewhere` also loses its "could not be listed" line for this cause.
     - **`at_head` fails during an undo**: HEAD's bytes are recorded as undefined, which `roll_back` takes to mean "HEAD has none". It then removes the file (line 721). The second plan refuses the tree, but the working copy is already gone.
   - What to do: have `changed_paths` die if a note was added while it ran. The loop and the undo already catch that. This keeps the plan's own statement true.
   Grade: Correct, minor

3. **A symlink's change that an index flag hides is still accepted**
   - Where: D2, "every regular file HEAD holds is compared by its bytes".
   - What is wrong: FR4's table refuses a symlink whose target differs, and a tracked path that is missing or has changed type. Its "Today" column says an index flag hides these outside the phase and review files. D2 extends the comparison to regular files only. A symlink that HEAD holds, marked skip-worktree or assume-unchanged and then retargeted or deleted, is still judged by `git status` alone, which shows nothing. The last version of this design compared such symlinks with `readlink`, and that step has gone with no reason given. AC5 asks for a test of this row, and D2 cannot pass it for a symlink.
   - What to do: restore the `readlink` comparison with HEAD's object for symlinks outside the phase and review files. If the case is to be left open, change FR4's row and give the reason.
   Grade: Correct, minor

4. **The design does not say how the private directory's variables reach each helper, and one natural way makes git write the target's index**
   - Where: D1, "borrows three things from the target by environment variable", and the hooks row of the route table, "no call writes the target's index or refs".
   - What is wrong:
     - **Lost lock setting**: `status_records` sets `GIT_OPTIONAL_LOCKS=0` in its default `env`, and a caller's `env` replaces that hash whole (`Common.pm` line 355). If the migration passes `GIT_DIR` and the rest that way, the setting is lost. `git status` may then refresh and rewrite the target's index (unconfirmed).
     - **No way in**: `paths_differing_from_head` and `pinned_git` take no `env` at all, so that way does not reach them.
     - **Inherited `GIT_COMMON_DIR`**: git reads config from the common directory. A value in the operator's environment that names the target would bring the target's config back (unconfirmed). `CWF::IO`'s scrub does not remove it.
   - What to do: state that the variables are set in the process environment after the `rev-parse` calls, and that every other name in `@GIT_LOCATION_VARS` is removed at that point. Add a test that the target's index file is unchanged by a report.
   Grade: Correct, minor

5. **Failure of the private directory's setup is undefined, and one existing guard stops working**
   - Where: D1, the decision and its details; "What still runs in the target".
   - What is wrong:
     - **Setup failure**: the plan says what happens when HEAD's commit is missing. It does not say what happens when the temporary directory cannot be made, `git init` fails, or the `info/exclude` link cannot be made.
     - **Operator defaults**: only the SHA-256 case is set explicitly. An operator whose own git defaults new repositories to SHA-256, or to the reftable ref format, would get a private directory that does not match a SHA-1 target or a `HEAD` written as a file. The likely result is "HEAD does not name a commit", which gives the wrong cause (unconfirmed).
     - **`HEAD moved` check**: `owner_confirms` re-reads `HEAD` through `$git` (line 328). With the private `HEAD` "set once", that check can never fire. The branch is unreachable today, but it is kept in the code, and its guard would be lost without notice.
   - What to do:
     - Stop the run before any tree, with a cause of its own, when setup fails.
     - Set the object format and ref format explicitly for both hash sizes, in a way that git 2.11 tolerates.
     - Name the `owner_confirms` read as one more `rev-parse` that runs in the target.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 5
summary: a missing tree object is still reported as "not v2.1" with a success status, because planning returns before the unreadable check; a git failure during the dirty check can go unread and let an undo delete a file; symlink changes hidden by an index flag are accepted; and how the private git directory's variables are passed, and what happens when its setup fails, are not defined
```