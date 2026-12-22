# Closure gate bypassed without checkpoint commit - Design
**Task**: 333 (bugfix)

## Task Reference
- **Tracker ID**: internal-333
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/333-closure-gate-bypassed-without-checkpoint-commit
- **Template Version**: 2.2

## Goal
Design one closure judgement, used in three places: before a checkpoint or squash
commit is made (a new `commit-msg` hook part), when the helpers close a phase (today's
gate), and when anything asks whether a phase has closed (`CWF::Seal::phase_closed`).
Requirements: `b-requirements-plan.md` FR1–FR7, NFR1–NFR4.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- `CWF::Seal::closure` / `_closure`: changes. Two additions: (1) a `findings => 1`
  option that runs the finding and round-limit checks at a past commit (today skipped
  whenever `end` is set), reading the records from the working tree (owner decision,
  b- FR6); it dies without `end`, as `ctx` already does. (2) The
  closing phase's own file is not counted as changed work when it differs from the tip
  only in the lines the review-record mask hides (`CWF::TaskState::review_record_masked`:
  a valid `**Status**:` line, the record lines). No new mask: `_j_masked_same` takes the
  letter instead of its fixed `'j'` and is applied to that file as it is to
  `j-retrospective.md`. Trade-off: Correct up (FR5: 332's b-, c- and d- checkpoints
  each changed only the Status line, which a judgement at the commit would otherwise
  refuse); Simple kept (reuse); the mask hides more than Status, the set the gate
  already treats as non-content for j-.
- `CWF::Seal::phase_closed`: changes. It finds the newest checkpoint commit of the
  phase on HEAD's first-parent history (or the squash, unchanged), then, for a reviewed
  phase of a v2.2 task, returns it only when the at-commit judgement (below) accepts
  it. It stays scalar. A new `phase_close_state($task, $file)` always returns two values,
  `($sha_or_undef, $cause_or_undef)`, and its callers test `defined $sha`, never the
  list; `phase_closed` returns its first. `control` uses it to print the cause. A
  refusal never dies; other failures die as today. Of the "above one of its own seals"
  rule, the half that needs a seal below the checkpoint goes, and the half that reopens
  the phase stays: a passing seal of the phase newer than its checkpoint makes it read as
  not closed until it closes again (stated in the FR7 docs). The records alone would
  reopen it only at the round limit (d-). Trade-off: Correct up (the empty-range report, closes past the
  hook); Efficient down (one seal read and one diff per call, NFR1).
- `.cwf/scripts/command-helpers/workflow-manager.d/control`: changes a little: prints
  the cause `phase_close_state` returns with its "not yet committed" line (NFR2).
- `cwf-checkpoint-commit`: stays. Its gate call and its "already closed" check go
  through the changed functions; a checkpoint the at-commit judgement refuses is not
  closed, so the helper can close the phase again once the cause is fixed.
- `_closed_by_squash` (read time): stays. It reads a squashed task's one commit as
  closing every phase when its j- reads Finished; the squash itself is verified at
  commit time (FR3, below) and again by the next task's start (`verify_squash`, Task
  326).
- `.githooks/` and `cwf-git-hook-dispatch`: the dispatcher stays; a new CwF part
  `.githooks/commit-msg.d/16-cwf-closure` (new) is added, with its template copy
  `.cwf/templates/install/githooks/commit-msg.d/16-cwf-closure` (new). Slot 16 is in
  CwF's 10–19 range (glossary, `hook slot`), so the dispatcher and validate hash-check
  it. Both, and the new helper, are registered in `.cwf/security/script-hashes.json`
  with owner-bits modes. Trade-off: Correct up; one more process per commit (NFR1).
- Found, not named in a-: `.cwf/docs/glossary.md` § closure gate and
  `.cwf/docs/skills/checkpoint-commit.md` § The closure gate change (FR7);
  `INSTALL.md` § 4 gains `commit-msg.d/16-cwf-closure` in its list of what CwF's parts
  do (what it refuses; no skip option); its install steps stay.

### Architecture Choice
- **Decision**: a thin hook part (`sh`, one `exec`, like `15-cwf-privacy`) runs a new
  helper, `cwf-commit-closure-check --message=<file>`, which verifies itself and the
  modules it loads against the recorded hashes (`CWF::Privacy::verify_running`, as
  `cwf-privacy-check` does), reads the message file, and calls one new function,
  `CWF::Seal::commit_refusal($root, $raw_octets)`. That function reads the staged paths
  once, classifies the commit, and judges it. Every judgement it makes is an existing
  one: the at-commit closure judgement that `phase_closed` also uses, `verify_squash`,
  and the format functions (`template_version_of_text`, `keeps_rounds`).
