<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 303
     Window start: 2cf286aebc767a6d4465a6a4e24f5e9c1a021476   Run key: 2cf286aebc76-1792647603
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Misalignment review of `/home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/c-design-plan.md` (design, first round).

**What I checked.** I read the alignment set (header shows `defects: 1`: the `central-template-pool` applies-when was truncated, so I judged that entry on its visible text) and the changeset. Then I checked the design's claims and reuse against the code:

- `migrate-v2.1-to-v2.2` already has `--exclude` and the `header-less` item class.
- `cwf-record-code-review-disposition` already has the `--waive` route and its `--round` restriction.
- `%ROUTE_SCOPED_GRANT` is in `cwf-claude-settings-merge`.
- `closure_refusal` and `migrate_owner_record` are in `CWF::TaskState`.
- `security-review.md` has a § "The routes".
- D1's scratch path matches `.cwf/docs/conventions/tmp-paths.md`, and D1's owner `! sh` line matches `.cwf/docs/conventions/shell-hygiene.md`.

Most of the design reuses what exists:
- D4 adds a route to the existing owner-route helper and its transition table. It does not add a new writer or an allow rule.
- D5's census calls `enumerate_tasks` and `detect_format` and adds no detection logic of its own.
- D2 uses the migrator's own per-tree decision and `--exclude`.

**Finding 1: D3's v2.0→v2.1 rename map is written by hand, omits a file v2.0 trees hold, and ignores the shipped list of v2.0 filenames.**
- *What is wrong:* The map lists seven renames and has no entry for `h-retrospective`. In v2.0 every task type ends in `h-retrospective.md`; see `%WORKFLOW_FILES` in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/WorkflowFiles/V20.pm`. 23 tracked task trees hold one today (`git ls-files implementation-guide`). After D3's renames, the old `h-retrospective.md` would sit beside a renamed `h-rollout.md` in the h- slot, which v2.1 reserves for rollout. The tree's retrospective would also never become `j-retrospective.md`. The map is a second copy of a fact the codebase already holds: `V20.pm` lists the v2.0 names, and the per-type v2.1 sets come from the template pool (`.cwf/docs/abstractions/central-template-pool.md`).
- *Where:* D3, "v2.0 trees (recommended)", the `Map:` list. The sentence "No phase file is added: an added f-/g-/j- would claim a phase that did not run" also reads as though no j- file results, but a renamed retrospective is one.
- *What to do:*
  - Add `h-retrospective`→`j-retrospective` to the map.
  - Have the rename script take its source names from `CWF::WorkflowFiles::V20::%WORKFLOW_FILES`, and refuse any file in a v2.0 tree that the map does not cover. A new name is then reported, not silently skipped.
  - Copy the `{ old, new }` pair shape of `@CWF::WorkflowFiles::WORKFLOW_MAPPINGS`, the v1→v2 precedent in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/WorkflowFiles.pm`.
  - `CWF::PhaseSetHistory` already treats `a-plan.md` and `a-task-plan.md` as one carrier, so the a- rename keeps phase-set history intact.

No other misalignment: the design otherwise reuses the existing helpers, gate, migrator options and conventions instead of reinventing them.

Input note: `plan_source_history[#2]` was not supplied ("refused: path shape"). My assessment did not depend on it.

```cwf-review
state: findings
summary: the hand-written v2.0-to-v2.1 rename map leaves out h-retrospective, which 23 trees hold, so a renamed tree keeps a stale h- file and never gets j-retrospective; derive the names from the shipped v2.0 file list
```