<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 303
     Window start: 19aba90f7c2df8d628729d927a33e824f346e130   Run key: 19aba90f7c2d-1791924205
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Misalignment review (requirements, fix round) of /home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/b-requirements-plan.md

**What I checked.** I read the whole plan as it stands, the round-1 misalignment report (its marker names this lens) and the changeset. The alignment-set entries that apply are standing-requirements, hash-updates, shell-hygiene, tmp-paths and the glossary. The set header shows `defects: 1`: the central-template-pool `applies-when` text was truncated. That entry is not relevant to this plan. R1–R4 match the convention. NFR4 matches hash-updates.md and NFR2 matches shell-hygiene.md. The scratch-repository constraint is consistent with tmp-paths.md. I also compared the plan's terms with `.cwf/scripts/migrations/migrate-v2.1-to-v2.2`: "judgement item", "open item", "blank record" and "refused" all match what the tool emits. I did not need the two supplied source histories (hash-updates.md, workflow-steps.md). No finding depended on them.

**Round-1 findings: all four are now in the file.**
- FR5 now names the report-mode records and lists what is added: top-level v1.0/v2.0 trees and refused trees.
- FR7 now uses the records' `reason:` lines.
- FR1 and FR4 now cite the INSTALL.md sections and the judgement-then-mechanical sequence.
- FR11 states the provenance constraint.
- AC2 no longer relies on validate to count trees below v2.2.

**Finding**

1. **AC2's "a check that reads every tree's format" does not name the format detector that already exists.** `.cwf/scripts/command-helpers/context-manager.d/version` combines a format detector and a template-version parser, built on `CWF::WorkflowFiles::get_template_version`. Because AC2 leaves the check unnamed, design is free to write a new tree-format scanner alongside it. **Fix:** in AC2, say the check is built on the existing detector (`context-manager version` / `get_template_version`), or say why it cannot be. One case to settle is whether it reports v1.0 files that have no `Template Version` line, rather than just failing on them. This is minor: it is one clause in AC2.

Otherwise the plan reuses what the migration already ships and introduces no competing terms.

```cwf-review
state: findings
summary: the every-tree format check in the acceptance criteria is unnamed, leaving room for a new scanner beside the existing context-manager version detector; earlier reinvention findings are resolved
```