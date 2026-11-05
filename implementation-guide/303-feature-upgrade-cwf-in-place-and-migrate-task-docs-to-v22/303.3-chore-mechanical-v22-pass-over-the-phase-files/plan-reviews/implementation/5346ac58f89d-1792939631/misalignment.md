<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 303.3
     Window start: 5346ac58f89d44dfafc0e795f4c6338685411f68   Run key: 5346ac58f89d-1792939631
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied. As improvements-2: plan_task's sequence, lines 307–348, keeps_rounds condition, round records separate, owner-record fixture.
- misalignment-2: applied. Held-back names pass CWF::TaskPath::parse_dirname with the two extra conditions of migrate-v2.1-to-v2.2 lines 65–73.
- misalignment-3: applied. Held-back records are kept in the leaf as the classes' source; rows with no record give path and format (and a refused tree's cause from write.out), so no classifier is re-derived.

Last round's finding has been applied. `format-lines-check.pl` now compares staged bytes with what the migration's own `CWF::TaskState` functions produce from HEAD, and the plan names them. The line numbers it cites check out: migrate-v2.1-to-v2.2 lines 127–132, 143–154, 160–165, 329, 348 and 374. `enumerate_tasks` does take an `on_unreadable` option (`.cwf/lib/CWF/TaskPath.pm:761`). The three new findings below all come from the same place. Each time, a scratch script re-derives something the migration or `CWF::TaskPath` already defines, so the two could disagree. Plan file: /home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.3-chore-mechanical-v22-pass-over-the-phase-files/d-implementation-plan.md

**Finding 1 — the check rebuilds only part of the migration's conversion, so it will flag the migration's own output.**
- **Where:** "Scratch only", the first sub-bullet under `format-lines-check.pl`. It is used in Steps 4.4 and 5.2.
- **What is wrong:** the migration builds each phase file's bytes in this order (`.cwf/scripts/migrations/migrate-v2.1-to-v2.2`, lines 307–348):
  1. `migrate_review_blocks`.
  2. Then `migrate_owner_record` (line 336). It renames the owner record's heading, re-seals it, and adds a line when the record cannot be verified (`.cwf/lib/CWF/TaskState.pm:4478–4489`).
  3. Then `template_version_lines`.
  4. Steps 1 and 2 run only when `keeps_rounds($TARGET, $letter)` is true.

  The plan leaves out `migrate_owner_record` and the `keeps_rounds` condition. So any phase file with an owner record will not match, and the check refuses a correct mechanical commit. It also lists `migrate_round_record`, which rewrites `round` record files, not phase files, so it does not belong in a phase-file comparison.
- **What to do:**
  - Specify the comparison as the migration's own sequence at lines 307–348, including `migrate_owner_record` and the `keeps_rounds` condition, and cite that line range.
  - Either move `migrate_round_record` (line 374) into a separate comparison of `round` records, or drop it from this bullet.
  - Add a fixture with an owner record to the Step 1.2 passing cases.

**Finding 2 — the held-back name check describes its own pattern instead of using the one `--exclude` enforces.**
- **Where:** "Scratch only", the `format-census.pl` bullet ("must match the task-directory pattern (`<num>-<type>-<slug>`)").
- **What is wrong:** these names are passed straight to `--exclude`. The migration checks them with `CWF::TaskPath::parse_dirname`, plus two conditions: no `/` in the name, and no `.` in the number, which means top-level only (lines 65–73). A pattern written separately can accept a name `--exclude` rejects, or the other way round.
- **What to do:** name `CWF::TaskPath::parse_dirname` with the same two conditions as the check, and cite lines 65–73.

**Finding 3 — "the migration's item classes" for directories without a record has no source to call.**
- **Where:** the `--fr2-list` sub-bullet, together with Step 2.2 (delete the held-back trees' report records).
- **What is wrong:** the migration's item classes exist only as inline strings in `plan_tree` inside the script (e.g. lines 296–333). No library exports them. Step 2.2 deletes the one artefact that holds the migration's own classification of the held-back tree, which is its report record. `format-census.pl` would then have to re-derive those classes for the held-back tree and its v2.0 directory. That is a second classifier, the same problem last round raised for the format-line check.
- **What to do:** before Step 2.2 deletes the held-back records, copy them to the scratch leaf. Have `--fr2-list` take classes from that copy, or, for a v2.0 directory, from its `## Untouched` entry. If no migration-derived source exists for some row, say what produces the class, and add a fixture for it in Step 1.2.

**Alignment set:**
- `tmp-paths.md` and `git-path-output.md` are cited and applied correctly.
- No CwF code changes, so `hash-updates.md` and `perl.md` do not apply.
- One defect, the truncated `central-template-pool` applies-when text, does not bear on this plan.
- The changeset holds only this plan file; no other path needed checking.

```cwf-review
state: findings
summary: the format-line check rebuilds the migration's conversion without the owner-record step, so it will refuse correct migrated files; held-back names and item classes are re-derived in scratch scripts instead of reusing the migration's own name parser and records
```