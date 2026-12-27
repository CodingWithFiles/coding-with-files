<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 345
     Window start: 46e8cce7252f7cc57b1e095180ec89a57bbe469a   Run key: 46e8cce7252f-1798329150
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — important; the contradicting case is reworded. The undone case stays, because the measured rule needs no test that tells undone from hidden: ten cases were run, with a CRLF checkout, a fresh checkout under `ident` and an undone file, and each gave the right answer. The proposed list comparison would miss a partly hidden file (Simple)
- improvements-2: applied — important; the design costs both options before it relies on the clause. The clause stays for now: it keeps the round 1 security fix robustness-1, and in a scratch git directory it should be one attributes line for each marked file. If it needs a second pass or a classifier, the choice goes to the owner (Simple)

**Inputs.** I read these in full: b-requirements-plan.md, a-task-plan.md, the changeset file, and my own previous-round report. Its marker names this lens. I checked the author's responses to the other four lenses by grep only. I did not open the source history of `.cwf/docs/workflow/phases.md`, because the plan cites it only for status values. No check depended on running code. The git behaviour in findings 1 and 2 comes from the code, its comments and existing tests, not from an experiment.

**What I checked**
- **Last round's three findings:** all are fixed in the current text.
- **Premise:** it still holds. The count and the body still follow attributes (`security-review-changeset:1020`, `:2844`).
- **Owner's scope:** the owner struck nothing, so I propose no cut to an FR.
- **Replacement objects (FR1):** this is cheap. `--no-replace-objects` is already used in `CWF::Seal` and `CWF::Common`.
- **Naming in FR4:** this is also cheap. The `note <token> [<path>]` record exists, and `count_production_lines` already sees git's `-` rows.

The remaining excess comes from two clauses added this round. Each forces more mechanism than the hole it covers.

## Findings

1. **FR3 and AC3 ask for more than the hole needs, and one AC3 case contradicts an existing test.**
   - **Where:** FR3's last sentence ("A committed change that the working tree really undoes is not hidden, and is not refused") and AC3's last sentence.
   - **What is wrong, part 1:** AC3 says the round still opens "when a filter is configured and hides nothing". Today `refuse_clean_filters` (`:1284`) refuses any in-scope path whose attribute names a configured driver, whether or not the filter hides anything. TC-1.8 (`t/security-review-changeset.t:3725`) asserts exactly that with a harmless `cat` filter. AC5 says existing tests pass, so both cannot hold for a file in scope. Read literally, AC3 also invites loosening a security refusal.
   - **What is wrong, part 2:** the "really undoes" exception needs a test that tells an undone change from a hidden one. The obvious test compares raw disk bytes with the start's blob. It gives the wrong answer where checkout itself converts the file, such as CRLF or LFS. The exception also conflicts with the existing filter refusal, which would refuse an undone file that has a filter.
   - **Simpler alternative (my proposal, built from existing parts):**
     - Add the names changed from the start to HEAD to the list given to `refuse_clean_filters`.
     - Refuse any such name that is missing from the diff of the start against the end tree before exclusions. The helper already writes that tree (`:763`).
     - This needs no reasoning about conversions. Using the end tree rather than the worktree list also avoids refusing committed files behind a sandbox mount.
   - **Trade-off:** someone on a v2.1 round who has undone a whole committed file must commit the undo first. A round under a seal already demands that. Like FR3's own test, this works per file: a built-in conversion that hides one line of a file listed for another change is not caught. FR3 says "a change", so it should say "a file" or state that limit.
   - **What to do:** drop the "really undoes" sentence and its AC3 case. Reword the other AC3 case to "a filter is configured and no changed file uses it", which TC-1.9 already covers.

   Grade: Simple, important

2. **The new half of the "text file" definition may rule out the simplest design.**
   - **Where:** Functional Requirements, "or that an attribute explicitly marks as text for diffs", and AC2's last clause.
   - **What is wrong:** the author's response last round says a scratch git directory, where no attributes apply, was measured and closes every route tried. That design needs no text classifier in CwF, and git gives one answer for body, count and history. The new clause makes one attribute count again. The design would then need a second pass (`check-attr`, then `--text` for each marked path), or CwF's own classifier. FR5 extends that to history, commit by commit, and the plan itself says FR5 loses "little" if dropped.
   - **Who benefits:** only files with a NUL byte near the start and a bare `diff` attribute. This repository has no tracked `.gitattributes`. UTF-16 files that use `working-tree-encoding` are stored as UTF-8, so they are text anyway.
   - **Trade-off:** the clause does protect something. Those files are shown today, and without it reviewers would see one line instead. FR4 now names each such file as not shown, so the loss would be visible, and a reviewer can open the file.
   - **What to do:** have the design cost both options before the clause is fixed. If keeping it needs a second pass or a classifier, put the choice to the owner as a behaviour change: keep today's display of marked NUL files, or have one rule with no exceptions. If it costs only a line or two, keep it. At the least, limit the clause to the changeset and leave it out of FR5's history. That would also mean relaxing the "one rule serves both helpers" constraint.
   - I list this as a security finding because dropping the clause would show reviewers less than today.

   Grade: Simple, important

```cwf-review
state: findings
findings: 2
security: 2
summary: exempting truly undone commits from the hidden-change refusal adds hard-to-decide logic, and a must-still-open case contradicts the existing refusal of any changed file with a configured filter; honouring the attribute that marks NUL-containing files as text may rule out the simplest attribute-free diff
```