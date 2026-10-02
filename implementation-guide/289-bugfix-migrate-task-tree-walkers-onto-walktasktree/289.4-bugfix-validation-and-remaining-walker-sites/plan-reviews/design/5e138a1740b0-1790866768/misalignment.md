<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 289.4
     Plan revision: 5e138a1740b0f5b1aacf69dcaea193d5b24970fd   Run key: 5e138a1740b0-1790866768
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 three hand-rolled listings: applied for phase_files and _infer_workflow_step (list_md_files); _get_dir_max_mtime keeps its own loop with the reason at S6 (counts every regular file; narrowing changes the recency signal).
- 2 second type-membership test: applied — S7 uses WorkflowFiles::is_supported_type.
- 3 D12 allowlist dropped without a note: applied — "Refines D12" with the reason.
- 4 perl.md not pointed at resolve_task_root: applied — :70-77 added to S9's edits.

Misalignment review of the 289.4 design plan (`/home/matt/repo/coding-with-files/implementation-guide/289-bugfix-migrate-task-tree-walkers-onto-walktasktree/289.4-bugfix-validation-and-remaining-walker-sites/c-design-plan.md`).

**Inputs:** the predecessor report's marker names the misalignment lens. All four of its requirements-phase findings were applied, and this design carries them through: the PerlConventions row in S9, the perl.md passages in S5 and S9, and the inference mtime scan in S6.

**Alignment set:** these entries apply:
- `docs/conventions/perl.md`
- `.cwf/docs/conventions/hash-updates.md` (Constraints covers it)
- `.cwf/docs/conventions/standing-requirements.md`
- `.cwf/docs/glossary.md`

The set reports `defects: 1` (central-template-pool, `applies-when` truncated). That entry does not apply here.

**Source citations:** two of the four were refused for their path shape. I checked the claims they would have covered directly against the code.

**What I checked against the code, all accurate:**
- `_resolve_root` and its callers `find_base_dir`/`_base` (`.cwf/lib/CWF/TaskPath.pm:53-188`).
- The walker contract, `read_task_level` and `list_md_files`.
- Workflow's inline `abs_path` and its top-level `opendir` loop.
- PerlConventions has seven rows, so row 6 is `glob_enumeration` and the new row is 8.
- `record-phase-sets` already defines `EX_UNREADABLE`.
- After S3, nothing outside `TaskPath.pm` calls `list_task_dirs` or `read_task_level`.

On the dead-code heuristics, both new public names have more than one consumer: `resolve_task_root` and `task_label`.

**Findings:**

1. **S6 and S8 write the absent/unreadable/regular-file split by hand again in three places. `list_md_files` already provides it.**
   - Sites: `_get_dir_max_mtime`, `_infer_workflow_step` and `phase_files`. Each gets its own `opendir`, errno branch and (for mtime) `lstat` classification.
   - `TaskPath::_list_dir` and `read_task_level` exist so that split has one copy. Their own comment says every independent copy "is a place to get it wrong".
   - `perl.md:79-80` names `list_md_files` for "which workflow files does this task hold". That is the question all three sites ask.
   - The carve-out at `perl.md:81-86` covers a different *name grammar*. Calling `list_md_files` and then filtering with `/^[a-j]-/` or the letter keeps that grammar.
   - S9's own row-8 message steers new code to `list_md_files`, yet the design does not use it at its own three sites.
   - **Fix:** use `list_md_files` plus a filter, trapping on `$UNREADABLE_PREFIX` as the walker's callers do, or give the reason at each site. `_get_dir_max_mtime` counts every regular file, not only `.md`, so narrowing it changes behaviour and should be stated. "Not a task-tree walk" (S8) answers D12, not this question.

2. **S7 checks the type against Backlog's config list instead of the module that owns the type test.**
   - `CWF::WorkflowFiles::is_supported_type` is declared "THE one membership test (Task 286)".
   - S7 keeps Backlog's own `_load_supported_types` (config `supported-task-types`) as a second membership test. It is applied to a hit from `resolve_num`, whose result already carries `type`.
   - **Fix:** use `is_supported_type`. If the config-filtered list is what's meant (a project restricting types), say so in S7.

3. **S9 changes parent D12 without saying so.**
   - D12 specified a `@GRANDFATHERED` allowlist that named `SubtaskGate.pm` and `task-workflow.d/delete`. S9 exempts `TaskPath.pm` only.
   - That is correct, since no caller remains outside it, but the design's own rule is "Where one refines a parent decision, it says so", and S9 does not.
   - **Fix:** add "Refines D12" with the reason: no remaining callers.

4. **perl.md does not point to the new resolver.**
   - S1 adds a public `resolve_task_root`, but S9's list of perl.md edits leaves out the root-resolution passage (`perl.md:70-77`), which names only `find_base_dir`.
   - The next caller with a supplied path would not find the new function and might write the third resolver S1 exists to prevent.
   - **Fix:** add that passage to S9's perl.md edits.

```cwf-review
state: findings
summary: inference and checkpoint-commit re-hand-roll the absent/unreadable/regular-file listing that list_md_files already owns; backlog type check keeps a second membership test beside WorkflowFiles::is_supported_type; parent allowlist dropped without a refines note; perl.md not pointed at the new public root resolver
```