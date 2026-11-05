<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 303.4
     Window start: 452e1e5548181a4405c743080ab7efa4f6d35f24   Run key: 452e1e554818-1793038737
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — Step 1.3 commits the renames in the clone (never fast-forwarded), gated by `rename-gate.pl`, before report mode
- misalignment-2: applied — Step 6.3's command carries the `--exclude=<exception trees>` placeholder, filled from the decision file

Misalignment review, round 3: 303.4 d-implementation-plan.md (implementation)

**What I checked.** The current plan, against the alignment set: 18 entries, with one defect (`central-template-pool` has a truncated applies-when, and that entry does not apply here). I also read last round's report and the changeset, and checked the plan against the code it cites. In `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` I read the main loop (lines 120–209), `at_head`/`head_paths` (214–225), `plan_tree` (232–266), `tree_version` (270–280), `plan_task` (282–353), `record_state` (399–420) and `write_record` (422–437). I also confirmed that `CWF::TaskLayout::version_vocabulary` and `CWF::TaskState::template_version_lines` exist.

**Last round's two findings are both applied.**
1. `record-gate.pl` now uses the record's real shape: an empty `reason:` line replaced by a filled one, as a pair, within one item. The report-mode refresh is now its own commit (Step 5.2). Later report runs are check runs in a throwaway `<leaf>/probe`, so no `state:` flip reaches the reason commit. The `--write` in Step 6 settles items from the committed reasons itself (`plan_tree`, lines 255–259), so that ordering works.
2. There is now one classifier. 303.4.1 ships it: report mode names the sub-cause. `reason-fill.pl` only maps that sub-cause to a sentence, and its table is marked provisional until 303.4.1 fixes the names.

Still aligned: the clone method reused from 303.3, the hash-checked reuse of `format-census.pl`/`mech-gate.pl`, `v20-rename.pl` against the library vocabulary and header composer, `-z` git paths (git-path-output), scratch under the per-task tmp parent (tmp-paths), and the hash entry and POD staying in 303.4.1 (hash-updates).

Findings:

1. **Step 1 cannot measure the renamed v2.0 directories, because the migration reads HEAD, not the working tree** (Step 1.3–1.4; also "Owner decisions", "Step 1 measures them").
   - `tree_version` reads each task's format from HEAD (`head_paths` uses `git ls-tree HEAD`, and `at_head` uses `git cat-file HEAD:`). `plan_task` likewise builds its phase list from `head_paths` and reads text from `at_head`.
   - Step 1.3 runs `v20-rename.pl` and then report mode without committing. Report mode therefore still sees the 27 directories as v2.0. A v2.0 top-level tree returns `not v2.1 (2.0)` at line 240; a v2.0 subtask is "left untouched" at lines 244–246. Their items are never planned.
   - Step 1.4 would then report a set that silently omits exactly the directories Step 1 exists to measure. The decisions and 303.4.1's scope are set from that result.
   - Fix: in Step 1, commit the renames in the disposable clone before report mode, without a fast-forward (the clone is deleted at 1.5). Optionally run `rename-gate.pl` first. Then state that report mode plans from the clone's HEAD.

2. **Minor: Step 6.3's command has no `--exclude`, but 6.2 says owner-exception trees are passed with it.** Add `--exclude=<trees>` to the command, as a placeholder filled from the decision file, so that the command the owner approves is the one Step 6.2 describes.

Files: /home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.4-chore-hand-fixes-for-the-phase-files-the-v22-pass-left/d-implementation-plan.md, /home/matt/repo/coding-with-files/.cwf/scripts/migrations/migrate-v2.1-to-v2.2

```cwf-review
state: findings
summary: the measuring step renames the v2.0 task directories without committing them, but the migration's report mode reads only committed files, so those 27 directories are skipped and their items never counted; the final write command also omits the exclusion list the plan says it passes
```