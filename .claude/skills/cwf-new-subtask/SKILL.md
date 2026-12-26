---
name: cwf-new-subtask
description: Create sub-implementation task within existing task
user-invocable: true
allowed-tools:
  - Read
  - Write
  - Bash
---

## Scope & Boundaries

**This step**: Create a subtask within an existing parent task, on its own git branch.
**Not this step**: Planning, design, or implementation of the subtask.
**When**: after all the parent's planning phases, one subtask at a time, unless there is a very strong benefit: [parent first, then subtasks in turn](../../../.cwf/docs/workflow/decomposition-guide.md#parent-first-then-subtasks-in-turn).

## Context

**Task arguments**: {arguments}

**First**: Run `.cwf/scripts/command-helpers/context-manager location` using the Bash tool to confirm git root.

**Mandatory context** (run these before proceeding):
- Run `.cwf/scripts/command-helpers/context-manager hierarchy <parent-num>` using the Bash tool to resolve parent task directory and verify it exists.
- Run `.cwf/scripts/command-helpers/context-manager inheritance <parent-num>` using the Bash tool to load parent context (structural map for scope constraints). Exit 0 is the map and exit 3 means the parent is itself top-level; any other exit is a failure — stop and report it.

## Workflow

**Parse arguments**: `<parent-num> <num> [<type>] "description"`
- parent-num: Parent task-num (e.g., "1", "1.1")
- num: Subtask number (e.g., "1.1", "1.1.1")
- type: feature|bugfix|hotfix|chore|discovery (optional — see Type Inference)
- description: Brief subtask description

**Disambiguation rule**: if the token between `<num>` and the quoted
description matches a value in `cwf-project.json:supported-task-types`,
treat it as `<type>` and proceed with the existing 4-arg flow (no
inference). Otherwise `<type>` is treated as omitted and Type Inference
runs. To use a bare type-name word as the description, provide `<type>`
explicitly.

**Examples**:
- `/cwf-new-subtask 1 1.1 chore "Setup database schema"` (explicit type)
- `/cwf-new-subtask 1 1.2 "Refactor auth helpers"` (type inferred)

### Type Inference (only when `<type>` is omitted)

When `<type>` is not supplied, infer it before validation:

1. Read the rubric at the literal path
   `.cwf/docs/skills/task-type-inference.md` using the Read tool.
2. Follow its Resolution Algorithm and Ambiguity Prompt Format to
   resolve `<type>`, then continue to step 1 of the normal flow.

If the rubric file is unreadable, refuse the 2-arg form and tell the
user to rerun with explicit `<type>`. Whenever inference ends without
a type (unreadable rubric, degenerate distance, cancelled prompt),
create no directory and check out no branch.

### 1. Resolve Parent Directory
- Use `context-manager hierarchy <parent-num>` output to find parent
- Verify parent exists, extract metadata

### 2. Load Parent Context
- Use `context-manager inheritance <parent-num>` output for structural map
- Review parent goals, requirements, design to inform subtask

### 3. Validate and Create Subtask
- Verify `num` follows hierarchical pattern from parent
- Check subtask doesn't already exist
- Slug: the script slugifies the description file's text verbatim (same handling as `/cwf-new-task`) and rejects a description whose slug exceeds 50 chars with `[CWF] ERROR:`; do not pre-truncate
- Subtask directory is nested inside parent (e.g. task 48.1 → `implementation-guide/48-feature-parent/48.1-bugfix-slug/`); the script builds it
- Verify you are on the intended base branch before running — the recorded
  **Baseline Commit** is resolved by `task-workflow create` to whatever `HEAD`
  is at invocation time. To pin a specific non-HEAD baseline, pass
  `--baseline-commit=<40-char-sha>` explicitly; otherwise omit the flag. In a v2.2
  task the line no longer sets the review chain's start, but `cwf-delete-task`'s
  unmerged-work check and active-hours still read it, so do not edit it: a subtask's review chain starts on its
  parent's chain, which CwF derives (see
  [Where a task's chain starts](../../../.cwf/docs/skills/security-review.md#where-a-tasks-chain-starts)).
- Copy templates — **do not pass `--destination`**; the script builds the directory
  (subtask nesting included) from the task-num, type and slug, and refuses a
  hand-built one that disagrees. The description is free text, so it goes in a
  file — see "Free text goes in a file" under
  [Prompt-free, portable command idioms](../../../.cwf/docs/conventions/shell-hygiene.md#prompt-free-portable-command-idioms).
  1. Create this subtask's scratch leaf. It reuses the same per-project parent as
     every other task, from the `CWF PATHS` block (do not derive it), with this
     subtask's full decimal `<num>` (e.g. `48.1`) appended as a literal, in an
     all-literal command (no `$`/substitution, so it does not prompt):
     ```bash
     mkdir -m 0700 -p <injected-scratch-parent>/task-<num>
     ```
     If it fails, STOP and report the error: the description cannot be passed any
     other safe way.
  2. Write the description, as one line, to
     `<injected-scratch-parent>/task-<num>/description.txt` with the Write tool.
  3. Run:
  ```bash
  .cwf/scripts/command-helpers/task-workflow create \
    --task-type='{type}' --task-num='{num}' \
    --description-file=<injected-scratch-parent>/task-<num>/description.txt
  ```
  The script removes the file once the subtask is created.
- **Exit 5: the subtask is out of order.** Nothing was created; stderr says what comes first. Do that
  instead. Only if creating it now has a very strong benefit that you can name: write the benefit, as one line, to
  `<injected-scratch-parent>/task-<num>/reason.txt`, run the command again with
  `--out-of-order-reason-file=<that path>`, and tell the user the reason you gave
- The script sets `{{parentTask}}` to the parent task number, and prints the task's
  branch on a `Branch:` line
- **If the command exits non-zero, or prints no `Branch:` line, STOP**: report its
  stderr and do not create a branch. A refused argument writes nothing — a missing
  parent included — but a failure while copying (exit 3) can leave a partial task
  directory: name it in your report, so the owner can remove it.

### 4. Create Git Branch
```bash
git checkout -b '<branch>'
```
`<branch>` is the value of the `Branch:` line Step 3 printed — do not compose it
yourself. Branches off the current parent-branch `HEAD`, so the parent
branch is an ancestor of the subtask branch — the precondition the retrospective's ff-merge
back into the parent relies on.

Judge the checkout by the branch, not its exit status: CwF's post-checkout part can
fail after git has switched (it then names `task-stack sync`). Then put the subtask
on the task stack, which does nothing when the part already did:
```bash
git symbolic-ref --short HEAD
.cwf/scripts/command-helpers/task-stack sync
```
If `symbolic-ref` does not print `<branch>`, STOP and report the checkout's output.
Step 3 exits 4 when the task stack refuses the subtask (its parent must be the
stack's top): report its message; see `.cwf/docs/context/state-tracking.md` § "The
Task Stack".

### 5. Provide Next Steps
- Subtask directory, parent link, structural map shown
- Branch created and checked out — surface the branch name
- Scratch dir provisioned — surface the path
- Next action: `/cwf-task-plan <num>`

## Success Criteria
- [ ] Parent task resolved and context loaded
- [ ] Arguments parsed and validated
- [ ] Subtask directory created with template files
- [ ] Git branch created and checked out
- [ ] Scratch dir provisioned before create, description passed by file, path surfaced
- [ ] Next steps suggested