- **The commit is judged as the object git is about to write.** `git write-tree` under
  the hook's own index, then `git -c commit.gpgSign=false commit-tree` with every parent
  the commit will have (HEAD, plus `MERGE_HEAD` when it exists) and the message: an
  unreferenced object, never a ref. A checkpoint commit is then judged by exactly the
  function `phase_closed` will later apply to the real commit, so the two agree by
  construction, except under `--amend` (owner decision, b- FR1).
- **Rationale**: one judgement in one module (NFR3); the hook adds classification, not
  rules; one gate run per checkpoint commit (NFR1).
- **Trade-offs**: Correct over Efficient by a wide margin (a gate run per checkpoint
  commit, a staged-path read per commit); Simple kept by reusing `closure`,
  `verify_squash` and the format functions in their rules.

### Rejected alternatives
- A pre-commit part: it has no message, so it cannot tell a checkpoint commit (b-
  robustness r2-2).
- Judging in HEAD mode (as `cwf-checkpoint-commit` does): it reads the real index and
  the working tree, not the index being committed, so a pathspec commit could carry
  unreviewed work it cannot see (c- robustness-1).
- A post-commit part that undoes a refused commit: it moves HEAD from a hook, which
  breaks rebase and `cwf-checkpoint-commit`'s subject check (owner decision, b- FR1).
- Reading records as the commit holds them: about 100+ lines to rebuild them in a temp
  tree (owner decision, b- FR6).

## System Design
### Component Overview
- **`.githooks/commit-msg.d/16-cwf-closure`** (and its template copy): `exec`s the
  helper with the message file. No logic.
- **`cwf-commit-closure-check`** (new, `.cwf/scripts/command-helpers/`): self-verify,
  read the message file, call `commit_refusal`, print a refusal on stderr and exit 1, or
  exit 0. A die that escapes `commit_refusal` refuses (the scope could not be decided).
- **`CWF::Seal::commit_refusal`** (new): staged paths, shape, judgement, the NFR4 rule.
- **`CWF::Seal::commit_closed_refusal($task, $letter, $sha, $ctx)`** (new, small): the
  at-commit judgement, `closure($task, $letter, ctx => task_context_at(root, rel, $sha,
  baseline), end => $sha, findings => 1)`, with the baseline from the caller's HEAD
  context `$ctx`, filled in when absent. Called by `commit_refusal` (on the would-be object) and by
  `phase_closed` (on the real commit).
- **`CWF::Seal::closure`** (changed): `findings => 1` and the Status-line mask.
- **`CWF::Seal::phase_closed`** (changed): newest checkpoint, judged by
  `commit_closed_refusal`.

### Data Flow
Commit time (`git commit`, any form that runs `commit-msg`):
1. git → stub → dispatcher → `16-cwf-closure` → helper, with the message file.
2. Helper: self-verify, then the raw message octets → `commit_refusal`.
3. `commit_refusal` reads the staged paths once: `git diff --cached --no-renames
   --raw --no-abbrev -z` (status, mode and blob) against HEAD, or against the empty tree when HEAD is unborn, with
   the hook's `GIT_INDEX_FILE` kept. A failed read refuses with the cause and the route
   "fix the cause, then commit again" (a failure to decide scope counts as in scope).
4. Shape, from the subject of both the raw message and the message as `git stripspace
   --strip-comments` leaves it (either form counts). The subject is git's own (`%s`): the
   first paragraph's lines joined by spaces, because that is what the closed reading
   compares. The shapes are not exclusive: a
   checkpoint commit also stages a phase file, and every shape that matches is judged
   in step 5; the first refusal refuses the commit.
   - **squash**: a staged `j-retrospective.md` that reads Finished, added in a top-level
     task directory that no parent (HEAD, each `MERGE_HEAD`) holds at that path (the
     `_closed_by_squash` predicate, which no header can declare away). A merge that brings
     in a branch holding a squash is not one. A subtask's squash is left alone, and so is
     that of a task before v2.2: the index is its checkpoints tip's tree, and the tip's
     history holds no 2.2 header for it (b- terms).
   - **format change**: a staged phase file, not a deletion, of a task whose HEAD
     a-task-plan header reads 2.2 (`template_version_of_text`).
   - **checkpoint**: `checkpoint_stem` matches the subject for a task whose directory
     is in the index, for a phase with a seal chain (`chain_of`), when `seals_judge` or
     the index's a-task-plan header says the task is v2.2. The first judges by history, so
     a header cannot take the task out; a v2.1 task is never in. Two directories for the
     number refuse.
   - none → accept, with no further git call (FR5).
