# Closure gate bypassed without checkpoint commit - Implementation Plan
**Task**: 333 (bugfix)

## Task Reference
- **Tracker ID**: internal-333
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/333-closure-gate-bypassed-without-checkpoint-commit
- **Template Version**: 2.2

## Goal
Build the design in `c-design-plan.md`: one at-commit closure judgement in `CWF::Seal`,
called by a new `commit-msg` hook part before a commit is made and by `phase_closed`
afterwards.

## Trade-offs
- **Spends / buys**: spends Efficient (one more verified Perl process per commit; one gate
  run per checkpoint commit and per closed-phase check) and a little Simple (about 150
  lines in `CWF::Seal`, one helper, one hook part); buys Correct, secure included (a plain
  `git commit` can no longer close a phase the gate refuses, and one that got past the hook
  does not read as closed) and Useful (an empty-range phase reads as closed; refusals name
  their cause).
- **Expected size**: 310
- **Existing code (from a-)**: see c-

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/Seal.pm` - `closure`/`_closure` (`findings => 1`, the own-file mask),
  `_j_masked_same` renamed `_masked_same` for any phase file, `_git` options `index` and
  `stdin`, `phase_close_state` with `phase_closed` as its first value, new
  `commit_closed_refusal` and `commit_refusal`
- `.cwf/lib/CWF/Common.pm` - `paths_differing_from_head` takes an optional commit,
  default HEAD, and its comment says so
- `.cwf/lib/CWF/PhaseSetHistory.pm` - `first_v22` takes an optional tip, default HEAD
- `.cwf/scripts/command-helpers/cwf-commit-closure-check` (new) - the hook's helper, 0500
  recorded
- `.cwf/templates/install/githooks/commit-msg.d/16-cwf-closure` (new) and its copy
  `.githooks/commit-msg.d/16-cwf-closure` (new, 0700)
- `.cwf/scripts/command-helpers/workflow-manager.d/control` - prints the cause

### Supporting Changes
- `.cwf/security/script-hashes.json` - the two new files (`cwf-commit-closure-check`,
  `git-hook-closure-commit-msg-part-template`) and the refreshed hashes, in the same
  commit as each edit
- `.cwf/docs/glossary.md` § closure gate, `.cwf/docs/skills/checkpoint-commit.md` § The
  closure gate, `INSTALL.md` § 4 - FR7
- `t/commit-closure.t` (new) - `commit_refusal` through real `git commit` calls, and the
  helper end to end
- `t/phase-closed.t`, `t/workflow-manager-control.t`, `t/seal-closure.t` - changed
  readings
- **Deletes**: _j_masked_same

## Implementation Steps
### Step 1: Baseline
- [ ] Time NFR1's three cases at 823fe1db (median of 5: a checkpoint close, a plain
      commit, a `control` call) in a throwaway clone, before any edit; keep the script in
      scratch for the after-run

### Step 2: The at-commit judgement (`CWF::Seal`)
- [ ] Tests first, in `t/seal-closure.t`: `findings` without `end` dies; at a commit whose
      tip round has an unflagged finding the closure refuses; a Status-only change to the
      closing plan phase's own file passes at a commit and in HEAD mode; the same change
      to another plan phase's file, and any other line of its own file, refuses
- [ ] `closure`: die on `findings` without `end`. `_closure`: the finding branch runs when
      `!defined $at || $o{findings}`
- [ ] `_masked_same($ctx, $end, $file, $at)`, the letter from the file name
      (`phase_letter_of`); for a phase other than j, drop the
      closing phase's own file from `@$changed` when it is masked-same. In both modes, so
      the helper and the hook never disagree (NFR3)
- [ ] `commit_closed_refusal($task, $letter, $sha, $ctx)`: `$ctx` is the HEAD context the
      caller holds; fill in only its start (`$ctx->{baseline} //= start_of($ctx, $level)`,
      as `_on_parent_walk` does), so HEAD's seals are read once. Then
      `task_context_at($sha)` and `closure(..., findings => 1)`. A Refusal of any kind
      becomes its own message and route

