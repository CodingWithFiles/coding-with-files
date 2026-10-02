<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: design   Task: 289.4
     Plan revision: 5e138a1740b0f5b1aacf69dcaea193d5b24970fd   Run key: 5e138a1740b0-1790866768
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 S8/S6 hand-write what list_md_files does: applied — phase_files and _infer_workflow_step list through list_md_files with the prefixed croak trapped; the symlinked-phase-file change is stated and tested. _get_dir_max_mtime keeps its loop, as advised.
- 2 PhaseSetHistory resolves twice: applied — $abs_base comes from resolve_task_root.

**Inputs.** I read the plan in full, plus 289.4's `a-task-plan.md` and `b-requirements-plan.md` in full. From the parent I read only `c-` D10–D12 (L288-314); I skipped the parent `b-` because 289.4's `b-` restates it. The prior-lens input's marker names `improvements` (requirements phase). All three of its findings show as applied here: no exception list, the call-shaped wording, and the `perl.md`/row-6 amendments, all in S9. There was no prior round on this file and no change record (first round; untracked). I did not read the two supplied source-history artefacts, because none of my questions turned on history. Two others were refused for their path shape, and nothing below depends on them. I checked the plan against `TaskPath.pm` (`_resolve_root`, `_list_dir`, `read_task_level`, `list_md_files`), `Validate/Workflow.pm`, `Validate/Consistency.pm`, `TaskLayout::compare`, `PhaseSetHistory.pm`, `record-phase-sets`, `TaskContextInference.pm` and `cwf-checkpoint-commit`.

**Overall.** Most decisions are already the smaller option:
- S1 gives an existing private resolver a public name.
- S3 deletes the trap in `cwf-manage`.
- S7 reuses `resolve_num`.
- `compare` reuses its existing `opendir`.
- S2's two passes are two greps over one walk.

I have two findings.

1. **S8 and S6 write new open-and-branch-on-the-errno code where `CWF::TaskPath::list_md_files` already does it (R3, R1).**
   - **Where:** S8 keeps `phase_files`' own `opendir` and adds a `(undef, $reason)` return. S6 has `_infer_workflow_step`'s `opendir` branch on the errno itself.
   - **Why it is extra:** both sites list one task directory and keep the `.md` names whose prefix is a phase letter. `list_md_files($dir)` (`TaskPath.pm:263`, through `read_task_level` and `_list_dir`) already returns:
     - an empty list on ENOENT;
     - a `$UNREADABLE_PREFIX` croak on EACCES, naming the path through `diag_path` and carrying the errno text;
     - regular files only, sorted by name.
   - That covers what S8's `$reason` builds by hand and what S6's errno branch adds. `_list_dir`'s own comment gives the reason for not writing another copy: every independent copy of the absent/unreadable split is another place to get it wrong.
   - **Precedent:** the trap-and-report idiom already exists, at `migrate-v2.1-file-order:82` (`eval { … list_md_files … }`) and in both status aggregators.
   - **Do:**
     - `phase_files` = `grep` on the letter over `list_md_files($dir)`. Trap the prefixed croak once, either inside `phase_files` (keeping S8's two-value return) or at its two callers.
     - `_infer_workflow_step` does the same and turns the trap into S6's one stderr warning.
     - S9's message already steers authors to `list_md_files`, so the design ends up following its own guidance.
   - **Trade-off:** a symlinked or non-regular `X-*.md` file stops counting in `phase_files`.
     - Today it counts, and `status_set` would then write through the link.
     - After the change it reads as "found 0". That is consistent with FR2, but it changes behaviour, so state it and test it.
     - `_infer_workflow_step` sees no change in output, because `read_regular` already skips links.
   - **Leave alone:** `_get_dir_max_mtime`. It scans every non-dot regular file, not just `.md`, and `read_task_level` is forbidden there by row 8. S6's `lstat` loop is right for it.

2. **S5, `PhaseSetHistory.pm:111`: `resolve_task_root($base)` is used only as a test, then `Cwd::abs_path($base)` runs again at `:114` (minor, R3).**
   - The resolver already returns the real path.
   - **Do:** take `$abs_base` from it, which replaces both the `-d` test and the second `abs_path` call. `$base` stays textual for `reroot`, as S5 requires.
   - **Trade-off:** none. It is one less resolution of the same path, and one less place for the two answers to differ.

**Not raised.**
- **Validators walk twice.** Workflow and Consistency each resolve and walk the tree. One shared walk would couple the two validators to save one traversal, and they already walk twice today.
- **`task_label` move (S4).** Moving it into `TaskLayout` is right once it has a second consumer.

```cwf-review
state: findings
summary: checkpoint-commit's phase-file listing and inference's step lookup each hand-write a new absent-vs-unreadable branch that the existing one-directory md lister already provides; one task-base check resolves the same path twice
```