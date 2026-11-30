<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 315
     Window start: d843a9a9c91e6f6008dc9e44bebc8882733d0240   Run key: d843a9a9c91e-1795973813
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — the config entry names the two-config-worlds entry and says a committed-blob read belongs in the single resolver (Useful)
- step-back: no — the findings narrow claims to what was measured and add backlog cross-references; the method, the primary gap rule and the recommendation stand; reversal: none

The changeset applies the prior round's single misalignment finding in full. One new minor finding: a new backlog entry partly repeats an existing one and doesn't point to it.

**Degraded alignment set.** The header shows `defects: 1`: `central-template-pool` has a truncated `applies-when`. The visible part covers workflow-file templates, phase sets and the `phase_set` contract. This diff touches none of them, so I judged the entry non-applicable, but that judgement rests on a partial condition.

**The prior finding (misalignment-1).** I checked it against the changeset as it now stands.
- `f-implementation-exec.md` no longer contains any `§` citation.
- The Step 10 citations are now `[Step 10](../../.cwf/docs/skills/retrospective-extras.md#checkpoints-branch-and-squash-step-10)`. The relative path resolves from the task directory, and the anchor matches the heading "Checkpoints Branch and Squash (Step 10)" at `.cwf/docs/skills/retrospective-extras.md:199`.
- The in-file links `#candidates-for-a-composability-layer-b--ac3`, `#glue-adherence-and-currency-b--ac4` and `#findings-summary` match headings in the file (lines 205, 294 and 25).
- Bare doc names are now backticked repo paths.
- All of this follows `docs/conventions/cross-doc-references.md`: the Task 253 supersession says new references should be links, and the intra-repo row says backticked paths.

**Other entries.**
- Glossary (`.cwf/docs/glossary.md`): the new gap-rule names ("work gap", "filter-exempt gap", "all-component gap") are task-local and defined in the prose where they appear. None of them is coined against a glossary term.
- `docs/conventions/design-alignment.md` does not apply: nothing is renamed, added or removed.
- `.cwf/docs/conventions/shell-hygiene.md` does not apply: `git log -S` and `git grep` are named as method, not as command lines to run.
- Commit-message and standing-requirements entries do not apply. The remaining entries do not apply either.
- The `e-testing-plan.md` TC-7 edit extends the existing bullet rather than adding a case, which keeps to the plan's structure.
- No code is in scope, so nothing reinvents a helper.

**Backlog entries.** I checked the facts in the first new entry against the source, and they hold:
- `.cwf/lib/CWF/TaskState.pm:268-273` carries the "read only from the committed copy" claim.
- `CWF::WorkflowFiles::_config_search_paths` (`.cwf/lib/CWF/WorkflowFiles.pm:786-799`) and `.cwf/lib/CWF/Versioning.pm:46` read the working-tree file.
- `CWF::CommittedStore` does read blobs with `cat-file`.

Both entries use the existing heading format. `BACKLOG.md` is exempt from the cross-doc rules. The overlap is the finding below.

## Findings

1. **The new config backlog entry repeats part of an existing entry and does not point to it.** The new entry "cwf-project.json is read from the working tree, not the committed copy the security bound assumes" (`BACKLOG.md:11704`) says the last three search entries are cwd-relative. Residual 1 of the existing entry "Two config readers and two config worlds: one tiered with a trust model, one first-match-wins" (`BACKLOG.md:7063`, residual at `:7149-7159`) already records that, with its test characterisation (`t/closure-gate.t` TC-53).
   - That existing entry's scope is to collapse `load_config` and `read_config` into one resolver with named trust rules. The new entry's first fix option, reading the security-relevant keys from HEAD via `CWF::CommittedStore`, would be a third config read path beside that planned resolver.
   - The new entry's core claim is distinct and worth keeping: the code comment and `security-review.md` justify the security bound with a committed-copy read that the code does not do.
   - Fix: add a line naming the existing entry by title, saying its residual 1 covers the cwd-relative half and that a committed-blob read should land in its single resolver. Do not delete or merge the entry. Deleting it loses the contradiction between the docs and the code; merging it into a Medium feature would bury a High bugfix.
   Grade: Useful, minor

```cwf-review
state: findings
findings: 1
summary: the earlier citation fix is fully applied; the new backlog entry on config being read from the working tree repeats the cwd-relative-read residual already recorded under the two-config-readers entry and proposes a third config read path without pointing to that entry's single-resolver plan
```