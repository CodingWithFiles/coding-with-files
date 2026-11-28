<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation   Task: 313.1
     Window start: f275a47ed6ef4f39edeb1df92ac2aaedffd798f5   Run key: f275a47ed6ef-1795642818
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1: applied — the exit-1 rule is safe by default: only all-chmod lines re-run, any other line (including an old fix-security's sha256 line) goes to the committed undo (Correct)
- robustness-2: applied — Step 4 keeps the re-run sentence after the link to the uncommitted undo (Correct)
- robustness-3: applied — line numbers are declared as the review anchor's; edits are made by heading or quoted text (Correct)

I reviewed the robustness of the 313.1 implementation plan (`/home/matt/repo/coding-with-files/implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.1-bugfix-upgrade-runbook-in-installmd/d-implementation-plan.md`). It has three findings.

**What I checked:**
- The plan against `c-design-plan.md` and the `INSTALL.md` line ranges it cites. All the ranges match the current file.
- `cwf-manage fix-security` at `v1.1.155` and in the current tree (`.cwf/scripts/cwf-manage` 1753–1771).
- The heading names that code messages use (`cwf-manage` 70, 585).
- That `INSTALL.md` is absent from `.cwf/security/script-hashes.json`. It is, so the plan's "no supporting changes" holds, and I needed no more of the supplied source history.
- The changeset holds only plan files, so there was no code for the changeset rubric.

**Predecessor:** the design-phase report's marker names robustness. All four of its findings are applied in c- as it stands: commit or stash before the re-install, quit Claude Code before the uncommitted undo, the revert's scope and stop cases, and the warning about `fix-security`'s `Recovery:` hint. d- carries them by reference ("as c- gives them") and repeats the commit-or-stash line in Step 4. None was dropped.

## Findings

1. **The exit-1 rule has no branch for a hash-mismatch line, which is the only kind of exit 1 an older `fix-security` gives on tampering**
   - Where: Step 3 (step 5's "If it fails" line, which the standing note also applies to runs on an install not yet upgraded) and Step 5's AC1 check.
   - At `v1.1.155`, `cmd_fix_security` exits 1 for every unfixable file, sha256 mismatches included. Exit 3 for a sha256 or existence line exists only in the current tree (`cwf-manage` 1769–1771).
   - c-'s exit-1 rule covers only "manifest missing or unreadable" and "every line is a `chmod` failure". A sha256 line on an old updater matches neither, so a tamper signal has nowhere to go.
   - Step 5 checks only that the commands exist in `v1.1.155`, not that the exit codes and output the runbook branches on are the same there.
   - Fix: make the exit-1 rule safe by default. If every reported line is a `chmod` failure, re-run once the file is writable; any other line means undo the committed upgrade. Also extend Step 5's AC1 check to compare `fix-security`'s exit codes at `v1.1.155`.
   - Grade: Correct, important

2. **Step 4 drops the re-run after the restore, so a part-way stop ends nowhere**
   - Where: Step 4, recovery section: "Its restore block becomes a link to the uncommitted undo; its opening paragraph sends the two cases that cannot re-run there too."
   - The uncommitted undo, as c- defines it, "does not re-run `update`". c- Key Decisions keeps the "re-run the update" line as a separate sentence, and step 2's failure line says "the uncommitted undo and then the re-run". d- leaves that sentence out.
   - An implementer working from d- would remove the only next step for the two cases that cannot re-run.
   - Fix: say in Step 4 that after the link, the opening paragraph keeps the sentence telling the reader to re-run the same `cwf-manage update <tag>`.
   - Grade: Correct, minor

3. **Step 4 cites line numbers that Step 3 has already shifted**
   - Where: Step 4 cites 109–146 (in effect), 155–156, 247–253 and 350–356. Step 3 has already inserted the steps and both undo blocks above line 92.
   - Every range from the recovery section down is stale by then, and Step 4's own edits move them further.
   - Fix: state that these line numbers refer to the Step 1 baseline. Either make the edits by heading or text, or make them bottom-up (350 → 33).
   - Grade: Correct, minor

```cwf-review
state: findings
findings: 3
summary: the upgrade runbook's fix-security exit-1 rule has no branch for a hash-mismatch line, which an older fix-security reports with exit 1 rather than 3; the plan drops the re-run after the stopped-update restore; its edit line numbers go stale once the new section is inserted
```