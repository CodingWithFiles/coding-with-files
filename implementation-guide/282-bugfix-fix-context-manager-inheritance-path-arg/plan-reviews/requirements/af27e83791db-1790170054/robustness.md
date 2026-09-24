<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: requirements   Task: 282
     Plan revision: af27e83791db1d57a012d3894f75702db4de9b3e   Run key: af27e83791db-1790170054
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 wrong-prefix full task-path resolves silently: applied — FR3 requires ancestor elements to match actual ancestry; AC3 tests the wrong-ancestor case; design decides where the check lives.
- 2 top-level vs failure exit codes unpinned, callers merge them: applied — FR3 keeps top-level distinct and bars call sites folding failure into "no parent context"; new AC4.
- 3 AC3 misses JSON, missing arg, duplicate num: applied — AC3 runs in both formats with missing/empty/duplicate-num cases.
- 4 AC4 not checkable: applied — FR4 fixes the sweep search as a recorded reproducible command before the sweep; AC5 checks re-run hits against the record.
- 5 AC7 inventory not required by an FR: applied — FR6 requires the external-interface inventory recorded before change.
- 6 AC6 names only two readers: applied differently — no code reads the field (confirmed by improvements and misalignment), so AC6 now checks that no live file writes the old label and existing files still pass the baseline checks.

Robustness review of `/home/matt/repo/coding-with-files/implementation-guide/282-bugfix-fix-context-manager-inheritance-path-arg/b-requirements-plan.md` (requirements).

Inputs: `prior_lens_review` came without a path ("absent — no previous reviewed phase"), and this is the first round on this plan file, so I had no predecessor report to use. None of the source-history artefacts were supplied. I checked the plan's claims against `.cwf/scripts/command-helpers/context-manager.d/inheritance`, `context-inheritance-v2.1`, `.cwf/lib/CWF/TaskPath.pm` (`resolve_any` and `resolve_arg`), `CWF::VersionRouter::detect_version`, `workflow-preamble.md` and `.cwf/docs/context/tools.md`. The baseline facts in the plan are accurate. The existing backends echo the argument ("Invalid task path format: $task_path", "Task not found: $task_path"), and AC3's no-echo clause covers that correctly.

Findings:

1. **A full task-path with a wrong prefix is accepted without complaint.** This affects the §Owner decisions (full form), FR3 and AC2. `resolve_any` reduces its input to `basename` before matching (TaskPath.pm:468). So `9-wrong-x/1.1-bugfix-y` resolves to task 1.1, and the only check the ancestry elements get is the `..` screen. The glossary will define the full form as naming a specific chain, and FR3 says input that "names no task" must fail, but no requirement says whether the prefix is checked. Fix: state one of two things. Either the prefix elements must match the resolved task's real ancestry and a mismatch fails under FR3, or only the leaf is significant and the glossary says so. Then add the chosen case to AC2 or AC3.

2. **Top-level and failure need different exit codes, and the callers must keep them apart.** This affects FR3 and AC2/AC3. Today top-level exits 3, invalid input exits 1 and not-found exits 2. AC2 only says a top-level task "reports no parents" and does not fix its exit status. The callers also merge the two cases. `tools.md:58` runs `… 2>/dev/null || echo "No parent context (top-level task or invalid path)"`, and `workflow-preamble.md` Step 2 does not handle failure at all. The helper could meet FR3 while the preamble still presents an unresolvable argument as "top-level", which is the failure the first user story describes. Fix: in AC2, require top-level to keep its own exit status. Extend FR3 to the documented call sites so that none of them folds a resolution failure into "no parent context".

3. **AC3 does not cover `--format=json` or a missing argument.** A JSON consumer is the one most likely to read an empty `[]`/`{}` as "no parents". AC3's inputs also leave out an empty or missing argument, and a duplicate task-num. The plan names duplicate task-nums as the leaf-resolution dependency, and `resolve_any` reports them as ambiguous. Fix: run AC3's cases in both output formats, and add missing or empty input plus a duplicate-num fixture.

4. **AC4 cannot be checked as written.** The "sweep search" is never defined. "No hit classified wrong" also lets through a hit that appears after classification and is not in the record at all, and a narrow search passes trivially. Fix: record the search as a reproducible command with its patterns, fixed before the sweep. Pass criterion: every hit of the re-run appears in the record and is classified correct.

5. **AC7 depends on an inventory that no FR requires.** AC7 refers to "the inventory" of baseline invocation forms, but FR7 never asks for one to be produced or recorded. FR4 does require this for its classification. Fix: have FR7 require a recorded inventory taken at `9ca7520c` (flags, positionals, skill args, module `use`s), with each form tested or marked as an owner-approved break.

6. **AC6 only names two readers of the tracker field.** FR6 needs every reader of the old label to accept both the old and the new label, because `implementation-guide/` records keep the old label verbatim under NFR3. AC6 names only `cwf-manage validate` and `workflow-manager status`, while the plan itself leaves "which readers parse `**Task ID**:`" open. Fix: AC6 should require every reader identified in design to be tested against both labels, not just the two named.

```cwf-review
state: findings
summary: a full task-path with a wrong parent prefix would resolve silently because resolution matches only the last element; top-level vs failure exit codes are unpinned and callers merge them; sweep, inventory and JSON-mode failure criteria are not testable as written
```