### Step 3: The closed reading
- [ ] Tests first, in `t/phase-closed.t`: a phase with nothing to review closes by its
      checkpoint alone (the Medium bug); a checkpoint over unreviewed work does not, and
      the cause names the path; a later own seal reopens it, and a second checkpoint
      closes it again; `phase_close_state` returns two values in every case
- [ ] `phase_close_state($task, $file)`: walk the first-parent log newest first as now; a
      passing seal of the phase seen before its newest checkpoint gives
      `(undef, 'a later review or waiver (<sha7>) reopened it')`; otherwise the newest
      checkpoint is judged by `commit_closed_refusal` when `seals_judge` says v2.2 and
      `chain_of` gives the letter a chain (as `phase_closed` decides today, never by a
      header alone).
      `(undef, undef)` when there is no checkpoint. `phase_closed` returns the first value
- [ ] `control`: call `phase_close_state`; with a cause, the "not yet committed" line ends
      `(its last checkpoint commit does not close it: <cause>)`, through `one_line`. With
      no cause the line is unchanged

### Step 4: The commit judgement (`CWF::Seal::commit_refusal`)
- [ ] Tests first, in `t/commit-closure.t`: the reproducing case (a checkpoint subject
      over unreviewed work), seen to fail before the code exists, then `commit_refusal`
      called directly for each shape. The hook cases follow in Step 5
- [ ] `_git` options: `index => 1` keeps `GIT_INDEX_FILE`; `stdin => $octets` feeds the
      child. Both default to today's behaviour
- [ ] `_subject($octets)`: git's `%s` (skip blank lines, join the first paragraph's lines
      with one space, trailing whitespace off each). Taken from the raw message and from
      `git stripspace --strip-comments` of it
- [ ] Read the staged paths with their modes and blobs (`diff --cached --no-renames --raw
      --no-abbrev -z`, `index => 1`) against HEAD, or the empty tree when HEAD is unborn
- [ ] Decide each shape's scope from those blobs, before any object is built, so a build
      failure can never refuse a commit out of scope (NFR4):
      - squash: an added `j-retrospective.md` that reads Finished, in a top-level task
        directory that no parent holds at that exact path (`ls-tree -d <parent> -- <dir>`,
        as `_squash_mark` asks; parents are HEAD, when it resolves, and each line of
        `MERGE_HEAD`). No exemption for a same-number directory elsewhere: it would let a
        planted one switch the check off. Out of scope only as a v2.1 task, on positive
        evidence: it has one checkpoints branch (the lookup is taken out of
        `verify_squash` into one function both use); the index is that tip's tree
        (`diff --cached --quiet <tip>`, `index => 1`); and `first_v22` at that tip, over
        each `a-task-plan.md` path its history holds in a directory for the number, finds
        no 2.2 header. No seal scan: a seal needs a 2.2 header. A git failure is in scope,
        and so is an empty path list, checked before `first_v22` is called.
        HEAD is not read, so an unborn one is no special case
      - format: a staged phase file, status not `D`, of a task whose `a-task-plan.md` at
        HEAD reads 2.2
      - checkpoint: a subject `checkpoint_stem` matches, for a letter with a chain
        (`chain_of`). The task directories for the number in the index are listed as
        `verify_squash` lists them: none → not a checkpoint; more than one, or one that is
        not the directory the working-tree task record resolves to → refuse, naming the
        number; no phase file for the letter in it, one more, or one of another name →
        refuse (corrected at f- round 3: FR1 goes by the subject alone). Before that,
        `seals_judge($task)`: 0 → out of scope (a v2.1 task), unless the index's
        `a-task-plan.md` reads 2.2, which refuses because the working tree's header
        differs from the commit's; its `format` Refusal refuses
