<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 289
     Review anchor: 9becb09b43674d56f55aa42e723e07d158e657e7   Run key: 9becb09b4367-1790886092
     Over cap: yes
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Two advisory misalignment findings in chunk b, both minor. Nothing in this chunk blocks.

**What I checked.** I read the chunk-b diff and the alignment set, and applied the entries whose `applies-when` is met: `docs/conventions/perl.md`, `.cwf/docs/abstractions/decimal-hierarchical-numbering.md`, `.cwf/docs/glossary.md`, `.cwf/docs/conventions/hash-updates.md`, `.cwf/docs/abstractions/central-template-pool.md` and `docs/conventions/design-alignment.md`.

**Degradation.** The set's header shows `defects: 1`: the `applies-when` for `central-template-pool` is truncated. I judged that entry on the visible part ("reads, passes on or acts on a task's phase set"). It applies to `next_wf_file` in `cwf-checkpoint-commit`. `of_phase` keeps the letter-glob rather than turning into a membership test, so there is no divergence.

**Where the change reuses existing code (no finding):**
- `cwf-apply-artefacts`: the private `_safe` copy is replaced by the now-public `CWF::TaskPath::diag_path`. This resolves the implementation-plan misalignment finding.
- Both status aggregators: `natural_cmp` is replaced by `version_compare`, and their duplicated root/resolve/recurse logic is replaced by a shared `CWF::StatusAggregator::Core::view_scope`. The scope uses number-prefix arithmetic, which matches decimal-hierarchical-numbering.
- `Backlog.pm`: `_scan_task_dirs` and `_load_supported_types` are replaced by `resolve_num` and `WorkflowFiles::is_supported_type`. `canonical_task_num` now delegates to `TaskPath::validate`, which refuses leading zeros, so there is one task-number grammar.
- `Validate/Workflow.pm`: `_label` moves to `TaskLayout::report_label`, and Consistency shares it.
- `TaskContextInference`: phase files are read through `CWF::Common::read_regular`.
- Row 8 in `PerlConventions` and the hook-trap rule are both documented in `perl.md`. The hook check classifies a file by its shebang, not its filename.
- "broken task tree" and "task root" match the glossary.
- hash-updates: the manifest is not in this chunk. `f-implementation-exec.md` records `cwf-manage validate` OK at `af11a6a1` after a permission clamp. I did not recompute any sha256.

**Findings**

1. `.cwf/scripts/command-helpers/task-workflow.d/delete:99` strips Carp's location by hand with `s/ at \S+ line \d+\.?\n?\z//`. `CWF::TaskPath::unreadable_detail` exists to own exactly this parse: its comment says "One parser, so no caller depends on the croak's wording or on Carp's suffix in its own way". `cwf-checkpoint-commit:308`, `record-phase-sets:83` and `TaskContextInference.pm:527` already use it.
   - The local regex fails when the script path contains whitespace (`\S+`). That is the checkout-path class `TaskPath.pm`'s enumeration notes guard against, so the suffix leaks into the refusal.
   - It also keeps the `[CWF] TaskPath: unreadable directory` prefix, so delete's message is shaped differently from the other three.
   - Fix: use `CWF::TaskPath::unreadable_detail($err)`.

2. In `.cwf/lib/CWF/Validate/Consistency.pm`, `_build_node` gives one unprintable directory two placeholders in a single `**Task**` violation. The `file` field and the fix text's file label come from `TaskLayout::report_label`, which gives `(unprintable task path) [n/…]` and keeps the parseable numbers. The fix text's "directory name" uses `clamp_name(basename($path)) // '(withheld)'`. This is the two-labels-for-one-directory issue the BACKLOG Task 289 subtask-3 note flagged; the change resolved it for the file label but not for the directory name. The directory name should come from the same label.

**Already tracked, so not a new finding.** The `rethrow_if_broken` plus `$UNREADABLE_PREFIX` sorting idiom is repeated at about nine sites in this chunk (`Core.pm`, `Workflow.pm`, `Consistency.pm`, `Backlog.pm`, `TaskContextInference.pm`, `delete`, `cwf-checkpoint-commit`, `record-phase-sets`). That is well past the Rule of Three. It is recorded in BACKLOG.md as "One unreadable-directory handler in TaskPath, not one per caller" (commit `3ed5a306`).

```cwf-review
state: findings
summary: delete hand-rolls the Carp-suffix strip that TaskPath::unreadable_detail owns (breaks on whitespace paths); Consistency labels one unprintable directory two different ways in one violation
```