<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 303
     Window start: 7d85c02515cd3c9eb195d9ef40799162046deb1f   Run key: 7d85c02515cd-1792927934
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied. Rows point at their record and name its open-item classes; items are written out only where no record exists; each class's decision and means are stated once in a per-class section.

**Improvements review: design plan for Task 303** (`/home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/c-design-plan.md`)

**Inputs**
- I read both prior plan files in full: `a-task-plan.md` and `b-requirements-plan.md`.
- I read the previous round's report for this lens (run key `7d85c02515cd-1792926790`). Its marker names the improvements lens. Its one finding was to drop the D4 waiver, and that has been applied: D4 is now a measurement plus a stop under FR10.
- I read the changeset. Outside the plan file it contains this task's other phase files and three new BACKLOG.md entries. None of it is code, so there was nothing for a code rubric.
- Plan-source history: 2 of 7 were supplied. I did not need them, because the questions this lens asks were settled against the current code. Nothing I needed was missing.
- Grep and Glob were not available in this session, so I searched with `grep` through Bash.

**Checked and sound**
- **D2 hold-back is needed.** `plan_tree` (`.cwf/scripts/migrations/migrate-v2.1-to-v2.2:232-254`) writes a v2.1 top-level task tree and lists its non-v2.1 subtasks under `## Untouched`. So the hold-back set, `--exclude` (line 58) and the gate's `## Untouched` check are all required.
  - I weighed a simpler order: rename tree 1's three v2.0 subtasks before the pass. That would remove the hold-back, the `--exclude` and the gate check.
  - It loses. It reverses the owner's stated order (mechanical first, hand edits second, from a-) and contradicts b- FR6, which says the class decision comes after the pass. The saving is one derived `--exclude` and one gate check.
- **D3 one-off rename table is still justified.** `.cwf/scripts/migrations/` holds only `migrate-v2.1-file-order`, `migrate-v2.1-to-v2.2` and `record-phase-sets`, so no v2.0-to-v2.1 converter exists. `version_vocabulary` exists (`.cwf/lib/CWF/TaskLayout.pm:646`), so checking the table against it costs a few lines.
- **D4 and D5 are now minimal.** D4 builds nothing. D5 is a scratch script that reuses `detect_format`.

**Finding 1: the FR5 list copies data it should point to (R3)**
- **Where:** D2's "The FR5 list" bullet and Data Models, where each `open-task-dirs.md` row is: task directory · format · open items · class · owner decision · abandoned · means.
- **What is wrong:**
  - **Open items are copied.** Each row repeats the open items from that tree's report-mode record. b- FR5 says those records *are* the list where they exist. The 302.6 dry run found about 200 items, so this is a second copy of a large set. Each hand fix followed by a report re-run changes the records, so the copy drifts.
  - **Decisions are repeated per row.** "Owner decision" and "means" are decided once per class (FR6), but each row carries them again.
- **What to do:**
  - For a directory that has a record, the row names the record path and its open-item classes. Write items out in full only for directories with no record (v2.0 directories, refused trees, held-back trees).
  - Record each class's decision and means once, in a per-class section. Keep only "class" and "abandoned" (FR8 is per task) on each row.
- **Trade-off:** the reader opens the records to see individual items, instead of reading one table. In return there is one copy to keep in step, a smaller file to review, and owner decisions that cannot disagree between rows of the same class.

```cwf-review
state: findings
summary: the hand-migration list copies every open item out of the migration records and repeats each per-class owner decision on every row; point rows at the records and state each class decision once
```