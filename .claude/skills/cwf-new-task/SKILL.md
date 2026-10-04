---
name: cwf-new-task
description: Create categorised implementation guide (v2.0 - hierarchical)
user-invocable: true
allowed-tools:
  - Read
  - Write
  - Bash
---

## Scope & Boundaries

**This step**: Create a new task directory with template files and git branch.
**Not this step**: Planning, design, or implementation — those are separate workflow phases.

## Context

**Task arguments**: {arguments}

**First**: Run `.cwf/scripts/command-helpers/context-manager location` using the Bash tool to confirm git root.

## Workflow

**Parse arguments**: `[<num>] [<type>] "description"`
- num: Task number in decimal notation (1, 1.1, 1.1.1, etc.) — **optional**, see
  Number Allocation
- type: feature|bugfix|hotfix|chore|discovery (optional — see Type Inference)
- description: Brief task description (will be slugified)

### Number Allocation (when `<num>` is omitted)

A leading token consisting only of digits and dots is `<num>`. If there is none,
**do not work the number out yourself** — scanning `implementation-guide/` and
reasoning about the maximum is deterministic work that belongs in code, and doing
it in-context reads a directory listing into the conversation for no benefit. Run:

```bash
.cwf/scripts/command-helpers/task-workflow next-num
```

for a top-level task, or `next-num --parent=<parent-num>` for a subtask. It prints
one number on stdout. Exit 2 means the parent does not exist or there is no task
tree — report it, do not guess a number.

The helper returns **max+1 at the target level and never reuses a gap**: a task
number becomes the patch component of a `v{major}.{minor}.{task_num}` tag and part
of a branch name, so a number that has reached history must not be handed out again.
`/cwf-delete-task` removes only the most recent, unmerged task and its branches, so
the number it frees never reached history and the next allocation may reuse it.
Creation refuses a task-num or slug another task already uses.

**Disambiguation rule**: if a token between `<num>` and the quoted
description matches a value in `cwf-project.json:supported-task-types`,
treat it as `<type>` and proceed with the existing 3-arg flow (no
inference). Otherwise `<type>` is treated as omitted and Type Inference
runs. To use a bare type-name word as the description, provide `<type>`
explicitly.

**Examples**:
- `/cwf-new-task 1 feature "Add user authentication"` (explicit type)
- `/cwf-new-task 1.1 chore "Setup database schema"` (explicit type)
- `/cwf-new-task 2 "Migrate Bash helpers to Perl"` (type inferred)
- `/cwf-new-task "Migrate Bash helpers to Perl"` (number and type both resolved)

### Type Inference (only when `<type>` is omitted)

When `<type>` is not supplied, infer it before validation:

1. Read the rubric at the literal path
   `.cwf/docs/skills/task-type-inference.md` using the Read tool.
2. Apply the rubric's Discriminating Questions to the description to
   produce an inferred step set `S`, always including the
   always-required steps the rubric names.
3. For each candidate type `T` listed in the rubric's Canonical Step
   Sets table, compute the symmetric-difference distance
   `|S Δ C_T|` between `S` and the canonical step set `C_T` of `T`.
4. If exactly one type has distance `0`, use it silently as the
   resolved `<type>` and continue to step 1 of the normal flow.
   Otherwise show the rubric's Ambiguity Prompt Format with the top
   candidates, let the user pick, and use the picked type. Cancel
   (no directory, no branch) on any non-numeric or out-of-range
   response.

If the rubric file is unreadable, or the minimum distance across all
candidate types is `>= 3`, refuse the 2-arg form and tell the user to
rerun with explicit `<type>`. No directory creation, no branch
checkout in either failure path.

### 1. Validate Arguments
- Verify `num` is valid decimal notation (numbers and dots only), or was obtained
  from `task-workflow next-num` per Number Allocation above
- Verify `type` is in supported-task-types from `cwf-project.json`
  (either supplied explicitly or resolved by Type Inference above)
- Verify `description` is provided

### 2. Generate Slug and Directory Path
- Slug: pass `--description` raw to the script; the script slugifies (lowercase, spaces to hyphens, remove special chars) and rejects overlong descriptions (>50 chars) with `[CWF] ERROR:`. Do not pre-truncate.
- The script builds the directory; do not compose it yourself:
  - Top-level: `implementation-guide/<num>-<type>-<slug>/`
  - Subtask: nested inside parent directory (e.g. task 48.1 → `implementation-guide/48-feature-parent/48.1-bugfix-slug/`)

### 3. Copy Template Files

Verify you are on the intended base branch (typically the trunk) before running — the
recorded **Baseline Commit** is whatever `HEAD` points to at this moment, and the
security-review-changeset helper uses it as the anchor for diffing. Detached HEAD or
branching off another task's branch is allowed but the user owns that decision.

```bash
.cwf/scripts/command-helpers/task-workflow create \
  --task-type='{type}' --task-num='{num}' --description='{description}'
```
**Single quotes, always**, writing each `'` in the description as `'\''` — see "Single-quote free text" under
[Prompt-free, portable command idioms](../../../.cwf/docs/conventions/shell-hygiene.md#prompt-free-portable-command-idioms).

Creates directory automatically, copies templates, substitutes variables (including
`{{baselineCommit}}` in `a-task-plan.md`, resolved to current HEAD by the helper),
sets permissions, and prints the task's branch on a `Branch:` line. Do not pass
`--destination`: the script refuses one whose last element is not the
`<num>-<type>-<slug>` it builds. To pin a specific non-HEAD baseline, pass
`--baseline-commit=<40-char-sha>` explicitly.

**If the command exits non-zero, or prints no `Branch:` line, STOP**: report its
stderr and do not create a branch. A refused argument writes nothing, but a failure
while copying (exit 3) can leave a partial task directory: name it in your report,
so the owner can remove it.

### 4. Create Git Branch
```bash
git checkout -b '<branch>'
```
`<branch>` is the value of the `Branch:` line Step 3 printed — do not compose it
yourself.

Judge the checkout by the branch, not its exit status: CwF's post-checkout part can
fail after git has switched (it then names `task-stack sync`). Then put the task on
the task stack, which does nothing when the part already did:
```bash
git symbolic-ref --short HEAD
.cwf/scripts/command-helpers/task-stack sync
```
If `symbolic-ref` does not print `<branch>`, STOP and report the checkout's output.
Step 3 exits 4 when the task stack refuses the new task (a top-level task needs an
empty stack): report its message; see `.cwf/docs/context/state-tracking.md` § "The
Task Stack".

### 5. Provision the Scratch Directory
Create this task's per-project scratch parent and leaf so one-off scripts and
captured output have a home from the first phase. The `CWF PATHS` block injected
into context each turn already carries the **scratch** parent for this repo — do
not derive it. Append `task-<num>` as a literal and create it, substituting the
injected scratch path and this task's `<num>` into an **all-literal** command
(no `$`/substitution, so it does not prompt):

```bash
mkdir -m 0700 -p <injected-scratch-parent>/task-<num>
```

**Non-fatal**: a failed `mkdir` must NOT block directory or branch creation
(task creation does not need scratch). On failure, do **not** print the path as
if it exists — say it will be created on first use. Consumers re-create on
demand if a reaper later removes it.

### 6. Provide Next Steps
- Directory created, files listed, branch checked out
- Scratch dir provisioned (or noted as deferred to first use) — surface the path
- Next action: `/cwf-task-plan <num>`

## Success Criteria
- [ ] Arguments parsed and validated
- [ ] Task directory created with template files
- [ ] Git branch created and checked out
- [ ] Scratch dir provisioned (non-fatal) and path surfaced
- [ ] Next steps suggested
