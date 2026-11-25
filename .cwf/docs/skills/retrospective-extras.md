# Retrospective Extra Steps

Additional steps specific to the retrospective phase, beyond the standard workflow preamble.

## Verify Git Branch (before Step 1)

Before proceeding, verify you're on the correct task branch:

1. Check current branch: `git branch --show-current`
2. Expected format: `{type}/{task-num}-{slug}` (e.g., `feature/44-refactor-template-generation-system`)
3. If on wrong branch: STOP and suggest `git checkout {task-branch}`

**Rationale**: Retrospective must run on task branch so git operations apply to correct branch before merge.

## Verify Task Status (Step 6)

Before documenting retrospective:

1. Confirm no subtask is still open:
   `.cwf/scripts/command-helpers/workflow-manager gate --task-num={task_num} --phase=j`.
   Non-zero exit: STOP and report its message verbatim. A subtask blocks its parent
   until it is Finished, Skipped, or Cancelled.
2. Ensure all phase files reflect reality — every phase must be in a terminal status
   (Finished, Skipped, Cancelled). Update any that don't.
3. Run `.cwf/scripts/command-helpers/workflow-manager status {task_num} --workflow`
   to confirm the overall task is at 100%.
4. **100% is the norm.** If below 100%: identify and resolve missing work or create
   follow-up tasks. The user must be explicitly informed if the task cannot reach 100%
   before the retrospective proceeds.
5. **Read the `code review:` and `review round` lines that walk prints.**
   `--workflow` surfaces any phase carrying a code-review disposition, with the
   window it was recorded against, and one line per review round of `d-`, `f-` and
   `g-`. This is deterministic output, not something to go looking for. Step 6a
   says what to report. The `keepalive refs:` line counts the task's refs that
   still stand; with the `j-` status it tells a reader whether a round's content
   is gone.

## Code review that did not happen (Step 6a)

A `code review: WAIVED`, `DEFERRED` or `HALTED` line means a phase's code changes
were **over the review cap and no reviewer read them**, and a `superseded:` list
on any line names routes taken earlier in that phase. Report each one in the
retrospective, with its window:

- **WAIVED** — the risk was accepted. Say so, name the reason recorded in the
  phase file, and say whether the judgement still looks right now the work is
  done. A waiver is never removed by a later review, so it stays visible
  precisely to be re-examined here. If waivers are becoming routine, that is the
  finding: the cap is doing its job and the changesets are too large.
- **DEFERRED** — the code was to be reviewed in a smaller changeset. Confirm it
  actually was. A deferral that reached the retrospective undischarged is a gap,
  not a footnote.
- **DISCHARGED** — a halt or deferral whose code was reviewed after all. Confirm
  the lens sections show the review; the record itself is not evidence of it.
- **`superseded: waived`**, **`superseded: deferred`** — a route taken earlier in
  the phase and later replaced by a halt. Report it as you would the route
  itself: a waiver superseded is still a waiver that was taken. Only the fact
  survives in the file — the superseded record's reason and window do not — so
  the account for one is in `git log -p`, not in the phase file.
- **`unverified`**, on a superseded entry or as the line's class — the record was
  edited after it was written, or was not written for this file. **Flag it.**
  Treat the phase as unreviewed code: the record cannot be relied on, so it does
  not discharge anything. The classes are listed in `glossary.md`
  (`disposition-unverified`); any of them means the same thing here.
- **UNPARSABLE** — a disposition section whose kind the aggregator could not read
  at all. Treat it as above.
