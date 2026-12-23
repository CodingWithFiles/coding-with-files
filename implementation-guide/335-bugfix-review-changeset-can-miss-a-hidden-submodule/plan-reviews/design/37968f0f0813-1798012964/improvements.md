<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 335
     Window start: 37968f0f0813df7c014c9e1126829ee24dc383cc   Run key: 37968f0f0813-1798012964
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; an entry counts only when both modes are a submodule's, and the masked excludes go; d- probes the masked case (Simple)
- improvements-2: applied — minor; the staged check goes through `_git` with its existing exit-status option (Simple)
- improvements-3: applied — minor; same fix as robustness-3; the `.git` test also covers a file replaced by a plain directory (Correct)
- improvements-4: applied — minor; `PhaseSetHistory.pm` 508 joins the table row (Correct)

## What I checked

**Read in full:** the c- plan, the a- and b- plans (both prior files declared written), the shared rules, `cwf-seal`, and my lens's requirements-phase report. It was supplied as `prior_lens_review`, and its marker names `improvements`. There is no earlier round on this file.

**Read in part:**
- The changeset: its context header and first hunk.
- `security-review-changeset`: lines 480-879 and 1165-1344.
- `Seal.pm`: lines 40-204 and 735-1024.
- `Common.pm`: `capture_git` and `status_records`.
- `cwf-manage`: `dirty_records`.
- `PhaseSetHistory.pm`: lines 470-529.
- I also grepped for the diff, log, show and status calls under `.cwf/lib` and `.cwf/scripts`.

**Not read:** the three supplied source histories. The current code answered my questions.

**Not run:** nothing was run against a submodule, because I may not create a fixture. Statements about git's behaviour below are marked where they rest on my knowledge of git.

**The shape is right and should be built.** Simpler options I weighed:

- **The option at each call, or once per wrapper.** Both lose, for D1's reasons. `Seal::_git`, both changeset adapters and `Upstream` do end in `CWF::Common::capture_git`, so one place covers them.
- **Leaving D3 out.** It costs two options on two calls. Both calls feed a refusal, so leaving it out would not meet a-'s fourth criterion.
- **Leaving `diff-files` and `show` out of D1's list.** No current gate needs them, but they are two words in a pattern and serve NFR3. Not worth a change.
- **Dropping `unstaged_submodules` for v2.1 rounds.** This loses, because that route has no uncommitted-work refusal.

The findings below are all small. Two remove parts, one corrects a test, and one completes the call list.

## Findings

1. **The masked-path excludes in the v2.1 check look unnecessary if the filter is stated exactly**
   - **Where:** D4, "keeping entries whose mode is a submodule's" and the v2.1 bullet's "and the masked paths it did not stage".
   - **What is wrong:** D4 says git skips only a tracked submodule that still exists and was moved, while removals and new submodules are staged. Such an entry has mode 160000 on **both** sides of the raw line. "A submodule's mode" does not say which side, and the extra excludes are there to cover the looser reading.
     - `masked_by` returns a node only when it is not a directory, a regular file or a symlink. A submodule behind a mask is therefore not a directory in the working tree, so its working-tree side should read as deleted or as another type, not 160000. That last step is my knowledge of git, not a probe.
   - **What to do:** define the function as "both modes are 160000" and pass only `:(top)` plus the active rules' exclude specs. Add the masked case to the probe list at d-.
   - **Trade-off:** this loses nothing D4 wants to catch. It removes one input and one batch of pathspecs at the call. If the probe disagrees, keep the excludes and say why.

   Grade: Simple, minor

2. **D2 writes a new three-way exit check for `cwf-seal` where `Seal::_git` already has one**
   - **Where:** D2, first bullet (`cwf-seal:67` moves onto `capture_git`, with 0, 1 and "anything else" handled there).
   - **What is wrong:** `CWF::Seal::_git` with `status => 1` already returns 0 or 1 and dies on every other result, including could-not-run and killed. `Seal.pm:1155` already runs this question that way: `_git({ index => 1, status => 1 }, $root, 'diff', '--cached', '--quiet', $tip, '--')`. Moving onto bare `capture_git` means writing the same check again in the script.
   - **What to do:** ask it through `_git({ index => 1, status => 1 }, ...)`, behind a small function in `Seal.pm`, because no script calls `_git` directly today. `index => 1` keeps the caller's index, as D4 also needs. The caller then has one `eval` and one stop message, which it can share with the `unstaged_submodules` call just before it.
   - **Trade-off:** one small named function against a repeated exit-code rule. `_git` also drops the git location variables, which the `git add` and `git commit` calls beside it do not. That matches the rest of `Seal.pm`, but d- should note it.

   Grade: Simple, minor

3. **"A directory on disk means a submodule" is false for a tracked symlink to a directory**
   - **Where:** D5, `submodule_advice` "returns nothing unless one of the paths is a directory on disk, which for a tracked path means a submodule".
   - **What is wrong:** Perl's `-d` follows symlinks. A changed tracked symlink that points at a directory would get the submodule advice: commit the edits inside it, or `git add -f`. This repository tracks symlinks, so the case is not exotic. A user with no submodule at all would be told about one.
   - **What to do:** test `!-l` as well as `-d` (`lstat`, then `-d _`, the form `masked_by` uses), and correct the sentence. A tracked file replaced by a plain directory still matches. That is rare and only changes advice, so accept it in a word rather than add a git call.
   - **Trade-off:** no extra parts; one more test case.

   Grade: Correct, minor

4. **`status_records` has a fourth user that the call list does not name**
   - **Where:** D3, "task deletion, the squash guard, a format change", and the `Common.pm` 348 row of the table.
   - **What is wrong:** `PhaseSetHistory.pm:508` also calls it, to find review records changed since they were added. The list's `PhaseSetHistory.pm` line mentions only `log`. The answer there should not change, because it keeps only paths matching the `migrated` and `blank` record names. But FR3 and AC4 ask for every call to be accounted for, and Validation ticks that box.
   - **What to do:** add it to the row as "unaffected: keeps only review record names".

   Grade: Correct, minor

```cwf-review
state: findings
findings: 4
summary: The one-place rule in the shared git wrapper is the right and smallest shape; remaining points are minor: masked-path excludes look unneeded if only entries that are submodules on both sides are kept, the seal command's staged-changes check should reuse the existing exit-status helper, the directory test mistakes symlinks to directories for submodules, and one user of the shared status function is missing from the call list.
```