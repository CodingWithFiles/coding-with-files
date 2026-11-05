<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 303.3
     Window start: 52c22234cfc5c5242e0a66ad9dd191c5670f7d90   Run key: 52c22234cfc5-1792970620
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied. The clause is deleted; the set is closed at the seven classes.

Last round's finding has been applied. One minor inaccuracy remains.

**Last round's finding is applied.** The mechanical-commit clause of `format-lines-check.pl` now also compares `migrated` and `blank` records with `compose_migrated_record` and `compose_blank_record`. It also refuses any other staged path except the tree's `written` record. Step 1.2 adds fixtures for an edited `migrated` record and for a stray path. Every line citation in the plan matches `.cwf/scripts/migrations/migrate-v2.1-to-v2.2`:
- 64–73: the `--exclude` check.
- 127–132: the stopped run at another HEAD.
- 143–154: the rollback.
- 160–165: the dirty tree.
- 307–348: `plan_task`'s order.
- 374: `migrate_round_record`.
- 380–393: the `migrated` and `blank` composers.

Leaving held-back name checks to the migration's own `--exclude` refusal reuses existing behaviour rather than repeating it.

**Finding 1 (minor): the item-class set cites classes the migration does not have.**
- **Where:** "Scratch only", `format-census.pl`, the `--fr2-list` bullet: "the migration's fixed set (`encoding`, `header-less`, `phase-open`, `closure`, `unclassifiable`, `owner`, `error`, and those `plan_records` adds)".
- **What is wrong:** `plan_records` (lines 357–395) adds no items. It only pushes writes and changes, and it `die`s on failure, which `plan_tree` turns into an `error:` item (lines 250–253). So the set is exactly the seven named classes. The trailing clause points the implementer at classes that do not exist, and it leaves open the allowlist the security lens relies on.
- **What to do:** delete "and those `plan_records` adds" so the set is closed at the seven classes `plan_tree` and `plan_task` emit (lines 251, 296, 301, 314, 322, 331, 338).

**Alignment set:** `tmp-paths.md` and `git-path-output.md` are cited and applied: the scratch leaf, `-z` and list-form spawns. The supplied history for both shows nothing that changes this plan. There is no CwF code change (b- NFR3), so `hash-updates.md` and `perl.md` do not apply. The set has one defect, a cut-off applies-when line for `central-template-pool`, which does not bear on this plan. Apart from excluded review reports and stubs, the changeset holds only this plan file.

```cwf-review
state: findings
summary: the open-task list's allowed item classes include ones the migration's record step supposedly adds, but that step adds none, so the allowlist is left open-ended; close it at the seven classes the migration actually emits
```