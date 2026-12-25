<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 343
     Window start: 89744b4305e21b7212d49eb0177adbeacc662666   Run key: 89744b4305e2-1798209081
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — important; a local source repository is one the human may not control, so the survey's rule now covers a repository that is read (Correct)
- misalignment-2: applied — minor; FR4 now says it extends the byte comparison that exists, and that this changes behaviour for other tracked files (Simple)
- misalignment-3: applied — minor; the constraint now cites the stated range (Correct)

I checked the requirements plan against the alignment set, the backlog entry, the migration script, `CWF::Common`, `t/migrate-v21-to-v22.t`, `INSTALL.md` and `README.md`.

**Alignment set:** 18 entries, 0 dropped, 1 defect. The defect is a truncated `applies-when` on `central-template-pool`. This plan touches no template, so the defect does not affect the result.

**What applies:** `.cwf/docs/conventions/standing-requirements.md` applies, and the plan is consistent with it: the block is present, trade-offs are stated and strikes are recorded. The git-path, Perl and hash-update conventions bind the later phases. Nothing here conflicts with them.

**Overlap:** FR1 and FR2 duplicate nothing. No existing helper closes the file-system monitor, filter and submodule routes for a status call. `pinned_git` pins history only, and `capture_git` scrubs only the environment.

## Findings

1. **FR3's definition leaves it unclear whether a local source repository is surveyed**
   - Where: FR3, "told by an argument, option or environment variable which directory to work on".
   - What is wrong: the backlog entry asks for every git call a human runs unsandboxed "against a directory they may not control". `CWF_SOURCE` can name a local repository (`file:///path`, `scripts/install.bash` line 10), and `.cwf/scripts/cwf-manage` line 178 reads the same variable. A human runs both commands, and both are pointed at a repository. But that repository is a source to read, not a directory "to work on". A surveyor could leave them out under FR3's wording, although the entry's wording covers them. I have not tested whether either git call can start a program that the source names; that is for the survey to settle.
   - What to do: say "which directory or local repository to read or work on", so these calls get a verdict. If they are meant to be out of scope, put that to the owner, because this survey is a deliverable the owner named.

   Grade: Correct, important

2. **FR4 does not say that part of its refusal rule already exists**
   - Where: FR4, second sentence and its "Dropped" line ("which FR1 forces a choice on"), and AC4.
   - What is wrong: the migration already compares phase files and review files with HEAD by their raw bytes, using `CWF::Common::paths_differing_from_head` (`hash-object --no-filters`). It refuses and names a file that differs only through a clean filter or line-ending conversion (`$HIDDEN_CHANGE`, `migrate-v2.1-to-v2.2` lines 55-56 and 694-702). The open choice is only for the other tracked files, which `changed_paths` leaves to `git status` "so they cannot refuse a clean tree" (comment at lines 643-648). As written, FR4 reads as a wholly new rule, which invites a second mechanism beside the existing one. It also does not say that it reverses that stated behaviour for filtered files outside the phase and review files.
   - What to do: state that the rule extends the existing byte comparison to the remaining tracked files, and that this changes the documented behaviour. In AC4, have the filtered-file cases cover one file of each kind. The existing migration test has no filter case; its nearest one is assume-unchanged, at line 259.

   Grade: Simple, minor

3. **"The git versions CwF supports" does not cite where they are stated**
   - Where: Constraints, first bullet.
   - What is wrong: the supported range is stated at `README.md` line 87 ("Git 1.7+, Perl 5.20+"). That floor is old enough to rule out some mechanisms that design might choose, and the plan does not point to it. Design could assume a newer git without noticing.
   - What to do: cite `README.md`'s Prerequisites line in the constraint. If the chosen mechanism needs a newer git, raise the floor as an explicit decision.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: The survey definition may leave out install and update commands pointed at a local source repository; the refusal rule for filtered files partly exists already as a raw-byte comparison and should extend it; the supported git range is not cited.
```