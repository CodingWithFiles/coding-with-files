## What I checked

I read the changeset in full, then verified its claims against the tree rather than against the plan documents: the new `template_phase_entries` / `phase_entry_name` in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/WorkflowFiles.pm`, the rewritten wrapper in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/WorkflowFiles/V21.pm`, the new violation category in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Templates.pm`, and every production consumer of `get_workflow_files` / `expected_files` (`TaskState.pm`, `SubtaskGate.pm`, `Validate/TemplateRefs.pm`, `status-aggregator-v2.1`, `context-inheritance-v2.1`, `cwf-checkpoint-commit`, `security-review-changeset`). I also read the readers the diff deliberately does *not* touch, in `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/template-copier-v2.1`.

## What holds up

The failure split is well constructed and several things I expected to be fragile are not:

- **The new `croak` is unreachable from every production consumer.** Every call site derives the type from a directory name with an `([a-z]+)` capture and a `feature` default — `status-aggregator-v2.1:90-91`, `TaskState.pm:924-925`, `TaskPath.pm:148`. So making a previously-infallible function able to throw does not, in fact, oblige callers to acquire a recovery posture. D6's withdrawal understates its own reasoning ("nothing propagates" is false — the croak propagates) but reaches the right answer.
- **`Cwd::abs_path($path) // $path` in `V21.pm:56-59` is a genuine fail-safe**, not decoration: without the `//`, a missing templates directory would yield `undef` and then trip the *caller-misuse* croak in `template_phase_entries`, reporting the wrong failure class for an environment problem. The exec record reasons this out correctly.
- **No load-time die** in `V21.pm` is right, given `Validate::Config` and `Validate::Templates` import only `supported_types()`.
- **`Validate::TemplateRefs::_known_names` stays fail-closed** and its minimum-set assertion (`TemplateRefs.pm:124-127`) is satisfied from the pool listing at `:99-105`, independently of the derivation — so an empty derived set cannot degrade that gate into passing everything.
- **The warned-set caches nothing that is returned**, so a repaired tree cannot keep reading broken within a run; and string-sorting `.md` names preserves a–j order because the letter prefix dominates.
- Today's type directories hold only correctly-named symlinks, so the new validator category yields no false positive on this tree; editor droppings like `.DS_Store` were already flagged (`type: regular file`) before this diff, so that is not a regression.

## Findings

**1. The partial-drop case has no runtime signal at all, and the compensating gate is not on the path that produces it.**
`WorkflowFiles.pm:145-149` warns in exactly two situations: `opendir` failed, or *zero* entries survived the filter. The far more likely shape — nine entries accepted, one dropped — returns a short list and says nothing, at every runtime site. The diff's own comment at `Validate/Templates.pm:43-47` asserts "Flagging it here is what stops the drop being silent", but `template-copier-v2.1` never calls `Validate::Templates`; the file is written to the task directory at `/cwf-new-task` time and the drop is only discoverable by someone separately running `cwf-manage validate`. That is the Task 260 shape — a file on disk that status, `SubtaskGate` and `security-review-changeset` are blind to — surviving the change that was meant to remove it. The total-drop case (which *does* warn) is the one the tests cover, TC-4 and TC-6; the partial-drop case has no test and no runtime detector.

**2. The enumerator's filter is strictly narrower than the copier's, and the diff leaves both in place with no reconciliation.**
Three patterns now decide what a phase template is:
- `phase_entry_name` (`WorkflowFiles.pm:98`): `/\A([a-j]-[a-z-]+)\.md\.template\z/`
- `template-copier-v2.1:255`: `next unless $file =~ /\.template$/`
- `template-copier-v2.1:303` (`get_phase_sequence`): `/^([a-j])-.*\.template$/`

They disagree on `a-task_plan.md.template`, `k-extra.md.template`, `a-foo.txt.template`. Before this diff the copier's width was harmless because `%WORKFLOW_FILES` was type-keyed and letter-complete; the copier's output was never compared against a name filter. Now the widest reader decides what lands on disk and the narrowest decides what is visible. D7 argued that three readers may *exist*; it did not address their *disagreement*, which is the thing that produces the defect. Relatedly, the new text at `.cwf/docs/abstractions/central-template-pool.md` — "the **reader** of those symlinks, and the only thing that turns a type directory into a phase list" — is false against the tree the diff leaves behind.

**3. The diff's own "adding a new task type" instructions omit the naming rule the derivation now enforces.**
`.cwf/docs/skills/task-type-inference.md` step 1 says create the symlinks; the rewritten step 4 says add the name to `@SUPPORTED_TYPES`. Neither states `<a-j>-<lowercase-hyphen-slug>.md.template`. The old text carried an explicit warning ("Landing either half alone writes a file nothing enumerates"); the diff removes it without replacing it with the warning the new mechanism needs. A maintainer following the edited procedure and hand-creating `a-task_plan.md.template` gets a symlink that passes every pre-existing check and is silently invisible — exactly finding 1's trigger, reached by following the documentation.

**4. Advisory (anti-fragility, not a defect): one-entry-per-letter is now enforced by nothing.**
`%WORKFLOW_FILES` implicitly guaranteed it; `phase_entry_name` does not, and `Validate::Templates` accepts two `a-` entries as both well-formed and correctly symlinked. Consumers degrade acceptably — `cwf-checkpoint-commit::next_wf_file` (`:279-282`) reports the ambiguity via `phase_files`, and `resolve_wf_step_file` (`security-review-changeset:788`) matches by name, not index — so this is not a break. But `security-review-changeset:775`'s standing comment "Letter ordering IS the array index" is now an assumption resting on an invariant the diff removed and did not re-establish. Cheap place to climb the spectrum: a duplicate-letter category alongside the new entry-name one, or a note at `:775` that the property is no longer guaranteed.

The cheapest structural fix for 1–3 is to make the copier reject what the enumerator will refuse — have `discover_templates` in `template-copier-v2.1` filter the a–j set through `CWF::WorkflowFiles::phase_entry_name` and abort (its existing `exit 2` posture) rather than copy, so creation fails loudly instead of producing an invisible file. That keeps the "one definition of a phase entry name" property the diff argues for and moves the detection onto the path that causes the damage.

```cwf-review
state: findings
summary: a template entry the task copier still writes can be silently refused by the new phase-set reader, and a partial drop warns at no runtime site — the file-on-disk-that-nothing-enumerates defect survives
```