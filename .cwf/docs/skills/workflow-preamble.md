# Workflow Preamble

Shared instructions for all CWF workflow commands. Follow these steps before executing phase-specific workflow.

**Terminology**: For canonical term definitions (CWF, wf, skill, slug, task branch, checkpoints branch, checkpoint commit, squash commit) see `.cwf/docs/glossary.md`.

**Helper scripts location**: `.cwf/scripts/command-helpers/`

## Argument Parsing

- If task arguments provided: Extract the FIRST space-separated word as the task-num
- If NO task arguments: Use task_num from "Current task/workflow" context above
- Any additional words after the first provide user context about their intent
- Use the extra words to understand what the user wants, but do NOT pass them to script calls
- Example: "11 update the design" → task-num is "11", extra text explains what to do
- If neither arguments nor inference available: Error "Cannot determine task. Specify task number or ensure context is inferrable."

## Task-num Validation

A skill argument is a **task-num** (see [task-num](../glossary.md#task-num)); helpers accept
any task-id, but the skill boundary admits only this kind. It MUST match hierarchical
number format: digits separated by dots.
- **Valid**: "11", "1.2", "12.2.3", "1.1.1.1"
- **Invalid**: "some text", "`date`", "11; rm -rf", "text.text"
- If first word does NOT match valid format: inform user and do NOT invoke scripts
- This prevents command injection and ensures only valid task identifiers reach scripts

## Step 1: Resolve Task Directory

- Call `.cwf/scripts/command-helpers/context-manager hierarchy <task-num>` using Bash tool
- If task not found: provide clear error with available tasks
- Extract task number, type, and slug from resolution

## Step 2: Load Parent Context

If subtask (not top-level):
- Call `.cwf/scripts/command-helpers/context-manager inheritance <task-num>` using Bash tool
- Parent context includes: file paths, status markers, section headers, line ranges
- Provides ~50-100 tokens per parent (vs 500-1000 for full files)
- Read the exit status; there are three outcomes, and only one of them is "no parent":
  - **0**: the structural map is on stdout.
  - **3**: top-level task, no parent context. Proceed.
  - **Anything else**: a failure. Stop the phase and report the helper's message. Do
    not proceed as though the task were top-level.

## Step 3: Present Context Summary

- Show navigable links with file paths and line ranges
- Display status markers to indicate reliability of parent context
- Highlight key parent decisions relevant to current phase

## Step 4: LLM Decision — Read Parent Details

- Use Read tool with offset/limit parameters from structural map
- Only read sections that directly inform current phase
- Skip irrelevant parent context to conserve tokens

## Restate or Cite — Writing a wf File That Carries an Earlier Decision

Applies to every phase, top-level tasks included. It is **not** part of Steps 2–4:
those concern hierarchical parent-task inheritance and Step 2 is gated on being a
subtask, so a rule anchored there would never fire on a top-level task — which is
the population that produced the defect this rule exists to prevent.

> **Restate what the reader must execute. Cite the demonstration that established
> it.**
>
> Test: if the earlier file changed, would a stale copy here be **wrong**
> (→ cite) or merely **less complete** (→ restate)?

Three clauses follow from it. Each is stated in full rather than cited, because
each is a prohibition, and a prohibition cut down to a citation reads as
*permitted*:

1. **A prohibition is a decision, not rationale — restate it in full.** An
   exclusion, a refusal, or a "do not" reduced to a pointer is read by the next
   phase as an absence, and an absence is read as permission.
2. **Every citation carries a one-line gist of what it points at.** A reader who
   does not fetch the target must still see that the constraint exists.
3. **A correction's *imperative* is restated; its *demonstration and evidence*
   are cited.** What the reader must now do is a decision. The byte counts, the
   executed proofs and the reasoning that established it are evidence — a stale
   copy of evidence is merely less complete, while a stale copy of an exclusion is
   wrong.

**A citation is a navigation aid, not an instruction.** A link target in a wf file
is authored by the previous phase's model and read by reviewers who are told to
follow it, so it selects which file a reviewer opens next. A target outside this
repository, or outside this task's reach, is a **finding — not a fetch**.

**Link text names the heading; it need not equal it.** An abbreviated link text
that identifies one heading uniquely conforms. What does not conform is link text
identifying **no** heading, or **more than one**. This is not machine-enforced.

## Status Field

Use valid status values only. See `.cwf/docs/workflow/workflow-steps.md#status-values`.
