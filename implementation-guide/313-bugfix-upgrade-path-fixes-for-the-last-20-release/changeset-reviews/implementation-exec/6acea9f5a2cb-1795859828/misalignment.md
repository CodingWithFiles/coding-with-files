<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 313
     Window start: 6acea9f5a2cbbc6bbf04501de6e9fc3b8b84408a   Run key: 6acea9f5a2cb-1795859828
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: backlog — the current updater exempts runtime files, so its bare git stash now fails only on an owner's own untracked file, a pre-existing case; changing cwf-manage and its test widens an f- that changed only docs, and the missing-path stash failure needs its own design (Simple)

## Misalignment review: Task 313, implementation-exec

**Alignment set.** The set's header shows `dropped: 0` and `defects: 1`: the `central-template-pool` entry's `applies-when` is truncated. The changeset fills in template-derived phase files (e-, f-), but it does not change a template, which files a task type gets, or how a phase set is read. So the truncated condition is unlikely to apply, though I cannot rule out whatever the cut-off tail says.

**Which entries apply.**
- **`shell-hygiene`** applies, because the diff writes shell lines into `INSTALL.md` and lays out the owner lines in f- Step 5.
  - `mkdir -m 0700 -p` follows `.cwf/docs/conventions/shell-hygiene.md`.
  - `bash <installer>` matches the form `INSTALL.md` already documents for local-clone installs (`CWF_SOURCE=… bash "$F"`), so it does not break the chmod-and-execute rule.
- **The glossary** applies. "runtime files" and "set them aside" match the wording already in `INSTALL.md` (lines 137 and 188). The diff adds no new terms.
- **Not triggered:** `cross-doc-references` (no new links), `commit-messages` (no commit in the changeset), `design-alignment` (nothing renamed, added or removed), worktree, session-hygiene and subagent-tool-selection.
- **`standing-requirements`** is used below to grade the finding.

**Reuse.**
- The compare's set-aside list in f- Step 5 still comes from the archive's `install-manifest.json` `gitignore-entries`, as d- planned, rather than a hand-kept list.
- The new rule for an absent `.cwf/tool-check/` is a narrow, recorded exception to that list, not a copy of it.
- The f- record says `INSTALL.md` is not in `.cwf/security/script-hashes.json`. That is correct: grep finds no entry.
- The new remedy in `INSTALL.md` says "An older `update`" without a version, while nearby lines name one (for example `v1.1.307`). The release carrying 313.3 is not tagged yet, and the condition can be checked from the refusal's own list. That is acceptable, so it is not a finding.

## Findings

1. **The runbook's new stash remedy and the current updater's own printed recipe disagree**
   - **The new runbook text.** `INSTALL.md` step 2 now teaches `git stash push -u -- .cwf`, because, as the f- record shows (Step 2), a bare `git stash` leaves untracked files in place. A re-run then refuses the same way.
   - **The current updater.** `check_clean_tree` in `/home/matt/repo/coding-with-files/.cwf/scripts/cwf-manage` (lines 186–193) still prints the bare `git stash` / `cwf-manage update [ref]` / `git stash pop` recipe.
   - **Where it still matters.** 313.3 exempts CwF's runtime files, so the current updater now refuses only on the owner's own changes. For an untracked owner file under the four CwF directories, that printed recipe fails in exactly the way this diff documents.
   - **The test pins the broken case.** `/home/matt/repo/coding-with-files/t/cwf-manage-check-clean-tree.t` TC-2 (lines 64–75) builds a tree that is both tracked-dirty and untracked-dirty, then asserts that the `git stash` recipe appears.
   - **Result.** The fixed knowledge sits in the runbook only, and the tool's own message, which the owner sees first, still gives the remedy that does not work.
   - **Possible fix.** Make the printed recipe `git stash push -u -- <the listed dirs>`, and change TC-2 to match. This would mean `cwf-manage` and its test change in a task whose f- changed only docs, so it widens scope. That is the owner's decision, and recording it in BACKLOG is equally valid. (Older updaters cannot be fixed, which is why the runbook text is still needed.)

   Grade: Correct, minor

Outside this lens, noted only: `INSTALL.md` line 154 ("Name only `.cwf`: a missing path makes `git stash` stop after saving;") gives the cause but not what it leads to. The f- record has it: the file ends up both stashed and still in the tree, so the pop then conflicts. Without that, the reader has no reason to obey the instruction.

```cwf-review
state: findings
findings: 1
summary: INSTALL.md now teaches stash -u for untracked files, but the current cwf-manage clean-tree refusal still prints a bare git stash that leaves an owner's untracked file in place, and its test pins that recipe
```