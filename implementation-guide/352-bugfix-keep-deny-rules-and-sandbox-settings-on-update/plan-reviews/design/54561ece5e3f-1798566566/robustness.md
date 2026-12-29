<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 352
     Window start: 54561ece5e3f6ec88547b1d22f2530290a51cdb1   Run key: 54561ece5e3f-1798566566
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; as security-1, and AC5 states the commit order

I read the design plan, the requirements plan, the changeset, both earlier robustness reports, the sandbox and main parts of `cwf-claude-settings-merge`, and `pinned_git`. I ran no experiments, because I may create no files. The findings come from reading. I did not check the claim that `display()` garbles a non-ASCII path.

Round 1's four findings:
- **1 (never-committed entries):** fixed. It is now a stated limit, with a fuller kept-keys line, a documented recovery and AC5.
- **2 (the record shows configuration, not what was written):** mostly fixed by also reading the committed settings file. One gap remains, below.
- **3 (shallow clone):** fixed.
- **4 (wrong types with the feature off):** fixed in step 5 and AC9.

The other failure paths are sound:
- No repository, an unborn `HEAD`, a deleted settings file, and committed JSON that does not parse all give "no record", which removes nothing.
- Removing the location variables is needed, because `pinned_git` does not do it.

## Findings

1. **Entries put back by hand are deleted again if they are committed before `cwf-project.json` is**

   Where: D1's rationale ("safe from then on, whether or not `cwf-project.json` was committed with it"); the third output line; the requirements' "Every other error of the record is towards keeping"; AC4.
   - The sequence:
     - The feature is turned off in `cwf-project.json`, and the merge removes the entries.
     - The user follows the third line, which names only `.claude/settings.json`. They commit that file, add the two keys and a whole `~/.ssh` set back, and commit it again.
     - `cwf-project.json` is still uncommitted, or goes in with a later commit.
   - The last commit that changed the settings now holds a configuration that says "on", plus both keys and the whole set. Both files agree, so step 5 removes the user's entries at the next merge. Committing `cwf-project.json` afterwards does not help, because that commit does not touch the settings file and so is not the record.
   - The claim holds only while the put-back entries stay uncommitted. AC4 tests only that state, so it would pass.
   - The same happens with the feature on, when a path is taken off the list and its whole set is put back and committed this way.
   - A related case also errs towards removal. The user's own two keys and whole set are committed together with a configuration that turns the feature on, and no merge has run. Turning the feature off then removes entries CwF never wrote. AC5's "no merge ran while it was on" does not say which commit order it means.
   - Each removal is printed, so it is not silent. It still breaks FR1 for a user who did what the output told them to.

   Fix:
   - Have the third line say to commit `.claude/settings.json` and `implementation-guide/cwf-project.json` together, then add the entry back. The `sandbox: on` line already words it this way. No extra code is needed.
   - Correct D1's rationale: the put-back entry is safe once both files are committed.
   - In the requirements, state the two removal cases above as limits, in place of "every other error is towards keeping". Make FR3's "commit the change" name both files.
   - In AC4, also commit the put-back entries before the next merge, with both files committed after the removal. In AC5, state the commit order.

   Grade: Correct, important

```cwf-review
state: findings
findings: 1
summary: sandbox entries a user puts back by hand are deleted again at the next merge if the settings file is committed while the committed cwf-project.json still says the feature is on; the printed advice names only the settings file and so leads there, and the plan claims this order is safe
```