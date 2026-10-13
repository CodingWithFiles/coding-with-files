<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 302
     Plan revision: aff70a76b4d07938ead46c89753f04d9721544c6   Run key: aff70a76b4d0-1791446024
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 Subtask-creation command: applied — `/cwf-new-subtask 302 302.<n> chore "<description>"`.
- 2 Digest / run-dir reuse and module cycle: applied — digest primitive moves to `CWF::ArtefactHelpers` (both modules already import it); TaskState reads the path via `ReportPreserve::round_file_path`; dependency one-way; 302.2's `d-` confirms no transitive cycle.
- 3 Marker module and single-caller ref builder: applied — `CWF::Common` named with its reader; `cwf_ref_prefix` has two callers (producer `update-ref`, `j-` sweep).

I reviewed `/home/matt/repo/coding-with-files/implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/d-implementation-plan.md` (implementation plan) for misalignment. This is the first round on this file, and the worktree diff shows the whole body is new since the stub.

**Inputs.**
- **Previous phase's report.** Its marker names misalignment (the design phase). The author applied all five of its findings, and this plan carries each one into the right subtask:
  - the exec `Run key:` sibling of `plan_review_header_get`;
  - the mask built from exported TaskState locators;
  - the probe following `classify_message`, but failing closed;
  - the POD revision;
  - the cutover dropped.
- **Alignment set.** These entries apply here and I checked them: hash-updates, perl, git-path-output, glossary, decimal-hierarchical-numbering, task-nesting/structural-map (subtasks), wf-phase, and the `dead-code-audit.md` plan-time heuristics. The set records `defects: 1` (central-template-pool, truncated), but I could verify the one fact it matters for directly: `.cwf/templates/chore/` holds a, b, d, e, f, g and j, which matches the plan.
- **Source files.** Only 8 of the plan's 22 cited source files reached me (path cap). I checked the ones my findings depend on directly in the repo.

**What aligns.**
- Every test file the plan names already exists, so it extends tests rather than adding new ones.
- Hashes are refreshed in the same commit as each edit, per hash-updates.
- Subtask numbering follows decimal-hierarchical-numbering.
- The plan matches the parent `c-` component table row for row.

Findings:

1. **The subtask-creation command is wrong for the skill.** Where: § Subtasks, `/cwf-new-subtask 302 chore "<description>"`. `.claude/skills/cwf-new-subtask/SKILL.md` expects `<parent-num> <num> [<type>] "description"`. As written, `chore` would be taken as the subtask number. *Fix*: write `/cwf-new-subtask 302 302.<n> chore "<description>"`.

2. **The `round` file's writer and reader do not name the shared code they need, and reusing it creates a module cycle.** Where: Files to Modify, the `review-report-preserve` and `CWF::TaskState` rows (302.2, 302.3).
   - **Writer.** It writes a "digest-bound" file. `c-` D-B names `_disposition_digest` as the digest, but this plan drops that name, and the sub is private to `TaskState` (not in `@EXPORT_OK`).
   - **Reader.** The TaskState reader has to find `<task>/changeset-reviews/<phase>/<run-key>/round`. `CWF::ReportPreserve::preserved_run_dir` already does that, and its header calls itself "the one derivation" of that directory.
   - **The cycle.** Reuse both and you get ReportPreserve → TaskState for the digest, plus TaskState → ReportPreserve for the directory. ReportPreserve's header records that it was placed specifically to avoid a cycle like this.
   - **Risk.** The likely way out under time pressure is a second digest in the writer, or a hand-built path in the reader. Either is the parallel-implementation heuristic, and a digest that differs between writer and reader breaks the binding silently.
   - **Fix.** In 302.2, name both reuses and decide which way the dependency runs. Two options: put the reader in ReportPreserve and have TaskState call it, or move the digest primitive into a module both can import.
   - The same entry says "`CWF::ReportPreserve` if the write lives there". Settle that too: the helper's own header says writing lives in ReportPreserve (Task 281).

3. **The `ArtefactHelpers.pm / Common.pm` row avoids saying where the change goes.** Where: Files to Modify, 302.1. `run_marker_text`, `parse_run_marker`, `read_run_marker`, `run_key` and `$RUN_KEY_ATOM` are all defined and exported in `CWF::Common`. ArtefactHelpers only calls `run_marker_text` (~430). *Fix*: name `CWF::Common` and its reader (`parse_run_marker`/`read_run_marker`).
   - The new "ref-name builder" has one stated caller, the producer's `update-ref`, because the ref is "never read back by name". By the single-callsite heuristic it should either also build the prefix for the `j-` sweep in `cwf-checkpoint-commit` (302.5), which gives it two callers, or be inlined.

```cwf-review
state: findings
summary: subtask-creation command omits the required subtask-number argument; round-file writer and reader name neither the shared digest nor the run-dir derivation, and reusing both creates a ReportPreserve-TaskState module cycle the plan must settle; run-marker change hedges between two modules when Common owns it, and the ref-name builder has a single caller
```