- [ ] Format needs no object: the staged file must be a regular file, and its version must
      exist and keep rounds for every letter that 2.2 does (`keeps_rounds`), so 2.1 refuses
      and a later reviewed format passes
- [ ] For a squash or checkpoint in scope, build the would-be commit once: `write-tree`
      (the commit's index) through `ArtefactHelpers::git_with_lock_retry`, whose output
      mixes in stderr and so is used only when it is exactly one object id, then
      `commit-tree` (`loud`) with one `-p` per parent above, the stripped message on stdin,
      and `-c` name, email and `commit.gpgSign=false`, so a missing identity cannot fail
      it. Git's own message is the cause when either fails
- [ ] Squash: `verify_squash($root, $new)`, with the one route c- step 6 gives
- [ ] Checkpoint, over the phase file and its review directory (`letter_family`,
      `round_phase` and `preserved_rel` name it; no second composition): every path the
      object holds there must have the same bytes on disk (`paths_differing_from_head`
      with the object as its commit and `--no-replace-objects`, as its other callers pass;
      it hashes, because `assume-unchanged` and
      `skip-worktree` mute a `git diff`), and `ls-files --others` without
      `--exclude-standard` must list nothing but the sandbox's device placeholders. Then
      the untracked rule over the chain, then `commit_closed_refusal`. Both untracked
      reads add each path `ls-files -z` (`index => 1`, the same pathspecs) lists that the
      object's `ls-tree -r -z --name-only` does not: a `git add -N` file is in the index
      but not in the object, so `--others` misses it. Not a `git diff`, which
      `assume-unchanged` and `skip-worktree` empty (both probed, git 2.43) and which can
      show a moved file as a rename
- [ ] Judge every shape in scope; the first refusal returns. One `eval` around scope and
      judgement: `$@` copied at once, a Refusal gives its own message and route, and only a
      plain die gets the route "fix the cause, then commit again". A path or header value
      quoted in a cause goes through `printable`
- [ ] The untracked rule is one function, taken out of `changed_since`, used by both

### Step 5: The helper and the hook part
- [ ] `cwf-commit-closure-check --message=<file>`: `use CWF::Seal ()`, then
      `verify_running` over itself and the modules only a late `require` loads (`TaskState
      PhaseSetHistory Backlog Validate::Templates`; the last through `detect_format`, at
      `.cwf/lib/CWF/WorkflowFiles.pm:529`), then `commit_refusal`. A module missing from
      the list is refused by name, never loaded unverified. Exit 0, 1
      with the cause and route on stderr, or 2. The file is read as bytes. No other option
- [ ] The hook part: one `exec`, a comment saying what it refuses. Template and copy
      byte-identical; both registered
- [ ] Hook tests, in `t/commit-closure.t`, on its own small install built from
      `t/lib/CWFTest/GitHooks.pm` (`install_dispatcher`, `copy_tree`, `write_hashes`):
      part 16 only, the whole templates tree (without it the late load above is never
      reached and its test proves nothing), and `cwf-privgrep` with its rules, which
      `verify_running` always hashes. `CWFTest::PrivacyHome` keeps the owner's `~/.cwf` out

### Step 6: Docs (FR7)
- [ ] Glossary and `checkpoint-commit.md`: where the gate runs (two helpers, commit time,
      the closed reading), what a refusal looks like, that CwF gives no way to skip it, the
      gaps by name (b- FR7, c- § "Gaps the docs name"), and that a later passing seal
      reopens a closed phase. `INSTALL.md` § 4: the new part in "What CwF's parts do"

### Step 7: Validation
- [ ] `prove -rQ -j16 t/`; `cwf-manage validate`; the after-run of Step 1's timings
- [ ] Install the part here in Step 5, so every later commit of this task, its checkpoints
      and its squash go through it (FR5's "the full flow passes")

## Code Changes
The part that is easy to get wrong is which index each read uses.

### Before
```perl
sub _unset { return $_[0]{xdg} ? [grep { $_ ne 'XDG_CONFIG_HOME' } @UNSET] : [@UNSET] }
```

### After
```perl
# { index => 1 } keeps GIT_INDEX_FILE: in a commit hook that index is the commit
# (git's own lock file under -a or a pathspec), and the real one is not.
sub _unset {
    my %keep = (XDG_CONFIG_HOME => $_[0]{xdg}, GIT_INDEX_FILE => $_[0]{index});
    return [grep { !$keep{$_} } @UNSET];
}
```

Measured (d- probe, throwaway repository): `git write-tree` in a `commit-msg` hook, under
the hook's `GIT_INDEX_FILE`, gave the tree git then committed for a staged commit, `-a`, a
pathspec, `--amend`, `--allow-empty`, a merge, and `-a` from a subdirectory. `MERGE_HEAD`
exists at that point in a merge.

## Test Coverage
**See e-testing-plan.md for complete test plan**

Each refusal case is a real `git commit` in a fixture install. It asserts that HEAD did not
move, that the index is unchanged and that stderr holds the expected cause, and it is
paired with an accepted commit in the same fixture, so no broken fixture or early die can
pass it. `git commit` hides the helper's exit code: direct helper tests tell 1 from 2.
- Checkpoint subject over: changed work; an untracked file under review; an unflagged
  finding; an owner condition at the round limit; a record that differs from the working
  tree; an untracked record. By plain commit, `-a`, a pathspec that hides unreviewed work
  already in HEAD, and `--amend`
- A record that differs under `assume-unchanged`, and an ignored, untracked one; a record
  and a file under review added with `git add -N`, each also under `skip-worktree` and
  `assume-unchanged`, and a tracked file under review moved and then added with it
- A checkpoint whose staged a- header reads 2.2 while the working tree's reads 2.1
- A second directory for the task's number; the two-commit downgrade (move `a-task-plan.md`
  away, then set the phase to 2.1 under its checkpoint subject)
- A checkpoint subject folded over two lines, and one whose commit also has a valid 2.2
  header staged (both shapes judged)
- A squash with no checkpoints branch (its route followed to an accepted squash), with one
  at HEAD, with one holding only an unrelated commit, one of a task with no
  `a-task-plan.md` in its history, one with a differing tree, one with its headers
  downgraded, one after an earlier commit planted `docs/<num>-chore-x/`, and a good one; a
  `--no-ff` merge and an octopus merge bringing in a good squash; a subtask's squash and a
  v2.1 task's squash, the latter on a branch with history and on an unborn one (accepted)
- A header removed, set to 2.1, set to an unknown version, a phase file replaced by a
  symlink; and one left alone
- Accepted: `cwf-seal work`, a round's seal, a waiver, `cwf-checkpoint-commit` for a plan
  phase and an exec phase, `Task 9999:` with no directory, a first commit in an unborn
  repository that adds a phase file, a v2.1 task's f- checkpoint, and a work commit while
  another phase file of the task is unreadable
- A die inside the judgement refuses a checkpoint commit, and so does failed format
  detection for a staged phase file; a held index lock is named in the refusal; a modified
  helper or module exits 2 and refuses

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Author findings
Author finding 1 (round 9804671588d5-1797941194): security: no; important; `verify_squash`
refuses every v2.1 task's squash, so the hook would block squashes in installs that still
have v2.1 tasks; resolved by the v2.1 rule in Step 4.

## Decomposition Check
No signals triggered: one module's judgement, one helper, one hook part.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Found and recorded, not fixed here: a subtask's squash never verifies (backlog: "A
subtask's squash commit never verifies"). It predates this task; the hook leaves such a
squash alone, and it still reads as not closed.


## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
All steps done; f- lists the deviations. One rule was wrong and is corrected above: a
checkpoint commit without its phase file is refused.

## Lessons Learned
Check each "out of scope" rule against the requirement it narrows.
