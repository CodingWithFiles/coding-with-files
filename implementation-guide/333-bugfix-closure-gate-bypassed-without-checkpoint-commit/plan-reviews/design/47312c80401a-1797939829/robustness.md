<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: design   Task: 333
     Window start: 47312c80401a0590b4e1b4a2489584fa53c1bdb8   Run key: 47312c80401a-1797939829
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — important; the checkpoint branch builds the would-be commit object (hook's index, every parent) and runs the same at-commit judgement `phase_closed` runs; the HEAD-mode call goes, so one gate run per commit (NFR1) and FR1/FR6 agree by construction outside --amend (Correct)
- robustness-2: applied — important; FR2's check also lists untracked files there, and keeps GIT_INDEX_FILE (Constraints updated) (Correct)
- robustness-3: applied — minor; `phase_closed` returns (undef, cause) for a refused checkpoint, `control` prints the cause; only a non-refusal die propagates; re-close stays possible (Useful)
- robustness-4: applied — minor; squash keyed on task number, parents include MERGE_HEAD, squash amend added to FR7's gaps (Correct)
- robustness-5: applied — minor; `--no-renames` on the staged-path read (Correct)
- robustness-6: applied — minor; unborn HEAD diffs against the empty tree; a failed read refuses with a route (Correct)
- robustness-7: applied — minor; both the raw and the stripped message are classified; either form counts (Correct)

Robustness review of `./implementation-guide/333-bugfix-closure-gate-bypassed-without-checkpoint-commit/c-design-plan.md` (design, first round on this file).

**What I checked**
- The plan file.
- The changeset: the revision to b- and the new c-.
- The b- robustness report. Its marker names the robustness lens. Its three findings are carried through to c-:
  - The amend case follows the owner's child-of-HEAD decision.
  - FR4 refuses only a header removed, unknown, or set to a format whose reviewed phases keep no rounds.
  - A subject naming a task with no directory is out of scope.
- In `.cwf/lib/CWF/Seal.pm`: `_git` (it unsets the location variables), `changed_since`, `closure`/`_closure`, `_j_masked_same`, `phase_closed`, `task_context_at`, `verify_squash`/`_squash_mark` and `chain_specs`.
- In `.cwf/scripts/command-helpers/cwf-checkpoint-commit`: its order of `phase_closed`, the gate, `git add -u` of the review directories, `status_set` and `git commit`.
- In `cwf-record-finding-resolution`: where the resolutions record goes and how it is staged.
- I did not need the source-history artefacts.

**Conclusion:** the structure is sound. There is one judgement module, a thin hook part, and a re-close route that repairs a bad checkpoint. Two gaps let the commit-time check and the committed result disagree. Both come from judging the working tree and the real index instead of the index git is about to commit. The other five findings are minor edge cases.

## Findings

1. **A pathspec commit can carry unreviewed work that the HEAD-mode gate cannot see.**
   - **What is wrong:** the checkpoint branch calls `closure` "in HEAD mode". That mode runs `changed_since`, which compares the tip seal against the working tree and the *real* index, because `_git` unsets `GIT_INDEX_FILE`. A `git commit <pathspec>` commits HEAD plus the pathspec instead.
   - **Example:**
     - Work commit W lands unreviewed after seal S, so HEAD is W.
     - `git checkout S -- file` puts the working tree and the index back to S.
     - `git commit -m "Task N: Complete … phase" other-path` makes commit C.
     - C's tree still holds W's change, but neither diff shows it, so the hook accepts.
     - FR6 then judges at C, sees the change, and reads the phase as not closed.
   - The result is safe, but it breaks NFR3 and FR1's AC that every accepted non-amend case reads as closed. The same applies to the Status mask if it follows `_j_masked_same`, which reads `:<path>` from the real index.
   - **Where:** Data Flow, commit time, step 3 (checkpoint (b)); Constraints.
   - **What to do:** build the would-be commit object, as the squash branch already does (`write-tree` under the hook's index, then `commit-tree -p HEAD`). Then also run `closure(..., ctx => task_context_at(...), end => <object>, findings => 1)` on it, the same call `phase_closed` will make. FR1 and FR6 then agree by construction, except under `--amend`. Keep the HEAD-mode call for its untracked-file check.

   Grade: Correct, important

2. **The FR2 record check uses `git diff --name-only`, which misses untracked records. That breaks the premise of the owner's "records as they stand now" decision.**
   - **What is wrong:** check (a) compares the hook's index against the working tree. An untracked file in the round directory does not appear in that diff. Example: a `resolutions` record removed from the index with `git restore --staged` or `git rm --cached`.
   - The gate reads it from the working tree, so findings read as resolved, and the commit is accepted without it. FR6 then reads the records "as they stand now", which is the working tree, so the phase reads as closed. The committed history holds no resolution at all.
   - The b- decision records that FR2 makes the records equal to the commit's. Here they are not equal.
   - The plan exempts only the staged-path and `write-tree` reads from `_git`'s unset list. This diff also needs `GIT_INDEX_FILE`, and is not exempted, so an implementer following Constraints would compare against the real index.
   - **Where:** Data Flow, checkpoint (a); Constraints, first bullet.
   - **What to do:**
     - In check (a), also list untracked, non-ignored files under the phase's round directories and the phase file (`ls-files --others`), and refuse when any exist.
     - Add this diff to the Constraints list of reads that keep `GIT_INDEX_FILE`.
     - Add an AC with an untracked resolutions record.

   Grade: Correct, important

3. **`phase_closed` gains new ways to fail, and the plan does not say how they degrade.**
   - **What is wrong:** `phase_closed` now derives a baseline from HEAD's context (`start_of`), then runs `task_context_at` and an end-mode `closure` with findings. Each of these can die or refuse in ways today's `start => 0` call cannot.
   - The plan covers only the format refusal. Two effects follow:
     - Any other die becomes a crash in `control`, and exit 4 ("closed-phase check could not run") in `cwf-checkpoint-commit`. That blocks the re-close route the design relies on.
     - A refused checkpoint returns `undef`, which `control` reports as "Finished but not yet committed" although a checkpoint commit exists. NFR2 wants the cause given.
   - **Where:** Data Flow, read time, step 2; Interface, `phase_closed` ("same signature and return").
   - **What to do:**
     - State that a refusal at C yields `undef` and that its cause is available to `control`, for example as a second return value in list context.
     - State that only a non-refusal die propagates.
     - Add a test that a refused C leaves `cwf-checkpoint-commit` able to close the phase again once the cause is fixed.

   Grade: Useful, minor

4. **The squash shape is tested by path, so moving or renaming a task directory is misread as a squash. A squash made as a merge, or amended, slips past the commit-time judgement.**
   - **What is wrong:**
     - "A staged path adds a task directory that HEAD lacks": a `git mv` of a task directory with Finished reviewed phases matches this. `verify_squash` then refuses it with a squash cause, which contradicts FR5.
     - The would-be object is built with `-p HEAD` only. With a `MERGE_HEAD`, the real commit has two parents, so `_squash_mark`'s one-parent rule can never fire at commit time. FR6 still catches it.
     - Under `--amend` of a squash, HEAD already holds the directory, so the commit is never classified as a squash. A trailer or subject edit goes unjudged until FR6.
   - **Where:** Data Flow, squash bullet; Scope and failure.
   - **What to do:**
     - Classify as a squash only when HEAD has no directory for that task *number*, matching the requirement's "no directory for the task".
     - Build the object with every parent the commit will have (HEAD plus `MERGE_HEAD`).
     - Add the squash amend to FR7's documented gaps.

   Grade: Correct, minor

5. **The staged-path read does not pass `--no-renames`.**
   - **What is wrong:** `git diff --cached --name-status -z` follows `diff.renames`, which is repository config and on by default. Rename and copy records then carry two paths.
   - The plan says "a renamed phase file is not this case". So a phase file renamed and given a downgraded header in one commit escapes FR4.
   - Every other `_git` diff in `Seal.pm` passes `--no-renames`.
   - **Where:** Data Flow, step 3; format change bullet.
   - **What to do:** pass `--no-renames`. A rename then reads as a delete plus an add, and the added path's header is checked like any other staged phase file.

   Grade: Correct, minor

6. **The plan does not handle a repository with no commits yet, or a failed read of the staged paths.**
   - **What is wrong:** `git diff --cached HEAD` fails on a repository's first commit, a plausible moment just after INSTALL's hook step. The helper reads the subject and the staged list before the judgement, so that a judgement failure "cannot hide them". The plan does not say what happens when that read itself fails. Under NFR4's "failure to decide scope counts as in scope", every commit would be refused.
   - **Where:** Scope and failure; Data Flow, step 3.
   - **What to do:**
     - Diff against the empty tree when HEAD is unborn; no task is then in HEAD.
     - State the outcome of a failed staged-path read: refuse with a repair route, and say so.

   Grade: Correct, minor

7. **The message is always normalised with `git stripspace --strip-comments`, which is not always what git records.**
   - **What is wrong:** with `-m` or `-F`, git's default cleanup keeps lines that start with `#`. `core.commentChar` is also repository config.
   - With `core.commentChar=T`, the hook strips `Task …` lines that git then records. The checkpoint goes unseen, and FR7 does not list this as a gap.
   - **Where:** Component Overview, the helper.
   - **What to do:** classify both the raw and the stripped message, and treat the commit as a checkpoint or squash if either form is one. Over-refusal is the safe direction.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 7
security: 2
summary: the commit-time gate reads the working tree and real index, not the index git will commit, so a pathspec commit can close over unreviewed work and an untracked resolutions record passes the record check; phase_closed's new failure paths, path-based squash detection, rename parsing, unborn HEAD and comment stripping are unhandled edge cases
```