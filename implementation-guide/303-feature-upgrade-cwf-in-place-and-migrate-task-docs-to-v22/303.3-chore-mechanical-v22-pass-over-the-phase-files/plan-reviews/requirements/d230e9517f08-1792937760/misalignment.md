<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 303.3
     Window start: d230e9517f08c12eb74bb4aae43e446eb485fa9d   Run key: d230e9517f08-1792937760
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied. NFR4 cites `docs/conventions/git-path-output.md`, `.cwf/docs/conventions/shell-hygiene.md` and `.cwf/docs/conventions/tmp-paths.md` in place of restating them.
- misalignment-2: applied. FR3 cites "parent c- D4, widened by d- Step 1.4".

The prior-round finding has been applied, and the fix round's rewrites still trace to the parent's plans. I found two small, actionable gaps, both about citing a source instead of restating it or citing the wrong one.

**Prior round.** The report's marker names the misalignment lens. Its one finding was NFR2: the plan allowed a scratch script and had dropped "stating what it changes". That is fixed. NFR2 now restates parent 303 b- NFR2: a fixed invocation of an existing helper, no value taken from phase-file content, stating what it changes.

**What I checked against the parent and the alignment set:**
- **FR4 narrowing:** correct. Parent FR9's structural and `Cancelled` allowances belong to FR6 and FR8, which are 303.4's hand changes. Leaving out 303's and 303.x's own phase files is consistent.
- **NFR5:** it moves away from parent NFR5's "re-run, no hand repair", but it cites parent d- Step 1.11, which supersedes that wording with one remedy per failure cause. Consistent.
- **AC1:** the one-fixture-per-refusal-cause test matches d- Step 1.2.
- **AC2:** the `detect_format` census matches c- D5 and parent b-'s own acceptance criterion.
- **FR5:** the added rule (a failure needing a CwF code change or an owner decision goes to the owner, and a BACKLOG entry does not let the subtask close) agrees with d-'s "stops the task under FR10 and returns it to design" and with NFR3's "no CwF code change".
- **Terms and standing requirements:** unchanged and still aligned.

**Findings**

1. **NFR4's third bullet restates conventions instead of citing them** (b- § Security (NFR4)). The bullet requires NUL-separated git paths, scratch scripts kept in this task's scratch leaf, and list-form spawns. The first two are already set by `docs/conventions/git-path-output.md` (alignment entry: "a change invokes `git` for a list of paths"), `.cwf/docs/conventions/shell-hygiene.md` and `.cwf/docs/conventions/tmp-paths.md` (alignment entry: "constructs … a temporary or scratch path"). Restated, they can drift from their source, as NFR2 did last round. **Fix:** cite those conventions by path and keep only what they don't already cover: list-form spawning and taking no argument from phase-file content.

2. **FR3 cites the wrong parent decision** (b- § Core Features, FR3). FR3 cites parent c- D4, but D4 only checks `phase-open` items for a `**Reviewers launched**` line. FR3's wording — every open phase must be provably "no round", and an undecidable round stops the task — comes from parent d- Step 1.4 (`review_round_state`, with `ROUND_UNDECIDABLE` stopping the task), which widens D4. NFR5 already cites d- by step. **Fix:** cite "parent c- D4, d- Step 1.4" so the requirement traces to the step that defines it.

**Other inputs:**
- The alignment set reports `defects: 1`: the central-template-pool entry's `applies-when` is truncated. This plan does not touch templates, so it has no effect here. `dropped: 0`.
- The changeset holds only this plan file (everything else in it is excluded as plan-review records or derived stubs), so no code paths needed the rubric.
- The source history for `.cwf/docs/workflow/workflow-steps.md` supports only the boilerplate status-values link, and I took only its head.
- I needed no file beyond those supplied, plus the parent's b-, c- and d-.

```cwf-review
state: findings
summary: the scratch-script rule restates the NUL-path and scratch-location conventions instead of citing them, and the no-launched-round rule cites the parent's waiver decision rather than the later step that defines its wider undecidable-stops check
```