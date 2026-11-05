<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 303
     Window start: 7d85c02515cd3c9eb195d9ef40799162046deb1f   Run key: 7d85c02515cd-1792924718
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: raised; the owner chose the glossary's "phase files" (2026-10-25), now used in a-, b- and c-.
- misalignment-2: applied. Rename targets come from `CWF::WorkflowFiles::V21` (`phase_set`); the by-phase list is marked illustration only.

**Inputs:** The prior-round report is for this lens (misalignment). Its one finding has been applied: the "Parser" bullet now has `CWF::TaskState` export a single verified-disposition query that both the gate and the marker helper use, so the record is parsed in one place. The alignment set has 1 defect, a truncated `applies-when` on `central-template-pool`. That entry doesn't bear on this re-scope. The plan cites 5 sources and 4 reached me; the missing one didn't affect anything I checked. The changeset holds only task-303 docs and `BACKLOG.md`, with no code, so no code rubric applied. I reviewed the current plan file, not the diff.

**Checked and aligned:**
- `--exclude` exists in `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` and takes top-level task directory names, which matches how D2 and D3 use it.
- "Top-level task tree" matches how INSTALL.md says "task trees" and validate counts them. "Task directory" is the glossary's own term.
- `CWF::WorkflowFiles::V20` `%WORKFLOW_FILES`, `@CWF::WorkflowFiles::WORKFLOW_MAPPINGS` (`{old,new}`, the v1.0→v2.0 map, cited only for its shape) and `CWF::PhaseSetHistory`'s a-plan/a-task-plan handling all exist as the plan describes.
- No v2.0→v2.1 migrator exists anywhere in `.cwf/`, so the one-off scratch rename script reinvents nothing.
- D4 reuses the existing owner-route helper, `closure_refusal`, `_disposition_digest`, `migrate_owner_record` and the free-text checks rather than adding new parallel mechanisms.
- D5 calls `enumerate_tasks` + `detect_format` and adds no detection logic of its own.

**Findings**

1. **"Task phase docs" is a coined synonym for the glossary's "phase files"** (Goal, D1, the D3 heading and body, D2's "The FR5 list", D4 "Round shape"). `.cwf/docs/glossary.md` § phase and § wf define the lettered files in a task directory as **phase files**, and the glossary is the canonical terminology source. The new term is used nowhere in the glossary or INSTALL.md. It comes in with this re-scope and is shared with b-.
   - Fix: write "phase files" in c- (and in b-, if it is in scope for this round). If the owner wants to keep their wording, define it once as "a task directory's phase files" and use it consistently.

2. **The source of the v2.0 rename map's target names isn't named** (D3, "v2.0 task directories"). The source side is pinned to `CWF::WorkflowFiles::V20`. The target side says only "the v2.1 set", but `CWF::WorkflowFiles::V21` exists (`get_workflow_files` / `phase_set`, derived from the pool symlinks). Without a named source, the hand-typed by-phase list that follows is likely to become the actual source, which contradicts "the map is not typed by hand".
   - Fix: name `CWF::WorkflowFiles::V21` as the target source, and keep the by-phase list as illustration only.

```cwf-review
state: findings
summary: the re-scope coins "task phase docs" where the glossary's canonical term is "phase files", and the v2.0 rename map pins its source names to the V20 module but leaves the target names unsourced although a V21 module provides them
```