5. Judgement, inside its own `eval`:
   - squash → build the object, return `verify_squash`'s cause, if any (FR3).
   - format change → refuse when the index's header is absent, unknown or a version
     whose reviewed phases keep no rounds (`keeps_rounds`' own refusal is the cause; the
     route is seals_judge's "restore the 2.2 headers") (FR4).
   - checkpoint → refuse when the phase file or its review directory differs between
     the commit's object and the working tree, compared by their bytes because an index
     flag can mute `git diff` (FR2), or holds any untracked file, ignored or not; when
     untracked work under review exists (`changed_since`'s rule over the chain); or when
     `commit_closed_refusal` refuses the object (FR1).
   - A die in the judgement, for a commit of one of these shapes, refuses with the
     cause and the route above (NFR4).
6. A refusal prints `cwf-commit-closure-check: refusing to close '<letter>' — <cause>`
   then `  route: <route>`, `cwf-checkpoint-commit`'s wording with its own program name
   (NFR2, FR1); a squash or format refusal names the task instead of a letter. A squash
   is refused after the soft reset, when HEAD is the base and the whole task is staged,
   so its one route is: "if only the message is at fault, correct it and commit again;
   otherwise put the branch back on the task's last checkpoint commit (`git reflog` shows
   it), fix the cause there, and redo the retrospective's Step 10".

Read time (`control`, `cwf-checkpoint-commit`'s already-closed check):
1. `phase_closed` walks HEAD's first-parent log once (as today), takes the newest
   checkpoint subject for the phase, `C`.
2. For a reviewed phase of a v2.2 task: `commit_closed_refusal($task, $letter, C)`;
   none → `(C, undef)`; a cause → `(undef, $cause)`. A format refusal from `seals_judge` (a
   downgrade in HEAD) dies as today, and `control` prints it (FR6's downgrade case).
3. A phase that keeps no rounds, or a v2.1 task: the newest checkpoint, as today.

### Gaps the docs name (FR7)
Besides b- FR7's list: an `--amend` of a squash (HEAD then holds the directory), and an
edit to the gate that also rewrites its recorded hashes (`verify_running` reads the
hashes from the work tree); a comment character given with `-c`; a checkpoints branch
replaced by one whose headers never read 2.2, which nothing in the repository tells from a
real v2.1 task; and a subtask's squash
(b- terms). Also stated: a later passing seal of a closed phase reopens it, and renaming a
finished task's directory is refused.

## Interface Design
### Command line
- `cwf-commit-closure-check --message=<file>`: exit 0 accept, 1 refuse (cause and route
  on stderr), 2 usage or a failed self-verification. No other option: nothing skips the
  check (FR7).

### Perl
- `CWF::Seal::commit_refusal($root, $octets) -> () | ($what, $cause, $route)`; dies only
  before the shape is known.
- `CWF::Seal::commit_closed_refusal($task, $letter, $sha, $ctx) -> ($cause, $route)`, closure's
  own pair, or a bare `return;` to accept; `phase_close_state` keeps the cause.
- `CWF::Seal::phase_close_state($task, $file) -> ($sha_or_undef, $cause_or_undef)`.
- `CWF::Seal::_git`: an option to keep `GIT_INDEX_FILE` for the reads of the commit's
  own index (no second wrapper).
- `CWF::Seal::closure($task, $letter, %o)`: adds `findings => 1` (requires `end`).
- `CWF::Seal::phase_closed($task, $file)`: unchanged signature, scalar return.

### Data Models
None new. The would-be commit is an unreferenced git object.

## Constraints
- Perl core modules only. `git` runs through the existing `_git` (location variables
  unset), except the reads of the commit's own index: the staged-path list, `write-tree`,
  and the untracked reads, which keep `GIT_INDEX_FILE` because that index is the
  commit.
- `write-tree` alone runs outside `_git`, through `git_with_lock_retry`, because a held
  index lock is routine; its output is used only when it is exactly one object id.
- Every path and subject is passed as an argv element, never through a shell (NFR4).
- NFR1: a commit that stages no phase file and has no `Task <n>:` subject pays one `git
  diff --cached` and two subject parses (one that does also reads HEAD's a- header or
  task directory); a
  checkpoint commit pays one gate run plus `write-tree` and `commit-tree`; a `control`
  call pays one `task_context_at` and one end-mode `closure`.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No: one judgement, at
      commit time and at read time.
- [ ] **Risk**: Are there high-risk components that need isolation? No.
- [ ] **Independence**: Can parts be worked on separately? Partly; they share
      `CWF::Seal` and its tests.

No signals triggered.

## Validation
- [ ] Design review completed
- [ ] Each FR maps to a component above: FR1/FR2 checkpoint judgement; FR3 squash; FR4
      format; FR5 the no-shape path and the Status mask; FR6 `phase_closed`; FR7 the two
      docs and INSTALL.md.
- [ ] The reopen case is tested: a phase closed at C, then a later passing seal of it,
      reads `(undef, cause)`; closing it again with `cwf-checkpoint-commit` then reads
      closed.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed. The commit check and the closed reading share one judgement of a commit.

## Lessons Learned
Judging a would-be commit object, not the working tree, covered every form of `git commit`.
