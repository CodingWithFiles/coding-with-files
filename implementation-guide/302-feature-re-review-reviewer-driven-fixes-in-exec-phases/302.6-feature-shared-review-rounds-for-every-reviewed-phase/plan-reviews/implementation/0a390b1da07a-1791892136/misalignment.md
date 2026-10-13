<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 302.6
     Plan revision: 0a390b1da07ad07fbdc2d499ea39c8e45efa958b   Run key: 0a390b1da07a-1791892136
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied (FR10) — same fix as improvements-1; _task_record's format is detect_format's result, and the copier bullet says so.
- misalignment-2: applied (FR10, NFR3) — one exported pool_version() in CWF::WorkflowFiles, resolving the pool relative to the library, used by the D13 notice, the unmigrated count, the copier and context-manager.d/version; comparisons by CWF::Common::version_cmp. Unreadable cited at :589.

I found two misalignment findings. The plan's other reuse claims hold against HEAD.

**Inputs**
- **Alignment set:** the header shows `defects: 1` (central-template-pool's `applies-when` is truncated), so I applied that entry on the part that is visible. Entries applied: hash-updates, perl, git-path-output, design-alignment, glossary, central-template-pool and wf-phase.
- **Prior-phase misalignment report:** its marker names misalignment and design. Both findings are honoured: the `_replay` extension keeps the add commits of `migrated`, `blank` and the migration records, and the record is named "migrated", not "boundary".
- **Inconsistency in the inputs:** the caller says this is the first round on this plan file. But the plan already carries a round-4 implementation block (`afc82a4e4382-1791891772`) and an owner Re-review record. Its misalignment summary (a typed exception rather than a reason string, the glossary entries left false, the `layout_of` name) has been applied: a typed refusal beside `CWF::TaskPath::Unreadable`, glossary amendments, `layout_version_of`.
- **Change records and source histories:** none were needed. I read the cited modules at HEAD. The files my findings rest on (`context-manager.d/version`, `template-copier-v2.1`, `TaskPath.pm`) are outside the 8 supplied histories, but I read them directly, so nothing is missing.

**Verified as aligned**
- The migration follows `record-phase-sets`' scaffolding (`EX_*` classes, `enumerate_tasks`, `in_dir` with its `create` option, `--include`-style validation via `parse_dirname`/`validate`). The name matches `migrate-v2.1-file-order`.
- `round_limit` goes through `Versioning::wf_step_setting`, and the config predicate is shared with `_validate_wf_step_config_block`/`_violation`.
- `classify_report`/`unknown_predecessor` move into `ReportPreserve` beside `preserved_state`/`compose_header`, rather than being copied.
- Git calls use list-form `capture_git`, and hash refreshes happen per commit.
- The once-per-process notice matches the warned-set `carp` pattern in `WorkflowFiles.pm:351–357`.

**Findings**

1. **The plan adds a second reader of a task's format version beside `detect_format` and does not say which one the task record uses.**
   - Where: Files to Modify, `TaskPath.pm` and `template-copier-v2.1` bullets; Step 1.
   - `detect_format` (`TaskPath.pm:1092–1135`) already answers this question. It takes the first `Template Version` header found in any `.md` file and falls back to file names. `_task_record` (`:684–686`) stores its result as `format`, and `VersionRouter::detect_version` and `template-copier-v2.1` consume that field.
   - The plan adds `format_version_of_task`, which applies different rules: phase files only, refusing mixed headers. It also says `_task_record` traps that function's refusal into `format => undef`.
   - Yet the copier bullet still says `$parent->{format}` comes "from `detect_format`", and `detect_format` gains `2.2` in its return set.
   - Read literally, two functions decide the same fact under different rules. On a mixed tree, or a task whose `notes.md` carries a header, they disagree, and the copier's parent check would pass a mixed parent that D9 says must be refused. This is the "Parallel implementation" heuristic in `.cwf/docs/dead-code-audit.md`: the plan has to say which reader wins.
   - **Action:** state that `_task_record`'s `format` is `format_version_of_task`'s result. Either reduce `detect_format` to a thin caller of it (keeping the warn-once mismatch report) or retire it. Fix the copier bullet to match.

2. **"The pool's version" has four new consumers but no named single source.**
   - Where: TaskState D13 notice ("older than the pool's"), `cwf-manage` unmigrated count ("pool's version is newer"), `template-copier-v2.1` (`parent-version-not-current`), `context-manager.d/version` (`{2.1, <pool>}`).
   - Today the only reader is a private one in `context-manager.d/version:29–36`. It reads `templates/pool/a-task-plan.md.template` relative to `$FindBin::Bin`, so it cannot be reused from a library. The copier has no pool-version read at all.
   - Unless the plan names one, each site will grow its own path-and-read, or compare against a literal `'2.2'`.
   - **Action:** add one exported pool-version function in `CWF::WorkflowFiles`, beside `template_version`/`layout_version_of`, resolving the pool relative to the library. Use it from all four sites and from `context-manager.d/version`. Do the older/newer comparisons with the existing `CWF::Common::version_cmp`, not string `cmp`.

Minor citation drift: `CWF::TaskPath::Unreadable` is cited at `:506`, but the package is at `TaskPath.pm:589` (`is_unreadable` is at `:514`).

```cwf-review
state: findings
summary: the new whole-task version reader duplicates detect_format with different rules and the plan leaves ambiguous which one feeds the task record's format field (the copier is still described as using detect_format), so a mixed parent can pass the subtask check; and the pool's current version gains four consumers with no shared library reader beside template_version, and no use of the existing version_cmp
```