- **AGENT-CLOSED** — the agent closed the phase at its round limit ([agent
  close](../glossary.md#agent-close)): its last fixes (`fixed unreviewed <n>`) were
  not reviewed in that phase, and `declined <n>` findings were not fixed. Check that
  the next reviewed phase's review covered those fixes, and read each decline's reason
  in its report. None follows `g-`, so a `g-` close is reported as unreviewed fixes.
  `agent close eligible`, `flags pending` and `owner needed` on an unfinished phase
  say where the limit decision stands.
- **Owner records** — `WAIVED … round <key>` and `RE-REVIEW … round <key>` are the
  owner's answers at the third-round stop. Report each, and each `(does not bind)`:
  a waiver whose round was rewritten after it no longer covers that round. An
  owner record taken under a non-prompting permission mode is checked here.

The `review round` lines (Task 302.5) report what the rounds left:

- **`unverified (<reason>)`** on a round, or **`review rounds: unverified`** — the
  round's record cannot be trusted. Report it as unreviewed code.
- **`flags: unverified (<reason>)`** — a resolution record that exists and does not
  verify. Report it.
- **`flags: absent`** — printed only on a `d-`/`g-` phase's latest round with
  findings and no binding waiver: its resolution record is missing. Report it.
- **`flags: applied N`** or **`raised N`** above zero on that round — a fix no
  round has re-reviewed, or a finding put to the owner. Report each.

**Do not summarise these away.** A waiver nobody mentions has, for every
practical purpose, not been recorded, and the rate of them is the only measure
of whether the cap is being respected or worked around.

## Retrospective Checkpoint Commit

After completing j-retrospective.md, stamp its own terminal status, then stage the
**entire task directory** and commit. This overrides the single-file staging in
`checkpoint-commit.md` (which applies to all other phases) — status corrections from
Step 7 must be included in this commit.

The subtask gate and the `cwf-set-status … Finished` stamp are **hard preconditions**,
`&&`-chained before `git add`: the other phases (a–i) reach a terminal status via
`cwf-checkpoint-commit`, which gates itself, but `j` makes its own whole-directory
commit, so it must gate and stamp itself the same way. If either exits non-zero the
chain stops and **no commit is made** — a blocked retrospective must never record the
parent as Finished while a child is open, and a failed stamp must never be papered over
by a green commit (the Step-6 sweep runs *before* this and cannot backstop it; the
`stop-stale-status-detector` hook is the remaining backstop).

First Write the message to `<scratch>/task-{N}/commit-msg.txt` (`<scratch>` from the
`CWF PATHS` block; free text never goes on the command line, see "Free text goes in a
file" in `.cwf/docs/conventions/shell-hygiene.md`):

```
Task {N}: Complete retrospective — {one-line summary}

<Why — what this task accomplished>

Co-developed-by: <AI-Model-Name> <model-id>
```

```bash
.cwf/scripts/command-helpers/workflow-manager gate --task-num={N} --phase=j \
  && .cwf/scripts/command-helpers/cwf-set-status \
       implementation-guide/{task-dir}/j-retrospective.md Finished \
  && git add implementation-guide/{task-dir}/ \
  && git commit -F <scratch>/task-{N}/commit-msg.txt \
  && rm -f <scratch>/task-{N}/commit-msg.txt
```

The trailer names you; see [Attribution](checkpoint-commit.md#attribution) for where the
values come from.

`cwf-set-status` takes `{task-dir}` from the resolved hierarchy; if a helper ever
executes this line instead of the operator pasting it, interpolate the slug via
list-form `system()` per the *Maintainer note* at the end of this document.

Then validate:

```bash
.cwf/scripts/cwf-manage validate
```

## CHANGELOG.md and BACKLOG.md Update (Step 8)

### 8.1 Update CHANGELOG.md

- Write the entry's parts to `<scratch>/task-{N}/` with the Write tool:
  - `status.txt`: one line, e.g. `Complete (YYYY-MM-DD)`;
  - `impact.txt`: one line, the problem addressed and the effect;
  - optionally `changes.txt` (key changes, duration vs estimate) and `notable.txt`.
- Then write the entry:
  ```bash
  .cwf/scripts/command-helpers/backlog-manager changelog --task={N} \
    --status-file=<scratch>/task-{N}/status.txt --impact-file=<scratch>/task-{N}/impact.txt \
    --changes-file=<scratch>/task-{N}/changes.txt
  ```
  Add `--notable-file=<scratch>/task-{N}/notable.txt` when you wrote one, and drop
  `--changes-file` when you did not. A top-level task's title is derived from its directory; a subtask adds
  `--title-file=<scratch>/task-{N}/title.txt`. An entry `retire` already started is
  updated in place, keeping its retired items, so 8.1 and 8.2 may run in either order.
  The retired items themselves are written by 8.2, not listed here.

BACKLOG.md and CHANGELOG.md are changed only through `backlog-manager` (the
`/cwf-backlog-manager` skill), never with Edit. A hand edit can leave a file out of
canonical form, which `backlog-manager validate` reports and every later write refuses.
Free text goes in a file under `<scratch>/task-{N}/`, Written with the Write tool.

### 8.2 Retire Completed BACKLOG Items

- Use Grep to find the task headers: `^## Task:`, and Read to confirm completion
- Retire each one by its UID (the `### UID:` line) where it has one:
  `backlog-manager retire --uid=<uid> --task={N}`, adding
  `--note-file=<scratch>/task-{N}/note.txt` when the implementation diverged
- Otherwise by id (`--id=<slug>`), and by `--exact-title-file=<scratch>/task-{N}/title.txt`
  only when no id is unique

### 8.3 Add New BACKLOG Items

- Read j-retrospective.md Recommendations/Future Work sections
- For each item, Write `title.txt`, `body.txt` (description, scope, rationale) and
  `identified-in.txt`; each successful `add` removes all three, so they are written
  afresh every time. Then run:
  ```bash
  .cwf/scripts/command-helpers/backlog-manager add \
    --title-file=<scratch>/task-{N}/title.txt --body-file=<scratch>/task-{N}/body.txt \
    --task-type=bugfix --priority=Medium --identified-in-file=<scratch>/task-{N}/identified-in.txt
  ```
  `--task-type` is one of bugfix|chore|feature|hotfix|discovery and `--priority` one
  of Very High|High|Medium|Low|Very Low. `identified-in.txt` holds e.g.
  `Task {N} retrospective (j-retrospective.md)`.

### 8.4 Stage Changes

```bash
git add CHANGELOG.md BACKLOG.md
```

## Checkpoints Branch and Squash (Step 10)

(Step 9 — `cwf-version-bump` — runs before this; see SKILL.md)

### 10.1 Create Checkpoints Branch

```bash
.cwf/scripts/command-helpers/checkpoints-branch-manager create
```

Preserves all checkpoint commits for future reference.

`create` re-runs the subtask gate itself and refuses while any child is non-terminal.
It is the last guard before the 10.2 squash, which rewrites the very base an open
subtask branch was cut from — stranding it on the pre-squash history.

It also refuses while anything under the task directory (its subtasks' included)
is not committed: an untracked file, an uncommitted change, or a directory git
could not read. The squash commits the index, so each would be lost from the
record. Commit it or remove it, then rerun. An ignored file is reported, not
refused. Every preserved review run its phase file does not name is reported too
(`later-unnamed`, `unordered`, `skip`, …): name it in the phase file, or say why
not. Neither report changes the exit status. `verify` repeats both checks.

`create` then sweeps the task's keepalive refs (`refs/cwf/<task>/` and its
subtasks'), but only once its own `j-` reads `Finished`; otherwise it prints
`keepalive refs kept: task <num>: retrospective not Finished`. A warning names
any ref it could not list or delete. The repair is
`checkpoints-branch-manager sweep`, run from the task branch or, once that is
gone, from `<branch>-checkpoints`. **Act on a sweep warning, or on that decline
line, before 10.2**. At 10.1 the `j-` is already `Finished`, so a decline means
the sweep could not see that: a hand-edited status, a `j-` that is not a regular
file, or a phase set that cannot be determined. The Step 6 walk shows which; fix
it first. Run `sweep` until it exits 0, or
record the refs left in the retrospective's results. Nothing later catches them:
the Step 6 walk ran before the sweep.

### 10.2 Squash Commits

```bash
.cwf/scripts/command-helpers/checkpoints-branch-manager show-history  # Find base commit
git reset --soft {base-commit-hash}      # Soft reset to base
# New squashed commit; commit-msg.txt Written first:
#   Task {N}: {brief title} / blank / {Why this change was needed} / blank / trailer
git commit -F <scratch>/task-{N}/commit-msg.txt && rm -f <scratch>/task-{N}/commit-msg.txt
```

The trailer is `Co-developed-by: <AI-Model-Name> <model-id>`, as the sole final
paragraph.

### 10.3 Verify

```bash
.cwf/scripts/command-helpers/checkpoints-branch-manager verify
```

Confirm all checkpoint commits preserved on checkpoints branch.

## Suggest Merge (Step 12)

(Step 11 — `cwf-version-tag` — runs after the squash; see SKILL.md)

Derive the merge target from the current task's position in the hierarchy:

1. Run `.cwf/scripts/command-helpers/context-manager hierarchy <task-num> --format=json`. Read `parent_num` and `branch`, the current task branch (built by `CWF::TaskPath::format_branch`; do not compose it).
2. If `parent_num` is empty, the task is top-level. Target is `main`. Suggest:
   ```bash
   sleep 1 && git checkout main && git merge --ff-only <current-task-branch>
   ```
3. If `parent_num` is non-empty, the task is a subtask. Run `.cwf/scripts/command-helpers/context-manager hierarchy <parent_num> --format=json`; read the parent's `branch`. Suggest:
   ```bash
   sleep 1 && git checkout <parent-branch> && git merge --ff-only <current-task-branch>
   ```
4. If the step-3 helper call exits non-zero, print the helper's stderr and the raw `parent_num` value; do **not** emit a `git checkout` line. The user investigates (renamed/missing parent directory) before retrying.
5. If either `branch` is empty, do **not** emit a `git checkout` line. The helper leaves `branch` empty when the directory's slug is not one the copier would have made, so a name that arrived by clone or by hand cannot steer the suggested command. Report that the task directory name needs checking.

The `sleep 1 && git` prefix is required because Claude Code spawns a background `git` process that briefly holds `.git/index.lock`; the prefix lets users paste the suggestion directly into Claude Code's Bash tool without the lock race. Scope: Bash-tool git calls and user-facing suggested git ff merge commands only.

*Maintainer note: output is for human paste only. If this is ever lifted into a helper that executes the command, switch to list-form `system()` to keep slug interpolation safe.*
