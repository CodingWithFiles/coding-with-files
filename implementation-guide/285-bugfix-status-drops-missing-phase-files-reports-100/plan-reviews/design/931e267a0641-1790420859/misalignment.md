<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 285
     Plan revision: 931e267a0641ecdffc6aac1186831e861bc7a9cc   Run key: 931e267a0641-1790420859
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 second compare / early return / type: applied — `cmp` passed in, count before the early return, `undef` type as today (D8).
- 2 base-dir default: applied — passed straight to `enumerate_tasks`.
- 3 migration row in design-alignment: applied — Component Overview.

I reviewed the round-3 design at `/home/matt/repo/coding-with-files/implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/c-design-plan.md` through the misalignment lens. I found one substantive problem and two minor ones.

**Inputs**
- The prior-round report's marker names the misalignment lens.
- Both of its findings are applied in the current file:
  - `_task_reference_locate` moves to `CWF::WorkflowFiles`, a cut-short section counts as malformed, and one regex pair is shared by the reader and the writer (D1).
  - The cross-check now uses `capture_git` with `ls-tree -z` (D7).
- The alignment set has one defect: the `applies-when` for central-template-pool is truncated. Its predicate still clearly applies, so the defect had no effect.
- Entries that apply: central-template-pool, glossary, hash-updates, git-path-output, perl and design-alignment. design-alignment applies because this round adds a script.
- Seven plan-source histories were not supplied. The two that matter for round 3 are the migration script and its test file, which do not exist yet. I checked the current code for everything the new design leans on (`.cwf/scripts/migrations/migrate-v2.1-file-order`, `CWF::Validate::Workflow`, `cwf-manage`, `CWF::TaskPath::enumerate_tasks`/`find_base_dir`, `CWF::TaskLayout::resolve`/`compare`), so no assessment depends on the missing histories.

**Confirmed reuse**
- `phase_set_record_set` sits beside `reviewers_launched_set` and writes through `_task_reference_set`.
- `unrecorded_count()` follows the `off_set_files()` accessor pattern.
- The FR15 line follows the `log_msg("validate: WORKFLOW - … (reported, not a violation)…")` pattern in `/home/matt/repo/coding-with-files/.cwf/scripts/cwf-manage` (around line 743).
- The migration sits beside the existing one and uses the same owner-only hash-recorded mode (0500).
- `record_candidate` has two real callers, the migration and validate, so none of the dead-code heuristics fire.

**Findings**

1. **D8 says there is "no extra traversal", but as written `record_candidate` recomputes the comparison validate already holds** (D8 "Cost", D7 `candidate`, Interface Design).
   - `_collect_off_set` in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Workflow.pm` (lines 80–111) already has `$cmp = CWF::TaskLayout::compare($task_path)`.
   - `record_candidate($task_dir, $type)` builds its `names` from its own `compare($dir)`. That is a second directory listing and a second set of `lstat` calls per task. It also means a second `resolve`, so the plan file is read again.
   - This contradicts the b- NFR1 claim D8 makes. It also passes up a result that is already in hand.
   - `_collect_off_set` returns early when the task has no off-set files (line 91). "The same loop" therefore needs that return moved, and the design does not say so.
   - Fix:
     - Let `record_candidate` take an optional precomputed `compare` result, the way `resolve`/`compare` already take an optional `$type`. Validate passes `$cmp`; the migration passes nothing.
     - State that the off-set early return is restructured.
     - State what validate passes for `$type`. It calls `compare($task_path)` with no type today.

2. **Minor: D7's default base directory repeats what `enumerate_tasks` already does.** D7 says the default is "the project's `implementation-guide/` via `find_git_root`". `CWF::TaskPath::enumerate_tasks($base)` already defaults an undefined base through `find_base_dir()` (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskPath.pm`, lines 38–57 and 390), and `find_base_dir` does that same `find_git_root` join. Fix: pass `--base-dir` through, or undef, and let the enumerator own the default.
   - If `find_base_dir`'s cwd-relative fallbacks are unwanted here, say so. That is a reason to diverge, not a hidden second copy.

3. **Minor: `docs/conventions/design-alignment.md` §1 has no canonical location for migrations.** Its table covers helper scripts and top-level CLIs but not `.cwf/scripts/migrations/`. §2 requires a `cwf-` prefix on every CWF-owned helper script.
   - `record-phase-sets` is the second migration, so migrations become a category of their own. Like its precedent it has no `cwf-` prefix, and FR15's verbatim wording fixes that name, so the name itself is not in question.
   - Fix: add a "Migration" row, `.cwf/scripts/migrations/<name>`, noting that migrations are exempt from the `cwf-` prefix. Otherwise the next migration inherits an unwritten rule.

Everything else fits existing patterns:
- the record is applied in `resolve`, and the carve-out has one home;
- the score and the per-phase view take `missing` from the same `compare()`;
- duplicate warnings are suppressed through `%_warned_types`;
- the too-new guard is built from `phase_names_union`;
- the FR14 doc updates are planned;
- hash refresh is listed for every touched recorded file.

```cwf-review
state: findings
summary: validate's recordable-task count re-runs the layout comparison it already holds (a second directory listing and plan-file read per task, contrary to the stated no-extra-traversal cost) and needs its off-set early return moved; minor: the migration re-derives the enumerator's default base directory, and migrations lack a canonical-location row in the design-alignment convention
```