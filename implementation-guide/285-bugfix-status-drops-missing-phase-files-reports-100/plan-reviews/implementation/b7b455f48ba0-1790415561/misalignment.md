<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 285
     Plan revision: b7b455f48ba05b6a25d33a2b586380c0fd869ad9   Run key: b7b455f48ba0-1790415561
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 hand-rolled open: applied — `read_regular` (Step 3).
- 2 second Template Version regex: applied — `$TEMPLATE_VERSION_RE` shared.
- 3 fixture line-writer: applied — fixture writes through `_task_reference_set` with the shared regexes.

Misalignment review of `/home/matt/repo/coding-with-files/implementation-guide/285-bugfix-status-drops-missing-phase-files-reports-100/d-implementation-plan.md` (implementation, round 2).

**Inputs**
- **Predecessors.** Both markers name the misalignment lens. The design report's two findings are carried through: the locator moves to WorkflowFiles with one regex pair shared with the writer (Step 3), and the cross-check uses `capture_git` with `ls-tree -z` (Step 11). Round 1's three findings are also handled. Core.pm is named and put to the owner as D-B. The `exempt` field is superseded by c- D3. The new test imports from `CWFTest::Fixtures`. I checked each against the current file, not the change record.
- **Alignment set.** It has one defect: central-template-pool's `applies-when` is truncated. The entry clearly applies anyway (the plan acts on the phase set), so the defect had no effect. The entries that apply are hash-updates, central-template-pool, glossary, perl, git-path-output, tmp-paths, standing-requirements and cross-doc-references. I also checked the dead-code plan-time heuristics, and none fire.
- **Unsupplied sources.** 17 cited paths were not supplied because of the path cap. I read the code I needed directly (`CWF/Common.pm`, `CWF/MarkdownParser.pm`, `t/lib/CWFTest/Fixtures.pm`), so no conclusion below depends on a missing artefact.

**Confirmed reuse:** `phase_names_union` (TaskLayout.pm:108), `_carp_once`, `_task_reference_set` and `_task_reference_locate` (TaskState.pm:2914 and 3013), `enumerate_tasks`, the `compute_variables` / `{{baselineCommit}}` substitution path, `baseline_get`'s absent/malformed/cut-short classes, and `template-copier-*.t` naming.

**Findings**

1. **The reader hand-rolls a no-follow open that `CWF::Common::read_regular` already provides, and drops part of that function's safety checks** (Step 3, `recorded_phase_set`).
   - The plan specifies `sysopen O_RDONLY|O_NOFOLLOW` followed by `-f $fh`.
   - `read_regular` (`.cwf/lib/CWF/Common.pm:1100`) is the single reader for exactly this case: a file an adversary can plant at a predictable path. It opens with `O_NOFOLLOW|O_NONBLOCK`, checks `-f` on the handle, and takes the `fstat` length before reading so a short read is caught. It returns `absent`/`unreadable` without dying.
   - The planned open leaves out `O_NONBLOCK`. A FIFO planted as `a-task-plan.md` would then hang `status` and the gate when opened, before `-f $fh` ever runs.
   - c- D1 names "the `review-report-preserve` pattern" as the model, and that helper calls `read_regular`. WorkflowFiles already `use`s `CWF::Common`, so no new dependency is needed.
   - **Fix:** call `read_regular($path)` and map `absent` to `absent`, and any other failure to `malformed`. Then decode and split the octets and pass them to `task_reference_locate`.

2. **Reading `**Template Version**` "from the same lines" creates a second copy of that field's regex** (Step 3).
   - `CWF::WorkflowFiles::template_version` (WorkflowFiles.pm:511) owns the only definition, and its comment says it replaced three copies (Task 275.3).
   - Reading from the same lines is the right choice, since it means one read. But as planned, the field's regex would then exist in two places.
   - **Fix:** move the pattern into a named `our $TEMPLATE_VERSION_RE` in WorkflowFiles, used by both `template_version` and `recorded_phase_set`, the same way the plan already shares the Phase Set regexes.

3. **Minor: `add_phase_set_record` is a new line-writer beside the production one** (Supporting Changes, `t/lib/CWFTest/Fixtures.pm`).
   - For well-formed records, it should write through `CWF::TaskState::_task_reference_set` with `$PHASE_SET_KEY_RE` / `$PHASE_SET_LOOSE_RE`. That way the fixtures exercise the bytes the backfill actually writes (the plan's own "one line definition").
   - Malformed-record cases can keep using `write_file`.

Everything else matches existing patterns: the record is applied only in `resolve`, the too-new guard reuses `phase_names_union`, zeros come from `compare()`, the hash refresh follows `hash-updates.md` and restores the permission ceiling, the glossary and abstraction updates are covered, and the backfill is `#!/usr/bin/env perl`, `use utf8;` and core-only.

```cwf-review
state: findings
summary: the new phase-set record reader hand-rolls an O_NOFOLLOW open without O_NONBLOCK instead of reusing CWF::Common::read_regular, so a planted FIFO can hang status; the Template Version field regex gets a second copy instead of one shared definition; the test fixture adds its own line-writer instead of using the production Task Reference writer
```